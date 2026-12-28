#!/usr/bin/env bash
# Record the sound of a scripted game with the stock app and with an app, and compare loudness, silence and tone. First check that
# the app has no headphone filter, which a recording to a file would not show.
# Nothing is audible: OpenAL writes to a file instead of the speakers. Takes about three minutes.
# Usage: tests/test-sound.sh [APP]
app=${1:-SlayTheSpireArm.app}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
filter=$root/work/runs/headphone-filter
mkdir -p "$filter"
unzip -qo "$app/Contents/Resources/$game_jar" openal.dylib -d "$filter"
clang -Wall -Werror -Wno-deprecated-declarations -o "$filter/check" tests/sound/no_headphone_filter.c
"$filter/check" "$filter/openal.dylib" || die "OpenAL would change the sound for headphones"

for run in "sound-stock:$stock" "sound-app:$app"; do
  STS_SOUND=1 STS_FPS=60 tests/run-game.sh "${run#*:}" "${run%%:*}" ARM64 3 > /dev/null
done
python3 -I tests/sound/compare.py work/runs/sound-{stock,app}/out/sound.wav
echo "OK: the sound is like that of the stock app"
