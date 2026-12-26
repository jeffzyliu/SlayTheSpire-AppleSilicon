#!/usr/bin/env bash
# Print the functions that Java looks up in the x86_64 libraries of the stock app: the content of reference/stock-2.3.4.functions.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
mkdir -p work
for jar in "$game_jar" "${tool_jars[@]}"; do
  unzip -Z1 "$stock/Contents/Resources/$jar" | { grep -E '\.(dylib|jnilib)$' || true; } | LC_ALL=C sort | while IFS= read -r library; do
    unzip -p "$stock/Contents/Resources/$jar" "$library" > work/original.bin
    nm -arch x86_64 work/original.bin > /dev/null 2>&1 || continue # lipo cannot read a library with PowerPC code
    echo "$jar $library"
    native_exports x86_64 work/original.bin | sed "s|^|$jar $library |"
  done
done
