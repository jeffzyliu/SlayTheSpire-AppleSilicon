#!/usr/bin/env bash
# Try ./sts install, restore and hidpi in a made-up Steam folder, also with failures half-way. It never touches the real one.
# Usage: tests/test-install.sh [APP]
app=$(cd "${1:-$(dirname "$0")/../SlayTheSpireArm.app}" && pwd -P) || exit 1
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
run=$root/work/runs/install
discard "$run"
export STS_GAME_DIR="$run/Steam folder/SlayTheSpire"
res=SlayTheSpire.app/Contents/Resources

setup() {  # a stock app that someone played
  discard "$STS_GAME_DIR"
  mkdir -p "$STS_GAME_DIR"
  cd "$STS_GAME_DIR"
  cp -Rc "$stock" SlayTheSpire.app
  mkdir -p "$res/mods" "$res/runs/IRONCLAD" "$res/runresumer"
  echo save-1 > "$res/saves/IRONCLAD.autosave"
  echo '{"name":"Someone"}' > "$res/preferences/STSPlayer"
  echo run > "$res/runs/IRONCLAD/1.run"
  echo mod > "$res/mods/A mod.jar"
  echo 1920 > "$res/info.displayconfig"
}
# everything in a folder: names, contents and links
tree() { (cd "$1" && { find . -type f -exec shasum {} + ; find . -type l -exec stat -f '%N -> %Y' {} +; } | LC_ALL=C sort | shasum); }
expect() { [ "$2" = "$3" ] || die "$1: expected '$2', found '$3'"; }
arch() { lipo -archs SlayTheSpire.app/Contents/MacOS/SlayTheSpire; }
sts() { "$root/sts" "$@" > "$run/log" 2>&1; }
works() { sts "$@" || { cat "$run/log" >&2; die "$* failed"; }; }
refuses() {  # MESSAGE COMMAND...: it fails with the message and changes nothing
  local message=$1 before after
  shift
  before=$(tree .)
  if sts "$@"; then die "$* worked, but should fail with '$message'"; fi
  grep -qF -- "$message" "$run/log" || { cat "$run/log" >&2; die "expected '$message'"; }
  after=$(tree .)
  expect "folder after a failed $*" "$before" "$after"
}
olds() { find . -maxdepth 1 -name 'SlayTheSpire-old-*' | wc -l | tr -d ' '; }
player_data() { (cd "$res" && cat saves/IRONCLAD.autosave preferences/STSPlayer runs/IRONCLAD/1.run "mods/A mod.jar" info.displayconfig | tr '\n' ' '); }

setup
before=$(tree SlayTheSpire.app)
works install "$app"
expect "architecture" arm64 "$(arch)"
expect "player data" 'save-1 {"name":"Someone"} run mod 1920 ' "$(player_data)"
expect "the old app" "$before" "$(tree SlayTheSpire-old-*.app)"
STOCK_APP=$stock works check "$STS_GAME_DIR/SlayTheSpire.app"
echo "OK: install"

echo save-2 > "$res/saves/IRONCLAD.autosave"
rm "$res/mods/A mod.jar"
sleep 1 # the name of an old app has seconds
works restore
expect "architecture" x86_64 "$(arch)"
expect "save" save-2 "$(cat "$res/saves/IRONCLAD.autosave")"
[ ! -e "$res/mods/A mod.jar" ] || die "restore brought a deleted mod back"
expect "number of old apps" 2 "$(olds)"
sleep 1
works restore
expect "architecture after going back twice" arm64 "$(arch)"
echo "OK: restore"

setup
works install "$app"
sleep 1
works install "$app"
echo save-3 > "$res/saves/IRONCLAD.autosave"
sleep 1
intel=$(find . -maxdepth 1 -name 'SlayTheSpire-old-*' | sort | head -1)
grep -qF "${intel#./} (Intel)" "$run/log" || die "the Intel app is not listed"
works restore "${intel#./}"
expect "architecture after going back by name" x86_64 "$(arch)"
expect "save after going back by name" save-3 "$(cat "$res/saves/IRONCLAD.autosave")"
refuses "there is no SlayTheSpire-old-1.app" restore SlayTheSpire-old-1.app
echo "OK: restore an app by its name"

setup
mv SlayTheSpire.app Other.app
ln -s Other.app SlayTheSpire.app
before=$(tree Other.app)
works install "$app"
[ ! -L SlayTheSpire.app ] || die "SlayTheSpire.app is still a link"
expect "player data of a linked app" 'save-1 {"name":"Someone"} run mod 1920 ' "$(player_data)"
expect "the linked app" "$before" "$(tree Other.app)"
sleep 1
works restore
expect "architecture" x86_64 "$(arch)"
expect "the linked app" "$before" "$(tree Other.app)"
echo "OK: SlayTheSpire.app is a link"

