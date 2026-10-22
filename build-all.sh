#!/usr/bin/env bash
# build-all.sh: automates every task in AGENTS.md, non-interactively.
#
# Run it from the root of the project (the directory that contains SlayTheSpireArm.app and the
# provided files). It patches SlayTheSpireArm.app in place for arm64, after backing up the x86_64
# originals into ./backup-x64. Every "Verify" step of AGENTS.md is an assertion and the first failure
# stops the script. The app is a duplicate: a failed run may leave it half patched, so restore the
# originals from ./backup-x64 (or use a fresh copy of the app) before running again. If the bundle
# is already patched the script stops before doing anything. Downloads and extracted sources are
# reused between runs.
set -Eeuo pipefail

# ---------------------------------------------------------------------------------------------
# Pinned downloads (every file is checked against its checksum)
# ---------------------------------------------------------------------------------------------
ZULU_URL=https://cdn.azul.com/zulu/bin/zulu8.96.0.205-ca-jdk8.0.504-macosx_aarch64.zip
ZULU_SHA256=4a6351f3ceda1c7705a59d454b6274f57e33091132f6d0a3f8e70ad4f3761545   # Azul metadata API

ANT_URL=https://archive.apache.org/dist/ant/binaries/apache-ant-1.10.18-bin.zip
ANT_SHA512=f86d7b263bc7c6903a91532943f1c8ecccc17dd999851a796617e79795908d7a666cbe999b9ecf06735cc7e830f50dca9f49b37bb5f6f02a0a3803cd22b558b0   # .sha512 published by Apache

MAVEN_URL=https://archive.apache.org/dist/maven/maven-3/3.9.16/binaries/apache-maven-3.9.16-bin.zip
MAVEN_SHA512=ed41650d42485cfc243fad22158caf9cbb5dc408ce7a09ddb94dd42a019de929ca43065bfa450612cf12bf78b5cafa3884b96c090de326ff590448c933454af3   # .sha512 published by Apache

PREMAKE_URL=https://github.com/premake/premake-core/releases/download/v5.0.0-beta7/premake-5.0.0-beta7-macosx.tar.gz
PREMAKE_SHA256=f7a6d4978960aefbc0b2c522f211eedf014e6a2783b04a096c3716213c1bff67   # digest published by GitHub

# shortcut: GitHub tag archives are not guaranteed byte-stable, so these three hashes (computed on first
# download) could change one day with identical contents; on a mismatch, compare the contents, then update the hash.
LIBGDX_URL=https://github.com/libgdx/libgdx/archive/refs/tags/1.9.5.zip
LIBGDX_SHA256=d373dcf84b56cc2d4bfc6d529570efcc2fdeb805af08cee5ddf245f374ef4dba   # computed on first download

SW4J190_URL=https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.9.0.zip
SW4J190_SHA256=96b42fad3806695fa850bb20ba36ecc2643daa7670b0380ae20b52b47df5bc12   # computed on first download

SW4J162_URL=https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.6.2.zip
SW4J162_SHA256=6fed86c4d124ebf94e9f2b2d4a4ea5956cd0bd959bf2b17cf8956133b3253b42   # computed on first download

# Prebuilt arm64 LWJGL 2 natives (unaudited third-party binaries): pinned to one commit.
LWJGL_COMMIT=3ce8d234dc44d68597bf5a4d1e2873613b54fde2
LWJGL_BASE=https://raw.githubusercontent.com/ankleBowl/m1-multimc-hack-1.8/$LWJGL_COMMIT/lwjglnatives
LWJGL_LIB_SHA256=635418fde4ca91fd7b19f381fabf70a0b26bd82cd804143b47dcd7a7d71c3919
LWJGL_OPENAL_SHA256=c6f9fef7c547e46991b03edee34ba56a5cc83659cd88faae7b089d8a78556a29

# JInput 2.0.5 sources (GitHub has no tag for it; Maven Central has the sources jar with the Mac C code)
JINPUT_URL=https://repo1.maven.org/maven2/net/java/jinput/jinput/2.0.5/jinput-2.0.5-sources.jar
JINPUT_SHA256=4683e1a256f1512224157dd55c1422127c3a07985842a47e203361df8bdc1e2d   # computed on first download; SHA-1 82604cfe... matches Maven Central

