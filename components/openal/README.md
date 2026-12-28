# OpenAL Soft 1.25.2

Plays the sound. The stock app has version 1.15.1 from 2013, which does not know arm64 Macs. The interface is the same in all versions.

Two groups of options in `build.sh` matter:

- `ALSOFT_EMBED_HRTF_DATA=OFF` leaves out the headphone filter (HRTF). This version turns it on by itself when macOS reports headphones, and the
  Intel game has none.
- The sound systems that are switched off are those that the build would add if it finds them on this Mac, for example from Homebrew.

`tests/test-sound.sh` asks for the headphone filter, which must not be there, and records a scripted game with the stock app and with this one: loudness and tone are alike. A real loudspeaker was not
tested.
