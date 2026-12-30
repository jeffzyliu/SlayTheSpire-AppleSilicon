# Slay the Spire arm64 recompilation

This project builds arm64 versions of the native parts of Slay the Spire (Steam, version 2.3.4), so that the game and its
mod launcher run on Apple Silicon Macs without Rosetta 2.

## Commands

| Command | What it does | Needs |
|---|---|---|
| `./sts build [STOCK.app] [NEW.app]` | builds every component, assembles `SlayTheSpireArm.app`, checks it | Apple's Command Line Tools or Xcode, both SDK zips, the stock app |
| `./sts check [APP]` | proves that only the intended files differ from the stock app, and that they are arm64 | the stock app |
| `./sts test [APP]` | plays scripted games without Steam and compares every game state and pictures with the Intel game | a built app, the stock app, Rosetta for the pictures |
| `./sts bench [ROUNDS]` | measures speed, energy and memory against the Intel game | a built app, the stock app, Rosetta |
| `./sts backup-saves` | copies the saves out of the apps in the Steam folder | |
| `./sts install [APP]`, `./sts restore [APP]` | puts an app into the Steam folder with the player's data, and goes back. Only the user runs these | a built app |
| `./sts hidpi on\|off [APP]` | switches the HiDPI mode of an app. Without APP, it changes the app in the Steam folder: only the user runs it so | an arm64 app |

`components/NAME/build.sh` builds one component. A failed component leaves its log in `work/logs/NAME.log`.

## Layout

- `components/NAME/`: one replaced part each. `build.sh` holds the pinned source and the build; `patches/` holds the changes to that source; `README.md` holds what one must know to change it.
- `scripts/`: `lib.sh` (shared functions, the list of replaced files), `tools.sh` (pinned build tools), and the scripts of the other commands of `./sts`, but `test` and `bench`, which are in `tests/`.
- `tests/`: the game harness, the Intel reference, the benchmark, the checks that GitHub runs. See `tests/README.md`.
- `docs/plan.md`: what is open, what is not tested, and what was decided. Read it first, and update it with every step.
- `docs/benchmark.md`: the measured speed, energy and memory.
- `docs/how-it-works.md`: how the app is put together, why each part is replaced, what stays Intel.
- `docs/opengl-fallback/`: what to do if Apple removes OpenGL.
- `docs/build-by-hand.md`: the same build as commands to type. It follows the scripts.
- `work/`: everything that the scripts download or make, and can make again. Git ignores it. Before you delete it, look for apps and backups that someone put there.

The user provides these files in the root. Git ignores them. Nobody may publish them.

- `steamworks_sdk_153a.zip` and `steamworks_sdk_139.zip`, from the Steamworks partner site.
- `SlayTheSpire-stock.app`: an unchanged copy of the Steam app. `./sts build` makes it from the app in the Steam folder if it is missing.

## Verification loop

A build that ends without an error is not yet a proof. Go through this loop for every change, and start again at 1 after each fix.

1. **Write the check first.** Find or write a test that fails without the change, and see it fail: on the stock app, on the last build, or with the patch left out. A test that never failed proves nothing.
2. **Build:** `./sts build`. It refuses to replace `SlayTheSpireArm.app`: move the old one into `work/`, and keep it to compare. The build stops at a wrong checksum, a patch that does not fit, a missing function, a path of this Mac inside a library, or a changed file that should be stock.
3. **Compare with the Intel game:** `./sts test`. The game states must be identical. Never record a reference again to make a test pass: the references come from the stock app only.
4. **Test the changed part:** the table in `tests/README.md` names the tests. Repeat one that depends on timing or on windows, because such faults appear only in some runs.
5. **Check the document:** after a change to `scripts/` or `components/`, `tests/check-manual.sh --run`. The app it builds must be identical to that of step 2.
6. **Run what GitHub runs:** `tests/ci.sh`.
7. **Report:** what ran and its result, what failed on the way, and what was not tested. Then the user plays it and approves it. Only that covers the real Steam, how the game looks and sounds, and long play.

If a test fails, first run it on the stock app or on the last good build. If that fails too, the cause is the Mac or the test, not the change: find it, and make the test say so. Do not weaken a test, or repeat it until it passes.

Tests of windows need an awake screen.

Tests on the real desktop (`--real`, and benchmarks) are not part of any routine: not after a change, before a release or after a macOS update. Run one only to answer a specific question that the stand-in desktop cannot. First tell the user the question, the command and how long it takes the screen, and wait for their yes. Each yes covers that one run; a repeat needs a new one. `tests/README.md` lists such questions.

## Rules

1. Agree on a step with the user before you start it. After it, stop: the user discusses, reviews and approves it.
2. If a better way exists, say so. If the user's plan seems wrong, say so and give the reason.
3. Never write to the stock app, the Steam folder or the user's saves. The game keeps its saves inside the `.app`, so never delete or overwrite an app that someone has played.
4. Pin every download to a version and a checksum. This does not apply to GitHub actions: use their major version, such as `@v7`. Do not change upstream code by hand: put a patch in `components/NAME/patches/`, one purpose per file, with the reason at its top. Only a file that the build generates may be edited in `build.sh`, with a check that the edit matched.
5. A failed command stops the build. Do not ignore an exit status.
6. No change is done before it went through the verification loop. What cannot be proven stays out, or is reported as not tested.
7. After a change to `scripts/` or `components/`, make the same change in `docs/build-by-hand.md`.
8. State a fact in one place only, next to the code it explains. Exceptions: `docs/build-by-hand.md`, and the summaries in `README.md`; keep both in step, also the performance table with `docs/benchmark.md`. Write plain, short sentences.
