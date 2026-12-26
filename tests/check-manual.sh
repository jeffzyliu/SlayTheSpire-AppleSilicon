#!/usr/bin/env bash
# Check that docs/build-by-hand.md uses the same downloads as the build scripts.
# Usage: tests/check-manual.sh          compare the checksums (fast)
#        tests/check-manual.sh --run    also run every command of the document, in a new work/by-hand (minutes), and
#                                       compare the app with SlayTheSpireArm.app from ./sts build: every byte must match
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
diff -r work/by-hand/SlayTheSpireArm.app SlayTheSpireArm.app >&2 || { echo "ERROR: the by-hand app differs from ./sts build" >&2; exit 1; }
echo "OK: the by-hand app is identical to the one of ./sts build"
