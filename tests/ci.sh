#!/usr/bin/env bash
# The checks that need neither the game nor the Steamworks SDK. GitHub runs them (.github/workflows/checks.yml); they also run here.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../scripts/lib.sh"
echo "== scripts"
fetch https://github.com/koalaman/shellcheck/releases/download/v0.12.0/shellcheck-v0.12.0.darwin.aarch64.tar.gz \
  c014f7e5f766d68c9ce6f2cd322f8c2b7e531dc7ad7f008b30ec76b6d606a307
unpack "$fetched" work/shellcheck
work/shellcheck/shellcheck -x sts scripts/*.sh components/*/build.sh tests/*.sh tests/window/*.sh
tests/check-manual.sh
tests/test-backup-saves.sh
echo "== test tools"
clang -Wall -Werror -O2 -o work/ci.bin tests/bench/rusage.c
clang -Wall -Werror -Wno-deprecated-declarations -o work/ci.bin tests/sound/speaker.c
clang -Wall -Werror -dynamiclib -framework AudioToolbox -o work/ci.bin tests/sound/silenced_speaker.c
clang -fobjc-arc -Wall -Werror -framework AppKit -o work/ci.bin tests/harness/background.m
clang -fobjc-arc -Wall -Werror -framework AppKit -o work/ci.bin tests/window/watch.m
clang -fobjc-arc -Wall -Werror -framework AppKit -o work/ci.bin tests/window/other.m
tests/window/build-desktop.sh work/ci.bin
clang -Wall -Werror -Wno-deprecated-declarations -arch arm64 -arch x86_64 -dynamiclib -framework CoreFoundation -framework IOKit -o work/ci.bin tests/controller/controller.m
rm -rf "$out"
for component in java launcher libgdx lwjgl openal jinput jna discord; do # steamworks4j needs the SDK
  echo "== $component"
  "components/$component/build.sh" > work/ci.log 2>&1 || { tail -50 work/ci.log >&2; die "$component failed"; }
  tail -1 work/ci.log
done
[ "$(find "$out" -name '*lib' -type f -path '*jars*' | wc -l | tr -d ' ')" = 8 ] || die "expected 8 libraries in $out"
tests/test-launcher.sh "$out"
clang -Wall -Werror -Wno-deprecated-declarations -o work/ci.bin tests/sound/no_headphone_filter.c
work/ci.bin "$out/jars/$game_jar/openal.dylib" || die "OpenAL must have no headphone filter"
echo "OK"
