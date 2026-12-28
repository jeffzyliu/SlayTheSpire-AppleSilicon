#!/usr/bin/env bash
# Start the launcher of an app in made-up apps, with a script as Java that prints its folder and its arguments. Opens no window.
# Usage: tests/test-launcher.sh [APP]
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
app=${1:-SlayTheSpireArm.app}
dir=$root/work/runs/launcher
rm -rf "$dir"
settings='program = "jre/bin/java"
args = ["-Xdock:icon=icons.icns", "-jar", "desktop-1.0.jar"]
working_dir = "../Resources"'

make_app() {  # NAME SETTINGS: sets contents; without SETTINGS the app has no settings file
  contents="$dir/$1.app/Contents"
  mkdir -p "$contents/MacOS" "$contents/Resources/jre/bin"
  cp "$app/Contents/MacOS/SlayTheSpire" "$contents/MacOS/"
  [ -z "$2" ] || echo "$2" > "$contents/MacOS/launcher_opts.toml"
  # shellcheck disable=SC2016 # the script expands them
  printf '%s\n' '#!/bin/bash' 'printf "%s|" "${PWD##*/}" "$@"' 'exit 7' > "$contents/Resources/jre/bin/java"
  chmod +x "$contents/Resources/jre/bin/java"
}
launch() {  # [ARGUMENT...]: from another folder, as macOS does; prints what Java got, and the exit code
  local status=0
  (cd / && exec "$contents/MacOS/SlayTheSpire" "$@") 2>&1 || status=$?
  echo "exit $status"
}
expect() {  # WHAT EXPECTED SEEN
  [ "$3" = "$2" ] || die "$1: expected '$2', got '$3'"
}

make_app stock "$settings"
expect "the settings of the stock app" "Resources|-Xdock:icon=icons.icns|-jar|desktop-1.0.jar|exit 7" "$(launch)"
expect "with arguments" "Resources|-Xdock:icon=icons.icns|-jar|desktop-1.0.jar|a|b c|exit 7" "$(launch a 'b c')"

make_app "Été two" "$settings"
expect "a path with a space and accents" "Resources|-Xdock:icon=icons.icns|-jar|desktop-1.0.jar|exit 7" "$(launch)"

make_app memory 'program = "jre/bin/java" # the Java of the app
args = [
  "-Xmx4G",
  "-jar", "desktop-1.0.jar"
]
working_dir = "../Resources"'
expect "more memory, over several lines" "Resources|-Xmx4G|-jar|desktop-1.0.jar|exit 7" "$(launch)"

make_app comments "# program = \"nothing\"
$settings
  # args = [\"-Xmx1G\"]
	# working_dir = \"nowhere\"
old_args = [\"-Xmx2G\"]"
expect "comments and another key" "Resources|-Xdock:icon=icons.icns|-jar|desktop-1.0.jar|exit 7" "$(launch)"

make_app default ''
expect "no settings file" "Resources|-Dsun.java2d.dpiaware=true|-jar|desktop-1.0.jar|exit 7" "$(launch)"

make_app "no Java" "$settings"
rm "$contents/Resources/jre/bin/java"
expect "no Java" "jre/bin/java: No such file or directory
exit 1" "$(launch)"
echo "OK: the launcher starts Java in the right folder, with the right arguments"
