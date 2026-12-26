# Discord RPC 3.4.0

Shows in Discord what the player does. The Steam build of the game never starts it; it is here so that the game jar holds
an arm64 version of every library that its Java code can ask for.

- The version of the stock library is not known. 3.4.0 is the last one. It exports all functions of the stock library, and
  `tests/test-discord.sh` finds no difference in what the two send and receive.
- The upstream CMake files are not used: they download RapidJSON without a checksum.
- It has not been tried with the real Discord.
