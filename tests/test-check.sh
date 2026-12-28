#!/usr/bin/env bash
# Break copies of an app, one thing at a time: ./sts check must find each. Usage: tests/test-check.sh [APP]
app=$(cd "${1:-$(dirname "$0")/../SlayTheSpireArm.app}" && pwd -P) || exit 1
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
export STOCK_APP=$stock
run=$root/work/runs/check
rm -rf "$run"
mkdir -p "$run"
copy=$run/copy.app
res=$copy/Contents/Resources launcher=$copy/Contents/MacOS/SlayTheSpire

fresh() { rm -rf "$copy"; cp -Rc "$app" "$copy"; }
check() { ./sts check "$copy" > "$run/log" 2>&1; }
finds() {  # MESSAGE: what is wrong with the copy
  if check; then die "the check missed it: $1"; fi
  grep -qF -- "$1" "$run/log" || { cat "$run/log" >&2; die "expected '$1'"; }
  fresh
}

fresh
mkdir -p "$res/mods"
echo mod > "$res/mods/A mod.jar"
check || { cat "$run/log" >&2; die "the check refuses a good app"; }
grep -q 'Not part of the game.* mods' "$run/log" || die "the check does not name the mods"
fresh

echo x >> "$res/config.json"
finds "wrong set of changed files"
cp "$stock/Contents/MacOS/SlayTheSpire" "$launcher"
finds "wrong set of changed files"
echo x > "$copy/Contents/MacOS/extra"
finds "files that are not part of the game"
printf X | dd of="$launcher" bs=1 seek=16500 conv=notrunc 2> /dev/null
finds "the launcher has no valid signature"
chmod a-x "$launcher"
finds "not executable"
echo x >> "$res/jre/lib/rt.jar"
finds "the JRE is not"
unzip -q "$stock/$(printf 'Contents/Resources/%s' "$game_jar")" openal.dylib -d "$run"
(cd "$run" && zip -q -X "$res/$game_jar" openal.dylib)
finds "wrong set of changed entries in $game_jar"
unzip -qo "$app/Contents/Resources/$game_jar" openal.dylib -d "$run"
printf X | dd of="$run/openal.dylib" bs=1 seek=40000 conv=notrunc 2> /dev/null
(cd "$run" && zip -q -X "$res/$game_jar" openal.dylib)
finds "openal.dylib in $game_jar has no valid signature"
echo x > "$run/new.txt"
(cd "$run" && zip -q -X "$res/mod-uploader.jar" new.txt)
finds "wrong set of changed entries in mod-uploader.jar"
if STOCK_APP=$app ./sts check "$copy" > "$run/log" 2>&1; then die "the check took our app for the stock app"; fi
grep -qF "is not the stock Steam app" "$run/log" || { cat "$run/log" >&2; die "expected a message about the stock app"; }

rm -rf "$run"
echo "OK: ./sts check finds changed, foreign, unsigned and Intel files"
