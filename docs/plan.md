# Status and open work

Update this file with every step. It is the place where work stops and starts again. The steps so far are in the git history.

The app builds with one command and passes its tests. The user plays with it, from Steam and with mods.

## Open

- [ ] Try a real controller: `tests/check-controller.sh`, also with `SlayTheSpire-stock.app`; then the game.
- [ ] A window with a frame shows the arrow of macOS next to the pointer of the game when it opens, until the focus changes once. LWJGL
  patches 04 and 06 repair this only for windows without a frame.
- [ ] Follow a change of the main display while the game runs. This is written in the
  [mod](https://github.com/jeffzyliu/SlayTheSpire-Mac-BorderlessFullscreenMod), not here, and waits for a try with a real display.
- [ ] The branch `main` on GitHub still holds the first version of this project. All work since then is on `verification-harness`.
  GitHub runs the monthly check only from `main`, so it starts when the work is there.
- Optional: the window of the mod loader is not sharp on a HiDPI display.

## Not tested

- Moving the window to a display with another scale, and unplugging a display.
- The real Discord, and the mod uploader with the real Steam.
- HiDPI mode by the scripts on any display but a 4K one that shows 1920 x 1080.

## Decisions

- The project builds the app on the player's own Mac. It publishes no built app.
- No game code changes. Fixes for the Mac that arm64 does not need are LWJGL patches of their own.
- What makes the window behave on macOS lives here. What matches the game to the display, at the start and later, lives in the mod.
- Nothing switches the main display.
- ModTheSpire comes from the Workshop; this project does not build it. `./sts install` keeps any launcher that is not the stock one, and does
  not recognise particular ones.
- Left as they are, because a fix needs changed game code: the game decodes a sound each time it plays it, inside a frame, typically 3.4 ms and
  80 to 110 ms for the long ambience loops. Decoding music takes only 0.2% of one core.
