# Slay The Spire Apple Silicon Recompilation

This project contains research, instructions, and scripts to automatically compile (most) necessary binaries and libraries within the video game "Slay The Spire" to run natively on Apple Silicon without using Rosetta 2 translation of x86_64 binaries. As Apple is deprecating Rosetta 2, it is wise to future-proof the games we love. There will be ways to run the game in the future even if all Rosetta support is pulled, but non-native solutions are less ergonomic to the user, less performant, less clean, and use more system power draw. Thus, it is nice to be able to recompile parts of games natively to preserve and enhance the gamer experience well into the future.

This project specifically works on the Steam version of the game. It is designed to integrate with the Steam client, overlay, and workshop for mods, and it requires two versions of the Steamworks SDK to build. Alternate versions of the game (such as GOG) are not supported, although GOG at least should be easier than the Steam version to compile.

![](docs/quicklook.png)

## Performance

The same scripted game with the Intel app under Rosetta and with this build, on an Apple M4 Pro. Medians of four rounds:

| | Intel | This build | |
|---|---|---|---|
| Processor energy, 60 fps cap | 48.1 J | 23.6 J | 51% less |
| Processor energy, 120 fps cap | 57.7 J | 31.4 J | 46% less |
| Slowest 1% of frames, 60 fps cap | 37 fps | 52 fps | 41% faster |
| Slowest 1% of frames, 120 fps cap | 50 fps | 90 fps | 80% faster |
| Worst single frame, 120 fps cap | 57 ms | 22 ms | 61% shorter |
| Average without a cap | 272 fps | 476 fps | 75% faster |
| Memory | 2.1 GB | 1.7 GB | 19% less |

The energy is that of the processor only, not of the graphics chip and the screen, and the runs are short and without mods. [docs/benchmark.md](docs/benchmark.md) has all numbers and how they were measured. `./sts bench` measures your own Mac.

