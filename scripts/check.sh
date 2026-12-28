#!/usr/bin/env bash
# Check that an arm64 app is the stock app with exactly the intended files replaced, all of them arm64. See ./sts.
app=$(cd "${1:-$(dirname "$0")/../SlayTheSpireArm.app}" && pwd -P) || exit 1
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
need_stock

# same WHAT EXPECTED ACTUAL
same() { [ "$2" = "$3" ] || { diff <(echo "$2") <(echo "$3") >&2 || true; die "$1 (< expected, > found)"; }; }

arm64_and_signed() {  # FILE NAME
  lipo "$1" -verify_arch arm64 || die "$2 is not arm64"
  codesign -v "$1" || die "$2 has no valid signature, so macOS would not run it"
}

changed=$(cd "$app" && { shasum -a 256 -c "$stock_hashes" 2> /dev/null || true; } | sed -n 's/: FAILED.*//p' | { grep -v /jre/ || true; } | LC_ALL=C sort)
same "wrong set of changed files" "Contents/MacOS/SlayTheSpire
Contents/Resources/$game_jar
$(printf 'Contents/Resources/%s\n' "${tool_jars[@]}" | LC_ALL=C sort)" "$changed"
# in its place, codesign takes the launcher for the signature of the whole app
cp "$app/Contents/MacOS/SlayTheSpire" work/launcher.bin
arm64_and_signed work/launcher.bin "the launcher"
[ -x "$app/Contents/MacOS/SlayTheSpire" ] && [ -x "$app/Contents/Resources/jre/bin/java" ] || die "the launcher or Java is not executable"
diff -r "$JAVA_HOME/jre" "$app/Contents/Resources/jre" > /dev/null || die "the JRE is not the arm64 Zulu JRE"

yours=$(player_items "$app")
foreign=$(cd "$app" && find . -path ./Contents/Resources/jre -prune -o ! -type d -print | sed 's|^\./||' | LC_ALL=C sort |
  LC_ALL=C comm -23 - <(sed 's/^[0-9a-f]* *//' "$stock_hashes" | LC_ALL=C sort))
while IFS= read -r item; do
  [ -z "$item" ] || foreign=$(awk -v start="Contents/Resources/$item" '$0 != start && index($0, start "/") != 1' <<< "$foreign")
done <<< "$yours"
same "files that are not part of the game" "" "$foreign"

check_jar() {  # JAR ENTRY...: exactly these entries differ from the stock jar
  local jar=$1 entry
  shift
  same "wrong set of changed entries in $jar" "$(printf '%s\n' "$@" | LC_ALL=C sort)" \
    "$(LC_ALL=C comm -3 <(jar_entries "$stock/Contents/Resources/$jar") <(jar_entries "$app/Contents/Resources/$jar") | awk '{print $2}' | LC_ALL=C sort -u)"
  for entry in "$@"; do
    unzip -p "$app/Contents/Resources/$jar" "$entry" > work/entry.bin
    arm64_and_signed work/entry.bin "$entry in $jar"
  done
}
check_jar "$game_jar" "${game_libraries[@]}"
for tool_jar in "${tool_jars[@]}"; do check_jar "$tool_jar" "${tool_libraries[@]}"; done
echo "OK: launcher, JRE, ${#game_libraries[@]} libraries in $game_jar and ${#tool_libraries[@]} each in ${tool_jars[*]} are arm64; all else is stock"
[ -z "$yours" ] || echo "Not part of the game, and not checked, in Contents/Resources: $(tr '\n' ' ' <<< "$yours")"
