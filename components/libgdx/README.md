# libGDX 1.9.5

The game's framework: `libgdx` (image and buffer code), `libgdx-freetype` (fonts), `libgdx-controllers-desktop` (game controllers,
through the OIS library).

- The build turns libGDX's own ant files for x86_64 Macs into files for arm64.
- `freetype-byte.patch`: FreeType 2.6.2 does not compile on current macOS without it.
- The game starts controllers only while its window has the focus. OIS ends the whole process if there is no such window. This is the
  same in the stock app.
- Not tested: a real game controller.
