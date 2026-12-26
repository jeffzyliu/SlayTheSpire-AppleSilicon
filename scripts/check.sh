#!/usr/bin/env bash
# Check that an arm64 app is the stock app with exactly the intended files replaced, all of them arm64. See ./sts.
app=$(cd "${1:-$(dirname "$0")/../SlayTheSpireArm.app}" && pwd -P) || exit 1
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java

# same WHAT EXPECTED ACTUAL
same() { [ "$2" = "$3" ] || { diff <(echo "$2") <(echo "$3") >&2 || true; die "$1 (< expected, > found)"; }; }

changed=$(cd "$app" && { shasum -a 256 -c "$stock_hashes" 2> /dev/null || true; } | sed -n 's/: FAILED.*//p' | { grep -v /jre/ || true; } | LC_ALL=C sort)
same "wrong set of changed files" "Contents/MacOS/SlayTheSpire
Contents/Resources/$game_jar
Contents/Resources/$mts_jar" "$changed"
lipo "$app/Contents/MacOS/SlayTheSpire" -verify_arch arm64 || die "the launcher is not arm64"
diff -r "$JAVA_HOME/jre" "$app/Contents/Resources/jre" > /dev/null || die "the JRE is not the arm64 Zulu JRE"

crcs() { unzip -v "$1" | awk 'NR > 3 && NF >= 8 {print $7, $8}' | LC_ALL=C sort; }
check_jar() {  # JAR ENTRY...: exactly these entries differ from the stock jar
  local jar=$1 entry
  shift
  same "wrong set of changed entries in $jar" "$(printf '%s\n' "$@" | LC_ALL=C sort)" \
    "$(LC_ALL=C comm -3 <(crcs "$stock/Contents/Resources/$jar") <(crcs "$app/Contents/Resources/$jar") | awk '{print $2}' | LC_ALL=C sort -u)"
  for entry in "$@"; do
    unzip -p "$app/Contents/Resources/$jar" "$entry" > work/entry.bin
    lipo work/entry.bin -verify_arch arm64 || die "$entry in $jar is not arm64"
  done
}
check_jar "$game_jar" "${game_libraries[@]}"
check_jar "$mts_jar" "${mts_libraries[@]}"
echo "OK: launcher, JRE, ${#game_libraries[@]} libraries in $game_jar and ${#mts_libraries[@]} in $mts_jar are arm64; all else is stock"
