#!/usr/bin/env bash
# Type a lot: what an event leaves in Java must be freed.
# Usage: tests/test-leaks.sh [APP]
# It needs neither the focus nor the mouse.
# shellcheck source=tests/window/probe.sh
source "$(dirname "$0")/window/probe.sh"
prepare_probe leaks LeakProbe "$@"
[ -z "$real" ] || die "no --real: the test counts on the stand-in desktop"
(cd "$dir" && exec_probe "$dir/probe.log") || die "the program failed; see $dir/probe.log"
diff - <(seen "$dir/probe.log" | grep '^key events') >&2 << 'END' || die "something is not freed: < expected, > seen"
key events: freed
END
echo "OK: key events leave nothing behind"
