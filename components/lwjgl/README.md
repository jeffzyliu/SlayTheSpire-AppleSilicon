# LWJGL 2.9.2 and OpenAL

`liblwjgl` opens the window and passes OpenGL calls on. `openal` plays the sound.

Both are **prebuilt files of unknown origin**. The repository they come from says that they are from Lunar Client. They have no licence,
and nobody audited them. They are the last such files in this project, and the next ones to replace:

- LWJGL: upstream LWJGL 2 plus the arm64 change of `https://github.com/shadowfacts/lwjgl2-arm64`. That fork also sends AppKit calls to the
  main thread and turns off high-DPI mode, so check the Retina settings.
- OpenAL: OpenAL Soft. The file here is version 1.21.0. The stock app has a build of 1.15.1.
