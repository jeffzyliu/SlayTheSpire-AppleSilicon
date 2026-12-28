# Build it by hand

These are the steps of `./sts build`, one at a time, for reading or for doing without the scripts. The scripts are the reference: if this
document and a script differ, the script is right and this document has a mistake. The reasons for each step are in the README of each
folder in `components/` and in [how-it-works.md](how-it-works.md).

- Run all commands from the root of the project, in one `bash` session (type `bash` first if you use another shell).
- If a command fails, or a check prints something else than described, stop.
- The path of the project must not contain a space.
- Everything is made in `work/by-hand`. Your stock app is only read.

## 1. Prepare

You need an Apple Silicon Mac with Apple's Command Line Tools (`xcode-select --install`) or Xcode, and in the root of the project:
`steamworks_sdk_139.zip`, `steamworks_sdk_153a.zip` and `SlayTheSpire-stock.app`, an unchanged copy of the Steam app, version 2.3.4.

Check these files. The first command prints OK twice, the second prints nothing:

```bash
shasum -a 256 -c - <<END
54b92e642f676fe83cc50dd5ecb05da614d96929784c18613921f94b2909cd68  steamworks_sdk_153a.zip
91160f29cd3b0b7a47d7bb1633d5e2cdacf26f06d65df3dcd34768490e63ed68  steamworks_sdk_139.zip
END
(cd SlayTheSpire-stock.app && shasum -a 256 -c --quiet ../tests/reference/stock-2.3.4.sha256)
```

Make the folders, and two helpers. `get` downloads a file and checks its checksum. `check_library` checks that a new library is arm64 and has
all the functions of the original that Java looks up by name.

```bash
root=$PWD
hand=$root/work/by-hand
stock=$root/SlayTheSpire-stock.app/Contents/Resources
mkdir -p "$hand"/{downloads,tools,src,game,mts}

get() {  # URL FILE CHECKSUM
  [ -f "$hand/downloads/$2" ] || curl -fL -o "$hand/downloads/$2" "$1"
  echo "$3  $hand/downloads/$2" | shasum -a "$([ ${#3} = 64 ] && echo 256 || echo 512)" -c -
}
functions() { nm -arch "$1" -gU "$2" | awk '{print $3}' | grep -E '^_(Java_|JNI_|al|Discord_)' | LC_ALL=C sort -u; }
check_library() {  # NEW_LIBRARY JAR ORIGINAL_ENTRY
  unzip -p "$stock/$2" "$3" > "$hand/original"
  lipo "$1" -verify_arch arm64 &&
    [ -z "$(LC_ALL=C comm -23 <(functions x86_64 "$hand/original") <(functions arm64 "$1"))" ] &&
    echo "OK: $1, $(functions x86_64 "$hand/original" | wc -l | tr -d ' ') functions"
}
```

## 2. Tools

Java 8 (also the Java runtime of the app), Ant and Maven:

```bash
get https://cdn.azul.com/zulu/bin/zulu8.96.0.205-ca-jdk8.0.504-macosx_aarch64.zip zulu.zip \
  4a6351f3ceda1c7705a59d454b6274f57e33091132f6d0a3f8e70ad4f3761545
get https://archive.apache.org/dist/ant/binaries/apache-ant-1.10.18-bin.zip ant.zip \
  f86d7b263bc7c6903a91532943f1c8ecccc17dd999851a796617e79795908d7a666cbe999b9ecf06735cc7e830f50dca9f49b37bb5f6f02a0a3803cd22b558b0
get https://archive.apache.org/dist/maven/maven-3/3.9.16/binaries/apache-maven-3.9.16-bin.zip maven.zip \
  ed41650d42485cfc243fad22158caf9cbb5dc408ce7a09ddb94dd42a019de929ca43065bfa450612cf12bf78b5cafa3884b96c090de326ff590448c933454af3
for tool in zulu ant maven; do unzip -q "$hand/downloads/$tool.zip" -d "$hand/tools"; done
export JAVA_HOME=$hand/tools/zulu8.96.0.205-ca-jdk8.0.504-macosx_aarch64/Contents/Home
export PATH=$hand/tools/autotools/bin:$hand/tools/apache-ant-1.10.18/bin:$hand/tools/apache-maven-3.9.16/bin:$JAVA_HOME/bin:$PATH
maven() { mvn -B -q -C -Dmaven.repo.local="$hand/tools/maven-repository" "$@"; } # leaves your own ~/.m2 alone
```

