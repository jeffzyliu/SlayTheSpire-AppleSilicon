#!/usr/bin/env bash
# Copy the saves and preferences that Slay the Spire keeps inside its .app bundles, plus the
# ModTheSpire settings, to a new timestamped folder. Reads the game folder, never writes to it.
# Usage: scripts/backup-saves.sh [destination, default ~/SlayTheSpire-save-backups]
set -euo pipefail
game="${STS_GAME_DIR:-$HOME/Library/Application Support/Steam/steamapps/common/SlayTheSpire}"
dest="${1:-$HOME/SlayTheSpire-save-backups}/$(date +%Y%m%d-%H%M%S)"
[ -d "$game" ] || { echo "no game folder: $game (set STS_GAME_DIR)" >&2; exit 1; }
[ ! -e "$dest" ] || { echo "$dest already exists" >&2; exit 1; }

copied=0
save() {  # SRC DEST: copy, then compare
  mkdir -p "$(dirname "$2")"
  cp -Rp "$1" "$2"
  diff -r "$1" "$2" > /dev/null || { echo "the copy of $1 differs from its source" >&2; exit 1; }
  copied=$((copied + 1))
}

for app in "$game"/*.app; do
  [ -L "$app" ] && continue
  for item in saves preferences betaPreferences runs runresumer info.displayconfig; do
    src="$app/Contents/Resources/$item"
    if [ -e "$src" ]; then save "$src" "$dest/$(basename "$app")/$item"; fi
  done
done
mts="$HOME/Library/Preferences/ModTheSpire"
if [ -d "$mts" ]; then save "$mts" "$dest/ModTheSpire"; fi

[ "$copied" -gt 0 ] || { echo "found nothing to back up in $game" >&2; exit 1; }
echo "backed up $copied items to $dest"
