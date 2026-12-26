# LWJGL 2.9.2

`liblwjgl` opens the window, reads keyboard and mouse, and passes OpenGL and OpenAL calls on. It is built from the official sources of the
version that the game's Java classes have.

Each file in `patches/` starts with its reason. In `tests/test-window.sh`, the stock library and the arm64 one used before failed in most
runs, and this one in none.

Patches 03 to 06 repair borderless fullscreen on the Mac and are not needed for arm64. The game gets that mode by opening a window without a
frame at the size of the main display. `tests/test-borderless.sh` checks them; each can be left out by itself.
Patch 07 repairs a crash of LWJGL on current macOS.

The idea comes from `https://github.com/shadowfacts/lwjgl2-arm64`, which patches the development version after 2.9.3 and also changes Java code.

The game never asks for the full Retina resolution, on Intel neither: it leaves `useHDPI` of libGDX off. macOS then enlarges the picture.
