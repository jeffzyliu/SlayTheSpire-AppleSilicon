#!/usr/bin/env bash
# Drive the window code of LWJGL in an app (size, style, position, fullscreen) and compare what it sees with the stock app.
# A window appears for a few seconds, and with --fullscreen it covers the screen for a moment.
# Usage: tests/test-window.sh [APP] [--fullscreen] [--runs N]
# The expected result is stored in window/stock.txt. The stock app cannot run next to it: its LWJGL changes the window style
# outside the main thread, and macOS 27 often ends the program for that. It got through once, which gave the file; the
# two lines about fullscreen are what must happen, not what the stock app did. The line about vsync is not compared: whether
# macOS makes a program wait depends on the display.
app=SlayTheSpireArm.app fullscreen='' runs=3
while [ $# -gt 0 ]; do
  case $1 in --fullscreen) fullscreen=fullscreen;; --runs) runs=$2; shift;; *) app=$1;; esac
  shift
done
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
dir=$root/work/runs/window
res=$app/Contents/Resources
rm -rf "$dir"
mkdir -p "$dir/classes"
"$JAVA_HOME/bin/javac" -nowarn -cp "$res/desktop-1.0.jar" -d "$dir/classes" tests/window/WindowProbe.java
unzip -q "$res/desktop-1.0.jar" liblwjgl.dylib -d "$dir"

expected=$(cat tests/window/stock.txt)
[ -n "$fullscreen" ] || expected=$(grep -vE '^(fullscreen|back in a window)' <<< "$expected")
bad=0
# (-ApplePersistenceIgnoreState: no question about reopening windows after a crash)
for run in $(seq "$runs"); do
  "$res/jre/bin/java" -XX:ErrorFile="$dir/crash-$run.log" -Dorg.lwjgl.librarypath="$dir" -cp "$res/desktop-1.0.jar:$dir/classes" \
    WindowProbe "${fullscreen:-windowed}" -ApplePersistenceIgnoreState YES > "$dir/$run.txt" 2>&1 &
  probe=$!
  (sleep 60; kill -9 "$probe") > /dev/null 2>&1 &
  timer=$!
  wait "$probe" 2> /dev/null || true
  kill "$timer" 2> /dev/null; wait "$timer" 2> /dev/null || true
  if ! diff <(echo "$expected") <(grep -vE 'ApplePersistenceIgnoreState|^vsync' "$dir/$run.txt") > "$dir/$run.diff"; then
    bad=$((bad + 1))
    [ $bad -gt 1 ] || head -12 "$dir/$run.diff" >&2
  fi
done
[ $bad = 0 ] || die "$bad of $runs window runs differ from the stock app (< stock, > app) or crashed"
echo "OK: $runs window runs, all as in the stock app"
