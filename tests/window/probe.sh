# shellcheck shell=bash
# shellcheck disable=SC2034  # the variables are for the tests that source this file
# Shared by the window tests, which source it: runs a program that opens a window with the LWJGL and the Java of an app. The program gets
# a stand-in for the desktop, stand_in_desktop.m, and so leaves the focus and the mouse alone; with --real it gets the real desktop.
# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java

prepare_probe() {  # NAME CLASS [--real] [APP]: sets app, real and dir, the folder of the run
  local name=$1 argument res
  probe_class=$2 app=SlayTheSpireArm.app real=''
  shift 2
  for argument; do
    case $argument in --real) real=--real;; -*) die "unknown option: $argument";; *) app=$argument;; esac
  done
  dir=$root/work/runs/$name
  res=$(cd "$app" && pwd)/Contents/Resources
  rm -rf "$dir"
  mkdir -p "$dir/classes"
  java=$res/jre/bin/java class_path=$res/$game_jar:$dir/classes
  "$JAVA_HOME/bin/javac" -nowarn -cp "$res/$game_jar" -sourcepath tests/window -d "$dir/classes" "tests/window/$probe_class.java"
  unzip -q "$res/$game_jar" liblwjgl.dylib -d "$dir"

  insert=() options=()
  [ -z "$real" ] || return 0
  tests/window/build-desktop.sh "$dir/desktop.dylib"
  insert=("DYLD_INSERT_LIBRARIES=$dir/desktop.dylib")
  options=(-Dapple.awt.UIElement=true "-DstandInDesktop=$dir/desktop.dylib")
}

# Run the probe in the current folder. It takes the place of the shell, so call it in a subshell.
# (alarm: a program with a window can hang. env after perl: macOS removes DYLD variables when perl starts.
# -ApplePersistenceIgnoreState: no question about reopening windows after a crash)
exec_probe() {  # LOG [ARGUMENT...]
  local log=$1
  shift
  exec perl -e 'alarm 120; exec @ARGV or die' env ${insert[@]+"${insert[@]}"} "$java" -XX:ErrorFile="${log%.*}-crash.log" \
    ${options[@]+"${options[@]}"} -Dorg.lwjgl.librarypath="$dir" -cp "$class_path" "$probe_class" "$@" -ApplePersistenceIgnoreState YES > "$log" 2>&1
}

seen() { grep -v ApplePersistenceIgnoreState "$1"; }  # LOG: what the probe printed
