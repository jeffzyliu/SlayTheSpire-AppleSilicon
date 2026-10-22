#!/bin/sh

mkdir -p bin
DIR=$(pwd)

# Create build-macosx-arm.xml from build-macosx64.xml (only if missing): no "64" in the dylib name, arm64 instead of x86_64, newer min macOS.
make_arm_xml() {
    [ -f build-macosx-arm.xml ] || sed \
        -e 's/64\.dylib/.dylib/g' \
        -e 's/-arch x86_64/-arch arm64/g' \
        -e 's/-mmacosx-version-min=10\.5/-mmacosx-version-min=10.11/g' \
        build-macosx64.xml > build-macosx-arm.xml
}

cd gdx/jni
pwd
make_arm_xml
ant -f build-macosx-arm.xml clean
ant -f build-macosx-arm.xml
cp ../libs/macosx64/*.dylib $DIR/bin
cd $DIR

cd extensions/gdx-freetype/jni
pwd
make_arm_xml
# zconf.h skips the Byte typedef on macOS (TARGET_OS_MAC); comment out the #if/#endif so it is always defined.
sed -i '' -e '218s|^#if|//#if|' -e '220s|^#endif|//#endif|' freetype-2.6.2/src/gzip/zconf.h
ant -f build-macosx-arm.xml clean
ant -f build-macosx-arm.xml
cp ../libs/macosx64/*.dylib $DIR/bin
cd $DIR

cd extensions/gdx-controllers/gdx-controllers-desktop/jni
pwd
make_arm_xml
ant -f build-macosx-arm.xml clean
ant -f build-macosx-arm.xml
cp ../libs/macosx64/*.dylib $DIR/bin
cd $DIR
