# JInput 2.0.5

A controller library that LWJGL can use. The game reads controllers through libGDX (see `components/libgdx`), and a test run never loads this
one. It is built so that no Intel library is left on a path that code could take.

- With the arm64 Java runtime, it lists keyboards and mice. A game controller was not tested.
- Some devices fail to open with `-536870203` (`kIOReturnNotPermitted`), probably for lack of the macOS Input Monitoring permission.
