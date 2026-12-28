#!/usr/bin/env bash
# openal from OpenAL Soft 1.25.2.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_cmake
fetch_source openal-soft-1.25.2 https://github.com/kcat/openal-soft/archive/refs/tags/1.25.2.zip \
  47e22c066dffa2f65a1747272978344db845dcef9c7ee118449ec560a44adc8f components/openal/patches/*.patch
openal=$src/openal-soft-1.25.2
cmake -S "$openal" -B "$openal/build" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0 \
  -DCMAKE_C_FLAGS="-ffile-prefix-map=$openal/=" -DCMAKE_CXX_FLAGS="-ffile-prefix-map=$openal/=" -DCMAKE_SHARED_LINKER_FLAGS=-Wl,-S \
  -DCMAKE_BUILD_WITH_INSTALL_NAME_DIR=ON -DCMAKE_INSTALL_NAME_DIR=@rpath \
  -DALSOFT_REQUIRE_COREAUDIO=ON -DALSOFT_BACKEND_PIPEWIRE=OFF -DALSOFT_BACKEND_PULSEAUDIO=OFF -DALSOFT_BACKEND_JACK=OFF \
  -DALSOFT_BACKEND_PORTAUDIO=OFF -DALSOFT_RTKIT=OFF -DALSOFT_EMBED_HRTF_DATA=OFF \
  -DALSOFT_UTILS=OFF -DALSOFT_EXAMPLES=OFF -DALSOFT_TESTS=OFF -DALSOFT_INSTALL=OFF
cmake --build "$openal/build" -j 8
deliver "$openal/build/libopenal.dylib" "$game_jar" openal.dylib
