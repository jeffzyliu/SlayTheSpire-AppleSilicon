# steamworks4j

The Java wrapper of the Steam API. The app has it twice, in two versions with different function names, so both are built:

| Used by | steamworks4j | Headers | `libsteam_api` |
|---|---|---|---|
| `desktop-1.0.jar` | 1.9.0 | SDK 1.53a | the one of the stock app |
| `mts-launcher.jar` | 1.6.2 | SDK 1.39 | SDK 1.53a, because the one of SDK 1.39 has no arm64 code |

`build-osx-arm64.lua` replaces the upstream premake file, which builds for x86_64.

The mod launcher has not been tested without Steam. It works with Steam.
