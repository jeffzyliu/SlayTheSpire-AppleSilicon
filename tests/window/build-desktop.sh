#!/usr/bin/env bash
# Build stand_in_desktop.m for arm64 and Intel programs.
# Usage: tests/window/build-desktop.sh LIBRARY.dylib
clang -fobjc-arc -Wall -Werror -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -dynamiclib -framework AppKit -framework Carbon \
  -o "$1" "$(dirname "$0")/stand_in_desktop.m"
