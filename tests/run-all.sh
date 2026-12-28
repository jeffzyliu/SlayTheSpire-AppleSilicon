#!/usr/bin/env bash
# Play every reference game with an app and compare its game states and pictures with those of the Intel game; then test the tools for
# mods. The first run also plays the games with the stock app, for the pictures: they show the game, so git does not keep them. That
# needs Rosetta; without it, the pictures are not compared.
# See ../sts.
app=${1:-SlayTheSpireArm.app}
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
# shellcheck source=scripts/tools.sh
source scripts/tools.sh
need_java
need_stock
classes=$root/work/picture-diff
mkdir -p "$classes" work/pictures
javac -d "$classes" tests/harness/PictureDiff.java
script=$(cat tests/run-all.sh tests/run-game.sh tests/harness/Harness.java | shasum -a 256 | cut -c1-12)
rosetta=yes
arch -x86_64 /usr/bin/true 2> /dev/null || rosetta=no

play() {  # REFERENCE SEED COMBATS
  local pictures=work/pictures/$1-$script
  if [ ! -d "$pictures" ] && [ "$rosetta" = yes ]; then
    tests/run-game.sh "$stock" "stock-$1" "$2" "$3"
    tests/compare-runs.sh "tests/reference/$1.jsonl" "work/runs/stock-$1/out/trace.jsonl"
    rm -rf "$pictures.new"
    mkdir "$pictures.new"
    cp "work/runs/stock-$1"/out/*.png "$pictures.new/"
    mv "$pictures.new" "$pictures"
  fi
  tests/run-game.sh "$app" "test-$1" "$2" "$3"
  tests/compare-runs.sh "tests/reference/$1.jsonl" "work/runs/test-$1/out/trace.jsonl"
  if [ -d "$pictures" ]; then
    java -Djava.awt.headless=true -cp "$classes" PictureDiff "$pictures" "work/runs/test-$1/out"
  else
    echo "$1: pictures not compared, because this Mac has no Rosetta"
  fi
}
play ARM64 ARM64 3
STS_CHARACTER=DEFECT STS_LANGUAGE=JPN STS_CONTINUE=1 play continue SPIRE 2
STS_CONTROLLERS=fake play controller ARM64 1
tests/test-launcher.sh "$app"
tests/test-steam-tools.sh "$app"
tests/test-discord.sh "$app"