# JNA 4.5.1 is the version in the game jar. Its libffi is replaced by the one of 5.14.0, its Makefile by the one of 5.8.0.
JNA451_URL=https://github.com/java-native-access/jna/archive/refs/tags/4.5.1.zip
JNA451_SHA256=77ccf60a7baf28065eb323ec1ad9341a3bf19afc09740d9c6dfbf607a9a2b43a   # computed on first download
JNA580_URL=https://github.com/java-native-access/jna/archive/refs/tags/5.8.0.zip
JNA580_SHA256=edc464931ca8d8b775f4d89ff2859c7884ededd60c527425aecd11e5ed0098f1   # computed on first download
JNA5140_URL=https://github.com/java-native-access/jna/archive/refs/tags/5.14.0.zip
JNA5140_SHA256=337711728335f1e0be0dcdb7df40ce89c1ecc3bf889eb228036f816502bd8b97   # computed on first download

# autotools for libffi (macOS has none; Apple's m4 is too old). Built into ./bin/autotools and linked into ./bin.
GNU_MIRROR=https://ftpmirror.gnu.org/gnu
M4_SHA256=63aede5c6d33b6d9b13511cd0be2cac046f2e70fd0a07aa9573a04a82783af96
AUTOCONF_SHA256=ba885c1319578d6c94d46e9b0dceb4014caafe2490e437a0dbca3f270a223f5a
AUTOMAKE_SHA256=f01d58cd6d9d77fbdca9eb4bbd5ead1988228fdb73d6f7a201f5f8d6b118b469
LIBTOOL_SHA256=4f7f217f057ce655ff22559ad221a0fd8ef84ad1fc5fcb6990cecc333aa1635d

# Expected numbers of JNI exports (those of the original x86_64 libraries)
SW4J190_EXPORTS=347
SW4J162_EXPORTS=330
JINPUT_EXPORTS=17
JNA_EXPORTS=70

# ---------------------------------------------------------------------------------------------
# Layout (all relative to the directory the script is run from)
# ---------------------------------------------------------------------------------------------
ROOT=$(pwd)
APP=SlayTheSpireArm.app
RES=$APP/Contents/Resources
GAME_JAR=$RES/desktop-1.0.jar
MTS_JAR=$RES/mts-launcher.jar
DL=downloads
BACKUP=backup-x64
TMP=.build-tmp

log()  { printf '\n==> %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }
die()  { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
trap 'rc=$?; printf "\nERROR: build failed (exit %s) near line %s of build-all.sh\n" "$rc" "$LINENO" >&2' ERR

# run_logged NAME CMD...: run a noisy command with its output in logs/NAME.log; show the tail on failure
run_logged() {
  local name=$1; shift
  mkdir -p logs
  note "$name (log: logs/$name.log)"
  if ! "$@" >"logs/$name.log" 2>&1; then
    printf -- '--- last lines of logs/%s.log\n' "$name" >&2
    tail -n 30 "logs/$name.log" >&2
    die "step '$name' failed"
  fi
}

# fetch URL FILE ALGO EXPECTED: download into ./downloads (once) and verify the checksum every time
fetch() {
  local url=$1 file=$2 algo=$3 want=$4 got
  mkdir -p "$DL"
  if [ ! -f "$DL/$file" ]; then
    note "downloading $file"
    curl -fsSL --retry 3 -o "$DL/$file.part" "$url"
    mv "$DL/$file.part" "$DL/$file"
  fi
  got=$(shasum -a "$algo" "$DL/$file" | cut -d' ' -f1)
  [ "$got" = "$want" ] || die "checksum mismatch for $DL/$file (sha$algo got $got, want $want); delete the file and re-run"
  note "$file: sha$algo ok"
}

# unpack ZIP PARENT NAME: extract ZIP (one top-level folder, NAME) to PARENT/NAME, all or nothing, so an
# interrupted unzip never leaves a half-filled folder that the next run would trust
unpack() {
  local zip=$1 parent=$2 name=$3 work
  [ -d "$parent/$name" ] && return 0
  work="$TMP/unpack/$(basename "$zip")"
  mkdir -p "$work" "$parent"
  unzip -oq "$zip" -d "$work"
  mv "$work/$name" "$parent/$name"
}

# keep_original NAME SRC: save SRC as ./backup-x64/NAME once; an existing backup must equal SRC
keep_original() {
  local name=$1 src=$2
  if [ ! -e "$BACKUP/$name" ]; then
    cp -Rp "$src" "$BACKUP/$name"; note "$name saved"
  else
    diff -rq "$BACKUP/$name" "$src" > /dev/null || die "$src differs from ./$BACKUP/$name (another game version, or an interrupted copy?); move ./$BACKUP aside or use the matching app"
  fi
}

archs()    { lipo -archs "$1"; }
has_arch() { case " $(archs "$1") " in *" $2 "*) return 0;; *) return 1;; esac; }
assert_archs() {  # FILE EXPECTED (exact list, as printed by lipo -archs)
  local got; got=$(archs "$1")
  [ "$got" = "$2" ] || die "$1: architectures '$got', expected '$2'"
}
# entry_archs JAR ENTRY: architectures of a library stored inside a jar
entry_archs() {
  mkdir -p "$TMP"
  unzip -p "$1" "$2" > "$TMP/entry.bin" 2> /dev/null || die "$1 has no entry $2 (or it cannot be read)"
  # lipo prints the archs of the original libjinput-osx.jnilib (ppc, i386, x86_64) but exits 1 on its ppc slice
  lipo -archs "$TMP/entry.bin" 2> /dev/null || true
}
# exports ARCH FILE: sorted JNI export names
exports() { nm -arch "$1" -gU "$2" | awk '{print $3}' | grep _Java_ | LC_ALL=C sort; }
# assert_same_exports ORIG_ARCH ORIG_FILE NEW_FILE EXPECTED_COUNT
assert_same_exports() {
  local count
  diff <(exports "$1" "$2") <(exports arm64 "$3") > /dev/null || die "JNI exports of $3 differ from the original $2"
  count=$(exports arm64 "$3" | wc -l | tr -d ' ')
  [ "$count" = "$4" ] || die "$3: $count JNI exports, expected $4"
  note "$3: arm64, $count JNI exports identical to the original"
}

