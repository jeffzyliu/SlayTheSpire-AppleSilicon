#!/usr/bin/env bash
# libgdx, libgdx-freetype and libgdx-controllers-desktop from libGDX 1.9.5, with its own ant files.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
need_ant
fetch_source libgdx-1.9.5 https://github.com/libgdx/libgdx/archive/refs/tags/1.9.5.zip \
  d373dcf84b56cc2d4bfc6d529570efcc2fdeb805af08cee5ddf245f374ef4dba components/libgdx/patches/*.patch
libgdx=$src/libgdx-1.9.5

build() {  # MODULE NAME
  local jni=$libgdx/$1/jni edit
  # the ant file for x86_64, turned into one for arm64 that leaves local paths out of the library; an arm64 JVM loads the library without "64" in its name
  local ant_file=$jni/build-macosx-arm64.xml
  cp "$jni/build-macosx64.xml" "$ant_file"
  for edit in 's/64\.dylib/.dylib/g' 's/-arch x86_64/-arch arm64/g' 's/-mmacosx-version-min=10\.5/-mmacosx-version-min=11.0/g' \
    "s|value=\"-c |&'-ffile-prefix-map=\${basedir}/=' |" "s|value=\"-shared |&-Wl,-reproducible,-install_name,@rpath/$2.dylib |"; do
    sed -e "$edit" "$ant_file" > "$ant_file.new"
    ! cmp -s "$ant_file" "$ant_file.new" || die "$ant_file has nothing to change for: $edit"
    mv "$ant_file.new" "$ant_file"
  done
  (cd "$jni" && ant -f build-macosx-arm64.xml)
  deliver "$libgdx/$1/libs/macosx64/$2.dylib" "$game_jar" "$2.dylib" "${2}64.dylib"
}
build gdx libgdx
build extensions/gdx-freetype libgdx-freetype
build extensions/gdx-controllers/gdx-controllers-desktop libgdx-controllers-desktop
