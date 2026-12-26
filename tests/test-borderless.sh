#!/usr/bin/env bash
# Open a window without a frame in LWJGL, take the focus away and give it back, and look at the window from outside:
# one that fills the screen must cover the menu bar only while it has the focus, a smaller one never.
# The screen must be unlocked, with the mouse resting on the main display. Takes the focus for some seconds.
# Usage: tests/test-borderless.sh [APP]
app=${1:-SlayTheSpireArm.app}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
dir=$root/work/runs/borderless
res=$app/Contents/Resources
rm -rf "$dir"
mkdir -p "$dir/classes"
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
  "$res/jre/bin/java" -XX:ErrorFile="$dir/crash-$1.log" -Dorg.lwjgl.librarypath="$dir" -cp "$res/desktop-1.0.jar:$dir/classes" \
    BorderlessProbe "$1" -ApplePersistenceIgnoreState YES > "$dir/$1.log" 2>&1 &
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
  diff <(printf 'with the focus: level %s, pointer invisible\nwithout it: level 0\nwith it again: level %s, pointer invisible\n' "$2" "$2") \
    <(sed '/^without it/s/, pointer.*//' <<< "$seen") >&2 || die "$1 window: < expected, > seen"
}
expect full 26
expect small 0
echo "OK: a borderless window covers the screen only while it has the focus, and the pointer stays hidden"
