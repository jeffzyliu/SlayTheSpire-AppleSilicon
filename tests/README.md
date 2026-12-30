# Tests

`./sts test` plays the reference games with `run-game.sh`, and runs `test-launcher.sh`, `test-steam-tools.sh` and `test-discord.sh`. The other tests are run by hand:

| After a change to | Run also |
|---|---|
| `lwjgl` | `test-window.sh`, `test-leaks.sh`, `test-borderless.sh`, `test-surface.sh`, `test-races.sh`, `test-hidpi.sh`, `test-sound.sh`, `test-mods.sh`, and `verify.sh` of the mod BorderlessFullscreen |
| `jna` | `test-mods.sh`, and `verify.sh` of the mod BorderlessFullscreen |
| `openal` | `test-sound.sh` |
| `scripts/install.sh` or `scripts/hidpi.sh` | `test-install.sh` |
| `scripts/backup-saves.sh` | `test-backup-saves.sh` |
| `scripts/check.sh` | `test-check.sh` |
| `clone_stock` in `scripts/lib.sh`, `scripts/build.sh` | `test-clone-stock.sh` |

`run-game.sh` copies the game out of an app into `work/runs/LABEL`, with a fresh fixed profile, and plays it by script: menu, new run, map,
combats, rewards. It writes a trace of the game states, screenshots and the list of loaded libraries.

- No Steam, no network, no saves at risk: a macOS sandbox blocks the network, the Steam folder and every write to the home folder outside
  the run. The game then behaves as it does when Steam is not running.
- The same result every time: the time per frame is fixed, the random numbers are seeded, and keyboard and mouse are cut off. This is also why
  it plays so fast.
- The game plays on the stand-in desktop (below), so you can go on working. In a benchmark it has a visible window behind yours instead,
  because macOS may slow down a hidden game.
- It needs a display that is awake. When the display has slept for a while, macOS lists no display modes, and LWJGL then ends the program, in
  the stock app too.
- The proof is the comparison. `reference/` holds the traces of the stock Intel app under Rosetta. The arm64 app must go through the same game
  states: same cards, same damage, same rewards. `harness/PictureDiff.java` then compares the pictures of the map and of the end with those of the
  stock app, which the first run records into `work/pictures` (with Rosetta). They must be alike, not equal, because a game may take other random numbers for its decoration.
- One game is in Japanese, with the Defect, and saves, quits and continues on the way. One is played with a made-up controller.

`test-launcher.sh` starts the launcher in made-up apps, with a script as Java: a folder with a space, changed settings, no settings, no Java.

`test-steam-tools.sh` runs the mod launcher and the mod uploader against `steam-tools/steam_api.cpp`, a stand-in for `libsteam_api` that logs each
call. The log must match that of the stock app. The answer to the last call of the uploader is an error, because after a success it opens a page
in the real Steam. The test also loads the real library, which must find no Steam.

`test-discord.sh` uses the Discord classes of the game, and with them JNA, against `discord/fake_discord.py`, a stand-in for the Discord app.

`test-mods.sh` plays with the official ModTheSpire, BaseMod and StSLib from your Workshop folder, and with `--list` with your own default mod list. Workshop
mods change, so there is no stored reference: it plays with the stock app and with ours, and compares. `harness/HarnessMod.java` makes the
harness itself a mod.

`test-install.sh` tries `./sts install` and `./sts restore` in a made-up Steam folder, with commands that fail or are killed half-way, and
there also `./sts hidpi`. `test-backup-saves.sh` does the same for `./sts backup-saves`, with linked apps and saves. `test-check.sh` breaks copies
of an app in one way after the other, and `./sts check` must notice each. `test-clone-stock.sh` makes the clean copy of the stock app that a
build starts from, out of a played and a linked one.

`test-sound.sh` records the sound of a scripted game to a file, with the stock app and with ours, and compares its course over time, left and right,
loudness, silence and tone. It also checks what OpenAL does only for the speakers: it has no headphone filter, and `sound/speaker.c` plays a tone
on each side, which `sound/silenced_speaker.c` measures and silences on its way to the sound output.

## Windows

The window tests and the scripted games run on a stand-in for the desktop, `window/stand_in_desktop.m`, and leave your focus and your mouse
alone. The window is real, but transparent. The focus, the pointer, clicks and keys exist only inside the program. If the program reaches the
real focus all the same, it ends with an error.

- `test-window.sh` changes size, style and position of a window, and goes to fullscreen and back.
- `test-leaks.sh` opens one window after the other and types a lot: closed windows and key events must leave nothing behind.
- `test-borderless.sh` opens a window that fills the main display, a smaller one and one with a frame, takes the focus away in several ways and
  gives it back, also with a click, lets another program show the arrow, and looks at the window level, the pointer, and what the game gets
  of clicks, the wheel and keys. It also lays another window over the mouse, and moves and resizes the window from outside.
- `test-surface.sh` resizes and minimises a window from outside LWJGL, in normal and in HiDPI mode, looks whether the picture fills it, and
  holds the main thread to see whether the game waits for it.
- `test-races.sh` lets macOS change the size while the program draws, and sends clicks and turns of the wheel while windows open and close.
- `test-hidpi.sh` needs a HiDPI main display. It checks the sizes and the mouse with HiDPI mode off and on, and then runs `test-borderless.sh` with it on.

The stand-in does only what it was told about macOS. These questions only the real desktop can answer:

| Question | Command |
|---|---|
| Does macOS give the window the focus, at the start and after a click? | `test-borderless.sh --real` |
| Does macOS put the arrow back by itself, also in a window with a frame (patch 04)? | `test-borderless.sh --real` |
| Does true fullscreen work? | `test-window.sh --real`, in HiDPI mode `test-hidpi.sh --real` |
| Does the program end after a window is closed (patch 07)? | `test-window.sh --runs 100 --real` |

Run one of them only for such a question, and only with the user's yes for that run: see `AGENTS.md`. They take the focus and the mouse, and
need an unlocked screen with the mouse on the main display. Use no keyboard or mouse meanwhile.

## Other checks

`ci.sh` holds the checks that need neither the game nor the Steamworks SDK. `.github/workflows/checks.yml` runs it on GitHub. For these checks, the names
of the functions in the stock libraries are stored in `reference/stock-2.3.4.functions`, the output of `list-stock-functions.sh`.

Not covered: features of the real Steam, the window in which one selects mods, what loudspeakers do with the sound, real input, long runs.

One of the games uses a made-up controller: `controller/controller.m` is loaded into the game in front of IOKit and shows it a device. The test
moves every button and stick, then plays a card and ends a turn with it. A real controller needs a person: `check-controller.sh` asks for one
movement after the other and says what the game would see. `STS_CONTROLLERS=1` only loads the controller library, with the devices that are there.

`bench.sh` plays the same script at a 60 fps cap (energy, processor time, memory) and without a cap (frame times), with the arm64 app, the
stock app, and the stock app on the newer Java version of the arm64 app. The last one separates the effect of Rosetta from that of Java.
