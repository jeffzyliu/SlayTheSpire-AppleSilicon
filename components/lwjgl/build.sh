#!/usr/bin/env bash
# liblwjgl and openal: prebuilt by a third party, pinned to one commit. See README.md in this folder.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
base=https://raw.githubusercontent.com/ankleBowl/m1-multimc-hack-1.8/3ce8d234dc44d68597bf5a4d1e2873613b54fde2/lwjglnatives
file=$(fetch $base/liblwjgl.dylib 635418fde4ca91fd7b19f381fabf70a0b26bd82cd804143b47dcd7a7d71c3919 lwjgl-liblwjgl.dylib)
deliver "$file" "$game_jar" liblwjgl.dylib
file=$(fetch $base/libopenal.dylib c6f9fef7c547e46991b03edee34ba56a5cc83659cd88faae7b089d8a78556a29 lwjgl-libopenal.dylib)
deliver "$file" "$game_jar" openal.dylib
