# steamworks4j

The Java wrapper of the Steam API. The app has two versions of it with different function names, so both are built:

| Used by | steamworks4j | Headers | `libsteam_api` |
|---|---|---|---|
| `desktop-1.0.jar` | 1.9.0 | SDK 1.53a | the one of the stock app |
| `mts-launcher.jar` and `mod-uploader.jar` | 1.6.2 | SDK 1.39 | SDK 1.53a, because the one of SDK 1.39 has no arm64 code |

The upstream build files for Macs are for x86_64, so `build.sh` calls `clang` itself.

`tests/test-steam-tools.sh` runs the mod launcher and the mod uploader against a stand-in for `libsteam_api`. It does not prove that the real
Steam accepts the calls. The mod launcher works with the real Steam; the mod uploader has not been tried with it.
