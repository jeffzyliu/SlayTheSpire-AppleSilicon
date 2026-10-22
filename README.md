# Slay The Spire Apple Silicon Recompilation

This project contains research, instructions, and scripts to automatically compile (most) necessary binaries and libraries within the video game "Slay The Spire" to run natively on Apple Silicon without using Rosetta 2 translation of x86_64 binaries. As Apple is deprecating Rosetta 2, it is wise to future-proof the games we love. There will be ways to run the game in the future even if all Rosetta support is pulled, but non-native solutions are less ergonomic to the user, less performant, less clean, and use more system power draw. Thus, it is nice to be able to recompile parts of games natively to preserve and enhance the gamer experience well into the future.

This project specifically works on the Steam version of the game. It is designed to integrate with the Steam client, overlay, and workshop for mods, and it requires two versions of the Steamworks SDK to build. Alternate versions of the game (such as GOG) are not supported, although GOG at least should be easier than the Steam version to compile.

![](docs/quicklook.png)

## Usage

Clone or download the source code of this repository. Then, the script `./build-all.sh` automates the entire process.

### Prerequisites:

- Owning a Steam copy of Slay the Spire
- Running Apple Silicon Mac with Xcode installed

### Requirements:

- A Steam copy of `SlayTheSpire.app`, renamed to `SlayTheSpireArm.app` and placed into this directory. Please use **a copy** of the game application since this script modifies the game application bundle in place.
- .zip files of Steamworks SDK versions 1.39 and 1.53a, which can be obtained here: [](https://partner.steamgames.com/?goto=%2Fdownloads%2Flist). This requires a Steam account login.

After running `./build-all.sh`, you can just move `SlayTheSpireArm.app` back to the Steam game folder for Slay the Spire, and swap it with the original x86_64 game application bundle. For example, you can rename the old game bundle to `SlayTheSpirex64.arm` and rename `SlayTheSpireArm.app` to just `SlayTheSpire.app`. Steam will then automatically launch the new Apple Silicon application bundle, either with or without mods, as per your Steam settings.

## Limitations

Discord rich presence support was not rebuilt for Apple Silicon. That could be done in future work.

Game controller support was developed but not tested.

The LWJGL 2.x.x and OpenAL libraries are not compiled in this project, but link to someone else's compilation. Those binaries were tested by me but are ultimately not verified or licensed. Future work should compile those from source as well.

Slay the Spire borderless windowed mode still works terribly on Mac and needs hacky workarounds. This recompilation does not fix that. However, [I made a mod](https://github.com/jeffzyliu/SlayTheSpire-Mac-BorderlessFullscreenMod) that fixes borderless windowed mode on Mac!

## Manual compilation

If you want to build this by hand without the big script, check AGENTS.md for precise human-readable instructions for how to do the entire process.

## Development history

I first started this project over a year ago (July 2025) from the initial publish date (October 2026) and I did everything by hand. I successfully built Apple Silicon-native Slay the Spire for my own use, but I did not rebuild the mod loader jar file to get full API compatibility with Steam. It worked perfectly with a third-party manual install of ModTheSpire, the true mod loader for the game, but it was not a drop-in replacement into the user's Steam library. The project was unwieldy, not easy to replicate, and not ergonomic for an end user. I extensively documented the process which I used to compile all the libraries manually, including build scripts that I had to rewrite and small code changes I needed to patch, but my documentation was also incomplete in parts. I abandoned the project after some time since I judged it would take a lot of time to clean it up and the value I could provide to others was not that high.

A year later, I decided to re-open the project with AI agents to do a lot of brute force work around making the process highly precise, reliable, and replicable from anyone's machine. With the help of agents, I was able to turn my 80% complete documentation into a tested and rigorous process, and expanded the number of libraries that I compiled to increase compatibility. The agents also helped to find extraneous steps that could be cut out (skipping gradle in libGDX!) and tested a lot of failure cases and hidden assumptions. I used the agents to automate the whole thing in one long bash script, so anyone else can also build this on their own machine with minimal setup.
