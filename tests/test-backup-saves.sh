#!/usr/bin/env bash
# Try ./sts backup-saves in a made-up Steam folder and home folder. It needs no game.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
run=$root/work/runs/backup-saves
rm -rf "$run"
export HOME=$run/home STS_GAME_DIR="$run/Steam folder/SlayTheSpire"
app=$STS_GAME_DIR/SlayTheSpire.app res=Contents/Resources

setup() {
  rm -rf "$run"
  mkdir -p "$app/$res"/{saves,preferences,runs/IRONCLAD} "$HOME/Library/Preferences/ModTheSpire"
  echo save > "$app/$res/saves/IRONCLAD.autosave"
  echo player > "$app/$res/preferences/STSPlayer"
  echo run > "$app/$res/runs/IRONCLAD/1.run"
  echo 1920 > "$app/$res/info.displayconfig"
  echo list > "$HOME/Library/Preferences/ModTheSpire/mod_lists.json"
}
backup() { rm -rf "$run/backup"; "$root/sts" backup-saves "$run/backup" > "$run/log" 2>&1; }
works() { backup || { cat "$run/log" >&2; die "$1: the backup failed"; }; }
refuses() {  # MESSAGE
  if backup; then die "it worked, but should fail with '$1'"; fi
  grep -qF -- "$1" "$run/log" || { cat "$run/log" >&2; die "expected '$1'"; }
}
# the save itself, not a link that ends with the original
holds_save() {  # WHAT APP
  rm -rf "$STS_GAME_DIR" "$run/elsewhere"
  [ "$(cat "$run"/backup/*/"$2/saves/IRONCLAD.autosave" 2> /dev/null)" = save ] || die "$1: the save is not in the backup"
}

setup
works "a normal app"
for file in SlayTheSpire.app/preferences/STSPlayer SlayTheSpire.app/runs/IRONCLAD/1.run SlayTheSpire.app/info.displayconfig ModTheSpire/mod_lists.json; do
  [ -s "$(echo "$run"/backup/*)/$file" ] || die "$file is not in the backup"
done
holds_save "a normal app" SlayTheSpire.app

setup
mv "$app" "$run/elsewhere"
ln -s "$run/elsewhere" "$app"
works "a linked app"
holds_save "a linked app" SlayTheSpire.app

setup
mv "$app/$res/saves" "$run/elsewhere"
ln -s "$run/elsewhere" "$app/$res/saves"
works "linked saves"
holds_save "linked saves" SlayTheSpire.app

setup
mv "$app" "$STS_GAME_DIR/SlayTheSpire-old-20260101-000000.app"
works "an old app"
holds_save "an old app" SlayTheSpire-old-20260101-000000.app

setup
rm -r "$app/$res/saves"
ln -s "$run/nowhere" "$app/$res/saves"
refuses "is not complete"

setup
rm -r "$app/$res"/{saves,preferences}
refuses "found no saves"

setup
find "$app/$res"/{saves,preferences} -type f -delete # as in the app of ./sts build
refuses "found no saves"

setup
mv "$app" "$STS_GAME_DIR/SlayTheSpire-old-20260101-000000.app"
ln -s "$run/not mounted" "$app"
refuses "cannot read SlayTheSpire.app"
holds_save "an old app beside a dead link" SlayTheSpire-old-20260101-000000.app

setup
mkdir "$run/bin"
# shellcheck disable=SC2016 # the script expands them
printf '%s\n' '#!/bin/bash' '/bin/cp "$@" && [ ! -d "${@: -1}" ] || echo x > "${@: -1}/extra"' > "$run/bin/cp"
chmod +x "$run/bin/cp"
PATH=$run/bin:$PATH refuses "differs from its source"

rm -rf "$STS_GAME_DIR"
refuses "set STS_GAME_DIR"
rm -rf "$run"
echo "OK: backup-saves"
