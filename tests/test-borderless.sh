#!/usr/bin/env bash
# Open a window in LWJGL, take the focus away and give it back, and look at the window from outside: one without a frame that
# fills the screen must cover the menu bar only while it has the focus, a smaller one or one with a frame never.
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

look() {  # full|small|framed [once]: print what watch sees, with once only after the window opened
  local probe rc=0
  (cd "$dir/game" && exec "$res/jre/bin/java" -XX:ErrorFile="$dir/crash-$1.log" -Dorg.lwjgl.librarypath="$dir" -cp "$res/desktop-1.0.jar:$dir/classes" \
    BorderlessProbe "$1" -ApplePersistenceIgnoreState YES) > "$dir/$1.log" 2>&1 &
  probe=$!
  if [ "${2:-}" = once ]; then "$dir/watch" "$probe"; else "$dir/watch" "$probe" "$dir/Other.app"; fi || rc=$?
  # (-9: a program with a window can hang when it is asked to end, and would keep the focus)
  kill -9 "$probe" 2> /dev/null || true
  wait "$probe" 2> /dev/null || true
  sleep 3 # macOS gives the focus to another app now, and a window that opens meanwhile may not get it
  return "$rc"
}
expect() {  # full|small|framed LEVEL
  local seen
  seen=$(look "$1") || die "$1 window: $seen"
  # without the focus the pointer may be visible or not
  diff - <(sed -E '/^(without it|under a palette)/s/, pointer.*//; /^after a click: not tested/d' <<< "$seen") >&2 << END || die "$1 window: < expected, > seen"
with the focus: level $2, pointer invisible
without it: level 0
with it again: level $2, pointer invisible
under a palette: level 0
after the palette: level $2, pointer invisible
after another program showed the arrow: level $2, pointer invisible
$(! grep -q '^after a click: level' <<< "$seen" || echo "after a click: level $2, pointer invisible")
END
  grep '^after a click: not tested' <<< "$seen" || true
}
# without the repair, macOS puts the arrow back in about half of the starts
# (before the others: their other app is still ending when they are done, and would change the focus)
for _ in 1 2 3 4 5 6; do
  seen=$(look framed once) || die "framed window: $seen"
  [ "$seen" = "with the focus: level 0, pointer invisible" ] || die "framed window after it opened: $seen"
done
expect full 26
expect small 0
expect framed 0
echo "OK: a borderless window covers the screen only while it has the focus, and the pointer stays hidden in every window"