Check: `command -v java jar ant mvn` prints four paths inside `work/by-hand/tools`. The `jar` of a newer Java damages the game jar.

The GNU autotools, which only JNA needs. Build them in this order, because each one uses those before it:

```bash
get https://ftpmirror.gnu.org/gnu/m4/m4-1.4.19.tar.xz m4-1.4.19.tar.xz \
  63aede5c6d33b6d9b13511cd0be2cac046f2e70fd0a07aa9573a04a82783af96
get https://ftpmirror.gnu.org/gnu/autoconf/autoconf-2.72.tar.xz autoconf-2.72.tar.xz \
  ba885c1319578d6c94d46e9b0dceb4014caafe2490e437a0dbca3f270a223f5a
get https://ftpmirror.gnu.org/gnu/automake/automake-1.16.5.tar.xz automake-1.16.5.tar.xz \
  f01d58cd6d9d77fbdca9eb4bbd5ead1988228fdb73d6f7a201f5f8d6b118b469
get https://ftpmirror.gnu.org/gnu/libtool/libtool-2.4.7.tar.xz libtool-2.4.7.tar.xz \
  4f7f217f057ce655ff22559ad221a0fd8ef84ad1fc5fcb6990cecc333aa1635d
for name in m4-1.4.19 autoconf-2.72 automake-1.16.5 libtool-2.4.7; do
  tar -xf "$hand/downloads/$name.tar.xz" -C "$hand/src"
  prefix=; [ $name = libtool-2.4.7 ] && prefix=--program-prefix=g # so that it does not hide Apple's libtool
  (cd "$hand/src/$name" && ./configure --prefix="$hand/tools/autotools" $prefix && make -j4 && make install)
done
printf '#!/bin/sh\nexit 0\n' > "$hand/tools/autotools/bin/makeinfo" # libffi's manual is not needed
chmod +x "$hand/tools/autotools/bin/makeinfo"
```

## 3. libGDX

```bash
get https://github.com/libgdx/libgdx/archive/refs/tags/1.9.5.zip libgdx.zip \
  d373dcf84b56cc2d4bfc6d529570efcc2fdeb805af08cee5ddf245f374ef4dba
unzip -q "$hand/downloads/libgdx.zip" -d "$hand/src"
for patch in components/libgdx/patches/*.patch; do patch -d "$hand/src/libgdx-1.9.5" -p1 -N -F0 < "$patch"; done
for module in gdx extensions/gdx-freetype extensions/gdx-controllers/gdx-controllers-desktop; do
  jni=$hand/src/libgdx-1.9.5/$module/jni
  name=lib$(basename $module)
  # the build file for x86_64 Macs, turned into one for arm64 that leaves local paths out of the library
  sed -e 's/64\.dylib/.dylib/g' -e 's/-arch x86_64/-arch arm64/g' -e 's/-mmacosx-version-min=10\.5/-mmacosx-version-min=11.0/g' \
    -e "s|value=\"-c |&'-ffile-prefix-map=\${basedir}/=' |" -e "s|value=\"-shared |&-Wl,-reproducible,-install_name,@rpath/$name.dylib |" \
    "$jni/build-macosx64.xml" > "$jni/build-macosx-arm64.xml"
  (cd "$jni" && ant -f build-macosx-arm64.xml)
  cp "$jni"/../libs/macosx64/*.dylib "$hand/game/"
done
```

Check: this prints OK three times. The originals have `64` in their names.

```bash
for name in libgdx libgdx-freetype libgdx-controllers-desktop; do check_library "$hand/game/$name.dylib" desktop-1.0.jar ${name}64.dylib; done
```

