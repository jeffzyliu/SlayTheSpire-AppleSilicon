#!/usr/bin/env bash
# libsteamworks4j for the game (steamworks4j 1.9.0, SDK 1.53a) and for the mod launcher (steamworks4j 1.6.2, SDK 1.39).
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
need_maven
need_premake
provided steamworks_sdk_153a.zip 54b92e642f676fe83cc50dd5ecb05da614d96929784c18613921f94b2909cd68
provided steamworks_sdk_139.zip 91160f29cd3b0b7a47d7bb1633d5e2cdacf26f06d65df3dcd34768490e63ed68
unpack steamworks_sdk_153a.zip "$src/sdk-153a"
unpack steamworks_sdk_139.zip "$src/sdk-139"
steam_api=$src/sdk-153a/redistributable_bin/osx/libsteam_api.dylib

compile() {  # DIR JAR
  cp components/steamworks4j/build-osx-arm64.lua "$1/build-natives/"
  (cd "$1/build-natives" && premake5 --file=build-osx-arm64.lua xcode4 &&
    xcodebuild -project steamworks4j-arm64.xcodeproj -configuration ReleaseDLL)
  deliver "$1/build-natives/bin/ReleaseDLL/libsteamworks4j-arm64.dylib" "$2" libsteamworks4j.dylib
}

game=$src/steamworks4j-1.9.0
fetch https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.9.0.zip \
  96b42fad3806695fa850bb20ba36ecc2643daa7670b0380ae20b52b47df5bc12 steamworks4j-1.9.0.zip
unpack "$fetched" "$game"
mkdir -p "$game/sdk"
# the whole folders: the Maven files also name files of other platforms
cp -Rc "$src/sdk-153a/public" "$src/sdk-153a/redistributable_bin" "$game/sdk/"
(cd "$game" && maven compile &&
  maven -pl jnigen org.codehaus.mojo:exec-maven-plugin:3.8.0:java -Dexec.mainClass=com.codedisaster.steamworks.jnigen.JNICodeGenerator)
compile "$game" "$game_jar"

mts=$src/steamworks4j-1.6.2
fetch https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.6.2.zip \
  6fed86c4d124ebf94e9f2b2d4a4ea5956cd0bd959bf2b17cf8956133b3253b42 steamworks4j-1.6.2.zip
unpack "$fetched" "$mts"
mkdir -p "$mts/sdk/redistributable_bin/osx"
cp -Rc "$src/sdk-139/public" "$mts/sdk/"
cp "$steam_api" "$mts/sdk/redistributable_bin/osx/"
# "mvn exec:java" does not work in this version: the generator needs java-wrapper as its working directory
(cd "$mts" && maven compile &&
  maven -pl jnigen org.apache.maven.plugins:maven-dependency-plugin:3.7.0:build-classpath -Dmdep.outputFile="$mts/jnigen.cp")
(cd "$mts/java-wrapper" && java -cp "$(cat "$mts/jnigen.cp"):$mts/jnigen/target/classes" com.codedisaster.steamworks.jnigen.JNICodeGenerator)
# intp is a 32-bit int in SDK 1.39, but Java holds these pointers as long. LC_ALL=C: the files are not all valid UTF-8.
LC_ALL=C sed -i '' 's/(intp)/(jlong)(intptr_t)/g' "$mts"/java-wrapper/src/main/native/*.cpp
compile "$mts" "$mts_jar"
deliver "$steam_api" "$mts_jar" libsteam_api.dylib