# ---------------------------------------------------------------------------------------------
# 0. Prerequisites
# ---------------------------------------------------------------------------------------------
check_prereqs() {
  log "Checking prerequisites"
  [ "$(uname -s)" = Darwin ] && [ "$(uname -m)" = arm64 ] || die "this must run on an Apple Silicon Mac"
  local c
  for c in curl unzip tar shasum clang lipo nm file awk diff cmp make perl xcodebuild; do
    command -v "$c" > /dev/null || die "required command not found: $c"
  done
  xcodebuild -version > /dev/null 2>&1 || die "full Xcode is required (xcodebuild failed); install Xcode and accept its license"
  local f
  for f in build-apple-silicon.sh build-osx-arm64.lua build-osx.sh build-jinput-osx.sh build-jna-osx.sh fix-intp.sh launcher.c \
           steamworks_sdk_153a.zip steamworks_sdk_139.zip; do
    [ -f "$f" ] || die "missing provided file: $f (run from the project root)"
  done
  [ -d "$APP" ] || die "missing $APP"
  [ -f "$GAME_JAR" ] && [ -f "$MTS_JAR" ] || die "missing jars inside $RES"
  mkdir -p "$TMP" bin
  note "ok"
}

# ---------------------------------------------------------------------------------------------
# Stop if the bundle is already patched (fully or partly): nothing below may run on it
# ---------------------------------------------------------------------------------------------
refuse_if_patched() {
  local found="" a got
  [ "$(archs "$APP/Contents/MacOS/SlayTheSpire")" = x86_64 ] || found="$found launcher($(archs "$APP/Contents/MacOS/SlayTheSpire"))"
  [[ $(file "$RES/jre/bin/java") == *x86_64* ]] || found="$found jre"
  # a separate assignment, so that a missing entry stops the script (a failure inside a case word would not)
  for a in libgdx.dylib libgdx-freetype.dylib libgdx-controllers-desktop.dylib liblwjgl.dylib openal.dylib libsteamworks4j.dylib \
           libjinput-osx.jnilib com/sun/jna/darwin/libjnidispatch.jnilib; do
    got=$(entry_archs "$GAME_JAR" "$a")
    case " $got " in *" arm64 "*) found="$found desktop-1.0.jar:$a";; esac
  done
  got=$(entry_archs "$MTS_JAR" libsteamworks4j.dylib)
  case " $got " in *" arm64 "*) found="$found mts-launcher.jar:libsteamworks4j.dylib";; esac
  if [ -n "$found" ]; then
    die "$APP is already patched for arm64 (found:$found). Nothing was changed. To build again, restore the originals from ./$BACKUP (or start from a fresh copy of the app)."
  fi
  log "The bundle is the unpatched x86_64 original"
}

