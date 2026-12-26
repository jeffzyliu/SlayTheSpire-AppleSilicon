#!/usr/bin/env bash
# The program that macOS starts: Contents/MacOS/SlayTheSpire.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
mkdir -p "$out/Contents/MacOS"
clang -Wall -Werror -O2 -arch arm64 -mmacosx-version-min=11.0 components/launcher/launcher.c -o "$out/Contents/MacOS/SlayTheSpire"
without_local_paths "$out/Contents/MacOS/SlayTheSpire"