## 4. LWJGL and OpenAL

LWJGL 2.9.2. Its own Ant file writes C sources from Java; the compiler command replaces its part for old versions of Xcode:

```bash
get https://github.com/LWJGL/lwjgl/archive/refs/tags/lwjgl2.9.2.zip lwjgl.zip \
  1d9bf08734517aab4138932fa1f53361aa605868f2dadee4fc8c41fb7aab8269
unzip -q "$hand/downloads/lwjgl.zip" -d "$hand/src"
lwjgl=$hand/src/lwjgl-lwjgl2.9.2
for patch in components/lwjgl/patches/*.patch; do patch -d "$lwjgl" -p1 -N -F0 < "$patch"; done
mkdir -p "$lwjgl/bin"
(cd "$lwjgl" && ant generate-all headers)
native=$lwjgl/src/native
clang -ObjC -O2 -w -dynamiclib -arch arm64 -mmacosx-version-min=11.0 -ffile-prefix-map="$lwjgl/=" \
  -I"$JAVA_HOME/include" -I"$JAVA_HOME/include/darwin" -I"$native/common" -I"$native/common/opengl" -I"$native/macosx" \
  "$native"/macosx/*.[cm] "$native"/common/*.c "$native"/common/opengl/*.c "$native"/generated/{openal,opencl,opengl}/*.c \
  -framework Foundation -framework AppKit -framework Carbon -framework OpenGL -framework QuartzCore \
  -L"$JAVA_HOME/jre/lib" -ljawt \
  -install_name @rpath/liblwjgl.dylib -Wl,-S,-x -o "$hand/game/liblwjgl.dylib"
check_library "$hand/game/liblwjgl.dylib" desktop-1.0.jar liblwjgl.dylib
```

Check: it says 2359 functions.

OpenAL Soft 1.25.2, with CMake:

```bash
get https://github.com/Kitware/CMake/releases/download/v4.5.2/cmake-4.5.2-macos-universal.tar.gz cmake.tar.gz \
  55d0cc30ab949dfa074a84cce5b90b45554ed035e032cd6470bc8dae09e86778
tar -xf "$hand/downloads/cmake.tar.gz" -C "$hand/tools"
cmake=$hand/tools/cmake-4.5.2-macos-universal/CMake.app/Contents/bin/cmake
get https://github.com/kcat/openal-soft/archive/refs/tags/1.25.2.zip openal.zip \
  47e22c066dffa2f65a1747272978344db845dcef9c7ee118449ec560a44adc8f
unzip -q "$hand/downloads/openal.zip" -d "$hand/src"
openal=$hand/src/openal-soft-1.25.2
for patch in components/openal/patches/*.patch; do patch -d "$openal" -p1 -N -F0 < "$patch"; done
"$cmake" -S "$openal" -B "$openal/build" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0 \
  -DCMAKE_C_FLAGS="-ffile-prefix-map=$openal/=" -DCMAKE_CXX_FLAGS="-ffile-prefix-map=$openal/=" -DCMAKE_SHARED_LINKER_FLAGS=-Wl,-S \
  -DCMAKE_BUILD_WITH_INSTALL_NAME_DIR=ON -DCMAKE_INSTALL_NAME_DIR=@rpath \
  -DALSOFT_REQUIRE_COREAUDIO=ON -DALSOFT_BACKEND_PIPEWIRE=OFF -DALSOFT_BACKEND_PULSEAUDIO=OFF -DALSOFT_BACKEND_JACK=OFF \
  -DALSOFT_BACKEND_PORTAUDIO=OFF -DALSOFT_RTKIT=OFF -DALSOFT_EMBED_HRTF_DATA=OFF \
  -DALSOFT_UTILS=OFF -DALSOFT_EXAMPLES=OFF -DALSOFT_TESTS=OFF -DALSOFT_INSTALL=OFF
"$cmake" --build "$openal/build" -j 8
cp "$openal/build/libopenal.dylib" "$hand/game/openal.dylib"
check_library "$hand/game/openal.dylib" desktop-1.0.jar openal.dylib
```

