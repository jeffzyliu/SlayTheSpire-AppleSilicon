#!/usr/bin/env bash
# Put an app into the Steam folder of the game, with the saves, settings and mods of the app that is there now. See ./sts.
# Usage: scripts/install.sh install [APP]   APP: default ./SlayTheSpireArm.app
#        scripts/install.sh restore [APP]   go back to APP: an old app in the Steam folder by its name, or any other app of the game.
#                                           Default: the app that the last install or restore replaced
# No app is changed or deleted: a new copy is put together first, then it takes the name SlayTheSpire.app, and the app that had this
# name is kept as SlayTheSpire-old-DATE.app. STS_GAME_DIR names another game folder.
mode=$1 new=${2:-}
[ "$mode" = restore ] || new=${new:-$(dirname "$0")/../SlayTheSpireArm.app}
case $new in ''|SlayTheSpire-old-*.app) ;; *) new=$(cd "$new" && pwd -P) || exit 1;; esac
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
need_game_folder
game=$game_folder
cd "$game"
case $new in SlayTheSpire-old-*)
  [ -d "$new" ] || die "there is no $new in $game"
  new=$(cd "$new" && pwd -P);;
esac

# Only one at a time in this folder. The lock is on the open folder, and ends with this process and the commands it started.
exec 9< .
perl -e 'use Fcntl ":flock"; open my $folder, "<&=", 9 or die "$!\n"; flock($folder, LOCK_EX | LOCK_NB) or !$!{EWOULDBLOCK} or exit 1' ||
  die "another ./sts install or restore is at work in this folder"

current=SlayTheSpire.app
parts=.sts-new.app # Steam and the Finder do not show it
exists() { [ -e "$1" ] || [ -L "$1" ]; }
old_apps() { find . -maxdepth 1 -name 'SlayTheSpire-old-*.app' | sed 's|^\./||' | LC_ALL=C sort; }
previous=$(old_apps | tail -1)

if ! exists "$current" && [ -n "$previous" ]; then
  [ "$mode" = restore ] || die "$current is missing, because an earlier install was cut off. Run ./sts restore first."
  mv "$previous" "$current"
  echo "An earlier install was cut off. $current is back as it was."
  [ -z "$new" ] || die "nothing else was done; run the command again to go back to $(basename "$new")"
  exit 0
fi
[ -f "$current/Contents/Resources/$game_jar" ] || die "no $current with the game in $game"
if [ "$mode" = restore ] && [ -z "$new" ]; then
  [ -n "$previous" ] || die "there is no SlayTheSpire-old-*.app in $game to go back to"
  new=$(cd "$previous" && pwd -P)
fi
[ -x "$new/Contents/MacOS/SlayTheSpire" ] && [ -f "$new/Contents/Resources/$game_jar" ] || die "$new is not a Slay the Spire app"

same_but_for() {  # JAR JAR LIBRARY...
  local first=$1 second=$2 libraries
  shift 2
  libraries=$(printf ' %s\n' "$@")
  [ "$(jar_entries "$first" | grep -vF "$libraries")" = "$(jar_entries "$second" | grep -vF "$libraries")" ]
}

# After an update of the game, this project would put the old version back
is_version_2_3_4() {
  if lipo "$current/Contents/MacOS/SlayTheSpire" -verify_arch arm64; then
    # Steam may leave our launcher in place, so look into the jar: only our libraries may differ from the jar that we bring
    same_but_for "$current/Contents/Resources/$game_jar" "$new/Contents/Resources/$game_jar" "${game_libraries[@]}"
  else
    (cd "$current" && grep -F "/$game_jar" "$stock_hashes" | shasum -a 256 -c --quiet > /dev/null 2>&1)
  fi
}
if [ "$mode" = install ]; then
  lipo "$new/Contents/MacOS/SlayTheSpire" -verify_arch arm64 ||
    die "$new is not an arm64 app; make one with ./sts build. To go back to an Intel app: ./sts restore APP"
  is_version_2_3_4 || die "the game in the Steam folder is not version 2.3.4"
