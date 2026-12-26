#!/usr/bin/env bash
# Record the sound of a scripted game with the stock app and with an app, and compare loudness, silence and tone.
# Nothing is audible: OpenAL writes to a file instead of the speakers. Takes about three minutes.
# Usage: tests/test-sound.sh [APP]
app=${1:-SlayTheSpireArm.app}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
for run in "sound-stock:$stock" "sound-app:$app"; do
  STS_SOUND=1 STS_FPS=60 tests/run-game.sh "${run#*:}" "${run%%:*}" ARM64 3 > /dev/null
done
python3 -I tests/sound/compare.py work/runs/sound-{stock,app}/out/sound.wav
echo "OK: the sound is like that of the stock app"
