#!/usr/bin/env bash
# Drive the window code of LWJGL in an app (size, style, position, fullscreen) and compare what it sees with the stock app.
# Usage: tests/test-window.sh [--runs N] [--real] [APP]
# Without --real it needs neither the focus nor the mouse. With it, a window appears for a few seconds and covers the screen for a moment.
# The expected result is stored in window/stock.txt. The stock app cannot run next to it: its LWJGL changes the window style
# outside the main thread, and macOS 27 often ends the program for that. It got through once, which gave the file; the
# two lines about fullscreen, and the last line with the exit status, are what must happen, not what the stock app did.
# shellcheck source=tests/window/probe.sh
source "$(dirname "$0")/window/probe.sh"
runs=10 bad=0 arguments=() # the stock library gets through more than half of the runs
while [ $# -gt 0 ]; do
  case $1 in --runs) runs=$2; shift;; *) arguments+=("$1");; esac
  shift
done
prepare_probe window WindowProbe ${arguments[@]+"${arguments[@]}"}

for run in $(seq "$runs"); do
  status=0
  { (exec_probe "$dir/$run.txt") || status=$?; } 2> /dev/null # bash reports a crash there
  echo "exit $status" >> "$dir/$run.txt"
  if ! diff tests/window/stock.txt <(seen "$dir/$run.txt") > "$dir/$run.diff"; then
    bad=$((bad + 1))
    [ $bad -gt 1 ] || head -12 "$dir/$run.diff" >&2
    [ $status != 142 ] || die "the program did not end by itself (run $run)"
  fi
done
[ $bad = 0 ] || die "$bad of $runs window runs differ from the stock app (< stock, > app) or crashed"
echo "OK: $runs window runs, all as in the stock app"