Check: it says 150 functions.

## 5. steamworks4j for the game

Version 1.9.0, with SDK 1.53a. Unpack both SDKs now; step 6 needs the other one.

```bash
unzip -q steamworks_sdk_153a.zip -d "$hand/src/sdk-153a"
unzip -q steamworks_sdk_139.zip -d "$hand/src/sdk-139"
get https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.9.0.zip steamworks4j-1.9.0.zip \
  96b42fad3806695fa850bb20ba36ecc2643daa7670b0380ae20b52b47df5bc12
unzip -q "$hand/downloads/steamworks4j-1.9.0.zip" -d "$hand/src"
sw=$hand/src/steamworks4j-1.9.0
mkdir -p "$sw/sdk"
cp -R "$hand/src/sdk-153a/sdk/public" "$hand/src/sdk-153a/sdk/redistributable_bin" "$sw/sdk/"
# compile the Java part, which then writes the C++ part
(cd "$sw" && maven compile &&
  maven -pl jnigen org.codehaus.mojo:exec-maven-plugin:3.8.0:java -Dexec.mainClass=com.codedisaster.steamworks.jnigen.JNICodeGenerator)
native=$sw/java-wrapper/src/main/native
clang++ -std=c++11 -Wall -O2 -fvisibility-inlines-hidden -dynamiclib -arch arm64 -mmacosx-version-min=11.0 -DNDEBUG -DMACOSX -DX64BITS \
  -isystem "$native" -isystem "$native/include/jni" -isystem "$native/include/jni/mac" \
  -isystem "$sw/sdk/public" -isystem "$sw/sdk/public/steam" "$native"/*.cpp \
  -L"$sw/sdk/redistributable_bin/osx" -lsteam_api -framework CoreFoundation \
  -install_name @rpath/libsteamworks4j.dylib -Wl,-S -o "$hand/game/libsteamworks4j.dylib"
check_library "$hand/game/libsteamworks4j.dylib" desktop-1.0.jar libsteamworks4j.dylib
```

Check: the last line says 347 functions.

## 6. steamworks4j for the mod launcher and the mod uploader

Version 1.6.2, with the headers of SDK 1.39 but the `libsteam_api.dylib` of SDK 1.53a, which has arm64 code.

```bash
get https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.6.2.zip steamworks4j-1.6.2.zip \
  6fed86c4d124ebf94e9f2b2d4a4ea5956cd0bd959bf2b17cf8956133b3253b42
unzip -q "$hand/downloads/steamworks4j-1.6.2.zip" -d "$hand/src"
sw=$hand/src/steamworks4j-1.6.2
steam_api=$hand/src/sdk-153a/sdk/redistributable_bin/osx/libsteam_api.dylib
mkdir -p "$sw/sdk/redistributable_bin/osx"
cp -R "$hand/src/sdk-139/sdk/public" "$sw/sdk/"
cp "$steam_api" "$sw/sdk/redistributable_bin/osx/"
# this version's generator only works from inside java-wrapper
(cd "$sw" && maven compile &&
  maven -pl jnigen org.apache.maven.plugins:maven-dependency-plugin:3.7.0:build-classpath -Dmdep.outputFile="$sw/jnigen.cp")
(cd "$sw/java-wrapper" && java -cp "$(cat "$sw/jnigen.cp"):$sw/jnigen/target/classes" com.codedisaster.steamworks.jnigen.JNICodeGenerator)
native=$sw/java-wrapper/src/main/native
# X64BITS: without it, the headers of SDK 1.39 cut pointers to 32 bits on arm64
clang++ -std=c++11 -Wall -O2 -fvisibility-inlines-hidden -dynamiclib -arch arm64 -mmacosx-version-min=11.0 -DNDEBUG -DMACOSX -DX64BITS \
  -isystem "$native" -isystem "$native/include/jni" -isystem "$native/include/jni/mac" \
  -isystem "$sw/sdk/public" -isystem "$sw/sdk/public/steam" "$native"/*.cpp \
  -L"$sw/sdk/redistributable_bin/osx" -lsteam_api -framework CoreFoundation \
  -install_name @rpath/libsteamworks4j.dylib -Wl,-S -o "$hand/mts/libsteamworks4j.dylib"
cp "$steam_api" "$hand/mts/"
check_library "$hand/mts/libsteamworks4j.dylib" mts-launcher.jar libsteamworks4j.dylib
check_library "$hand/mts/libsteamworks4j.dylib" mod-uploader.jar libsteamworks4j.dylib
lipo -archs "$hand/mts/libsteam_api.dylib"
```

