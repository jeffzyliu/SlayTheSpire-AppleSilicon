#!/usr/bin/env bash
# Put an app into the Steam folder of the game, with the saves, settings and mods of the app that is there now. See ./sts.
# Usage: scripts/install.sh install [APP]   APP: default ./SlayTheSpireArm.app
#        scripts/install.sh restore         go back to the app that the last install or restore replaced
# No app is changed or deleted: a new copy is put together first, then it takes the name SlayTheSpire.app, and the app that had this
# name is kept as SlayTheSpire-old-DATE.app. STS_GAME_DIR names another game folder.
mode=$1
new=''
if [ "$mode" = install ]; then new=$(cd "${2:-$(dirname "$0")/../SlayTheSpireArm.app}" && pwd -P) || exit 1; fi
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
game=${STS_GAME_DIR:-$HOME/Library/Application Support/Steam/steamapps/common/SlayTheSpire}
cd "$game"
current=SlayTheSpire.app
parts=.sts-new.app # Steam and the Finder do not show it
exists() { [ -e "$1" ] || [ -L "$1" ]; }
previous=$(find . -maxdepth 1 -name 'SlayTheSpire-old-*.app' | LC_ALL=C sort | tail -1)

if ! exists "$current" && [ -n "$previous" ]; then
  [ "$mode" = restore ] || die "$current is missing, because an earlier install was cut off. Run ./sts restore first."
  mv "$previous" "$current"
  echo "An earlier install was cut off. $current is back as it was."
  exit 0
fi
[ -f "$current/Contents/Resources/$game_jar" ] || die "no $current with the game in $game"
if [ "$mode" = restore ]; then
  [ -n "$previous" ] || die "there is no SlayTheSpire-old-*.app in $game to go back to"
  new=$(cd "$previous" && pwd -P)
fi
[ -x "$new/Contents/MacOS/SlayTheSpire" ] && [ -f "$new/Contents/Resources/$game_jar" ] || die "$new is not a Slay the Spire app"
if [ "$mode" = install ]; then
  lipo "$new/Contents/MacOS/SlayTheSpire" -verify_arch arm64 || die "$new is not an arm64 app; make one with ./sts build"
  # an Intel app comes from Steam: after an update of the game, this project would put the old version back
  if ! lipo "$current/Contents/MacOS/SlayTheSpire" -verify_arch arm64; then
    (cd "$current" && grep -F "/$game_jar" "$stock_hashes" | shasum -a 256 -c --quiet > /dev/null 2>&1) ||
      die "the game in the Steam folder is not version 2.3.4"
  fi
fi
for app in "$current" "$new"; do
  ! lsof -t -- "$app/Contents/Resources/$game_jar" > /dev/null 2>&1 || die "the game is running from $app; quit it first"
done

old=SlayTheSpire-old-$(date +%Y%m%d-%H%M%S).app
! exists "$old" || die "$old already exists; try again"
swapped=''
undo() {
  local status=$?
  if [ -z "$swapped" ]; then
    if ! exists "$current" && exists "$old"; then mv "$old" "$current"; fi
    rm -rf "$parts"
    echo "Nothing was installed; $current is as it was." >&2
  fi
  exit "$status"
}
trap undo EXIT
trap 'exit 1' INT TERM HUP

rm -rf "$parts" # from a run that was cut off
cp -Rcp "$new" "$parts"
# what the game does not bring along belongs to the player: saves, settings, statistics, mods, and what mods write
shipped=$(sed -n 's|.*Contents/Resources/\([^/]*\).*|\1|p' "$stock_hashes" | sort -u)
players() { (cd "$1/Contents/Resources" && find . -mindepth 1 -maxdepth 1 | sed 's|^\./||' | grep -vxF "$shipped" || true); }
while IFS= read -r item; do rm -rf "$parts/Contents/Resources/$item"; done < <(players "$parts")
count=0
while IFS= read -r item; do
  cp -Rcp "$current/Contents/Resources/$item" "$parts/Contents/Resources/$item"
  diff -r "$current/Contents/Resources/$item" "$parts/Contents/Resources/$item" > /dev/null || die "the copy of $item differs from its source"
  count=$((count + 1))
done < <(players "$current")

# The player may have a newer mod launcher than the game brings: some Workshop versions of ModTheSpire come with one. Keep any launcher
# but the stock one, and put the arm64 libraries into it, because its own are usually for Intel only.
launcher=Contents/Resources/mts-launcher.jar
if [ "$mode" = install ] && [ -f "$current/$launcher" ] &&
  ! (cd "$current" && grep -F "$launcher" "$stock_hashes" | shasum -a 256 -c --quiet > /dev/null 2>&1); then
  steam=$game/$parts/steam
  mkdir -p "$steam/ours" "$steam/theirs"
  unzip -q "$new/$launcher" "${tool_libraries[@]}" -d "$steam/ours"
  cp -p "$current/$launcher" "$parts/$launcher"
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

mv "$current" "$old"
mv "$parts" "$current"
swapped=1
echo "$current is now a copy of $new, with $count files and folders of the player (saves, settings, mods)."
echo "The app that was there is $old. Keep it until you have played; then you may delete it. ./sts restore goes back to it."
