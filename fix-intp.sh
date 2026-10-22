#!/usr/bin/env bash
# fix-intp.sh: replace the 32-bit (intp) pointer casts in the generated steamworks4j 1.6.2 C++.
# Usage: ./fix-intp.sh [native dir, default java-wrapper/src/main/native]
set -euo pipefail
dir="${1:-java-wrapper/src/main/native}"
n=$({ LC_ALL=C grep -l '(intp)' "$dir"/*.cpp || true; } | wc -l | tr -d ' ')
# BSD sed on macOS; LC_ALL=C because the generated sources are not all valid UTF-8
LC_ALL=C sed -i '' 's/(intp)/(jlong)(intptr_t)/g' "$dir"/*.cpp
if LC_ALL=C grep -q '(intp)' "$dir"/*.cpp; then echo "(intp) casts still present" >&2; exit 1; fi
echo "fixed (intp) casts in $n file(s)"
