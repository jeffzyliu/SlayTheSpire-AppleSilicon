# Slay The Spire Apple Silicon Recompilation

This project contains research, instructions, and scripts to automatically compile (most) necessary binaries and libraries within the video game "Slay The Spire" to run natively on Apple Silicon without using Rosetta 2 translation of x86_64 binaries. As Apple is deprecating Rosetta 2, it is wise to future-proof the games we love. There will be ways to run the game in the future even if all Rosetta support is pulled, but non-native solutions are less ergonomic to the user, less performant, less clean, and use more system power draw. Thus, it is nice to be able to recompile parts of games natively to preserve and enhance the gamer experience well into the future.

This project specifically works on the Steam version of the game. It is designed to integrate with the Steam client, overlay, and workshop for mods, and it requires two versions of the Steamworks SDK to build. Alternate versions of the game (such as GOG) are not supported, although GOG at least should be easier than the Steam version to compile.

![](docs/quicklook.png)

## Usage

You need:

- an Apple Silicon Mac with Apple's Command Line Tools (`xcode-select --install`) or Xcode,
- your own Steam copy of Slay the Spire, version 2.3.4,
- the Steamworks SDK zip files of versions 1.39 and 1.53a, from <https://partner.steamgames.com/downloads/list> (this needs a Steam login). Put `steamworks_sdk_139.zip` and `steamworks_sdk_153a.zip` into this folder.

Then run:

```
./sts backup-saves   # the game keeps your saves inside its app
./sts build          # makes SlayTheSpireArm.app here, from the game in your Steam folder
./sts test           # optional: plays two short scripted games and compares them with the Intel version
./sts install        # puts the new app into your Steam folder, with your saves, settings and mods
```

The build only reads your Steam copy. If it is not the original any more, put an unchanged copy here as `SlayTheSpire-stock.app`, or name it: `./sts build path/to/the.app`.

Then start the game from Steam, with or without mods.

`./sts install` deletes nothing: the app that was there stays in the folder as `SlayTheSpire-old-DATE.app`. `./sts restore` goes back to it, and takes your newest saves along. The old apps use little space, because macOS shares equal files, but you may delete them when you are happy with the new one.

Some versions of ModTheSpire in the Workshop come with their own `mts-launcher.jar`. If yours is in the app when you install, it is kept and gets the arm64 libraries. If you copy one into the app later, run `./sts install` again.

To build again later, the scripts need the original game: rename the first `SlayTheSpire-old-DATE.app` or name it in `./sts build path/to/the.app`. Do not use "Verify integrity of game files" in Steam: it puts the Intel files back.

## Borderless fullscreen and HiDPI mode

The game's own "Borderless Fullscreen" works with this build: it covers the menu bar and the Dock while you play, and gets out of the way when you switch to something else. In the stock game it does not; players of that can use [my mod](https://github.com/jeffzyliu/SlayTheSpire-Mac-BorderlessFullscreenMod).

On a HiDPI display, such as Retina, the game draws in the resolution that macOS shows, for example 1920 x 1080 on a 4K display, and macOS enlarges the picture. HiDPI mode draws in all pixels of the display instead. It is off until you make an empty file named `hidpi` next to your saves:

```
touch ~/Library/Application\ Support/Steam/steamapps/common/SlayTheSpire/SlayTheSpire.app/Contents/Resources/hidpi
```

The next time, the game opens in a small window, because its saved size now counts in smaller pixels. Turn "Borderless Fullscreen" off and on again in its settings and restart it. The other option, "Fullscreen", keeps the lower resolution, because the game does not know the higher one there.

To turn the mode off, quit the game, delete `hidpi` and also `info.displayconfig` next to it, which holds the saved size, and choose your display settings again.

## Limitations

- The Steam build of the game does not use Discord. The library for it is rebuilt, but it has not been tried with the real Discord.
- Game controllers are tested only with a made-up one. `tests/check-controller.sh` checks a real one, step by step.
- ModTheSpire's `--imgui` option does not work.
- The mod uploader (a tool for mod authors) runs, but it has not been tried with the real Steam.

## How it works

To build it without the scripts, follow [docs/build-by-hand.md](docs/build-by-hand.md).

See [docs/how-it-works.md](docs/how-it-works.md), the README in each folder of [components](components), and [tests/README.md](tests/README.md).

## Development history

I first started this project over a year ago (July 2025) from the initial publish date (October 2026) and I did everything by hand. I successfully built Apple Silicon-native Slay the Spire for my own use, but I did not rebuild the mod loader jar file to get full API compatibility with Steam. It worked perfectly with a third-party manual install of ModTheSpire, the true mod loader for the game, but it was not a drop-in replacement into the user's Steam library. The project was unwieldy, not easy to replicate, and not ergonomic for an end user. I extensively documented the process which I used to compile all the libraries manually, including build scripts that I had to rewrite and small code changes I needed to patch, but my documentation was also incomplete in parts. I abandoned the project after some time since I judged it would take a lot of time to clean it up and the value I could provide to others was not that high.

A year later, I decided to re-open the project with AI agents to do a lot of brute force work around making the process highly precise, reliable, and replicable from anyone's machine. With the help of agents, I was able to turn my 80% complete documentation into a tested and rigorous process, and expanded the number of libraries that I compiled to increase compatibility. The agents also helped to find extraneous steps that could be cut out (skipping gradle in libGDX!) and tested a lot of failure cases and hidden assumptions. I used the agents to automate the whole thing in one long bash script, so anyone else can also build this on their own machine with minimal setup.
