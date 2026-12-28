#!/usr/bin/env bash
# Change a window from outside LWJGL after it was left alone for a while: the program must draw all of it, and must not
# wait for the main thread in every frame.
# Usage: tests/test-surface.sh [--real] [APP]
# Without --real it needs neither the focus nor the mouse. With it, a window appears for some seconds.
# shellcheck source=tests/window/probe.sh
source "$(dirname "$0")/window/probe.sh"
prepare_probe surface SurfaceProbe "$@"
(exec_probe "$dir/surface.log") || die "the program failed; see $dir/surface.log"
diff - <(seen "$dir/surface.log") >&2 << END || die "< expected, > seen"
window 800x500, last pixel drawn, does not wait for the main thread
resized from outside 1000x600, last pixel drawn, does not wait for the main thread
minimised and back 1000x600, last pixel drawn, does not wait for the main thread
resized by the program 640x360, last pixel drawn, does not wait for the main thread
END
echo "OK: the picture follows the window, and the game does not wait for the main thread"
