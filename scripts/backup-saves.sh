#!/usr/bin/env bash
# Copy the saves and preferences that Slay the Spire keeps inside its .app bundles, plus the ModTheSpire settings, to a new
# timestamped folder. Links are followed, so that the backup holds the files themselves. Reads the game folder, never writes to it.
# Usage: scripts/backup-saves.sh [destination, default ~/SlayTheSpire-save-backups]
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
need_game_folder
dest="${1:-$HOME/SlayTheSpire-save-backups}/$(date +%Y%m%d-%H%M%S)"
[ ! -e "$dest" ] || die "$dest already exists"

save() {  # SRC DEST: copy, then compare
  mkdir -p "$(dirname "$2")"
  cp -RpL "$1" "$2" || die "cannot copy all of $1 (a link in it may lead nowhere). The backup in $dest is not complete."
  diff -r "$1" "$2" > /dev/null || die "the copy of $1 differs from its source"
}

with_saves=0 unreadable=()
for app in "$game_folder"/*.app; do
  [ -e "$app" ] || [ -L "$app" ] || continue
  [ -d "$app/Contents/Resources" ] || { unreadable+=("$(basename "$app")"); continue; }
  copied=()
  for item in saves preferences betaPreferences runs runresumer info.displayconfig hidpi; do
    from=$app/Contents/Resources/$item
    if [ -e "$from" ] || [ -L "$from" ]; then
      save "$from" "$dest/$(basename "$app")/$item"
      copied+=("$item")
    fi
  done
  [ ${#copied[@]} = 0 ] || echo "$(basename "$app"): ${copied[*]}"
  [ -z "$(find "$dest/$(basename "$app")"/{saves,preferences} -type f ! -name .DS_Store -print -quit 2> /dev/null)" ] || with_saves=$((with_saves + 1))
done
[ ${#unreadable[@]} = 0 ] || die "cannot read ${unreadable[*]} in $game_folder (a link may lead nowhere). The backup in $dest does not hold its saves."
[ "$with_saves" -gt 0 ] || die "found no saves and no preferences in the apps in $game_folder"

mts="$HOME/Library/Preferences/ModTheSpire"
if [ -d "$mts" ]; then
  save "$mts" "$dest/ModTheSpire"
  echo "settings of ModTheSpire"
fi
echo "Backed up to $dest"