Check: it says 330 functions twice, and the list of architectures includes `arm64`.

## 7. JInput

```bash
get https://repo1.maven.org/maven2/net/java/jinput/jinput/2.0.5/jinput-2.0.5-sources.jar jinput.jar \
  4683e1a256f1512224157dd55c1422127c3a07985842a47e203361df8bdc1e2d
unzip -q "$hand/downloads/jinput.jar" -d "$hand/src/jinput"
mac=$hand/src/jinput/plugins/OSX/src/native
common=$hand/src/jinput/plugins/common/src/native
clang -Wall -Wno-deprecated-declarations -O2 -dynamiclib -arch arm64 -mmacosx-version-min=11.0 \
  -I"$JAVA_HOME/include" -I"$JAVA_HOME/include/darwin" -I"$mac" -I"$common" \
  "$common/util.c" "$mac/macosxutil.c" "$mac"/net_java_games_input_OSXHID{Device,DeviceIterator,Queue}.c \
  -framework CoreFoundation -framework IOKit -framework CoreServices \
  -install_name libjinput-osx.jnilib -o "$hand/game/libjinput-osx.jnilib"
check_library "$hand/game/libjinput-osx.jnilib" desktop-1.0.jar libjinput-osx.jnilib
```

Check: it says 17 functions.

## 8. JNA

Version 4.5.1, with parts of two later versions that know arm64 Macs: the `libffi` of 5.14.0 and the `Makefile` of 5.8.0.

```bash
jna=https://github.com/java-native-access/jna/archive/refs/tags
get $jna/4.5.1.zip jna-4.5.1.zip 77ccf60a7baf28065eb323ec1ad9341a3bf19afc09740d9c6dfbf607a9a2b43a
get $jna/5.8.0.zip jna-5.8.0.zip edc464931ca8d8b775f4d89ff2859c7884ededd60c527425aecd11e5ed0098f1
get $jna/5.14.0.zip jna-5.14.0.zip 337711728335f1e0be0dcdb7df40ce89c1ecc3bf889eb228036f816502bd8b97
for version in 4.5.1 5.8.0 5.14.0; do unzip -q "$hand/downloads/jna-$version.zip" -d "$hand/src"; done
native=$hand/src/jna-4.5.1/native
rm -r "$native/libffi"
mv "$hand/src/jna-5.14.0/native/libffi" "$native/libffi"
for patch in components/jna/patches/*.patch; do patch -d "$hand/src/jna-5.8.0" -p1 -N -F0 < "$patch"; done
cp "$hand/src/jna-5.8.0/native/Makefile" "$native/Makefile"
(cd "$hand/src/jna-4.5.1" && gcc_cv_as_cfi_pseudo_op=no LIBTOOLIZE=glibtoolize MACOSX_DEPLOYMENT_TARGET=11.0 ant -Ddebug=false native)
mkdir -p "$hand/game/com/sun/jna/darwin"
cp "$hand/src/jna-4.5.1/build/native-darwin/libjnidispatch.jnilib" "$hand/game/com/sun/jna/darwin/"
check_library "$hand/game/com/sun/jna/darwin/libjnidispatch.jnilib" desktop-1.0.jar com/sun/jna/darwin/libjnidispatch.jnilib
```

Check: it says 72 functions.

## 9. Discord

