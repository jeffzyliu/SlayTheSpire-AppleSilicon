#!/usr/bin/env bash
# Compare the game states of a run with a reference trace, ignoring frame numbers (they can drift by a
# frame or two with audio timing; the states may not).
# Usage: tests/compare-runs.sh REFERENCE.jsonl RUN.jsonl
#        tests/compare-runs.sh --strip RUN.jsonl    print the trace in the form of the stored references
set -euo pipefail
[ $# = 2 ] || { sed -n '2,5p' "$0" >&2; exit 2; }
strip() { sed -E 's/^\{"frame":[0-9]+,/{/' "$1"; }
if [ "$1" = --strip ]; then strip "$2"; exit; fi
[ -s "$1" ] && [ -s "$2" ] || { echo "missing or empty trace" >&2; exit 2; }
if diff <(strip "$1") <(strip "$2") > /dev/null; then
  echo "identical: $(wc -l < "$2" | tr -d ' ') game states"
else
  echo "DIFFERENT; first differences (< reference, > run):" >&2
  { diff <(strip "$1") <(strip "$2") || true; } | head -6 | cut -c1-600 >&2
  exit 1
fi
