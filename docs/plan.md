# Plan and progress

Update this file with every step. It is the place where work stops and starts again.

## Steps

- [x] 1. Test harness: play scripted games without Steam and compare them with the Intel game.
- [x] 2. One command (`./sts`), one folder per component, a short `AGENTS.md`.
- [x] 3. Repeatable, strict builds, and instructions for building by hand.
- [x] Benchmark arm64 against Intel (`./sts bench 4`). Results: [benchmark.md](benchmark.md).
- [x] 4. Compile the last prebuilt libraries: LWJGL 2.9.2 and OpenAL Soft.
- [ ] 4b. Optional: the libraries of the mod uploader (it has the steamworks4j version of the mod launcher), then Discord.
- [ ] 5a. Mod tests: ModTheSpire with BaseMod and StSLib, then the longer mod list. Compare with Intel.
- [ ] 5b. Test the Steam mod launcher against a stand-in for `libsteam_api`.
- [ ] 5c. `./sts install` and `./sts restore`, which carry the saves and can undo. Test only on a made-up Steam folder.
- [ ] 5d. Controllers: load the library in the game, then a simulated controller, on arm64 and on Intel. Prepare a guided check for a real one.
- [ ] 6. Checks on GitHub for what needs no Steam files.

## Later: only when all steps above are done

- [ ] Benchmark again with the libraries built here, and compare with the numbers of the first benchmark.
- [ ] Then look for possible optimisations. Measure first, and change one thing at a time.

## Agreed limits for steps 4 to 6

- They run without a review between steps. Commit each step on `verification-harness`. Do not push, publish or open a pull request.
- Each commit passes the build, `./sts test` and `tests/check-manual.sh`.
- What cannot be proven stays out, and is reported. A new library that fails a test does not replace the current one.
- Do not change the Steam folder, saves or mod settings. Copy mods from there, only reading. Install nothing outside this project.

## For the user to check at the end

- Play for a few minutes with Steam: sound, sharpness of the window, mods.
- Try a real controller.
- Run the installer on the real Steam folder.
