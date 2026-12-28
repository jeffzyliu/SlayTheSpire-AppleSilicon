#!/usr/bin/env bash
# Change a window from outside LWJGL after it was left alone for a while: the program must draw all of it and nothing beyond, and must not
# wait for the main thread in every frame. In HiDPI mode too, which needs a HiDPI main display.
# Usage: tests/test-surface.sh [--real] [APP]
# Without --real it needs neither the focus nor the mouse. With it, a window appears for some seconds.
# shellcheck source=tests/window/probe.sh
source "$(dirname "$0")/window/probe.sh"
prepare_probe surface SurfaceProbe "$@"
mkdir "$dir"/{normal,hidpi}
touch "$dir/hidpi/hidpi"
check() {  # normal|hidpi SIZE: what the program sees after a change from outside to 1000x600 points
  (cd "$dir/$1" && exec_probe "$dir/$1.log") || die "the program failed; see $dir/$1.log"
  diff - <(seen "$dir/$1.log") >&2 << END || die "$1 mode: < expected, > seen"
window 800x500, last pixel drawn, does not wait for the main thread
resized from outside $2, last pixel drawn, does not wait for the main thread
minimised and back $2, last pixel drawn, does not wait for the main thread
resized by the program 640x360, last pixel drawn, does not wait for the main thread
END
}
check normal 1000x600
check hidpi 2000x1200
echo "OK: the picture follows the window, and the game does not wait for the main thread"
