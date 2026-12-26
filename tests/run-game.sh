#!/usr/bin/env bash
# Play the harness script in a throwaway copy of an app, without Steam or network, on a fixed fresh profile.
# Usage: tests/run-game.sh APP LABEL [SEED] [COMBATS]
# Output: work/runs/LABEL/out (trace.jsonl, screenshots, images.txt, result.txt) and work/runs/LABEL/game.log
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(pwd -P)
[ $# -ge 2 ] || { sed -n '2,4p' "$0" >&2; exit 2; }
app=$1 label=$2 seed=${3:-ARM64} floors=${4:-3}
res=$app/Contents/Resources
jdk=${STS_JDK:-$root/zulu8-jdk}
case "$label" in ''|*/*|.*) echo "bad label: $label" >&2; exit 2;; esac
[ -f "$res/desktop-1.0.jar" ] || { echo "not a Slay the Spire app: $app" >&2; exit 2; }
[ -x "$jdk/bin/javac" ] || { echo "no javac in $jdk (set STS_JDK)" >&2; exit 2; }

run=$root/work/runs/$label
rm -rf "$run"
mkdir -p "$run"/{game/preferences,home,tmp,out,classes}
cp -c "$res/desktop-1.0.jar" "$run/game/"
cp -Rc "$res/jre" "$run/game/jre"

# a profile with a name, tutorials seen, silent audio and no uploads; NEOW_SKIP false starts the run on the map
printf '1280\n720\n240\nfalse\nfalse\nfalse\n' > "$run/game/info.displayconfig"
p=$run/game/preferences
echo '{"DEFAULT_SLOT":"0","PROFILE_NAME":"Harness"}' > "$p/STSSaveSlots"
echo '{"name":"Harness","alias":"harness"}' > "$p/STSPlayer"
echo '{"Master Volume":"0.0","Ambience On":"true","Mute in Bg":"false"}' > "$p/STSSound"
echo '{"Upload Data":"false","Fast Mode":"true"}' > "$p/STSGameplaySettings"
echo '{"NEOW_SKIP":"false","NEOW_INTRO":"true","NO_FTUE":"true","COMBAT_TIP":"true","BLOCK TIP":"true","POWER_TIP":"true","M_POWER_TIP":"true","ENERGY_USE_TIP":"true","SHUFFLE_TIP":"true","POTION_TIP":"true","CARD_REWARD_TIP":"true","INTENT_TIP":"true","RELIC_TIP":"true"}' > "$p/STSTips"

# -XDignore.symbol.file: lets javac see com.apple.eawt
"$jdk/bin/javac" -nowarn -XDignore.symbol.file -cp "$run/game/desktop-1.0.jar" -d "$run/classes" tests/harness/Harness.java

user_home=$HOME
rc=0
(cd "$run/game" && env HOME="$run/home" sandbox-exec -D HOME_DIR="$user_home" -D RUN_DIR="$run" -f "$root/tests/harness/no-steam.sb" \
  jre/bin/java -Xmx1G -Duser.home="$run/home" -Djava.io.tmpdir="$run/tmp" \
  -Dharness.out="$run/out" -Dharness.seed="$seed" -Dharness.floors="$floors" \
  -cp "desktop-1.0.jar:$run/classes" Harness) > "$run/game.log" 2>&1 || rc=$?

[ -f "$run/out/result.txt" ] || { echo "$label: no result (exit $rc); see $run/game.log" >&2; exit 1; }
sed "s/^/$label: /" "$run/out/result.txt"
if grep -nE 'Exception|UnsatisfiedLinkError' "$run/game.log" >&2; then echo "$label: exceptions in the log" >&2; exit 1; fi
# every native library the game uses must have been loaded, for the architecture of the app
arch=$(lipo -archs "$run/game/jre/bin/java")
suffix=''; [ "$arch" = x86_64 ] && suffix=64
controllers=libgdx-controllers-desktop$suffix
if grep -q '^controllers NOT TESTED' "$run/out/result.txt"; then controllers=''; fi
for lib in "libgdx$suffix" "libgdx-freetype$suffix" ${controllers:+"$controllers"} liblwjgl openal libsteamworks4j libsteam_api; do
  f=$(grep "^$run/tmp/.*/$lib\.dylib$" "$run/out/images.txt" | head -1 || true)
  [ -n "$f" ] || { echo "$label: $lib.dylib was not loaded" >&2; exit 1; }
  lipo "$f" -verify_arch "$arch" || { echo "$label: $f is not $arch" >&2; exit 1; }
done

# libGDX 1.9.5 ends a normal exit with System.exit(-1)
[ "$rc" = 0 ] || [ "$rc" = 255 ] || { echo "$label: the game exited with $rc" >&2; exit 1; }
[[ $(head -1 "$run/out/result.txt") == PASS* ]]
