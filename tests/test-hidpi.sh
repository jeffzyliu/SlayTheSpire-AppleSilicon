#!/usr/bin/env bash
# Compare what a program sees with and without HiDPI mode: sizes, how much of the window it can draw, the mouse. Then run
# test-borderless.sh in HiDPI mode. The main display must be a HiDPI one.
# Usage: tests/test-hidpi.sh [--real] [APP]
# Without --real it needs neither the focus nor the mouse. With it, it moves the mouse and covers the screen for some seconds.
# shellcheck source=tests/window/probe.sh
source "$(dirname "$0")/window/probe.sh"
prepare_probe hidpi HidpiProbe "$@"
mkdir "$dir"/{on,off}
touch "$dir/on/hidpi"
for mode in off on; do
  (cd "$dir/$mode" && exec_probe "$dir/$mode.log") || die "the program failed; see $dir/$mode.log"
done
points=$(sed -n 's/^desktop //p' "$dir/off.log")
pixels=$(sed -n 's/^desktop //p' "$dir/on.log")
[ "$pixels" != "$points" ] || die "not tested: the main display is no HiDPI display"
[ "$pixels" = "$((${points%x*} * 2))x$((${points#*x} * 2))" ] || die "$points became $pixels"
expect() {  # MODE SIZE
  diff - <(seen "$dir/$1.log") >&2 << END || die "HiDPI mode $1: < expected, > seen"
desktop $2
window 1200x800, last pixel drawn, mouse fits
borderless $2, last pixel drawn, mouse fits
fullscreen $2, last pixel drawn, mouse fits
END
}
expect off "$points"
expect on "$pixels"
STS_HIDPI=1 tests/test-borderless.sh ${real:+"$real"} "$app"
echo "OK: HiDPI mode turns $points into $pixels, and the mouse follows"
