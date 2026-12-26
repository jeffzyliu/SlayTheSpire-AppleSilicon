#!/usr/bin/env bash
# Benchmark the arm64 app against the stock Intel app, on the same scripted run, and print a summary.
# Usage: tests/bench.sh [ROUNDS, default 4]
# Setups:  arm64        SlayTheSpireArm.app
#          intel        SlayTheSpire-stock.app as shipped, under Rosetta
#          intel-zulu   the same, on the Intel build of the Java version that the arm64 app uses
# Modes:   60fps        real-time play at a 60 fps cap: CPU use, energy, memory
#          uncapped     as fast as it goes: frame times
# The setups alternate, so that other load on the Mac hits all of them. Leave the Mac alone while it runs.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(pwd -P)
rounds=${1:-4}
name=zulu8.96.0.205-ca-jdk8.0.504-macosx_x64
sha=51aae091dcfa4cb95edbac351bd79c3719032ab5638b80dae4a5d1a1a4c12d94
zip=downloads/$name.zip
mkdir -p downloads work
if [ ! -f "$zip" ]; then
  curl -fsSL --retry 3 -o "$zip.part" "https://cdn.azul.com/zulu/bin/$name.zip"
  mv "$zip.part" "$zip"
fi
echo "$sha  $zip" | shasum -a 256 -c - > /dev/null || { echo "checksum mismatch for $zip" >&2; exit 1; }
if [ ! -d work/zulu8-x64 ]; then
  rm -rf work/zulu-unpack
  unzip -q "$zip" -d work/zulu-unpack
  mv work/zulu-unpack/*/Contents/Home work/zulu8-x64 2>/dev/null || mv work/zulu-unpack/*/zulu-8.jdk/Contents/Home work/zulu8-x64
fi

rm -rf work/runs/bench-*
one() {  # SETUP MODE ROUND
  local app=SlayTheSpire-stock.app jre='' fps=60
  case $1 in arm64) app=SlayTheSpireArm.app;; intel-zulu) jre=$root/work/zulu8-x64/jre;; esac
  [ "$2" = 60fps ] || fps=100000
  local label=bench-$2-$1-$3
  STS_BENCH=1 STS_FPS=$fps STS_JRE=$jre tests/run-game.sh "$app" "$label" ARM64 3 > /dev/null
  tests/compare-runs.sh tests/reference/ARM64.jsonl "work/runs/$label/out/trace.jsonl" > /dev/null
  echo "$label done, load$(uptime | sed 's/.*load averages*://')"
}
for round in $(seq "$rounds"); do
  # reverse the order every other round, so that no setup always runs first
  order='arm64 intel intel-zulu'
  [ $((round % 2)) = 1 ] || order='intel-zulu intel arm64'
  for mode in 60fps uncapped; do
    for setup in $order; do one "$setup" "$mode" "$round"; done
  done
done
python3 -I tests/bench/report.py work/runs
