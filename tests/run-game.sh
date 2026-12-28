#!/usr/bin/env bash
# Play the harness script in a throwaway copy of an app, without Steam or network, on a fixed fresh profile.
# Usage: tests/run-game.sh APP LABEL [SEED] [COMBATS]
# Environment: STS_JRE (run on this JRE, not the one of the app),
#   STS_CHARACTER (default IRONCLAD), STS_LANGUAGE (default ENG), STS_CONTINUE=1 (save, quit and continue on the way),
#   STS_CONTROLLERS=1 (also load the controller library),
#   STS_CONTROLLERS=fake (the same with a made-up controller, which also plays a turn),
#   STS_SOUND=1 (write the sound to out/sound.wav, at full volume; nothing is audible),
#   STS_MODS=DIR (start with DIR/ModTheSpire.jar and all mods of DIR/mods),
#   STS_FPS (frame rate cap, default 240), STS_BENCH=1 (benchmark mode, see tests/bench.sh)
# Output: work/runs/LABEL/out (trace.jsonl, screenshots, images.txt, result.txt) and work/runs/LABEL/game.log
[ $# -ge 2 ] || { sed -n '2,11p' "$0" >&2; exit 2; }
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
app=$1 label=$2 seed=${3:-ARM64} floors=${4:-3}
res=$app/Contents/Resources
case "$label" in ''|*/*|.*) echo "bad label: $label" >&2; exit 2;; esac
[ -f "$res/desktop-1.0.jar" ] || { echo "not a Slay the Spire app: $app" >&2; exit 2; }

run=$root/work/runs/$label
rm -rf "$run"
mkdir -p "$run"/{game/preferences,home,tmp,out,classes}
cp -c "$res/desktop-1.0.jar" "$run/game/"
cp -Rc "${STS_JRE:-$res/jre}" "$run/game/jre"

# a profile with a name, tutorials seen, silent audio and no uploads; NEOW_SKIP false starts the run on the map
printf '1280\n720\n%s\nfalse\nfalse\nfalse\n' "${STS_FPS:-240}" > "$run/game/info.displayconfig"
p=$run/game/preferences
echo '{"DEFAULT_SLOT":"0","PROFILE_NAME":"Harness"}' > "$p/STSSaveSlots"
echo '{"name":"Harness","alias":"harness"}' > "$p/STSPlayer"
echo '{"Master Volume":"0.0","Ambience On":"true","Mute in Bg":"false"}' > "$p/STSSound"
echo '{"Upload Data":"false","Fast Mode":"true","LANGUAGE":"'"${STS_LANGUAGE:-ENG}"'"}' > "$p/STSGameplaySettings"
echo '{"NEOW_SKIP":"false","NEOW_INTRO":"true","NO_FTUE":"true","COMBAT_TIP":"true","BLOCK TIP":"true","POWER_TIP":"true","M_POWER_TIP":"true","ENERGY_USE_TIP":"true","SHUFFLE_TIP":"true","POTION_TIP":"true","CARD_REWARD_TIP":"true","INTENT_TIP":"true","RELIC_TIP":"true"}' > "$p/STSTips"

sources=(tests/harness/Harness.java) class_path=desktop-1.0.jar
if [ -n "${STS_MODS:-}" ]; then
  cp -c "$STS_MODS/ModTheSpire.jar" "$run/game/"
  cp -Rc "$STS_MODS/mods" "$run/game/mods"
  sources+=(tests/harness/HarnessMod.java) class_path+=:ModTheSpire.jar
fi
(cd "$run/game" && "$JAVA_HOME/bin/javac" -nowarn -cp "$class_path" -d "$run/classes" "${sources[@]/#/$root/}")
program=(-cp "desktop-1.0.jar:$run/classes" Harness)
if [ -n "${STS_MODS:-}" ]; then
  echo '{"modid":"harness","name":"Harness","version":"1.0.0","author_list":[],"description":""}' > "$run/classes/ModTheSpire.json"
  jar cf "$run/game/mods/harness.jar" -C "$run/classes" .
  ids=()
  for mod in "$run"/game/mods/*.jar; do
    unzip -p "$mod" ModTheSpire.json > "$run/mod.json"
    ids+=("$(plutil -extract modid raw -o - "$run/mod.json")")
  done
  program=(-jar ModTheSpire.jar --skip-launcher --skip-intro --mods "$(IFS=,; echo "${ids[*]}")")
fi

options=("-Dharness.character=${STS_CHARACTER:-IRONCLAD}") libraries=()
[ "${STS_CONTINUE:-}" != 1 ] || options+=(-Dharness.continue=true)
if [ "${STS_BENCH:-}" = 1 ]; then
  clang -Wall -Werror -O2 -o "$run/rusage" tests/bench/rusage.c
  options+=("-Dharness.rusage=$run/rusage")
else
  tests/window/build-desktop.sh "$run/desktop.dylib"
  libraries+=("$run/desktop.dylib")
  export STAND_IN_FOCUS=1 # the stock app does not ask for the focus, and the controller library needs it
  options+=(-Dapple.awt.UIElement=true)
fi
if [ -n "${STS_CONTROLLERS:-}" ]; then
  clang -Wall -Werror -Wno-deprecated-declarations -arch arm64 -arch x86_64 -dynamiclib -framework CoreFoundation -framework IOKit \
    -o "$run/controller.dylib" tests/controller/controller.m
  libraries+=("$run/controller.dylib")
  options+=(-Dharness.controllers=true)
fi
if [ "${STS_CONTROLLERS:-}" = fake ]; then
  touch "$run/controller"
  export FAKE_CONTROLLER=$run/controller
  options+=("-Dharness.fakeController=$run/controller")
fi
if [ "${STS_SOUND:-}" = 1 ]; then
  sed -i '' 's/"Master Volume":"0.0"/"Master Volume":"1.0"/' "$p/STSSound"
  printf '[general]\nfrequency = 44100\n[wave]\nfile = %s\n' "$run/out/sound.wav" > "$run/alsoft.conf"
  export ALSOFT_DRIVERS=wave ALSOFT_CONF=$run/alsoft.conf
fi
# macOS removes this variable when sandbox-exec starts, so env sets it after that
insert=()
[ ${#libraries[@]} = 0 ] || insert=(env "DYLD_INSERT_LIBRARIES=$(IFS=:; echo "${libraries[*]}")")
user_home=$HOME
rc=0
limit=300 # seconds; ModTheSpire stays open, for example, when a patch of a mod does not fit
(cd "$run/game" && exec perl -e 'alarm shift; exec @ARGV or die' "$limit" env HOME="$run/home" sandbox-exec -D HOME_DIR="$user_home" -D RUN_DIR="$run" -f "$root/tests/harness/no-steam.sb" \
  ${insert[@]+"${insert[@]}"} jre/bin/java -Xmx1G -Duser.home="$run/home" -Djava.io.tmpdir="$run/tmp" \
  -Dharness.out="$run/out" -Dharness.seed="$seed" -Dharness.floors="$floors" \
  ${options[@]+"${options[@]}"} "${program[@]}") > "$run/game.log" 2>&1 &
game=$!
trap 'kill "$game" 2> /dev/null || true' EXIT
if [ "${STS_BENCH:-}" = 1 ]; then
  clang -fobjc-arc -Wall -Werror -framework AppKit -o "$run/background" tests/harness/background.m
  "$run/background" "$game" &
fi
wait "$game" || rc=$?
trap - EXIT

[ "$rc" != 142 ] || { tail -20 "$run/game.log" >&2; echo "$label: the game did not end within $limit seconds; see $run/game.log" >&2; exit 1; }
[ -f "$run/out/result.txt" ] || { echo "$label: no result (exit $rc); see $run/game.log" >&2; exit 1; }
sed "s/^/$label: /" "$run/out/result.txt"
# mods may report errors that are not ours; tests/test-mods.sh compares them with those of the Intel game
errors='Exception|UnsatisfiedLinkError'; [ -z "${STS_MODS:-}" ] || errors=UnsatisfiedLinkError
if grep -nE "$errors" "$run/game.log" >&2; then echo "$label: exceptions in the log" >&2; exit 1; fi
# every native library the game uses must have been loaded, for the architecture of the app
arch=$(lipo -archs "$run/game/jre/bin/java")
suffix=''; [ "$arch" = x86_64 ] && suffix=64
for lib in "libgdx$suffix" "libgdx-freetype$suffix" ${STS_CONTROLLERS:+"libgdx-controllers-desktop$suffix"} liblwjgl openal libsteamworks4j libsteam_api; do
  f=$(grep "^$run/tmp/.*/$lib\.dylib$" "$run/out/images.txt" | head -1 || true)
  [ -n "$f" ] || { echo "$label: $lib.dylib was not loaded" >&2; exit 1; }
  lipo "$f" -verify_arch "$arch" || { echo "$label: $f is not $arch" >&2; exit 1; }
done

# libGDX 1.9.5 ends a normal exit with System.exit(-1)
[ "$rc" = 0 ] || [ "$rc" = 255 ] || { echo "$label: the game exited with $rc" >&2; exit 1; }
[[ $(head -1 "$run/out/result.txt") == PASS* ]]