# other mod launchers than the stock one: made from it, with another file inside
launcher=$res/mts-launcher.jar
other_launcher() {  # [JAR]: with the libsteamworks4j of JAR
  setup
  mkdir -p "$run/other"
  echo new > "$run/other/new.txt"
  [ -z "${1:-}" ] || unzip -qo "$1" libsteamworks4j.dylib -d "$run/other"
  chmod u+w "$launcher"
  (cd "$run/other" && zip -q -X "$STS_GAME_DIR/$launcher" ./*)
  rm -r "$run/other"
}
other_launcher
chmod 444 "$launcher"
works install "$app"
expect "the file in the launcher" new "$(unzip -p "$launcher" new.txt)"
for library in "${tool_libraries[@]}"; do
  expect "$library in the launcher" "$(unzip -p "$app/Contents/Resources/mts-launcher.jar" "$library" | shasum)" "$(unzip -p "$launcher" "$library" | shasum)"
done
sleep 1
works install "$app" # over an app that has it already
expect "the file in the launcher after a second install" new "$(unzip -p "$launcher" new.txt)"
other_launcher "$stock/Contents/Resources/$game_jar"
refuses "another version of steamworks4j" install "$app"
other_launcher "$app/Contents/Resources/$game_jar"
before=$(shasum < "$launcher")
works install "$app"
expect "a launcher with its own arm64 library" "$before" "$(shasum < "$launcher")"
other_launcher
works install "$app"
sleep 1
works restore "$stock"
grep -q "mod launcher.* Yours is in SlayTheSpire-old-" "$run/log" || die "restore does not say where the mod launcher of the player is"
echo "OK: other mod launchers are kept"

setup
refuses "has no HiDPI mode" hidpi on
works install "$app"
export STS_SCREEN='1512 982 2'
config() { printf '%s\n' "$@" > "$res/info.displayconfig"; }
display() { echo "$(tr '\n' ' ' < "$res/info.displayconfig")$([ ! -e "$res/hidpi" ] || echo hidpi)"; }
works hidpi off # it is off
config 1512 982 60 false true true
works hidpi on
expect "borderless, on" '3024 1964 60 false true true hidpi' "$(display)"
works hidpi on # again
expect "borderless, on twice" '3024 1964 60 false true true hidpi' "$(display)"
works hidpi off
expect "borderless, off" '1512 982 60 false true true ' "$(display)"
config 1280 720 144 false false false
works hidpi on
expect "a window, on" '2560 1440 144 false false false hidpi' "$(display)"
works hidpi off
expect "a window, off" '1280 720 144 false false false ' "$(display)"
config 1512 982 60 true false true
works hidpi on
expect "fullscreen, on" '1512 982 60 true false true hidpi' "$(display)"
rm "$res/hidpi" "$res/info.displayconfig"
works hidpi on # before the first start of the game
[ -e "$res/hidpi" ] && [ ! -e "$res/info.displayconfig" ] || die "expected only the file hidpi"
rm "$res/hidpi"
config 1512 982 60 false true true
works hidpi on
sleep 1
works restore
expect "back to an app without HiDPI mode" '1512 982 60 false true true ' "$(display)"
works install "$app"
tail -f "$res/desktop-1.0.jar" > /dev/null &
reader=$!
refuses "the game is running" hidpi on
kill "$reader"
wait "$reader" 2> /dev/null || true
config nonsense
refuses "cannot read info.displayconfig" hidpi on
STS_SCREEN='1920 1080 1' refuses "no HiDPI display" hidpi on
unset STS_SCREEN
echo "OK: hidpi"

setup
refuses "to go back to" restore
refuses "not an arm64 app" install "$stock"
tail -f "$res/desktop-1.0.jar" > /dev/null &
reader=$!
refuses "the game is running" install "$app"
kill "$reader"
wait "$reader" 2> /dev/null || true
echo x >> "$res/desktop-1.0.jar"
refuses "not version 2.3.4" install "$app"
cp "$app/Contents/MacOS/SlayTheSpire" SlayTheSpire.app/Contents/MacOS/ # Steam may leave our launcher when it updates the game
cp -f "$app/Contents/Resources/desktop-1.0.jar" "$res/"
echo new > "$run/new.txt"
(cd "$run" && zip -q -X "$STS_GAME_DIR/$res/desktop-1.0.jar" new.txt)
refuses "not version 2.3.4" install "$app"
echo "OK: wrong uses are refused"

setup
chflags uchg "$res/info.displayconfig"
chmod +a "everyone deny delete" "$res/mods"
chmod 555 "$res/mods"
works install "$app"
sleep 1
works restore
sleep 1
works install "$app"
printf '%s\n' 3024 1964 60 false true true > "$run/config"
chflags nouchg "$res/info.displayconfig"
cp "$run/config" "$res/info.displayconfig"
touch "$res/hidpi"
chflags uchg "$res/info.displayconfig"
sleep 1
STS_SCREEN='1512 982 2' works restore "$stock"
expect "the size after going back from HiDPI mode" 1512 "$(sed -n 1p "$res/info.displayconfig")"
echo "OK: files and folders that the player locked"

setup
sts install "$app" &
first=$!
until [ -e .sts-new.app ]; do sleep 0.05; done
if "$root/sts" install "$app" > "$run/second" 2>&1; then die "two installs ran at the same time"; fi
grep -qF "another ./sts install" "$run/second" || { cat "$run/second" >&2; die "expected a message about the other install"; }
wait "$first" || { cat "$run/log" >&2; die "the first install failed"; }
STOCK_APP=$stock works check "$STS_GAME_DIR/SlayTheSpire.app"
echo "OK: a second install at the same time is refused"

setup
before=$(tree .)
set -m # a process group of its own, as in a terminal
sts install "$app" &
first=$!
set +m
until [ -e .sts-new.app ]; do sleep 0.05; done
kill -INT -- "-$first"
if wait "$first"; then die "the interrupted install reported success"; fi
expect "the folder after Ctrl-C" "$before" "$(tree .)"
echo "OK: Ctrl-C"

# commands that fail, or are killed, at the N-th call
mkdir "$run/bin"
for command in cp mv diff; do
  # shellcheck disable=SC2016
  printf '#!/bin/bash\nn=$(($(cat "$COUNTER.%s" 2> /dev/null || echo 0) + 1)); echo $n > "$COUNTER.%s"\nif [ "$FAIL" = "%s $n" ]; then [ -z "${KILL:-}" ] || kill -9 $PPID; exit 1; fi\nexec %s "$@"\n' \
    "$command" "$command" "$command" "$(command -v "$command")" > "$run/bin/$command"
  chmod +x "$run/bin/$command"
done
export COUNTER=$run/counter
setup
chflags uchg "$res/info.displayconfig"
for fail in 'cp 1' 'cp 5' 'diff 3' 'mv 1' 'mv 2'; do
  rm -f "$COUNTER".*
  FAIL=$fail PATH=$run/bin:$PATH refuses "Nothing was installed" install "$app"
done
[ ! -e .sts-new.app ] || die "parts are left over"
echo "OK: after a failed command, the folder is as before"

setup
mkdir "$run/bin2"
printf '#!/bin/bash\n[ -e "%s" ] || { tail -f "%s" > /dev/null 2>&1 & echo $! > "%s"; }\nexec %s "$@"\n' \
  "$run/reader" "$STS_GAME_DIR/$res/desktop-1.0.jar" "$run/reader" "$(command -v diff)" > "$run/bin2/diff"
chmod +x "$run/bin2/diff"
PATH=$run/bin2:$PATH refuses "the game is running" install "$app"
kill "$(cat "$run/reader")"
echo "OK: a game that starts during an install"

for fail in 'cp 2' 'mv 2'; do
  rm -f "$COUNTER".*
  setup
  before=$(tree SlayTheSpire.app)
  if (KILL=1 FAIL=$fail PATH=$run/bin:$PATH; export KILL FAIL PATH; sts install "$app") 2> /dev/null; then die "the kill at $fail had no effect"; fi
  if [ "$fail" = 'mv 2' ]; then
    [ ! -e SlayTheSpire.app ] || die "expected the state between two renames"
    refuses "Run ./sts restore first" install "$app"
    if sts restore "$app"; then die "restore APP after a kill reported success"; fi
    grep -q "run the command again" "$run/log" || { cat "$run/log" >&2; die "expected a word about the second run"; }
  fi
  expect "the app after a kill at $fail" "$before" "$(tree SlayTheSpire.app)"
  works install "$app"
  expect "player data after a kill at $fail" 'save-1 {"name":"Someone"} run mod 1920 ' "$(player_data)"
  [ ! -e .sts-new.app ] || die "parts are left over"
  STOCK_APP=$stock works check "$STS_GAME_DIR/SlayTheSpire.app"
done
echo "OK: after a kill, nothing is lost and a new install works"
cd "$root"
discard "$run"
