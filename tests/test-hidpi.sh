#!/usr/bin/env bash
# Compare what a program sees with and without HiDPI mode: sizes, how much of the window it can draw, the mouse. Then run
# test-borderless.sh in HiDPI mode. The main display must be a HiDPI one, unlocked. Moves the mouse and covers the screen for some seconds.
# Usage: tests/test-hidpi.sh [APP]
app=${1:-SlayTheSpireArm.app}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
dir=$root/work/runs/hidpi
res=$(cd "$app" && pwd)/Contents/Resources
rm -rf "$dir"
mkdir -p "$dir"/{classes,on,off}
touch "$dir/on/hidpi"
"$JAVA_HOME/bin/javac" -nowarn -cp "$res/desktop-1.0.jar" -d "$dir/classes" tests/window/HidpiProbe.java
unzip -q "$res/desktop-1.0.jar" liblwjgl.dylib -d "$dir"
for mode in off on; do
  (cd "$dir/$mode" && "$res/jre/bin/java" -Dorg.lwjgl.librarypath="$dir" -cp "$res/desktop-1.0.jar:$dir/classes" \
    HidpiProbe -ApplePersistenceIgnoreState YES) > "$dir/$mode.log" 2>&1 || die "the program failed; see $dir/$mode.log"
done
points=$(sed -n 's/^desktop //p' "$dir/off.log")
pixels=$(sed -n 's/^desktop //p' "$dir/on.log")
[ "$pixels" != "$points" ] || die "not tested: the main display is no HiDPI display"
[ "$pixels" = "$((${points%x*} * 2))x$((${points#*x} * 2))" ] || die "$points became $pixels"
expect() {  # MODE SIZE
  diff - <(grep -v ApplePersistenceIgnoreState "$dir/$1.log") >&2 << END || die "HiDPI mode $1: < expected, > seen"
desktop $2
window 1200x800, last pixel drawn, mouse fits
borderless $2, last pixel drawn, mouse fits
fullscreen $2, last pixel drawn, mouse fits
END
}
expect off "$points"
expect on "$pixels"
STS_HIDPI=1 tests/test-borderless.sh "$app"
echo "OK: HiDPI mode turns $points into $pixels, and the mouse follows"
