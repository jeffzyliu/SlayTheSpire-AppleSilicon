# Slay the Spire arm64 recompilation

This project builds arm64 versions of the native parts of Slay the Spire (Steam, version 2.3.4), so that the game and its
mod launcher run on Apple Silicon Macs without Rosetta 2.

## Commands

| Command | What it does | Needs |
|---|---|---|
| `./sts build [STOCK.app] [NEW.app]` | builds every component, assembles `SlayTheSpireArm.app`, checks it | Apple's Command Line Tools or Xcode, both SDK zips, the stock app |
| `./sts check [APP]` | proves that only the intended files differ from the stock app, and that they are arm64 | the stock app |
| `./sts test [APP]` | plays scripted games without Steam and compares every game state with the Intel game | a built app |
| `./sts bench [ROUNDS]` | measures speed, energy and memory against the Intel game | a built app, the stock app, Rosetta |
| `./sts backup-saves` | copies the saves out of the apps in the Steam folder | |
| `./sts install [APP]`, `./sts restore` | puts an app into the Steam folder with the player's data, and goes back. Only the user runs these | a built app |
| `./sts hidpi on\|off [APP]` | switches the HiDPI mode of an app. Without APP, it changes the app in the Steam folder: only the user runs it so | an arm64 app |

`components/NAME/build.sh` builds one component. A failed component leaves its log in `work/logs/NAME.log`.

## Layout

- `components/NAME/`: one replaced part each. `build.sh` holds the pinned source and the build; `patches/` holds the changes to that source; `README.md` holds what one must know to change it.
- `scripts/`: `lib.sh` (shared functions, the list of replaced files), `tools.sh` (pinned build tools), `build.sh`, `check.sh`.
- `tests/`: the game harness, the Intel reference, the benchmark. See `tests/README.md`.
- `docs/plan.md`: the steps, what is done, and what was agreed. Read it first, and update it with every step.
- `docs/how-it-works.md`: how the app is put together, why each part is replaced, what stays Intel.
- `docs/build-by-hand.md`: the same build as commands to type. It follows the scripts.
- `work/`: everything that the scripts download or make. It is safe to delete, and git ignores it.

The user provides these files in the root. Git ignores them. Nobody may publish them.

- `steamworks_sdk_153a.zip` and `steamworks_sdk_139.zip`, from the Steamworks partner site.
- `SlayTheSpire-stock.app`: an unchanged copy of the Steam app. Without it, the scripts read the app in the Steam folder.

## Rules

1. Work in the order of the agreed plan. After each step, stop: the user discusses, reviews and approves it.
2. If a better way exists, say so. If the user's plan seems wrong, say so and give the reason.
3. Never write to the stock app, the Steam folder or the user's saves. The game keeps its saves inside the `.app`, so never delete or overwrite an app that someone has played.
4. Pin every download to a version and a checksum. Do not change upstream code by hand: put a patch in `components/NAME/patches/`, one purpose per file, with the reason at its top. Only a file that the build generates may be edited in `build.sh`, with a check that the edit matched.
5. A failed command stops the build. Do not ignore an exit status.
6. After a change to a component, run `./sts build` and `./sts test`. Say what was not tested.
7. After a change to `scripts/` or `components/`, make the same change in `docs/build-by-hand.md`, and run `tests/check-manual.sh --run`. It runs the commands of that document.
8. State a fact in one place only, next to the code it explains. That document is the exception. Write plain, short sentences.
