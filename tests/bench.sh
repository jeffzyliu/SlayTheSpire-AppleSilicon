#!/usr/bin/env bash
# Benchmark the arm64 app against the stock Intel app, on the same scripted run, and print a summary.
# Usage: tests/bench.sh [ROUNDS, default 4]
# Setups:  arm64        SlayTheSpireArm.app
#          intel        SlayTheSpire-stock.app as shipped, under Rosetta
#          intel-zulu   the same, on the Intel build of the Java version that the arm64 app uses
# Modes:   60fps        real-time play at a 60 fps cap: CPU use, energy, memory
#          uncapped     as fast as it goes: frame times
# Each game waits until the Mac is quiet, and is played again if the Mac is busy when it ends. STS_BENCH_BUSY=1 turns
# this off. The setups alternate, so that the rest of the load hits all of them. The screen must stay unlocked: with the
# display asleep macOS shows no picture, and the numbers are not those of real play.
rounds=${1:-4}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
name=zulu8.96.0.205-ca-jdk8.0.504-macosx_x64
fetch https://cdn.azul.com/zulu/bin/$name.zip 51aae091dcfa4cb95edbac351bd79c3719032ab5638b80dae4a5d1a1a4c12d94
install_tool "$fetched" $name

# quiet: at least 75% of the processor was idle in the last 5 seconds
quiet() {
  [ "${STS_BENCH_BUSY:-}" = 1 ] || top -l 2 -s 5 -n 0 | awk '/^CPU usage/ {idle = $7} END {exit !(idle + 0 >= 75)}'
}
wait_for_quiet() {
  quiet && return
  echo "waiting until the Mac is quiet (75% idle)"
  until quiet; do sleep 20; done
}

check_unlocked() {
  # (no grep -q: it would end the pipe early)
  ! ioreg -n Root -d1 | grep '"IOConsoleLocked" = Yes' > /dev/null || die "the screen is locked: unlock it and start again"
}
check_unlocked
caffeinate -d -w $$ &
caffeinate -u -t 1

rm -rf work/runs/bench-*
one() {  # SETUP MODE ROUND
  local app=$stock jre='' fps=60
  case $1 in arm64) app=SlayTheSpireArm.app;; intel-zulu) jre=$tools/$name/Contents/Home/jre;; esac
  [ "$2" = 60fps ] || fps=100000
  local label=bench-$2-$1-$3
  wait_for_quiet
  STS_BENCH=1 STS_FPS=$fps STS_JRE=$jre tests/run-game.sh "$app" "$label" ARM64 3 > /dev/null
  tests/compare-runs.sh tests/reference/ARM64.jsonl "work/runs/$label/out/trace.jsonl" > /dev/null
  check_unlocked
  quiet || { echo "$label: the Mac got busy, again"; one "$@"; return; }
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
