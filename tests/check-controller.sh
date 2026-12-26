#!/usr/bin/env bash
# Guided check of a real game controller with the libraries of an app: connect the controller, start this, and do what it says.
# Usage: tests/check-controller.sh [APP]     try it also with SlayTheSpire-stock.app: both should say the same
app=$(cd "${1:-$(dirname "$0")/../SlayTheSpireArm.app}" && pwd -P) || exit 1
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
run=$root/work/runs/controller-check
rm -rf "$run"
mkdir -p "$run"/{classes,tmp}
class_path=$app/Contents/Resources/$game_jar:$run/classes
"$JAVA_HOME/bin/javac" -cp "$class_path" -d "$run/classes" tests/controller/ControllerCheck.java
"$app/Contents/Resources/jre/bin/java" -Djava.io.tmpdir="$run/tmp" -cp "$class_path" ControllerCheck
