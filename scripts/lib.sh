# shellcheck shell=bash
# shellcheck disable=SC2034  # the variables are for the scripts that source this file
# Shared by the scripts of this repo. Source it from bash; it changes to the root of the repo.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
root=$(pwd -P)
src=$root/work/src     # unpacked sources, new for every build
tools=$root/work/tools # build tools, kept between builds
out=$root/work/out     # what the components deliver: Contents/ and jars/NAME.jar/, laid over the stock app

game_jar=desktop-1.0.jar
tool_jars=(mts-launcher.jar mod-uploader.jar)
game_libraries=(libgdx.dylib libgdx-freetype.dylib libgdx-controllers-desktop.dylib liblwjgl.dylib openal.dylib
  libsteamworks4j.dylib libjinput-osx.jnilib com/sun/jna/darwin/libjnidispatch.jnilib darwin/libdiscord-rpc.dylib)
tool_libraries=(libsteamworks4j.dylib libsteam_api.dylib)  # in each of the tool_jars
mac_flags=(-arch arm64 -mmacosx-version-min=11.0) # for clang
stock_hashes=$root/tests/reference/stock-2.3.4.sha256
stock_functions=$root/tests/reference/stock-2.3.4.functions # lines "JAR LIBRARY" and "JAR LIBRARY FUNCTION"

game_folder=${STS_GAME_DIR:-$HOME/Library/Application Support/Steam/steamapps/common/SlayTheSpire}
kept_stock=$root/SlayTheSpire-stock.app # ./sts build puts it there
stock=${STOCK_APP:-$kept_stock}
[ -n "${STOCK_APP:-}" ] || [ -d "$stock" ] || stock=$game_folder/SlayTheSpire.app

die() { echo "ERROR: $*" >&2; exit 1; }

need_game_folder() { [ -d "$game_folder" ] || die "no folder $game_folder. If your Steam library is elsewhere, set STS_GAME_DIR to the folder of the game in it."; }

need_stock() {
  [ -d "$stock" ] || die "no stock app at $stock"
  (cd "$stock" && shasum -a 256 -c --quiet "$stock_hashes" 2> /dev/null) ||
    die "$stock is not the stock Steam app, version 2.3.4 (the files above differ). Name the original: STOCK_APP=path/to/the.app"
}

# What the game does not bring along in Contents/Resources belongs to the player: saves, settings, statistics, mods, and what mods write
player_items() {  # APP
  local shipped
  shipped=$(sed -n 's|.*Contents/Resources/\([^/]*\).*|\1|p' "$stock_hashes" | sort -u)
  (cd "$1/Contents/Resources" && find . -mindepth 1 -maxdepth 1 | sed 's|^\./||' | { grep -vxF "$shipped" || true; } | LC_ALL=C sort)
}

# The files in an app that the stock app does not have
foreign_files() {  # APP
  (cd "$1" && find . ! -type d | sed 's|^\./||' | LC_ALL=C sort) | LC_ALL=C comm -23 - <(sed 's/^[0-9a-f]* *//' "$stock_hashes" | LC_ALL=C sort)
}

# The stock app without what a player, a mod or the Finder left in it. The original may be a link, and stays as it is.
clone_stock() {  # TARGET
  discard "$1"
  cp -RcH "$stock" "$1"
  make_writable "$1"
  while IFS= read -r file; do rm -f "$1/$file"; done < <(foreign_files "$1")
  find "$1/Contents/Resources" -mindepth 2 -type d -empty ! -path '*/Resources/jre/*' -delete
}

# A copy keeps the locks and the permissions of the player's files, and then nobody could delete it
make_writable() {  # APP
  chflags -R nouchg "$1"
  find "$1" ! -type l -exec chmod -N {} + # not chmod -RN, which follows links
  find "$1" -type d ! -perm -u+w -exec chmod u+w {} +
}
discard() {  # APP
  [ -e "$1" ] || [ -L "$1" ] || return 0
  [ -L "$1" ] || make_writable "$1"
  rm -rf "$1"
}

has_hidpi_mode() { unzip -p "$1" liblwjgl.dylib | LC_ALL=C grep -ac hidpi > /dev/null; } # GAME JAR