My mod [Lighter Spire](https://github.com/jeffzyliu/SlayTheSpire-LighterSpire) takes more work off the processor in this build.

## Usage

You need:

- an Apple Silicon Mac with Apple's Command Line Tools (`xcode-select --install`) or Xcode,
- your own Steam copy of Slay the Spire, version 2.3.4,
- the Steamworks SDK zip files of versions 1.39 and 1.53a, from <https://partner.steamgames.com/downloads/list> (this needs a Steam login). Put `steamworks_sdk_139.zip` and `steamworks_sdk_153a.zip` into this folder.

Then run:

```
./sts backup-saves   # the game keeps your saves inside its app
./sts build          # makes SlayTheSpireArm.app here, from the game in your Steam folder
./sts test           # optional: plays short scripted games and compares them with the Intel version
./sts install        # puts the new app into your Steam folder, with your saves, settings and mods
```

The build only reads your Steam copy, and keeps a copy of the original here as `SlayTheSpire-stock.app`, without your saves. Later builds and checks use that one. If your Steam copy is not the original any more, name one that is: `./sts build path/to/the.app`.

If your Steam library is not in the usual place, name the folder of the game in it before the commands, for example `export STS_GAME_DIR="/Volumes/Games/SteamLibrary/steamapps/common/SlayTheSpire"`.

Then start the game from Steam, with or without mods.

`./sts install` deletes nothing: the app that was there stays in the folder as `SlayTheSpire-old-DATE.app`. `./sts restore` goes back to it, and takes your newest saves along. After several installs, name the app: `./sts restore SlayTheSpire-old-DATE.app`, or `./sts restore SlayTheSpire-stock.app` for the original Intel game. The old apps use little space, because macOS shares equal files, but you may delete them when you are happy with the new one.

Some versions of ModTheSpire in the Workshop come with their own `mts-launcher.jar`. If yours is in the app when you install, it is kept and gets the arm64 libraries. If you copy one into the app later, run `./sts install` again.

Do not use "Verify integrity of game files" in Steam: it puts the Intel files back.

## Borderless fullscreen and HiDPI mode

The game's own "Borderless Fullscreen" works with this build: it covers the menu bar and the Dock while you play, and gets out of the way when you switch to something else. In the stock game it does not; players of that can use [my mod](https://github.com/jeffzyliu/SlayTheSpire-Mac-BorderlessFullscreenMod).

The mod is useful in this build too, if you switch between displays:

- At each start, it sets the game to the resolution of the main display.
- When the main display changes while you play, for example because you unplug a monitor, the game moves to the new one and fills it. It keeps the resolution it started with until the next start, so the picture is scaled, with black bars if the new display has another shape.

Both work in "Borderless Fullscreen" only.

On a HiDPI display, such as Retina, the game draws in the resolution that macOS shows, for example 1920 x 1080 on a 4K display, and macOS enlarges the picture. HiDPI mode draws in all pixels of the display instead. It is off at first:

```
./sts hidpi on    # or off
```

Quit the game before. The command makes or removes an empty file `hidpi` next to your saves and fits the size that the game has saved. If you change the main display or its resolution later, and do not use the mod, choose "Borderless Fullscreen" again in the settings of the game and restart it. The other option, "Fullscreen", keeps the lower resolution, because the game does not accept the higher one there.

## How it is verified

You do not have to trust a finished app, or that a build which ran to its end is a good one. Nothing prebuilt is published here: your Mac builds the app, and each stage stops at the first thing that is not as expected.

| Stage | What is checked |
|---|---|
| Sources | Every download, both SDK files and the stock app must have a known checksum. The one exception are the libraries that Maven loads to build steamworks4j: it compares them with the checksums on its own server. Changes to someone else's source are small patch files with their reason at the top, and must fit exactly. |
| Libraries | Each new library must be arm64, and have every function that Java looks up in the Intel one. |
| App | Compared with the stock app file by file: only the launcher, the Java runtime and the listed libraries inside the jars may differ, and nothing may be added. The new files must be signed, as macOS demands. `./sts check` repeats this at any time, and lists what is yours in an installed app. It refuses an app with another mod launcher than the stock one. |
| Game | `./sts test` plays scripted games with fixed random numbers. Cards, damage and rewards must be the same as in recordings of the Intel game, state by state. Pictures of the map and of the end must look alike. One of the games is played with a made-up controller, one in Japanese and with "Save & Quit" on the way. |
| Mod tools | The mod launcher and the mod uploader must make the same calls to a stand-in for Steam as the stock ones. |
| Installing | `./sts install` replaces the app only when the new copy is complete, and keeps the old one. A test cuts it off and lets commands fail half-way, in a made-up Steam folder. |

The build is repeatable: with the same Apple compiler and SDK, the [build by hand](docs/build-by-hand.md) and `./sts build` give the same app, byte for byte. A test runs that document's commands to prove it. More tests compare the sound and play with mods against the Intel game, and try the window, the mouse and the HiDPI mode; see [tests/README.md](tests/README.md). GitHub lints the scripts and builds all that needs neither the game nor the SDK, at every push and, while the project is active, once a month.

The scripted games run without Steam and without network, in a sandbox that cannot write to your saves. So the tests do not prove what needs the real Steam, a real controller or a long game. The next section says what is still open.

## Limitations

- The whole build and the game were tried on one Mac only, an M4 Pro with macOS 27. GitHub builds most of the libraries on macOS 26.
- The Steam build of the game does not use Discord. The library for it is rebuilt, but it has not been tried with the real Discord.
- Game controllers are tested only with a made-up one. `tests/check-controller.sh` checks a real one, step by step.
- ModTheSpire's `--imgui` option does not work.
- The mod uploader (a tool for mod authors) runs, but it has not been tried with the real Steam.

## How it works

To build it without the scripts, follow [docs/build-by-hand.md](docs/build-by-hand.md).

See [docs/how-it-works.md](docs/how-it-works.md), the README in each folder of [components](components), and [tests/README.md](tests/README.md).

## License

The scripts, tests and documents are under the [MIT License](LICENSE). The patches in `components/*/patches` contain lines of the projects they change; those keep the licenses of their projects. The game and the Steamworks SDK are not part of this repository.

## Development history

I first started this project over a year ago (July 2025) from the initial publish date (October 2026) and I did everything by hand. I successfully built Apple Silicon-native Slay the Spire for my own use, but I did not rebuild the mod loader jar file to get full API compatibility with Steam. It worked perfectly with a third-party manual install of ModTheSpire, the true mod loader for the game, but it was not a drop-in replacement into the user's Steam library. The project was unwieldy, not easy to replicate, and not ergonomic for an end user. I extensively documented the process which I used to compile all the libraries manually, including build scripts that I had to rewrite and small code changes I needed to patch, but my documentation was also incomplete in parts. I abandoned the project after some time since I judged it would take a lot of time to clean it up and the value I could provide to others was not that high.

A year later, I decided to re-open the project with AI agents to do a lot of brute force work around making the process highly precise, reliable, and replicable from anyone's machine. With the help of agents, I was able to turn my 80% complete documentation into a tested and rigorous process, and expanded the number of libraries that I compiled to increase compatibility. The agents also helped to find extraneous steps that could be cut out (skipping gradle in libGDX!) and tested a lot of failure cases and hidden assumptions. I used the agents to automate the whole thing in one command, so anyone else can also build this on their own machine with minimal setup.
