#!/usr/bin/env bash
# Build libjnidispatch.jnilib (arm64) for JNA 4.5.1. Run from the root.
# JNA 4.5.1 has a libffi without arm64 macOS support, so its libffi is replaced with libffi 3.4.4 (from
# JNA 5.14.0) and its native Makefile with the one of JNA 5.8.0 (the first with an arm64 macOS section).
set -euo pipefail
: "${JAVA_HOME:?set JAVA_HOME to ./zulu8-jdk}"
for d in jna-4.5.1 jna-5.8.0 jna-5.14.0; do [ -d "$d" ] || { echo "missing ./$d" >&2; exit 1; }; done
for c in autoreconf glibtoolize makeinfo; do command -v "$c" > /dev/null || { echo "$c not found: link the autotools into ./bin and put ./bin in the PATH" >&2; exit 1; }; done
N=jna-4.5.1/native

[ -d $N/libffi-orig ] || mv $N/libffi $N/libffi-orig
rm -rf jna-4.5.1/native/libffi
cp -R jna-5.14.0/native/libffi $N/libffi
[ -f $N/Makefile.orig ] || cp $N/Makefile $N/Makefile.orig
# the deployment target 10.3 of the Makefile is invalid for arm64
sed 's/^MACOSX_DEPLOYMENT_TARGET=10\.3/MACOSX_DEPLOYMENT_TARGET=11.0/' jna-5.8.0/native/Makefile > $N/Makefile

# libffi needs autoreconf (the autotools are linked into ./bin). The assembler of the current Xcode rejects the .cfi
# directives of libffi's aarch64 assembly, so the configure check for them is forced off.
export LIBTOOLIZE=glibtoolize
export gcc_cv_as_cfi_pseudo_op=no
rm -rf jna-4.5.1/build/native-darwin
# shortcut: `ant native` also compiles the JNA test library, which fails with the current Xcode and is not
# needed; the exit status is ignored and the dispatch library is checked below. Upgrade: skip testlib.
(cd jna-4.5.1 && ant -Ddebug=false native) || echo "ant native failed (expected for testlib), checking the output"
[ -f jna-4.5.1/build/native-darwin/libjnidispatch.jnilib ] || { echo "no libjnidispatch.jnilib was built" >&2; exit 1; }
mkdir -p jna-4.5.1/build/jar-stage/com/sun/jna/darwin
cp jna-4.5.1/build/native-darwin/libjnidispatch.jnilib jna-4.5.1/build/jar-stage/com/sun/jna/darwin/libjnidispatch.jnilib
