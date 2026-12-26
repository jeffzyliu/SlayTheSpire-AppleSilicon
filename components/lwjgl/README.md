# LWJGL 2.9.2

`liblwjgl` opens the window, reads keyboard and mouse, and passes OpenGL and OpenAL calls on. It is built from the official sources of the
version that the game's Java classes have.

`macos-arm64.patch`:

- Window changes (size, style, the link between window and OpenGL) move to the main thread. The original does them on the game's thread, and
  current macOS often ends the program for that. In `tests/test-window.sh`, the stock library and the arm64 one used before failed in most
  runs, and this one in none.
- The window is told explicitly whether to use the full Retina resolution. A library built with a current SDK gets "yes" otherwise, but the
  game expects what it asked for.
- The rest replaces things that current SDKs no longer have.

The idea comes from `https://github.com/shadowfacts/lwjgl2-arm64`, which patches the development version after 2.9.3 and also changes Java code.

Not tested: how sharp the window looks on a Retina screen, and real keyboard and mouse input.
