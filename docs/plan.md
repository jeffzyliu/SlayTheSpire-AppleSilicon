# Plan and progress

Update this file with every step. It is the place where work stops and starts again.

## Steps

- [x] 1. Test harness: play scripted games without Steam and compare them with the Intel game.
- [x] 2. One command (`./sts`), one folder per component, a short `AGENTS.md`.
- [x] 3. Repeatable, strict builds, and instructions for building by hand.
- [x] Benchmark arm64 against Intel (`./sts bench 4`). Results: [benchmark.md](benchmark.md).
- [x] 4. Compile the last prebuilt libraries: LWJGL 2.9.2 and OpenAL Soft.
- [x] 4b. Optional: the libraries of the mod uploader.
- [x] 4c. Optional: Discord. This also tests JNA.
- [x] 5a. Mod tests: ModTheSpire with BaseMod and StSLib, then the longer mod list (18 mods). Same game states as Intel.
- [x] 5b. Test the Steam mod launcher against a stand-in for `libsteam_api`.
- [x] 5c. `./sts install` and `./sts restore`, which carry the saves and can undo. Tested only on a made-up Steam folder.
- [x] 5d. Controllers: a simulated controller plays a turn, on arm64 as on Intel. `tests/check-controller.sh` is the guided check for a real one.
- [x] 6. Checks on GitHub for what needs no Steam files (`tests/ci.sh`). They pass on GitHub too.
- [x] 7a. Every change to downloaded source is a patch file in `components/NAME/patches/`. The app stayed identical, byte for byte.
- [x] 7b. Compile steamworks4j with `clang` alone, without Premake and an Xcode project.
- [x] 7c. Build with only Apple's Command Line Tools. With Xcode made unreadable, the app was identical, byte for byte.
- [x] 8. The user installed the app in the real Steam folder and played for a longer time, with mods: it works, and sound and sharpness are normal. `./sts install` now keeps a mod launcher that is not the stock one.
- [x] 9. Benchmark again with the libraries built here: `docs/benchmark.md`. The arm64 app needs 49% less processor energy than Intel at 60 fps.
- [x] 10. Borderless fullscreen, as four LWJGL patches: the window covers the menu bar and the Dock only while it has the keyboard focus, so
  palettes like Spotlight open above it; the pointer stays hidden; the window opens on the main display also when the focus was on the
  other one; and it takes the focus when it opens. Tested with a window on
  both displays, with the real game on the main one, and together with the user's mod
  (https://github.com/jeffzyliu/SlayTheSpire-Mac-BorderlessFullscreenMod). The user played it and approved it. Do not use
  `setPresentationOptions` for this: it hides the menu bar on all displays.

## Next, in this order

- [ ] 11. HiDPI mode, LWJGL patch 08, off by default, switched on by an empty file `hidpi` next to the saves (see the README). Built and tested;
  the user still has to judge it. Tested on a 4K display that shows 1920 x 1080: borderless, a window, the sizes in the options menu, the mouse,
  and the game with 17 mods at 3840 x 2160. The states of the game are the same as in the Intel game. Not tested: the built-in display as the
  main one, and moving the window to a display with another scale.
  - The options menu offers the size in pixels by itself. After switching the mode on or off, the saved size does not fit, and the player has
    to choose it again. A command `./sts hidpi on|off` could do both.
  - "Fullscreen" stays at the lower resolution; see `components/lwjgl/README.md`.
  - The `useHDPI` of libGDX is no way: the game takes its layout from `info.displayconfig`, so layout and mouse would not fit.
  - The cost is in `docs/benchmark.md`.

The patches of steps 10 and 11 are fixes for the Mac, not needed for arm64. Each must be easy to leave out, and no game code changes. The
mod stays in its own repository for players of the Intel app; improve it only after step 10 works. The user judges both steps.

## Later: only when all steps above are done

- [ ] A window with a frame shows the arrow of macOS next to the pointer of the game when it opens, until the focus changes once. Patches 04 and 06
  repair this only for windows without a frame.
- [ ] Then look for possible optimisations. Measure first, and change one thing at a time. A first profile at 60 fps, of one short run, gave two
  candidates. LWJGL updates the OpenGL context in every frame, and our patch 02 makes the game wait for the main thread each time: 20% of the
  samples in native code. It may be enough to do that only after the window changed. And the game decodes its music in Java: about 40% of
  the few samples in Java code.

## Agreed limits for steps 4 to 6

- They run without a review between steps. Commit each step on `verification-harness`. Do not push, publish or open a pull request.
- Each commit passes the build, `./sts test` and `tests/check-manual.sh --run`.
- What cannot be proven stays out, and is reported. A new library that fails a test does not replace the current one.
- Do not change the Steam folder, saves or mod settings. Copy mods from there, only reading. Install nothing outside this project.

## For the user to check at the end

- Try a real controller: `tests/check-controller.sh`, also with `SlayTheSpire-stock.app`; then the game.
