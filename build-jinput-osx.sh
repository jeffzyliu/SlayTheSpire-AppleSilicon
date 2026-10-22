#!/usr/bin/env bash
# Build libjinput-osx.jnilib (arm64) from the JInput 2.0.5 sources. Run from the root.
set -euo pipefail
: "${JAVA_HOME:?set JAVA_HOME to ./zulu8-jdk}"
SRC=jinput-2.0.5/plugins
OUT=jinput-2.0.5/build
mkdir -p "$OUT"
# macosxutil.c uses AbsoluteToNanoseconds (deprecated since macOS 10.8), so the deprecation warning is off.
clang -Wall -Wno-deprecated-declarations -O2 -dynamiclib -arch arm64 -mmacosx-version-min=11.0 \
    -I"$JAVA_HOME/include" -I"$JAVA_HOME/include/darwin" -I$SRC/OSX/src/native -I$SRC/common/src/native \
    $SRC/common/src/native/util.c \
    $SRC/OSX/src/native/macosxutil.c \
    $SRC/OSX/src/native/net_java_games_input_OSXHIDDevice.c \
    $SRC/OSX/src/native/net_java_games_input_OSXHIDDeviceIterator.c \
    $SRC/OSX/src/native/net_java_games_input_OSXHIDQueue.c \
    -framework CoreFoundation -framework IOKit -framework CoreServices \
    -install_name libjinput-osx.jnilib \
    -o "$OUT/libjinput-osx.jnilib"
