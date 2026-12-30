# Status and open work

Update this file with every step. It is the place where work stops and starts again. The steps so far are in the git history.

The app builds with one command and passes its tests. The user plays with it, from Steam and with mods.

## Open

- [ ] Try a real controller: `tests/check-controller.sh`, also with `SlayTheSpire-stock.app`; then the game.
- Optional, not now: the window of the mod loader is not sharp on a HiDPI display, because Java 8 asks macOS for the wrong display. A small
  replacement of `jre/bin/java` could correct that.
- Optional: closed views of a window are never freed, and each mouse and key event leaves a reference behind in Java. Neither matters in
  normal play (audit of 28 December, a7 and a8).
- Optional: no test covers that the borderless window follows a move or a resize, or its flags for Mission Control (patch 03).
- BorderlessFullscreen: its window test on GitHub runs on `macos-15-intel`, which ends in autumn 2027, and a release needs that test.

## Not tested

- Another Mac than one M4 Pro with macOS 27. GitHub builds a part of it on macOS 26.
- Dragging the window to a display with another scale.
- Real headphones. OpenAL no longer turns its filter on for them, tried with a made-up jack.
- Sound outputs that start slowly or have one side, such as Bluetooth headsets.
- The real Discord, and the mod uploader with the real Steam.
- What a real update by Steam leaves of an installed app. `./sts install` refuses to put an old version over a new one, tried with made-up updates.
- HiDPI mode by the scripts on any display but a 4K one that shows 1920 x 1080.

## Decisions

- The project builds the app on the player's own Mac. It publishes no built app.
- No game code changes. Fixes for the Mac that arm64 does not need are LWJGL patches of their own.
- What makes the window behave on macOS lives here. What matches the game to the display, at the start and later, lives in the mod.
- Nothing switches the main display.
- ModTheSpire comes from the Workshop; this project does not build it. `./sts install` keeps any launcher that is not the stock one, and does
  not recognise particular ones.
- Old apps are named by the local time. An install that is cut off in the hour when the clock goes back may bring back an older one; no save is
  lost, and `./sts restore APP` names the right one.
- The game stays on Apple's OpenGL. On an M4 Pro, two captured 4K frames need 7 to 8% more GPU time on it than in hand-written Metal, and at 60 fps
  a frame uses about a tenth of the time it has. If Apple removes OpenGL, Zink on KosmicKrisp is the fallback: a prototype plays the game with
  the same game states, for about 12% more GPU time than Apple's OpenGL. See `docs/opengl-fallback/`.
- Left as they are, because a fix needs changed game code: the game decodes a sound when it plays it for the first time, inside a frame,
  typically 3.4 ms and 80 to 110 ms for the long ambience loops. Decoding music takes only 0.2% of one core.
