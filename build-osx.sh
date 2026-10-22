#!/usr/bin/env bash
premake5 --file=build-osx-arm64.lua xcode4
xcodebuild -project steamworks4j-arm64.xcodeproj -alltargets clean
xcodebuild -project steamworks4j-arm64.xcodeproj -configuration ReleaseDLL
mv bin/ReleaseDLL/libsteamworks4j-arm64.dylib bin/ReleaseDLL/libsteamworks4j.dylib
