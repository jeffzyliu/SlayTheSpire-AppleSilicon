#!/usr/bin/env bash
# Open a window without a frame in LWJGL, take the focus away and give it back, and look at the window from outside:
# one that fills the screen must cover the menu bar only while it has the focus, a smaller one never.
# The screen must be unlocked, with the mouse resting on the main display. Takes the focus for some seconds.
# Usage: tests/test-borderless.sh [APP]
# Environment: STS_HIDPI=1 (in HiDPI mode)
app=${1:-SlayTheSpireArm.app}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
dir=$root/work/runs/borderless
res=$(cd "$app" && pwd)/Contents/Resources
rm -rf "$dir"
mkdir -p "$dir"/{classes,game}
[ "${STS_HIDPI:-}" != 1 ] || touch "$dir/game/hidpi"
"$JAVA_HOME/bin/javac" -nowarn -cp "$res/desktop-1.0.jar" -d "$dir/classes" tests/window/BorderlessProbe.java
clang -fobjc-arc -Wall -Werror -framework AppKit -o "$dir/watch" tests/window/watch.m
clang -fobjc-arc -Wall -Werror -framework AppKit -o "$dir/other" tests/window/other.m
mkdir -p "$dir/Other.app/Contents/MacOS"
mv "$dir/other" "$dir/Other.app/Contents/MacOS/Other"
plutil -create xml1 "$dir/Other.app/Contents/Info.plist"
plutil -insert CFBundleExecutable -string Other "$dir/Other.app/Contents/Info.plist"
plutil -insert CFBundleIdentifier -string test.borderless.other "$dir/Other.app/Contents/Info.plist"
plutil -insert CFBundlePackageType -string APPL "$dir/Other.app/Contents/Info.plist"
unzip -q "$res/desktop-1.0.jar" liblwjgl.dylib -d "$dir"

look() {  # full|small: print what watch sees
  local probe rc=0
  (cd "$dir/game" && exec "$res/jre/bin/java" -XX:ErrorFile="$dir/crash-$1.log" -Dorg.lwjgl.librarypath="$dir" -cp "$res/desktop-1.0.jar:$dir/classes" \
    BorderlessProbe "$1" -ApplePersistenceIgnoreState YES) > "$dir/$1.log" 2>&1 &
  probe=$!
  "$dir/watch" "$probe" "$dir/Other.app" || rc=$?
  # (-9: a program with a window can hang when it is asked to end, and would keep the focus)
  kill -9 "$probe" 2> /dev/null || true
  wait "$probe" 2> /dev/null || true
  return "$rc"
}
expect() {  # full|small LEVEL
  local seen
  seen=$(look "$1") || die "$1 window: $seen"
  # without the focus the pointer may be visible or not
  diff - <(sed -E '/^(without it|under a palette)/s/, pointer.*//; /^after a click: not tested/d' <<< "$seen") >&2 << END || die "$1 window: < expected, > seen"
with the focus: level $2, pointer invisible
without it: level 0
with it again: level $2, pointer invisible
under a palette: level 0
after the palette: level $2, pointer invisible
$(! grep -q '^after a click: level' <<< "$seen" || echo "after a click: level $2, pointer invisible")
END
  grep '^after a click: not tested' <<< "$seen" || true
}
expect full 26
expect small 0
echo "OK: a borderless window covers the screen only while it has the focus, and the pointer stays hidden"
