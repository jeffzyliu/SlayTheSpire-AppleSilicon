# If Apple removes OpenGL

The game would run on Zink (OpenGL on Vulkan, part of Mesa) with KosmicKrisp (Vulkan on Metal). A prototype did this on 27 December 2026.
It is not part of the build. This page holds what one needs to make it again.

## Parts

- **Mesa 26.3.3**, <https://archive.mesa3d.org/mesa-26.3.3.tar.xz>, SHA-256
  `36d5dd6f96244ceb3ab27e93cd20da63c8c57800151d032955d4d7adc81df025`.
- **`mesa-window-surfaces.patch`** in this folder. Without it, EGL on macOS cannot draw into a window.
- **Two Homebrew bottles**, at `https://ghcr.io/v2/homebrew/core/NAME/blobs/sha256:SHA256` (send the header `Authorization: Bearer QQ==`):

  | NAME | Version | SHA-256 | Gives |
  |---|---|---|---|
  | `mesa` | 26.3.3 | `44760941440970da51393ca6adfbb6494a20219f60ba05dc578cb871546acaf2` | KosmicKrisp, `libvulkan_kosmickrisp.dylib` |
  | `vulkan-loader` | 1.4.370.0 | `25eff1e1d311f2558ead0df7602d4a3073566eb9533ff64aaf010490a4dffa0d` | `libvulkan.1.dylib` |

## Build of Mesa

Meson 1.12.1, on macOS 27.0.1 with Apple clang 21. Python needs `mako`, `pyyaml`, `packaging` and `setuptools`. The other build tools and
headers came from Homebrew; `moltenvk-dir` names its `molten-vk` 1.4.2.

```
meson setup build -Dbuildtype=release -Db_ndebug=true -Dgallium-drivers=zink -Dvulkan-drivers= -Dllvm=disabled -Dplatforms=macos \
  -Dglx=disabled -Degl=enabled -Dopengl=true -Dgles1=disabled -Dgles2=enabled -Dshared-glapi=enabled -Dmoltenvk-dir=MOLTEN_VK
```

The library links to Homebrew's `zstd`. A build for players must not: try `-Dzstd=disabled`.

## Run

```
MESA_LOADER_DRIVER_OVERRIDE=zink
GALLIUM_DRIVER=zink
VK_DRIVER_FILES=kk.json  # names libvulkan_kosmickrisp.dylib; the mesa bottle has a template in share/vulkan/icd.d
```

## Change to LWJGL

The prototype changed three places of the macOS code, on top of the patches in `components/lwjgl`:

1. `extgl_GetProcAddress` (`context.m`) returns `eglGetProcAddress`.
2. After `makeCurrentContext`, it sets up EGL once: `eglGetPlatformDisplay` with the surfaceless platform (`0x31DD`), the OpenGL API, and a
   window surface on a `CAMetalLayer` in a new subview of the game's view.
3. In place of `flushBuffer`, it calls `eglSwapBuffers`.

## What it did

On an M4 Pro, against Apple's OpenGL:

| | Apple | Zink |
|---|---|---|
| GPU time for a captured 4K fight frame / attack frame, ms | 1.42 / 1.48 | 1.60 / 1.66 |
| GPU energy per frame at 60 fps, whole Mac, mJ (runs overlap) | 38 | 40 |
| no window, no cap, 1280 x 720, fps | 1102 | 1362 |
| the same, 3840 x 2160 | 690 | 619 |

- Game states were identical on the seeds ARM64 and SPIRE, and with 7 mods. Settled screenshots had about 99.95% identical pixels.
- Wrong: lines are always 1 pixel wide, outline polygons are not drawn, and the border and clamp wrap modes differ.
- Not tested: resizing, HiDPI, full screen, long play, other Macs.
