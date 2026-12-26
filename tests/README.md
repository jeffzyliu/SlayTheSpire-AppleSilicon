# Tests

`run-game.sh` copies the game out of an app into `work/runs/LABEL`, with a fresh fixed profile, and plays it by script: menu, new run, map,
combats, rewards. It writes a trace of the game states, screenshots and the list of loaded libraries.

- No Steam, no network, no saves at risk: a macOS sandbox blocks the network, the Steam folder and every write to the home folder outside
  the run. The game then behaves as it does when Steam is not running.
- The same result every time: the time per frame is fixed, the random numbers are seeded, and keyboard and mouse are cut off. This is also why
  it plays so fast.
- The game window is hidden while it plays, so you can go on working. In a benchmark it stays behind your windows instead, because macOS may
  slow down a hidden game.
- The proof is the comparison. `reference/` holds the traces of the stock Intel app under Rosetta. The arm64 app must go through the same game
  states: same cards, same damage, same rewards.

`test-sound.sh` records the sound of a scripted game to a file, with the stock app and with ours, and compares loudness, silence and tone.
`test-window.sh` changes size, style and position of a window, and with `--fullscreen` also tries that. Run both after a change to `lwjgl` or
`openal`. The window of the second one is visible and takes the focus.

Not covered: Steam features, mods, real loudspeakers, real input, a real game controller, long runs. `STS_CONTROLLERS=1` loads the
controller library, but the window must then have the focus.

`bench.sh` plays the same script at a 60 fps cap (energy, processor time, memory) and without a cap (frame times), with the arm64 app, the
stock app, and the stock app on the newer Java version of the arm64 app. The last one separates the effect of Rosetta from that of Java.