# ---------------------------------------------------------------------------------------------
# Task 0. Backups of the originals (never overwritten; the bundle is known to be unpatched here)
# ---------------------------------------------------------------------------------------------
backup_originals() {
  log "Backing up the x86_64 originals into ./$BACKUP"
  mkdir -p "$BACKUP"
  keep_original SlayTheSpire "$APP/Contents/MacOS/SlayTheSpire"
  keep_original desktop-1.0.jar "$GAME_JAR"
  keep_original mts-launcher.jar "$MTS_JAR"
  keep_original jre "$RES/jre"
  note "backups match the app"
}

# ---------------------------------------------------------------------------------------------
# Task 1. Java: Zulu 8 (arm64), replace the bundled JRE
# ---------------------------------------------------------------------------------------------
install_java() {
  log "Java: Zulu 8"
  fetch "$ZULU_URL" zulu8-macosx_aarch64.zip 256 "$ZULU_SHA256"
  if [ ! -x zulu8-jdk/bin/java ]; then
    unzip -oq "$DL/zulu8-macosx_aarch64.zip" -d "$DL/zulu-extract"
    # the JDK is the Contents/Home folder inside the archive's single top-level folder
    mv "$DL"/zulu-extract/zulu8*/Contents/Home zulu8-jdk
    note "installed ./zulu8-jdk"
  fi
  export JAVA_HOME="$ROOT/zulu8-jdk"
  export PATH="$ROOT/bin:$JAVA_HOME/bin:$PATH"
  local jv; jv=$(java -version 2>&1)
  [[ $jv == *Zulu* ]] || die "java on the PATH is not Zulu"
  [ "$(command -v jar)" -ef "$JAVA_HOME/bin/jar" ] || die "jar on the PATH is not the one of the Zulu JDK (a newer jar rewrites module-info.class)"
  note "$(printf '%s\n' "$jv" | sed -n 2p)"

  rm -rf SlayTheSpireArm.app/Contents/Resources/jre
  cp -Rp zulu8-jdk/jre "$RES/jre"
  note "bundled JRE replaced"
  [[ $(file "$RES/jre/bin/java") == *arm64* ]] || die "the bundled JRE is not arm64"
}

