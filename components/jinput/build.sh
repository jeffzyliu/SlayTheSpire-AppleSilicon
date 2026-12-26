#!/usr/bin/env bash
# libjinput-osx from the JInput 2.0.5 sources on Maven Central, which come without a build file for it.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
fetch https://repo1.maven.org/maven2/net/java/jinput/jinput/2.0.5/jinput-2.0.5-sources.jar \
  4683e1a256f1512224157dd55c1422127c3a07985842a47e203361df8bdc1e2d
unpack "$fetched" "$src/jinput"
mac=$src/jinput/plugins/OSX/src/native
common=$src/jinput/plugins/common/src/native
# macosxutil.c uses AbsoluteToNanoseconds, deprecated since macOS 10.8
clang -Wall -Wno-deprecated-declarations -O2 -dynamiclib -arch arm64 -mmacosx-version-min=11.0 \
  -I"$JAVA_HOME/include" -I"$JAVA_HOME/include/darwin" -I"$mac" -I"$common" \
  "$common/util.c" "$mac/macosxutil.c" "$mac"/net_java_games_input_OSXHID{Device,DeviceIterator,Queue}.c \
  -framework CoreFoundation -framework IOKit -framework CoreServices \
  -install_name libjinput-osx.jnilib -o "$src/jinput/libjinput-osx.jnilib"
deliver "$src/jinput/libjinput-osx.jnilib" "$game_jar" libjinput-osx.jnilib
