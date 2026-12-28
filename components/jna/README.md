# JNA 4.5.1

Lets Java call C libraries. In the game, only the Discord integration uses it, and the Steam build never starts that. Mods use it too: the
user's borderless fullscreen mod calls AppKit through it.

- The Java half in the game jar accepts only a native half of exactly its own version, so a newer JNA does not fit.
- JNA 4.5.1 came out before Apple Silicon. Its libffi (the part that makes the calls) is replaced with version 3.4.4, from JNA 5.14.0. Its
  native `Makefile` is replaced with the one of JNA 5.8.0, the first with a section for arm64 Macs.
- libffi is built without `.cfi` directives. Whether that affects stack traces through its frames was not checked.
- `tests/test-discord.sh` tests it with the Discord classes of the game: structures, texts, and callbacks from C to Java.
- A mod that calls a C function with a variable number of arguments, such as `printf`, through `Function.invoke` gets wrong values on arm64.
  A Java interface that declares `Object...` works. arm64 Macs pass such arguments in another way, and `Function.invoke` cannot know.
