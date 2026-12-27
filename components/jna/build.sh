#!/usr/bin/env bash
# libjnidispatch from JNA 4.5.1, with the libffi of JNA 5.14.0 and the native Makefile of JNA 5.8.0. See README.md.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
need_ant
need_autotools
url=https://github.com/java-native-access/jna/archive/refs/tags
fetch_source jna-4.5.1 $url/4.5.1.zip 77ccf60a7baf28065eb323ec1ad9341a3bf19afc09740d9c6dfbf607a9a2b43a
fetch_source jna-5.8.0 $url/5.8.0.zip edc464931ca8d8b775f4d89ff2859c7884ededd60c527425aecd11e5ed0098f1 components/jna/patches/*.patch
fetch_source jna-5.14.0 $url/5.14.0.zip 337711728335f1e0be0dcdb7df40ce89c1ecc3bf889eb228036f816502bd8b97
jna=$src/jna-4.5.1
native=$jna/native
rm -rf "$native/libffi"
mv "$src/jna-5.14.0/native/libffi" "$native/libffi"
cp "$src/jna-5.8.0/native/Makefile" "$native/Makefile"

# the assembler of the current Xcode rejects the .cfi directives in libffi's aarch64 assembly
export gcc_cv_as_cfi_pseudo_op=no
export LIBTOOLIZE=glibtoolize
export MACOSX_DEPLOYMENT_TARGET=11.0 # the Makefile applies its own only when it links
(cd "$jna" && ant -Ddebug=false native)
deliver "$jna/build/native-darwin/libjnidispatch.jnilib" "$game_jar" com/sun/jna/darwin/libjnidispatch.jnilib
