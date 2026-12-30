#!/usr/bin/env bash
# Open a window in LWJGL, take the focus away and give it back, and look at the window: one without a frame that
# fills the screen must cover the menu bar only while it has the focus, a smaller one or one with a frame never.
# Usage: tests/test-borderless.sh [--real] [APP]
# Without --real it needs neither the focus nor the mouse. With it, macOS decides about the focus and the pointer, and watch.m looks
# from outside: the screen must be unlocked, with the mouse resting on the main display. Use no keyboard or mouse meanwhile.
# Environment: STS_HIDPI=1 (in HiDPI mode)
# shellcheck source=tests/window/probe.sh
source "$(dirname "$0")/window/probe.sh"
prepare_probe borderless BorderlessProbe "$@"
mkdir "$dir/game"
[ "${STS_HIDPI:-}" != 1 ] || touch "$dir/game/hidpi"

prepare_watch() {
  clang -fobjc-arc -Wall -Werror -framework AppKit -o "$dir/watch" tests/window/watch.m
  mkdir -p "$dir/Other.app/Contents/MacOS"
  clang -fobjc-arc -Wall -Werror -framework AppKit -o "$dir/Other.app/Contents/MacOS/Other" tests/window/other.m
  plutil -create xml1 "$dir/Other.app/Contents/Info.plist"
  plutil -insert CFBundleExecutable -string Other "$dir/Other.app/Contents/Info.plist"
  plutil -insert CFBundleIdentifier -string test.borderless.other "$dir/Other.app/Contents/Info.plist"
  plutil -insert CFBundlePackageType -string APPL "$dir/Other.app/Contents/Info.plist"
}
watch() {  # full|small|framed [once]: print what watch.m sees, with once only after the window opened
  local probe rc=0
  (cd "$dir/game" && exec_probe "$dir/$1.log" "$1") &
  probe=$!
  if [ "${2:-}" = once ]; then "$dir/watch" "$probe"; else "$dir/watch" "$probe" "$dir/Other.app"; fi || rc=$?
  # (-9: a program with a window can hang when it is asked to end, and would keep the focus)
  kill -9 "$probe" 2> /dev/null || true
  wait "$probe" 2> /dev/null || true
  sleep 3 # macOS gives the focus to another app now, and a window that opens meanwhile may not get it
  return "$rc"
}
look() {  # full|small|framed: print what is seen of the window
  if [ -n "$real" ]; then watch "$1"; return; fi
  (cd "$dir/game" && exec_probe "$dir/$1.log" "$1") || { cat "$dir/$1.log"; return 1; }
  seen "$dir/$1.log"
}
expect() {  # full|small|framed LEVEL
  local seen
  seen=$(look "$1") || die "$1 window: $seen"
  local expected="with the focus: level $2, pointer invisible
without it: level 0
with it again: level $2, pointer invisible
under a palette: level 0
after the palette: level $2, pointer invisible
after another program showed the arrow: level $2, pointer invisible"
  grep -q '^after a click: not tested' <<< "$seen" || expected+=$'\n'"after a click: level $2, pointer invisible"
  [ -n "$real" ] || expected+=$'\n'"input: button 0 down button 0 up button 1 down button 1 up wheel up wheel down key A down key A up key LSHIFT down key LSHIFT up"
  if [ -z "$real" ]; then
    local mission_control="leaves it out"
    [ "$1" = framed ] || mission_control="shows it"
    local filled=26
    [ "$1" != framed ] || filled=0
    expected+="
under another window: mouse outside
after that window: mouse inside
made to fill the screen: level $filled, Mission Control $mission_control
moved aside: level 0
made to fill it again: level $filled, Mission Control $mission_control
made small: level 0"
  fi
  # without the focus the pointer may be visible or not
  diff <(echo "$expected") <(sed -E '/^(without it|under a palette)/s/, pointer.*//; /^after a click: not tested/d' <<< "$seen") >&2 ||
    die "$1 window: < expected, > seen"
  grep '^after a click: not tested' <<< "$seen" || true
}
if [ -n "$real" ]; then
  prepare_watch
  # without the repair, macOS puts the arrow back in about half of the starts
  # (before the others: their other app is still ending when they are done, and would change the focus)
  for _ in 1 2 3 4 5 6; do
    seen=$(watch framed once) || die "framed window: $seen"
    [ "$seen" = "with the focus: level 0, pointer invisible" ] || die "framed window after it opened: $seen"
  done
fi
expect full 26
expect small 0
expect framed 0
echo "OK: a borderless window covers the screen only while it has the focus, and the pointer stays hidden in every window"
