#!/usr/bin/env bash
# Build every component and assemble the arm64 app from a copy of the stock app. See ./sts.
[ $# = 0 ] || [ -z "$1" ] || { STOCK_APP=$(cd "$1" && pwd -P) || exit 1; export STOCK_APP; }
new=${2:-SlayTheSpireArm.app}
case $new in /*) ;; *) new=$PWD/$new;; esac
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh

[ "$(uname -sm)" = "Darwin arm64" ] || die "this needs a Mac with Apple Silicon"
[[ $root != *' '* ]] || die "the path of this project must not contain a space: $root"
{ xcode-select -p && clang --version; } > /dev/null 2>&1 ||
  die "this needs the compiler from Apple. Run: xcode-select --install (if you have Xcode, open it once to accept its licence)"
for zip in steamworks_sdk_139.zip steamworks_sdk_153a.zip; do
  [ -f "$zip" ] || die "missing ./$zip: download it from https://partner.steamgames.com/downloads/list"
done
[ ! -e "$new" ] || die "$new already exists. Move it away first; if you played it, your saves are inside."
echo "Stock app: $stock"
need_stock

# clone_stock TARGET: without what a player left in it
clone_stock() {
  rm -rf "$1"
  cp -Rc "$stock" "$1"
  while IFS= read -r item; do
    if [ -d "$1/Contents/Resources/$item" ] && [ ! -L "$1/Contents/Resources/$item" ]; then
      find "$1/Contents/Resources/$item" -mindepth 1 -delete
    else
      rm "$1/Contents/Resources/$item"
    fi
  done < <(player_items "$1")
}

if [ ! -e "$kept_stock" ]; then
  clone_stock work/stock.app
  mv work/stock.app "$kept_stock"
  echo "Kept a copy of it as $kept_stock, for later builds and checks, and to go back to: ./sts restore SlayTheSpire-stock.app"
fi

rm -rf "$out"
mkdir -p work/logs
for component in java launcher libgdx lwjgl openal steamworks4j jinput jna discord; do
  echo "Building $component"
  "components/$component/build.sh" > "work/logs/$component.log" 2>&1 ||
    { tail -30 "work/logs/$component.log" >&2; die "$component failed; see work/logs/$component.log"; }
done

echo "Assembling the app"
app=$root/work/new.app
clone_stock "$app"
rm -rf "$app/Contents/Resources/jre"
cp -Rc "$out/Contents/" "$app/Contents"
need_java
# a jar stores the local time of each file: fix both, so that the same build gives the same jar
export TZ=UTC
find "$out/jars" -type f -exec touch -t 202212180000 {} +
for jar in "$out"/jars/*; do
  entries=()
  while IFS= read -r entry; do entries+=(-C "$jar" "$entry"); done < <(cd "$jar" && find . -type f | sed 's|^\./||' | sort)
  jar uf "$app/Contents/Resources/$(basename "$jar")" "${entries[@]}"
done
scripts/check.sh "$app"
mv "$app" "$new"
echo "Done: $new"
