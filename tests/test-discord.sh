#!/usr/bin/env bash
# Use the Discord classes of the game, and with them libdiscord-rpc and JNA, against a stand-in for the Discord app. What is sent and
# received must be the same as with the stock app. The Steam build of the game does not use these classes.
# Usage: tests/test-discord.sh [APP]
app=$(cd "${1:-$(dirname "$0")/../SlayTheSpireArm.app}" && pwd -P) || exit 1
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
run=$root/work/runs/discord
rm -rf "$run"
mkdir -p "$run"/{classes,home}
temp=$(mktemp -d /tmp/sts-discord.XXXXXX) # the path of a socket must be short
trap 'rm -rf "$temp"' EXIT
class_path=$app/Contents/Resources/$game_jar:$run/classes
"$JAVA_HOME/bin/javac" -cp "$class_path" -d "$run/classes" tests/discord/DiscordCheck.java
/usr/bin/python3 -I tests/discord/fake_discord.py "$temp/discord-ipc-0" > "$run/sent.txt" &
discord=$!
while [ ! -S "$temp/discord-ipc-0" ]; do kill -0 "$discord" 2> /dev/null || die "the stand-in did not start"; sleep 0.1; done
TMPDIR=$temp "$app/Contents/Resources/jre/bin/java" -Dfile.encoding=UTF-8 -Djava.io.tmpdir="$temp" -Duser.home="$run/home" -cp "$class_path" \
  DiscordCheck "$run/unpacked" > "$run/received.txt" 2>&1 || { cat "$run/received.txt" >&2; die "the program failed"; }
wait "$discord" || die "the stand-in failed"
{ LC_ALL=C sort "$run/sent.txt"; cat "$run/received.txt"; } > "$run/all.txt"
diff tests/reference/discord.txt "$run/all.txt" >&2 || die "the messages (>) differ from those of the stock app (<)"
echo "OK: Discord gets the same messages as from the stock app"
