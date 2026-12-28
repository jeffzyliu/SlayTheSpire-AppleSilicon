#!/usr/bin/env bash
# Let macOS change the size of the window while the program draws, and send clicks and turns of the mouse wheel while windows open and
# close. The program must live through both. Only on the stand-in desktop. Takes about a minute.
# Usage: tests/test-races.sh [APP]
# shellcheck source=tests/window/probe.sh
source "$(dirname "$0")/window/probe.sh"
prepare_probe races RaceProbe "$@"
[ -z "$real" ] || die "this test has no --real"
for what in size input size; do
  status=0
  { (exec_probe "$dir/$what.log" "$what") || status=$?; } 2> /dev/null # bash reports a crash there
  [ "$status" = 0 ] && [ "$(seen "$dir/$what.log" | tail -1)" = "done" ] || die "the program ended with $status ($what); see $dir/$what.log"
done
echo "OK: changes of the size while drawing, and input while windows open and close"
