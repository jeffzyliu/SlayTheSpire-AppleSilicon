#!/usr/bin/env bash
# The arm64 JRE of the app: Azul Zulu 8, as downloaded.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
rm -rf "$out/Contents/Resources/jre"
mkdir -p "$out/Contents/Resources"
cp -Rc "$JAVA_HOME/jre" "$out/Contents/Resources/jre"
