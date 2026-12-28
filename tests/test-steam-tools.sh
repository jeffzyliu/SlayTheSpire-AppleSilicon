#!/usr/bin/env bash
# Run the mod launcher and the mod uploader of an app without Steam: first with a stand-in for libsteam_api, whose log must be the
# same as with the stock app, then with the real libsteam_api, which must load and find no Steam.
# Usage: tests/test-steam-tools.sh [APP]
app=$(cd "${1:-$(dirname "$0")/../SlayTheSpireArm.app}" && pwd -P) || exit 1
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
res=$app/Contents/Resources
arch=$(lipo -archs "$res/jre/bin/java")
run=$root/work/runs/steam-tools-$arch
rm -rf "$run"
mkdir -p "$run"/{stand-in,classes,home,tmp,item/ModTheSpire}

provided steamworks_sdk_139.zip 91160f29cd3b0b7a47d7bb1633d5e2cdacf26f06d65df3dcd34768490e63ed68
unpack steamworks_sdk_139.zip "$run/sdk"
clang++ -std=c++14 -arch "$arch" -mmacosx-version-min=11.0 -dynamiclib -Wall -Wno-pragma-pack -DSTEAM_API_EXPORTS -isystem "$run/sdk/public/steam" \
  -install_name @loader_path/libsteam_api.dylib tests/steam-tools/steam_api.cpp -o "$run/stand-in/libsteam_api.dylib"
"$JAVA_HOME/bin/javac" -d "$run/classes" tests/steam-tools/ModTheSpire.java
jar cfe "$run/item/ModTheSpire/ModTheSpire.jar" ModTheSpire -C "$run/classes" ModTheSpire.class

folder() {  # DIR: the files that the tools expect around them
  mkdir -p "$1"
  cp -Rc "$res/jre" "$1/jre"
  cp "$res/mts-launcher.jar" "$res/mod-uploader.jar" "$1/"
  touch "$1/desktop-1.0.jar"
}
user_home=$HOME
tool() {  # DIR NAME ARGUMENT...: run a jar; headless, so that an error dialog ends the program instead of waiting for a click
  local dir=$1 name=$2
  shift 2
  (cd "$dir" && HOME=$run/home STAND_IN_LOG=$dir/$name.calls STAND_IN_FOLDER=$run/item/ModTheSpire \
    perl -e 'alarm 60; exec @ARGV or die' sandbox-exec -D HOME_DIR="$user_home" -D RUN_DIR="$run" -f "$root/tests/harness/no-steam.sb" \
    jre/bin/java -Djava.awt.headless=true -Duser.home="$run/home" -Djava.io.tmpdir="$run/tmp" -Dfile.encoding=UTF-8 -jar "$name.jar" "$@") > "$dir/$name.log" 2>&1
}
has() { grep -qF -- "$2" "$1" || { cat "$1" >&2; die "$1: expected '$2'"; }; }

fake=$run/fake real=$run/real
folder "$fake"
for jar in mts-launcher mod-uploader; do jar uf "$fake/$jar.jar" -C "$run/stand-in" libsteam_api.dylib; done
tool "$fake" mts-launcher || { cat "$fake/mts-launcher.log" >&2; die "the mod launcher failed"; }
child=$(find "$fake" -name mts_process_launch.log)
for _ in {1..50}; do [ -s "$child" ] && break; sleep 0.2; done
java_arch=aarch64; [ "$arch" = arm64 ] || java_arch=x86_64
has "$child" "started ModTheSpire on $java_arch with 0 arguments"

tool "$fake" mod-uploader new -w item || { cat "$fake/mod-uploader.log" >&2; die "the mod uploader cannot make a workspace"; }
cat > "$fake/item/config.json" << 'END'
{"title": "A tïtle ⚔", "description": "Two\nlines", "visibility": "friends", "changeNote": "First version", "tags": ["Tool", "Expansion"]}
END
echo content > "$fake/item/content/mod.jar"
rc=0
tool "$fake" mod-uploader upload -w item || rc=$?
[ "$rc" = 1 ] || { cat "$fake/mod-uploader.log" >&2; die "the mod uploader exited with $rc, not 1"; }
has "$fake/mod-uploader.log" "SteamResult=LimitExceeded"

for jar in mts-launcher mod-uploader; do echo "== $jar"; sed "s|$run|RUN|g" "$fake/$jar.calls"; done > "$run/calls.txt"
diff tests/reference/steam-tools.txt "$run/calls.txt" >&2 || die "the calls to Steam (>) differ from those of the stock app (<)"

folder "$real"
if tool "$real" mts-launcher; then die "the mod launcher found Steam inside the sandbox"; fi
has "$real/mts-launcher.log" "Could not connect to Steam"
mkdir -p "$real/item/content"
cp "$fake/item/config.json" "$real/item/"
if tool "$real" mod-uploader upload -w item; then die "the mod uploader found Steam inside the sandbox"; fi
has "$real/mod-uploader.log" "Steam API failed to initialize correctly"
if grep -nE 'UnsatisfiedLinkError|SteamException' "$real"/*.log >&2; then die "a library did not load"; fi
echo "OK: the mod launcher and the mod uploader make the same calls to Steam as in the stock app"