fi
need_game_closed() {
  for app in "$current" "$new"; do
    ! lsof -t -- "$app/Contents/Resources/$game_jar" > /dev/null 2>&1 || die "the game is running from $app; quit it first"
  done
}
need_game_closed

old=SlayTheSpire-old-$(date +%Y%m%d-%H%M%S).app
! exists "$old" || die "$old already exists; try again"
swapped=''
undo() {
  local status=$?
  if [ -z "$swapped" ]; then
    if ! exists "$current" && exists "$old"; then mv "$old" "$current"; fi
    discard "$parts"
    echo "Nothing was installed; $current is as it was." >&2
  fi
  exit "$status"
}
trap undo EXIT
trap 'exit 1' INT TERM HUP

discard "$parts" # from a run that was cut off
cp -Rcp "$new" "$parts"
make_writable "$parts"
while IFS= read -r item; do rm -rf "$parts/Contents/Resources/$item"; done < <(player_items "$parts")
count=0
while IFS= read -r item; do
  cp -Rcp "$current/Contents/Resources/$item" "$parts/Contents/Resources/$item"
  diff -r "$current/Contents/Resources/$item" "$parts/Contents/Resources/$item" > /dev/null || die "the copy of $item differs from its source"
  count=$((count + 1))
done < <(player_items "$current")

# The player may have a newer mod launcher than the game brings: some Workshop versions of ModTheSpire come with one. Keep any launcher
# but the stock one, and put the arm64 libraries into it, because its own are usually for Intel only.
launcher=Contents/Resources/mts-launcher.jar
if [ "$mode" = install ] && [ -f "$current/$launcher" ] &&
  ! (cd "$current" && grep -F "$launcher" "$stock_hashes" | shasum -a 256 -c --quiet > /dev/null 2>&1); then
  steam=$game/$parts/steam
  mkdir -p "$steam/ours" "$steam/theirs"
  unzip -q "$new/$launcher" "${tool_libraries[@]}" -d "$steam/ours"
  cp -p "$current/$launcher" "$parts/$launcher"
  chmod u+w "$parts/$launcher"
  theirs=$steam/theirs/libsteamworks4j.dylib
  if unzip -l "$current/$launcher" libsteamworks4j.dylib > /dev/null; then
    unzip -q "$current/$launcher" libsteamworks4j.dylib -d "$steam/theirs"
    arch=x86_64
    ! lipo "$theirs" -verify_arch arm64 || arch=arm64
    missing=$(LC_ALL=C comm -23 <(native_exports $arch "$theirs") <(native_exports arm64 "$steam/ours/libsteamworks4j.dylib"))
    if [ -z "$missing" ]; then
      (cd "$steam/ours" && zip -q -X "$game/$parts/$launcher" "${tool_libraries[@]}")
    elif [ $arch != arm64 ]; then
      die "the mod launcher in $current needs another version of steamworks4j than this project builds"
    fi
  fi
  rm -rf "$steam"
  echo "The mod launcher of $current is kept, because it is not the stock one."
fi

if [ -e "$parts/Contents/Resources/hidpi" ] && ! has_hidpi_mode "$new/Contents/Resources/$game_jar"; then
  make_writable "$parts"
  "$root/scripts/hidpi.sh" off "$game/$parts" # else the saved size is twice that of the screen
fi

need_game_closed # a save that it wrote after the copy would be missing
mv "$current" "$old"
mv "$parts" "$current"
swapped=1
echo "$current is now a copy of $new, with $count files and folders of the player (saves, settings, mods)."
options=Contents/MacOS/launcher_opts.toml
cmp -s "$old/$options" "$current/$options" || echo "The options for Java in $options are those of the new app. Yours are in $old."
same_but_for "$old/$launcher" "$current/$launcher" "${tool_libraries[@]}" ||
  echo "The mod launcher in ${launcher##*/} is that of the new app. Yours is in $old."
echo "The app that was there is $old. Keep it until you have played; then you may delete it."
echo "To go back: ./sts restore, or ./sts restore APP for one of these:"
while IFS= read -r app; do echo "  $app ($(lipo -archs "$app/Contents/MacOS/SlayTheSpire" | sed 's/x86_64/Intel/'))"; done < <(old_apps)