jar_entries() { unzip -v "$1" | awk 'NR > 3 && NF >= 8 {print $7, $8}' | LC_ALL=C sort; } # lines "CHECKSUM NAME"

# fetch URL SHA [NAME]: download once, check the SHA-256 or SHA-512 every time, and set $fetched to the path. It does not
# print the path, because bash goes on after a failure inside "$(fetch …)" when that is an argument.
fetch() {
  local file=$root/work/downloads/${3:-${1##*/}} algorithm=256
  [ ${#2} = 64 ] || algorithm=512
  if [ ! -f "$file" ]; then
    mkdir -p "$(dirname "$file")"
    curl -fsSL --retry 3 -o "$file.part" "$1" || die "cannot download $1"
    mv "$file.part" "$file"
  fi
  echo "$2  $file" | shasum -a "$algorithm" -c - > /dev/null 2>&1 || die "wrong checksum: $file (from $1)"
  fetched=$file
}

# provided FILE SHA256: check a file that the user must provide
provided() { echo "$2  $1" | shasum -a 256 -c - > /dev/null 2>&1 || die "./$1 is missing, or not the expected file (wrong checksum)"; }

# unpack ARCHIVE DIR: into a new DIR, without the top folder if the archive has only one
unpack() {
  local tmp=$2.unpacking
  rm -rf "$tmp" "$2"
  mkdir -p "$tmp"
  case $1 in *.zip|*.jar) unzip -q "$1" -d "$tmp";; *) tar -xf "$1" -C "$tmp";; esac
  local entries=("$tmp"/*)
  if [ ${#entries[@]} = 1 ] && [ -d "${entries[0]}" ]; then
    mv "${entries[0]}" "$2"
    rm -rf "$tmp"
  else
    mv "$tmp" "$2"
  fi
}

# fetch_source NAME URL SHA [PATCH...]: download a source, unpack it into $src/NAME, and apply the patches in this order
fetch_source() {
  local name=$1 url=$2 sha=$3 extension=${2##*.} patch
  case $url in *.tar.*) extension=tar.$extension;; esac
  shift 3
  fetch "$url" "$sha" "$name.$extension"
  unpack "$fetched" "$src/$name"
  # -F0: the lines around a change must match exactly; -N: do not ask whether to undo a patch that is already there
  for patch in "$@"; do patch -d "$src/$name" -p1 -N -F0 < "$patch" || die "$patch does not fit $name"; done
}

# native_exports ARCH FILE: the functions that Java (or LWJGL for OpenAL, or JNA for Discord) looks up by name
native_exports() { nm -arch "$1" -gU "$2" | awk '{print $3}' | { grep -E '^_(Java_|JNI_|al|Discord_)' || true; } | LC_ALL=C sort -u; }

# without_local_paths FILE: a path of this Mac in a file means that the same build gives another file elsewhere
without_local_paths() { ! LC_ALL=C grep -qaF "$root" "$1" || die "$1 contains the path $root"; }

# deliver FILE JAR ENTRY [ORIGINAL]: check a library and hand it to the app as ENTRY of JAR. It must be arm64 and export
# what the x86_64 library in the stock app exports; ORIGINAL names that library if it is not ENTRY. The names of these
# functions are stored, so that the checks on GitHub can do without the stock app.
deliver() {
  local expected missing
  grep -qxF "$2 ${4:-$3}" "$stock_functions" || die "no ${4:-$3} of $2 in $stock_functions"
  expected=$(awk -v jar="$2" -v entry="${4:-$3}" '$1 == jar && $2 == entry && $3 {print $3}' "$stock_functions")
  lipo "$1" -verify_arch arm64 || die "$1 is not arm64"
  without_local_paths "$1"
  missing=$(LC_ALL=C comm -23 <(echo "$expected" | sed '/^$/d') <(native_exports arm64 "$1"))
  [ -z "$missing" ] || die "$1 lacks functions of the original: $missing"
  echo "$2/$3: arm64, $(echo "$expected" | sed '/^$/d' | wc -l | tr -d ' ') functions of the original present"
  mkdir -p "$(dirname "$out/jars/$2/$3")"
  cp "$1" "$out/jars/$2/$3"
}
