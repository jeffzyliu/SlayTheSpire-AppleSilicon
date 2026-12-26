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
- [x] 6. Checks on GitHub for what needs no Steam files (`tests/ci.sh`). They ran only on this Mac so far; the first push starts them on GitHub.
- [x] 7a. Every change to downloaded source is a patch file in `components/NAME/patches/`. The app stayed identical, byte for byte.
- [x] 7b. Compile steamworks4j with `clang` alone, without Premake and an Xcode project.
- [x] 7c. Build with only Apple's Command Line Tools. With Xcode made unreadable, the app was identical, byte for byte.
- [x] 8. The user installed the app in the real Steam folder and played, with mods: it works. `./sts install` now keeps a mod launcher that is not the stock one.

## Later: only when all steps above are done

- [ ] Benchmark again with the libraries built here, and compare with the numbers of the first benchmark.
- [ ] Then look for possible optimisations. Measure first, and change one thing at a time.

## Agreed limits for steps 4 to 6

- They run without a review between steps. Commit each step on `verification-harness`. Do not push, publish or open a pull request.
- Each commit passes the build, `./sts test` and `tests/check-manual.sh --run`.
- What cannot be proven stays out, and is reported. A new library that fails a test does not replace the current one.
- Do not change the Steam folder, saves or mod settings. Copy mods from there, only reading. Install nothing outside this project.

## For the user to check at the end

- Play for a few minutes with Steam: sound, sharpness of the window, mods.
- Try a real controller: `tests/check-controller.sh`, also with `SlayTheSpire-stock.app`; then the game.
