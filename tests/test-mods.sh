#!/usr/bin/env bash
# Play a scripted game with mods in an arm64 app and in the stock app, and compare the game states and the errors in the log.
# Usage: tests/test-mods.sh [APP]            with BaseMod and StSLib
#        tests/test-mods.sh --list [APP]     with the default mod list of ModTheSpire on this Mac
# The mods come from the Steam Workshop folder, or from the folder mods of the installed game. They are copied; nothing there changes.
# Items of the Workshop may bring a ModTheSpire of their own: the official one comes first.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
jars=(BaseMod.jar StSLib.jar) label=mods
if [ "${1:-}" = --list ]; then
  shift
  label=mod-list lists="$HOME/Library/Preferences/ModTheSpire/mod_lists.json" jars=()
  list=$(plutil -extract defaultList raw -o - "$lists")
  while IFS= read -r jar; do jars+=("$jar"); done < <(plutil -extract "lists.$list" json -o - "$lists" | plutil -convert xml1 -o - - | sed -n 's|.*<string>\(.*\)</string>.*|\1|p')
  [ ${#jars[@]} -gt 0 ] || die "the mod list $list is empty"
fi
app=${1:-SlayTheSpireArm.app}
steam="$HOME/Library/Application Support/Steam/steamapps"
workshop=$steam/workshop/content/646570

mods=$root/work/runs/$label
rm -rf "$mods"
mkdir -p "$mods/mods"
take() {  # NAME.jar DIR
  local found
  # find reports a folder that is not there, such as mods, as an error
  found=$({ find "$workshop/1605060445" "$workshop" "$steam/common/SlayTheSpire/SlayTheSpire.app/Contents/Resources/mods" -name "$1" 2> /dev/null || true; } | sed -n 1p)
  [ -n "$found" ] || die "$1 is not in the Steam Workshop folder: subscribe to it"
  echo "$1: from ${found#"$steam/"}"
  cp "$found" "$2/"
}
take ModTheSpire.jar "$mods"
for jar in "${jars[@]}"; do take "$jar" "$mods/mods"; done

errors() {  # LABEL: the errors in the log, without times and paths of the run
  # a game that ends may interrupt its logger; that is chance
  { grep -E 'Exception|Error|ERROR' "work/runs/$1/game.log" || true; } | { grep -v 'Interrupted attempt to acquire write lock' || true; } | sed -E -e 's/^[0-9:.]+ //' -e "s|work/runs/$1/|RUN/|g" | LC_ALL=C sort -u
}
for seed in ARM64 SPIRE; do
  STS_MODS=$mods tests/run-game.sh "$stock" "$label-$seed-stock" "$seed" 2
  STS_MODS=$mods tests/run-game.sh "$app" "$label-$seed" "$seed" 2
  tests/compare-runs.sh "work/runs/$label-$seed-stock/out/trace.jsonl" "work/runs/$label-$seed/out/trace.jsonl"
  new_errors=$(LC_ALL=C comm -13 <(errors "$label-$seed-stock") <(errors "$label-$seed"))
  [ -z "$new_errors" ] || die "errors that the stock app does not have: $new_errors"
done
echo "OK: with ${#jars[@]} mods, the game plays like the stock app"