```bash
get https://github.com/discord/discord-rpc/archive/refs/tags/v3.4.0.tar.gz discord.tar.gz \
  e13427019027acd187352dacba6c65953af66fdf3c35fcf38fc40b454a9d7855
get https://github.com/Tencent/rapidjson/archive/refs/tags/v1.1.0.tar.gz rapidjson.tar.gz \
  bf7ced29704a1e696fbccf2a2b4ea068e7774fa37f6d7dd4039d0787f8bed98e
tar -xf "$hand/downloads/discord.tar.gz" -C "$hand/src"
tar -xf "$hand/downloads/rapidjson.tar.gz" -C "$hand/src"
discord=$hand/src/discord-rpc-3.4.0
flags=(-arch arm64 -mmacosx-version-min=11.0 -O2 -DNDEBUG -fPIC -DDISCORD_OSX -DDISCORD_DYNAMIC_LIB -DDISCORD_BUILDING_SDK
  -I"$discord/include" -isystem "$hand/src/rapidjson-1.1.0/include")
clang "${flags[@]}" -c "$discord/src/discord_register_osx.m" -o "$discord/register.o"
mkdir -p "$hand/game/darwin"
clang++ -std=c++14 "${flags[@]}" -dynamiclib "$discord"/src/{discord_rpc,rpc_connection,serialization,connection_unix}.cpp "$discord/register.o" \
  -framework AppKit -install_name @rpath/libdiscord-rpc.dylib -o "$hand/game/darwin/libdiscord-rpc.dylib"
check_library "$hand/game/darwin/libdiscord-rpc.dylib" desktop-1.0.jar darwin/libdiscord-rpc.dylib
```

Check: it says 9 functions.

## 10. Put the app together

A copy of the stock app gets the new launcher, the new Java runtime, nine libraries in the game jar and two in each
jar of the mod tools. A jar stores the time of each file; with a fixed time, the same build always gives the same jar.

```bash
app=$hand/SlayTheSpireArm.app
cp -RH SlayTheSpire-stock.app "$app" # -H: it may be a link; without it, the next commands would change the original
# leave out what the stock app does not bring along, such as saves and settings
(cd "$app" && find . ! -type d | sed 's|^\./||' | sort | comm -23 - <(sed 's/^[0-9a-f]* *//' "$root/tests/reference/stock-2.3.4.sha256" | sort) |
  while IFS= read -r file; do rm -f "$file"; done)
find "$app/Contents/Resources" -mindepth 2 -type d -empty ! -path '*/Resources/jre/*' -delete
clang -Wall -Werror -O2 -arch arm64 -mmacosx-version-min=11.0 components/launcher/launcher.c -o "$app/Contents/MacOS/SlayTheSpire"
rm -r "$app/Contents/Resources/jre"
cp -R "$JAVA_HOME/jre" "$app/Contents/Resources/jre"
export TZ=UTC
find "$hand/game" "$hand/mts" -type f -exec touch -t 202212180000 {} +
jar uf "$app/Contents/Resources/desktop-1.0.jar" \
  -C "$hand/game" libgdx.dylib -C "$hand/game" libgdx-freetype.dylib -C "$hand/game" libgdx-controllers-desktop.dylib \
  -C "$hand/game" liblwjgl.dylib -C "$hand/game" openal.dylib -C "$hand/game" libsteamworks4j.dylib \
  -C "$hand/game" libjinput-osx.jnilib -C "$hand/game" com/sun/jna/darwin/libjnidispatch.jnilib \
  -C "$hand/game" darwin/libdiscord-rpc.dylib
for tool in mts-launcher mod-uploader; do
  jar uf "$app/Contents/Resources/$tool.jar" -C "$hand/mts" libsteam_api.dylib -C "$hand/mts" libsteamworks4j.dylib
done
```

## 11. Check the app

This compares the whole app with the stock app, and prints one line that starts with `OK`:

```bash
./sts check "$app"
```

With the same version of Apple's compiler and SDK, every file is identical to that of `./sts build`: `diff -r "$app" SlayTheSpireArm.app` prints nothing.

Then move `work/by-hand/SlayTheSpireArm.app` out of `work`, test it with `./sts test APP`, and install it as the main README describes. Delete
`work/by-hand` before you start over.
