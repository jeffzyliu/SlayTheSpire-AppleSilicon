#!/usr/bin/env bash
# libsteamworks4j for the game (steamworks4j 1.9.0, SDK 1.53a) and for the mod tools (steamworks4j 1.6.2, SDK 1.39).
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
need_maven
provided steamworks_sdk_153a.zip 54b92e642f676fe83cc50dd5ecb05da614d96929784c18613921f94b2909cd68
provided steamworks_sdk_139.zip 91160f29cd3b0b7a47d7bb1633d5e2cdacf26f06d65df3dcd34768490e63ed68
unpack steamworks_sdk_153a.zip "$src/sdk-153a"
unpack steamworks_sdk_139.zip "$src/sdk-139"
steam_api=$src/sdk-153a/redistributable_bin/osx/libsteam_api.dylib

compile() {  # DIR JAR...
  local dir=$1 native=$1/java-wrapper/src/main/native library=$1/libsteamworks4j.dylib jar
  shift
  # X64BITS: without it, the headers of SDK 1.39 cut pointers to 32 bits on arm64
  clang++ -std=c++11 -Wall -O2 -fvisibility-inlines-hidden -dynamiclib "${mac_flags[@]}" -DNDEBUG -DMACOSX -DX64BITS \
    -isystem "$native" -isystem "$native/include/jni" -isystem "$native/include/jni/mac" \
    -isystem "$dir/sdk/public" -isystem "$dir/sdk/public/steam" "$native"/*.cpp \
    -L"$dir/sdk/redistributable_bin/osx" -lsteam_api -framework CoreFoundation \
    -install_name @rpath/libsteamworks4j.dylib -Wl,-S -o "$library"
  for jar in "$@"; do deliver "$library" "$jar" libsteamworks4j.dylib; done
}

build_game() {
  local dir=$src/steamworks4j-1.9.0
  fetch_source steamworks4j-1.9.0 https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.9.0.zip \
    96b42fad3806695fa850bb20ba36ecc2643daa7670b0380ae20b52b47df5bc12
  mkdir -p "$dir/sdk"
  # the whole folders: the Maven files also name files of other platforms
  cp -Rc "$src/sdk-153a/public" "$src/sdk-153a/redistributable_bin" "$dir/sdk/"
  (cd "$dir" && maven compile &&
    maven -pl jnigen org.codehaus.mojo:exec-maven-plugin:3.8.0:java -Dexec.mainClass=com.codedisaster.steamworks.jnigen.JNICodeGenerator)
  compile "$dir" "$game_jar"
}

build_tools() {
  local dir=$src/steamworks4j-1.6.2 jar
  fetch_source steamworks4j-1.6.2 https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.6.2.zip \
    6fed86c4d124ebf94e9f2b2d4a4ea5956cd0bd959bf2b17cf8956133b3253b42
  mkdir -p "$dir/sdk/redistributable_bin/osx"
  cp -Rc "$src/sdk-139/public" "$dir/sdk/"
  cp "$steam_api" "$dir/sdk/redistributable_bin/osx/"
  # "mvn exec:java" does not work in this version: the generator needs java-wrapper as its working directory
  (cd "$dir" && maven compile &&
    maven -pl jnigen org.apache.maven.plugins:maven-dependency-plugin:3.7.0:build-classpath -Dmdep.outputFile="$dir/jnigen.cp")
  (cd "$dir/java-wrapper" && java -cp "$(cat "$dir/jnigen.cp"):$dir/jnigen/target/classes" com.codedisaster.steamworks.jnigen.JNICodeGenerator)
  compile "$dir" "${tool_jars[@]}"
  for jar in "${tool_jars[@]}"; do deliver "$steam_api" "$jar" libsteam_api.dylib; done
}

build_game
build_tools
