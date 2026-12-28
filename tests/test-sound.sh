#!/usr/bin/env bash
# Record the sound of a scripted game with the stock app and with an app, and compare its course, loudness, silence and tone.
# A recording to a file does not show what OpenAL does for the speakers, so first check that: it has no headphone filter, and it brings
# left and right, pitch and level to the output of this Mac.
# Nothing is audible. Takes about three minutes, and needs a sound output.
# Usage: tests/test-sound.sh [APP]
app=${1:-SlayTheSpireArm.app}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
run=$root/work/runs/speaker
mkdir -p "$run"
unzip -qo "$app/Contents/Resources/$game_jar" openal.dylib -d "$run"
clang -Wall -Werror -Wno-deprecated-declarations -o "$run/no_headphone_filter" tests/sound/no_headphone_filter.c
"$run/no_headphone_filter" "$run/openal.dylib" || die "OpenAL must have no headphone filter"
clang -Wall -Werror -dynamiclib -framework AudioToolbox -o "$run/silenced_speaker.dylib" tests/sound/silenced_speaker.c
clang -Wall -Werror -Wno-deprecated-declarations -o "$run/speaker" tests/sound/speaker.c
DYLD_INSERT_LIBRARIES=$run/silenced_speaker.dylib "$run/speaker" "$run/openal.dylib" || die "the speaker does not get what the program plays"

for run in "sound-stock:$stock" "sound-app:$app"; do
  STS_SOUND=1 STS_FPS=60 tests/run-game.sh "${run#*:}" "${run%%:*}" ARM64 3 > /dev/null
done
python3 -I tests/sound/compare.py work/runs/sound-{stock,app}/out/sound.wav
echo "OK: the sound is like that of the stock app"