# ---------------------------------------------------------------------------------------------
# Task 2. Tools: build tools in ./bin: ant, maven, premake5 beta7, autotools
# ---------------------------------------------------------------------------------------------
install_tools() {
  log "Tools in ./bin: ant, maven, premake5, autotools"
  fetch "$ANT_URL" apache-ant-1.10.18-bin.zip 512 "$ANT_SHA512"
  fetch "$MAVEN_URL" apache-maven-3.9.16-bin.zip 512 "$MAVEN_SHA512"
  fetch "$PREMAKE_URL" premake-5.0.0-beta7-macosx.tar.gz 256 "$PREMAKE_SHA256"

  unpack "$DL/apache-ant-1.10.18-bin.zip" bin apache-ant-1.10.18
  ln -sf apache-ant-1.10.18/bin/ant bin/ant
  unpack "$DL/apache-maven-3.9.16-bin.zip" bin apache-maven-3.9.16
  ln -sf apache-maven-3.9.16/bin/mvn bin/mvn
  mkdir -p "$TMP/premake"
  tar -xzf "$DL/premake-5.0.0-beta7-macosx.tar.gz" -C "$TMP/premake"
  cmp -s "$TMP/premake/premake5" bin/premake5 || { cp "$TMP/premake/premake5" bin/premake5; chmod +x bin/premake5; }

  ant -version | sed 's/^/    /'
  mvn -version 2>&1 | sed -n 1p | sed 's/^/    /'
  premake5 --version | sed 's/^/    /'
  has_arch bin/premake5 arm64 || die "premake5 has no arm64 slice"

  # autotools for libffi (JNA): m4, autoconf, automake, libtool (prefix g) and a makeinfo stub in ./bin/autotools, linked into ./bin
  local f t spec name sha prefix="$ROOT/bin/autotools"
  # (each package is linked into ./bin right after its install, so the next build finds the new m4/autoconf through the PATH)
  link_autotools() { for f in bin/autotools/bin/*; do ln -sf "autotools/bin/$(basename "$f")" "bin/$(basename "$f")"; done; }
  if [ ! -x bin/autotools/bin/autoreconf ] || [ ! -x bin/autotools/bin/glibtoolize ] || [ ! -x bin/autotools/bin/makeinfo ]; then
    for spec in "m4/m4-1.4.19:$M4_SHA256" "autoconf/autoconf-2.72:$AUTOCONF_SHA256" "automake/automake-1.16.5:$AUTOMAKE_SHA256" "libtool/libtool-2.4.7:$LIBTOOL_SHA256"; do
      t=${spec%%:*}; sha=${spec##*:}; name=$(basename "$t")
      fetch "$GNU_MIRROR/$t.tar.xz" "$name.tar.xz" 256 "$sha"
      mkdir -p "$TMP/autotools"
      tar -xJf "$DL/$name.tar.xz" -C "$TMP/autotools"
      # (the later tools need the earlier ones in the PATH; libtool gets the prefix g so it does not hide Apple's libtool)
      local pfx=""; case $name in libtool*) pfx=--program-prefix=g;; esac
      run_logged "autotools-$name" bash -c 'cd "$1/$2" && ./configure --prefix="$3" $4 && make -j4 && make install' _ "$TMP/autotools" "$name" "$prefix" "$pfx"
      link_autotools
    done
    # libffi builds docs with makeinfo; JNA does not use them
    printf '#!/bin/sh\nexit 0\n' > bin/autotools/bin/makeinfo && chmod +x bin/autotools/bin/makeinfo
    link_autotools
  fi
  link_autotools
  autoreconf --version | sed -n 1p | sed 's/^/    /'
  command -v glibtoolize > /dev/null && command -v makeinfo > /dev/null || die "glibtoolize/makeinfo are not in the PATH after linking"
}

# ---------------------------------------------------------------------------------------------
# Task 3, Group A. LibGDX: libgdx.dylib, libgdx-freetype.dylib, libgdx-controllers-desktop.dylib
# ---------------------------------------------------------------------------------------------
build_libgdx() {
  log "LibGDX group"
  local f
  fetch "$LIBGDX_URL" libgdx-1.9.5.zip 256 "$LIBGDX_SHA256"
  unpack "$DL/libgdx-1.9.5.zip" . libgdx-1.9.5
  cp build-apple-silicon.sh libgdx-1.9.5/build-apple-silicon.sh
  run_logged libgdx bash -c 'cd libgdx-1.9.5 && ./build-apple-silicon.sh'
  for f in libgdx.dylib libgdx-freetype.dylib libgdx-controllers-desktop.dylib; do
    assert_archs "libgdx-1.9.5/bin/$f" arm64
  done
  jar uf "$GAME_JAR" -C libgdx-1.9.5/bin libgdx.dylib -C libgdx-1.9.5/bin libgdx-freetype.dylib -C libgdx-1.9.5/bin libgdx-controllers-desktop.dylib
  note "added the three libgdx libraries to the game jar"
}

# ---------------------------------------------------------------------------------------------
# Task 3, Group B. lwjgl: liblwjgl.dylib, openal.dylib (prebuilt, pinned commit, checksummed)
# ---------------------------------------------------------------------------------------------
install_lwjgl() {
  log "lwjgl group (prebuilt natives, commit ${LWJGL_COMMIT:0:10})"
  fetch "$LWJGL_BASE/liblwjgl.dylib" liblwjgl.dylib 256 "$LWJGL_LIB_SHA256"
  fetch "$LWJGL_BASE/libopenal.dylib" openal.dylib 256 "$LWJGL_OPENAL_SHA256"
  assert_archs "$DL/liblwjgl.dylib" arm64
  assert_archs "$DL/openal.dylib" arm64
  jar uf "$GAME_JAR" -C "$DL" liblwjgl.dylib -C "$DL" openal.dylib
  note "added liblwjgl.dylib and openal.dylib to the game jar"
}

# ---------------------------------------------------------------------------------------------
# Task 3, Group C. Steamworks (game): steamworks4j 1.9.0 with the SDK 1.53a headers
# ---------------------------------------------------------------------------------------------
build_steamworks_game() {
  log "Steamworks group: steamworks4j 1.9.0"
  fetch "$SW4J190_URL" steamworks4j-1.9.0.zip 256 "$SW4J190_SHA256"
  unpack steamworks_sdk_153a.zip steamworks-sdk-153a sdk
  unpack "$DL/steamworks4j-1.9.0.zip" . steamworks4j-1.9.0
  mkdir -p steamworks4j-1.9.0/sdk
  [ -d steamworks4j-1.9.0/sdk/public ] || cp -R steamworks-sdk-153a/sdk/public steamworks4j-1.9.0/sdk/public
  [ -d steamworks4j-1.9.0/sdk/redistributable_bin ] || cp -R steamworks-sdk-153a/sdk/redistributable_bin steamworks4j-1.9.0/sdk/redistributable_bin

  run_logged sw4j190-compile bash -c 'cd steamworks4j-1.9.0 && mvn -B -q compile'
  [ -d steamworks4j-1.9.0/java-wrapper/target/classes ] || die "mvn compile produced no java-wrapper/target/classes"
  # (the generator does not touch .cpp files that already exist, so a re-run finds the patch below already applied)
  run_logged sw4j190-generate bash -c 'cd steamworks4j-1.9.0 && mvn -B -q -pl jnigen exec:java -Dexec.mainClass=com.codedisaster.steamworks.jnigen.JNICodeGenerator'
  local native=steamworks4j-1.9.0/java-wrapper/src/main/native n
  n=$(ls "$native"/*.cpp 2> /dev/null | wc -l | tr -d ' ')
  [ "$n" -gt 0 ] || die "the JNI generator wrote no .cpp files"
  note "generated $n .cpp files"

  # dismissFloatingGamepadTextInput is missing in the 1.53a ISteamUtils: return false instead
  local target=$native/com.codedisaster.steamworks.SteamUtilsNative.cpp
  local pat='return SteamUtils()->DismissFloatingGamepadTextInput();'
  # the body of Java_..._dismissFloatingGamepadTextInput contains 'return false;' (the state after the patch)
  patched_body() {
    awk '/Java_com_codedisaster_steamworks_SteamUtilsNative_dismissFloatingGamepadTextInput\(/ {f=1} f && /return false;/ {ok=1} f && /^}/ {f=0} END {exit !ok}' "$target"
  }
  n=$(grep -cF "$pat" "$target" || true)
  if [ "$n" = 1 ]; then
    sed -i '' 's|return SteamUtils()->DismissFloatingGamepadTextInput();|return false;|' "$target"
    note "patched DismissFloatingGamepadTextInput"
  elif [ "$n" = 0 ] && patched_body; then
    note "DismissFloatingGamepadTextInput already patched"
  else
    die "expected exactly one '$pat' in $target (or the already patched body), found $n"
  fi
  [ "$(grep -cF "$pat" "$target" || true)" = 0 ] && patched_body || die "the DismissFloatingGamepadTextInput patch is not in place"

  cp build-osx-arm64.lua build-osx.sh steamworks4j-1.9.0/build-natives/
  run_logged sw4j190-build bash -c 'cd steamworks4j-1.9.0/build-natives && ./build-osx.sh'
  local out=steamworks4j-1.9.0/build-natives/bin/ReleaseDLL/libsteamworks4j.dylib
  [ -f "$out" ] || die "the build produced no $out"
  assert_archs "$out" arm64
  unzip -p "$BACKUP/desktop-1.0.jar" libsteamworks4j.dylib > "$TMP/orig-sw4j190.dylib"
  assert_same_exports x86_64 "$TMP/orig-sw4j190.dylib" "$out" "$SW4J190_EXPORTS"
  jar uf "$GAME_JAR" -C steamworks4j-1.9.0/build-natives/bin/ReleaseDLL libsteamworks4j.dylib
  note "added libsteamworks4j.dylib to the game jar"
}

# ---------------------------------------------------------------------------------------------
# Task 3, Group D. JInput: libjinput-osx.jnilib from the JInput 2.0.5 sources
# ---------------------------------------------------------------------------------------------
build_jinput() {
  log "JInput 2.0.5"
  fetch "$JINPUT_URL" jinput-2.0.5-sources.jar 256 "$JINPUT_SHA256"
  if [ ! -d jinput-2.0.5 ]; then  # the sources jar has no top-level folder
    rm -rf .build-tmp/jinput-2.0.5
    unzip -oq "$DL/jinput-2.0.5-sources.jar" -d "$TMP/jinput-2.0.5"
    mv "$TMP/jinput-2.0.5" jinput-2.0.5
  fi
  [ -f jinput-2.0.5/plugins/OSX/src/native/macosxutil.c ] && [ -f jinput-2.0.5/plugins/common/src/native/util.c ] || die "the JInput sources lack the Mac C files"
  run_logged jinput ./build-jinput-osx.sh
  local out=jinput-2.0.5/build/libjinput-osx.jnilib
  [ -f "$out" ] || die "the build produced no $out"
  assert_archs "$out" arm64
  unzip -p "$BACKUP/desktop-1.0.jar" libjinput-osx.jnilib > "$TMP/orig-jinput.jnilib"
  assert_same_exports x86_64 "$TMP/orig-jinput.jnilib" "$out" "$JINPUT_EXPORTS"
  jar uf "$GAME_JAR" -C jinput-2.0.5/build libjinput-osx.jnilib
  note "added libjinput-osx.jnilib to the game jar"
}

# ---------------------------------------------------------------------------------------------
# Task 3, Group E. JNA: com/sun/jna/darwin/libjnidispatch.jnilib from the JNA 4.5.1 sources
# ---------------------------------------------------------------------------------------------
build_jna() {
  log "JNA 4.5.1"
  fetch "$JNA451_URL" jna-4.5.1.zip 256 "$JNA451_SHA256"
  fetch "$JNA580_URL" jna-5.8.0.zip 256 "$JNA580_SHA256"
  fetch "$JNA5140_URL" jna-5.14.0.zip 256 "$JNA5140_SHA256"
  unpack "$DL/jna-4.5.1.zip" . jna-4.5.1
  unpack "$DL/jna-5.8.0.zip" . jna-5.8.0
  unpack "$DL/jna-5.14.0.zip" . jna-5.14.0
  run_logged jna ./build-jna-osx.sh
  local out=jna-4.5.1/build/jar-stage/com/sun/jna/darwin/libjnidispatch.jnilib
  [ -f "$out" ] || die "the build produced no $out"
  assert_archs "$out" arm64
  unzip -p "$BACKUP/desktop-1.0.jar" com/sun/jna/darwin/libjnidispatch.jnilib > "$TMP/orig-jna.jnilib"
  assert_same_exports x86_64 "$TMP/orig-jna.jnilib" "$out" "$JNA_EXPORTS"
  jar uf "$GAME_JAR" -C jna-4.5.1/build/jar-stage com/sun/jna/darwin/libjnidispatch.jnilib
  note "added com/sun/jna/darwin/libjnidispatch.jnilib to the game jar"
}

# ---------------------------------------------------------------------------------------------
# Task 4. Game jar checks
# ---------------------------------------------------------------------------------------------
check_game_jar() {
  log "Checking the game jar"
  local f changed want
  [[ $(unzip -p "$GAME_JAR" META-INF/MANIFEST.MF) == *Main-Class:* ]] || die "the game jar manifest has no Main-Class"
  jar_crcs() { unzip -v "$1" | awk 'NR>3 && NF>=8 {print $7, $8}' | LC_ALL=C sort; }
  changed=$({ diff <(jar_crcs "$BACKUP/desktop-1.0.jar") <(jar_crcs "$GAME_JAR") || true; } | grep '^>' | awk '{print $3}' | LC_ALL=C sort | tr '\n' ' ')
  diff <(unzip -Z1 "$BACKUP/desktop-1.0.jar" | LC_ALL=C sort) <(unzip -Z1 "$GAME_JAR" | LC_ALL=C sort) > /dev/null || die "the game jar has other or missing entries compared with the original"
  want='com/sun/jna/darwin/libjnidispatch.jnilib libgdx-controllers-desktop.dylib libgdx-freetype.dylib libgdx.dylib libjinput-osx.jnilib liblwjgl.dylib libsteamworks4j.dylib openal.dylib '
  [ "$changed" = "$want" ] || die "the game jar differs from the original in: $changed (expected: $want)"
  for f in libgdx.dylib libgdx-freetype.dylib libgdx-controllers-desktop.dylib liblwjgl.dylib openal.dylib libsteamworks4j.dylib libjinput-osx.jnilib com/sun/jna/darwin/libjnidispatch.jnilib; do
    [ "$(entry_archs "$GAME_JAR" "$f")" = arm64 ] || die "$f in the game jar is not arm64"
  done
  for f in libgdx64.dylib libgdx-freetype64.dylib libgdx-controllers-desktop64.dylib; do
    [ "$(entry_archs "$GAME_JAR" "$f")" = x86_64 ] || die "$f in the game jar should still be x86_64"
  done
  note "Main-Class present, only the eight libraries changed, all arm64 (the three 64 libraries untouched)"
}

# ---------------------------------------------------------------------------------------------
# Task 5. Native launcher
# ---------------------------------------------------------------------------------------------
build_launcher() {
  log "Native launcher"
  clang -Wall -O2 -arch arm64 -mmacosx-version-min=11.0 launcher.c -o SlayTheSpire
  assert_archs SlayTheSpire arm64
  cp SlayTheSpire "$APP/Contents/MacOS/SlayTheSpire"
  assert_archs "$APP/Contents/MacOS/SlayTheSpire" arm64
  note "installed the arm64 launcher"
}

# ---------------------------------------------------------------------------------------------
# Task 6. ModTheSpire launcher: steamworks4j 1.6.2 with the SDK 1.39 headers
# ---------------------------------------------------------------------------------------------
build_mts_launcher() {
  log "ModTheSpire launcher: steamworks4j 1.6.2"
  fetch "$SW4J162_URL" steamworks4j-1.6.2.zip 256 "$SW4J162_SHA256"
  unpack steamworks_sdk_139.zip steamworks-sdk-139 sdk
  unpack "$DL/steamworks4j-1.6.2.zip" . steamworks4j-1.6.2
  mkdir -p steamworks4j-1.6.2/sdk/redistributable_bin/osx
  [ -d steamworks4j-1.6.2/sdk/public ] || cp -R steamworks-sdk-139/sdk/public steamworks4j-1.6.2/sdk/public
  cp steamworks-sdk-153a/sdk/redistributable_bin/osx/libsteam_api.dylib steamworks4j-1.6.2/sdk/redistributable_bin/osx/libsteam_api.dylib
  has_arch steamworks4j-1.6.2/sdk/redistributable_bin/osx/libsteam_api.dylib arm64 || die "the 1.53a libsteam_api.dylib has no arm64 slice"

  run_logged sw4j162-compile bash -c 'cd steamworks4j-1.6.2 && mvn -B -q compile'
  run_logged sw4j162-classpath bash -c 'cd steamworks4j-1.6.2 && mvn -B -q -pl jnigen dependency:build-classpath -Dmdep.outputFile=$PWD/jnigen.cp'
  run_logged sw4j162-generate bash -c 'cd steamworks4j-1.6.2/java-wrapper && java -cp "$(cat ../jnigen.cp):../jnigen/target/classes" com.codedisaster.steamworks.jnigen.JNICodeGenerator'
  run_logged sw4j162-fix-intp ./fix-intp.sh steamworks4j-1.6.2/java-wrapper/src/main/native
  cat logs/sw4j162-fix-intp.log | sed 's/^/    /'

  cp build-osx-arm64.lua build-osx.sh steamworks4j-1.6.2/build-natives/
  run_logged sw4j162-build bash -c 'cd steamworks4j-1.6.2/build-natives && ./build-osx.sh'
  local out=steamworks4j-1.6.2/build-natives/bin/ReleaseDLL/libsteamworks4j.dylib
  [ -f "$out" ] || die "the build produced no $out"
  assert_archs "$out" arm64
  unzip -p "$BACKUP/mts-launcher.jar" libsteamworks4j.dylib > "$TMP/orig-sw4j162.dylib"
  assert_same_exports x86_64 "$TMP/orig-sw4j162.dylib" "$out" "$SW4J162_EXPORTS"

  jar uf "$MTS_JAR" -C steamworks4j-1.6.2/build-natives/bin/ReleaseDLL libsteamworks4j.dylib -C steamworks-sdk-153a/sdk/redistributable_bin/osx libsteam_api.dylib
  [ "$(entry_archs "$MTS_JAR" libsteamworks4j.dylib)" = arm64 ] || die "libsteamworks4j.dylib in mts-launcher.jar is not arm64"
  local sa; sa=$(entry_archs "$MTS_JAR" libsteam_api.dylib)
  case " $sa " in *" arm64 "*) ;; *) die "libsteam_api.dylib in mts-launcher.jar has no arm64 slice";; esac
  note "mts-launcher.jar now contains the arm64 libsteamworks4j.dylib and the arm64-capable libsteam_api.dylib"
}

main() {
  check_prereqs
  refuse_if_patched
  backup_originals
  install_java
  install_tools
  build_libgdx
  install_lwjgl
  build_steamworks_game
  build_jinput
  build_jna
  check_game_jar
  build_launcher
  build_mts_launcher
  log "Done: $APP is patched for arm64 (originals are in ./$BACKUP)"
}

# (sourcing the file, as test-build-all.sh does, only defines the functions)
if [ "${BASH_SOURCE[0]}" = "$0" ]; then main "$@"; fi
