#!/usr/bin/env bash
# Play every reference game with an app and compare its game states with those of the Intel game; then test the tools for mods.
# See ../sts.
set -euo pipefail
cd "$(dirname "$0")/.."
app=${1:-SlayTheSpireArm.app}
play() {  # REFERENCE SEED COMBATS
  tests/run-game.sh "$app" "test-$1" "$2" "$3"
  tests/compare-runs.sh "tests/reference/$1.jsonl" "work/runs/test-$1/out/trace.jsonl"
}
play ARM64 ARM64 3
play SPIRE SPIRE 2
STS_CONTROLLERS=fake play controller ARM64 1
tests/test-launcher.sh "$app"
tests/test-steam-tools.sh "$app"
tests/test-discord.sh "$app"
