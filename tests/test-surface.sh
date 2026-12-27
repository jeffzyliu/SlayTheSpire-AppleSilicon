#!/usr/bin/env bash
# Change a window from outside LWJGL after it was left alone for a while: the program must draw all of it, and must not
# wait for the main thread in every frame. A window appears for some seconds.
# Usage: tests/test-surface.sh [APP]
app=${1:-SlayTheSpireArm.app}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
dir=$root/work/runs/surface
res=$(cd "$app" && pwd)/Contents/Resources
rm -rf "$dir"
mkdir -p "$dir"/{classes,game}
"$JAVA_HOME/bin/javac" -nowarn -cp "$res/desktop-1.0.jar" -d "$dir/classes" tests/window/SurfaceProbe.java
unzip -q "$res/desktop-1.0.jar" liblwjgl.dylib -d "$dir"
(cd "$dir/game" && "$res/jre/bin/java" -Dorg.lwjgl.librarypath="$dir" -cp "$res/desktop-1.0.jar:$dir/classes" \
  SurfaceProbe -ApplePersistenceIgnoreState YES) > "$dir/log" 2>&1 || die "the program failed; see $dir/log"
diff - <(grep -v ApplePersistenceIgnoreState "$dir/log") >&2 << END || die "< expected, > seen"
window 800x500, last pixel drawn, does not wait for the main thread
resized from outside 1000x600, last pixel drawn, does not wait for the main thread
minimised and back 1000x600, last pixel drawn, does not wait for the main thread
resized by the program 640x360, last pixel drawn, does not wait for the main thread
END
echo "OK: the picture follows the window, and the game does not wait for the main thread"
