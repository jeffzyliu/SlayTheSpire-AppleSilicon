#!/usr/bin/env bash
# Make the clean copy of the stock app that ./sts build starts from, out of one that someone played and looked into. The original must
# stay as it is, also when it is a link. Needs the stock app.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
run=$root/work/runs/clone-stock
discard "$run"
mkdir -p "$run"
played=$run/played.app copy=$run/copy.app res=Contents/Resources
state() { (cd "$1" && { find . -type f -exec shasum {} +; find . -exec stat -f '%N %Sf %Sp %Y' {} +; } | LC_ALL=C sort | shasum); }

clone_stock "$played"
echo save > "$played/$res/saves/IRONCLAD.autosave"
mkdir -p "$played/$res/mods" "$played/$res/runs/IRONCLAD" "$run/elsewhere"
echo mod > "$played/$res/mods/A mod.jar"
echo run > "$played/$res/runs/IRONCLAD/1.run"
echo run > "$run/elsewhere/1.run"
ln -s "$run/elsewhere" "$played/$res/runs/linked"
touch "$played/Contents/.DS_Store" "$played/Contents/MacOS/extra" "$played/$res/jre/extra"
echo 1920 > "$played/$res/info.displayconfig"
chflags uchg "$played/$res/info.displayconfig"
chmod 555 "$played/$res/mods"
before=$(state "$played")

ln -s "$played" "$run/link.app"
for stock in "$played" "$run/link.app"; do
  cp -Rcp "$played" "$copy" # left over from a build that was cut off
  clone_stock "$copy"
  [ ! -L "$copy" ] || die "the copy of a link is a link, so a build would change the original"
  [ -z "$(foreign_files "$copy")" ] || die "the copy holds: $(foreign_files "$copy")"
  [ -d "$copy/$res/saves" ] || die "the empty folder for saves is missing"
  (stock=$copy; need_stock)
  echo x > "$copy/Contents/MacOS/SlayTheSpire"
  [ "$(state "$played")" = "$before" ] || die "the original changed"
  discard "$copy"
done
[ -s "$run/elsewhere/1.run" ] || die "a file outside the app is gone"

discard "$run"
echo "OK: the copy of the stock app is clean, and the original is as it was"
