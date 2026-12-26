#!/usr/bin/env bash
# liblwjgl from the official LWJGL 2.9.2 sources, the version of the Java classes in the game, with a patch for arm64 macOS.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
need_ant
lwjgl=$src/lwjgl
fetch https://github.com/LWJGL/lwjgl/archive/refs/tags/lwjgl2.9.2.zip \
  1d9bf08734517aab4138932fa1f53361aa605868f2dadee4fc8c41fb7aab8269 lwjgl-2.9.2.zip
unpack "$fetched" "$lwjgl"
patch -d "$lwjgl" -p1 < components/lwjgl/macos-arm64.patch
# LWJGL's own ant file makes the C sources and headers from Java; the Mac part of it is for old Xcodes, so clang follows here
mkdir -p "$lwjgl/bin"
(cd "$lwjgl" && ant generate-all headers)
native=$lwjgl/src/native
clang -ObjC -O2 -w -dynamiclib -arch arm64 -mmacosx-version-min=11.0 -ffile-prefix-map="$lwjgl/=" \
  -I"$JAVA_HOME/include" -I"$JAVA_HOME/include/darwin" -I"$native/common" -I"$native/common/opengl" -I"$native/macosx" \
  "$native"/macosx/*.[cm] "$native"/common/*.c "$native"/common/opengl/*.c "$native"/generated/{openal,opencl,opengl}/*.c \
  -framework Foundation -framework AppKit -framework Carbon -framework OpenGL -framework QuartzCore \
  -L"$JAVA_HOME/jre/lib" -ljawt \
  -install_name @rpath/liblwjgl.dylib -Wl,-S,-x -o "$lwjgl/liblwjgl.dylib"
deliver "$lwjgl/liblwjgl.dylib" "$game_jar" liblwjgl.dylib
