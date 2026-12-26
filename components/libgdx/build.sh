#!/usr/bin/env bash
# libgdx, libgdx-freetype and libgdx-controllers-desktop from libGDX 1.9.5, with its own ant files.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
need_ant
fetch https://github.com/libgdx/libgdx/archive/refs/tags/1.9.5.zip \
  d373dcf84b56cc2d4bfc6d529570efcc2fdeb805af08cee5ddf245f374ef4dba libgdx-1.9.5.zip
unpack "$fetched" "$src/libgdx"
patch -d "$src/libgdx" -p1 < components/libgdx/freetype-byte.patch

build() {  # MODULE NAME
  local jni=$src/libgdx/$1/jni
  # the ant file for x86_64, turned into one for arm64 that leaves local paths out of the library; an arm64 JVM loads the library without "64" in its name
  sed -e 's/64\.dylib/.dylib/g' -e 's/-arch x86_64/-arch arm64/g' -e 's/-mmacosx-version-min=10\.5/-mmacosx-version-min=11.0/g' \
    -e "s|value=\"-c |&'-ffile-prefix-map=\${basedir}/=' |" -e "s|value=\"-shared |&-Wl,-reproducible,-install_name,@rpath/$2.dylib |" \
    "$jni/build-macosx64.xml" > "$jni/build-macosx-arm64.xml"
  (cd "$jni" && ant -f build-macosx-arm64.xml)
  deliver "$src/libgdx/$1/libs/macosx64/$2.dylib" "$game_jar" "$2.dylib" "${2}64.dylib"
}
build gdx libgdx
build extensions/gdx-freetype libgdx-freetype
build extensions/gdx-controllers/gdx-controllers-desktop libgdx-controllers-desktop
