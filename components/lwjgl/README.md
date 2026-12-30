# LWJGL 2.9.2

`liblwjgl` opens the window, reads keyboard and mouse, and passes OpenGL and OpenAL calls on. It is built from the official sources of the
version that the game's Java classes have.

Each file in `patches/` starts with its reason. Patches 01, 02 and 07 are needed on current macOS. Patches 03 to 06 and 08 to 12 are not needed for
arm64, and the library builds without them. They build on each other: without 03, 06 no longer fits; without 04 or 05, 08; without 08, 09; without 10, 12.
With patch 09, the picture follows a change of the window only through its list of notifications: that list must be complete.

`tests/test-window.sh` and `tests/test-races.sh` check patch 02. The stock library fails the first in many runs. The fault that patch 07 repairs appears only on the real desktop, in
about 1 of 25 runs: `tests/test-window.sh --runs 100 --real`.

Patches 03 to 06 repair borderless fullscreen on the Mac. The game gets that mode by opening a window without a frame at the size of the main
display. Patch 04 also hides the arrow of macOS in windows with
a frame. Do not make it wait for an event: none comes when another program changes the pointer. `tests/test-borderless.sh` checks them;
the cursor rectangles of patch 04, for windows with a frame, only with `--real`. Do not use `setPresentationOptions` for this: it hides the menu bar on all displays.

The idea comes from `https://github.com/shadowfacts/lwjgl2-arm64`, which patches the development version after 2.9.3 and also changes Java code.

Patch 08 is the HiDPI mode, off by default, for `./sts hidpi`; `tests/test-hidpi.sh` and `tests/test-surface.sh` check it. The game never asks for the full resolution of a Retina display, on
Intel neither: it leaves `useHDPI` of libGDX off, and macOS enlarges the picture. True fullscreen stays at that resolution also in HiDPI mode: the
launcher class of the game compares the saved size with the one from AWT, in points, and resets a larger one before LWJGL is asked.

Patch 09 is an optimisation, measured in `docs/benchmark.md`. `tests/test-surface.sh` checks it.

Patch 10 repairs a crash that the Intel game has too. `tests/test-races.sh` checks it.

Patches 11 and 12 repair two leaks that the Intel game has too. `tests/test-leaks.sh` checks them.
