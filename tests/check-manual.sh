#!/usr/bin/env bash
# Check that docs/build-by-hand.md uses the same downloads as the build scripts.
# Usage: tests/check-manual.sh          compare the checksums (fast)
#        tests/check-manual.sh --run    also run every command of the document, in a new work/by-hand (minutes)
set -euo pipefail
cd "$(dirname "$0")/.."
manual=docs/build-by-hand.md
checksums() { grep -ohE '\b([0-9a-f]{128}|[0-9a-f]{64})\b' "$@" | sort -u; }
diff <(checksums scripts/tools.sh components/*/build.sh) <(checksums "$manual") >&2 ||
  { echo "ERROR: $manual (>) and the scripts (<) pin different files" >&2; exit 1; }
echo "$manual pins the same $(checksums "$manual" | wc -l | tr -d ' ') files as the scripts"
[ "${1:-}" = --run ] || exit 0
rm -rf work/by-hand
mkdir -p work/by-hand
{ echo 'set -euo pipefail'; awk '/^```bash$/ {on = 1; next} /^```$/ {on = 0} on' "$manual"; } > work/by-hand/commands.sh
bash work/by-hand/commands.sh
