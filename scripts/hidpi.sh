#!/usr/bin/env bash
# Switch the HiDPI mode of an arm64 app on or off, and fit the saved size of the game to it. See ./sts.
# Usage: scripts/hidpi.sh on|off [APP]   APP: default the game in the Steam folder
# Borderless fullscreen gets the size of the main display, a window keeps its size on the screen. True fullscreen keeps its
# resolution, because the game does not accept the higher one there. STS_GAME_DIR names another game folder.
# "off" also works on an app without this mode, to repair the size.
mode=${1:-}
case $mode in on|off) ;; *) sed -n '3p' "$0" >&2; exit 2;; esac
app=''
if [ -n "${2:-}" ]; then app=$(cd "$2" && pwd -P) || exit 1; fi
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
if [ -z "$app" ]; then
  need_game_folder
  app=$(cd "$game_folder/SlayTheSpire.app" && pwd -P) || exit 1
fi
cd "$app/Contents/Resources"
[ -f "$game_jar" ] || die "$app is not a Slay the Spire app"
[ "$mode" = off ] || has_hidpi_mode "$game_jar" ||
  die "$app has no HiDPI mode; install an app from ./sts build first"
! lsof -t -- "$game_jar" > /dev/null 2>&1 || die "the game is running from $app; quit it first"
[ "$mode" = on ] || [ -e hidpi ] || { echo "HiDPI mode is off already."; exit 0; }
[ "$mode" = off ] || [ ! -e hidpi ] || { echo "HiDPI mode is on already."; exit 0; }

# STS_SCREEN="WIDTH HEIGHT SCALE" is for the test
read -r width height scale <<< "${STS_SCREEN:-$(osascript -l JavaScript -e 'ObjC.import("AppKit")
  const screen = $.NSScreen.screens.objectAtIndex(0), size = screen.frame.size
  ;[size.width, size.height, screen.backingScaleFactor].join(" ")')}"
[ "${scale:-0}" -ge 1 ] || die "cannot read the size of the main display"
if [ "$mode" = on ]; then
  [ "$scale" -gt 1 ] || die "the main display is no HiDPI display, or its resolution in the System Settings is not a HiDPI one"
  width=$((width * scale)) height=$((height * scale))
fi

config=info.displayconfig # lines: width, height, frame rate, fullscreen, borderless, vsync
if [ -f "$config" ]; then
  awk -v mode="$mode" -v width="$width" -v height="$height" -v scale="$scale" '
    { sub(/\r$/, ""); line[NR] = $0 }
    END {
      if (NR != 6 || line[1] !~ /^[0-9]+$/ || line[2] !~ /^[0-9]+$/) exit 1
      if (line[4] != "true") {
        for (i = 1; i <= 2; i++) line[i] = int(mode == "on" ? line[i] * scale : line[i] / scale)
        if (line[5] == "true" || line[1] > width || line[2] > height) { line[1] = width; line[2] = height }
      }
      for (i = 1; i <= 6; i++) print line[i]
    }' "$config" > "$config.new" || { rm -f "$config.new"; die "cannot read $config; start the game once, or delete that file"; }
fi
# the size first: if this is cut off here, the same command again finishes it (but changes the size of a window twice)
[ ! -f "$config.new" ] || mv "$config.new" "$config"
if [ "$mode" = on ]; then touch hidpi; else rm hidpi; fi
echo "HiDPI mode is $mode.$([ ! -f "$config" ] || echo " The game will use $(sed -n 1p "$config") x $(sed -n 2p "$config").")"
[ "$mode" = off ] || [ "$(sed -n 4p "$config" 2> /dev/null)" != true ] ||
  echo "The game is set to Fullscreen, which stays at the lower resolution. Choose Borderless Fullscreen in its settings."
