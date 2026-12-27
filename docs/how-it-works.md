# How it works

## The app

macOS starts `Contents/MacOS/SlayTheSpire`. That program reads `launcher_opts.toml` and runs the game with the Java runtime inside
the app. When Steam starts the game with mods, `mts-launcher.jar` asks Steam where the Workshop mods are and then starts
ModTheSpire, which loads `desktop-1.0.jar`.

The Java code is the same on every processor. Only the native parts are replaced:

| Part | Where | Component |
|---|---|---|
| launcher | `Contents/MacOS/SlayTheSpire` | `launcher` |
| Java runtime | `Contents/Resources/jre` | `java` |
| `libgdx`, `libgdx-freetype`, `libgdx-controllers-desktop` | `desktop-1.0.jar` | `libgdx` |
| `liblwjgl` | `desktop-1.0.jar` | `lwjgl` |
| `openal` | `desktop-1.0.jar` | `openal` |
| `libsteamworks4j` | `desktop-1.0.jar`, `mts-launcher.jar` and `mod-uploader.jar` | `steamworks4j` |
| `libsteam_api` | `mts-launcher.jar` and `mod-uploader.jar` (the one in `desktop-1.0.jar` already has arm64 code) | `steamworks4j` |
| `libjinput-osx` | `desktop-1.0.jar` | `jinput` |
| `libjnidispatch` | `desktop-1.0.jar` | `jna` |
| `libdiscord-rpc` | `desktop-1.0.jar` | `discord` |

## How the game finds its libraries

libGDX adds `64` to the names of its own three libraries only if `os.arch` is `amd64` or `x86_64`. On arm64 it is `aarch64`, so the game asks
for the names without `64`, which hold 32-bit Intel code in the stock app. Those are replaced. The three `64` libraries stay as they are. The
other libraries have one name for all processors.

libGDX unpacks each library into a folder named after the checksum of its bytes. It never reads the `.sha1` files in the jars, so
those stay as they are too.

## What stays Intel

- `openal.dylib` in `mts-launcher.jar` and `mod-uploader.jar`. These programs play no sound.
- Outside the app: BaseMod's ImGui library and the LWJGL 3 libraries in ModTheSpire. ModTheSpire's `--imgui` option needs them, and
  does not work on arm64.

## Signing

Apple Silicon runs only signed code. The linker signs what this project builds with an ad-hoc signature, Azul signed the Java runtime,
and Valve signed `libsteam_api.dylib`. The app as a whole is not signed again, and does not need to be on the Mac that built it.

An app that is downloaded from the internet would need a Developer ID signature and Apple's notarization. `codesign --deep` is no
shortcut: it replaces the signatures of Azul and Valve.
