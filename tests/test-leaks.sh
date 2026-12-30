#!/usr/bin/env bash
# Open one window after the other and type a lot: the views of closed windows must be freed, and so must what an event leaves in Java.
# Usage: tests/test-leaks.sh [APP]
# It needs neither the focus nor the mouse.
# shellcheck source=tests/window/probe.sh
source "$(dirname "$0")/window/probe.sh"
prepare_probe leaks LeakProbe "$@"
[ -z "$real" ] || die "no --real: the test counts on the stand-in desktop"
export STAND_IN_FOCUS=1 # the stock app does not ask for the focus, and without it no key arrives
(cd "$dir" && exec_probe "$dir/probe.log") || die "the program failed; see $dir/probe.log"
diff - <(seen "$dir/probe.log" | grep -E '^(views|key events)') >&2 << 'END' || die "something is not freed: < expected, > seen"
views after 10 new windows: 1
key events: freed
END
echo "OK: closed windows and key events leave nothing behind"
