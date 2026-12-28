# OpenAL Soft 1.25.2

Plays the sound. The stock app has version 1.15.1 from 2013, which does not know arm64 Macs. The interface is the same in all versions.

This version turns on a headphone filter (HRTF) by itself when macOS reports headphones, and the Intel game has none. Patch 02 removes that
choice. No test repeats it: it was tried once with a made-up headphone jack and the data of the filter in the home folder.

Two groups of options in `build.sh` matter:

- `ALSOFT_EMBED_HRTF_DATA=OFF` leaves the data of the filter out of the library.
- The sound systems that are switched off are those that the build would add if it finds them on this Mac, for example from Homebrew.

`tests/test-sound.sh` asks for the headphone filter, which must not be there, and records a scripted game with the stock app and with this one: loudness and tone are alike. A real loudspeaker was not
tested.

One known difference: a mono sound is 5 dB quieter than in the stock library. The game has only stereo sounds; a mod may have others.
