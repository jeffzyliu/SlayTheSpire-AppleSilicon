#!/usr/bin/env bash
# Play every reference game with an app and compare its game states with those of the Intel game; then test the tools for mods.
# See ../sts.
set -euo pipefail
cd "$(dirname "$0")/.."
app=${1:-SlayTheSpireArm.app}
for game in ARM64:3 SPIRE:2; do  # SEED:COMBATS
  seed=${game%:*}
  tests/run-game.sh "$app" "test-$seed" "$seed" "${game#*:}"
  tests/compare-runs.sh "tests/reference/$seed.jsonl" "work/runs/test-$seed/out/trace.jsonl"
done
tests/test-steam-tools.sh "$app"
