# shellcheck shell=bash
# shellcheck disable=SC2154  # src, tools and fetched come from lib.sh
# Build tools, installed in work/tools on first use. Source it after lib.sh, then call the need_ functions.

# install_tool ARCHIVE NAME: unpack into work/tools/NAME, once
install_tool() { [ -d "$tools/$2" ] || unpack "$1" "$tools/$2"; }

# Zulu 8: the JDK for the build, and its JRE goes into the app. Its jar must be the one on the PATH: the jar of a newer
# JDK rewrites META-INF/versions/9/module-info.class in the game jar.
need_java() {
  local name=zulu8.96.0.205-ca-jdk8.0.504-macosx_aarch64
  fetch https://cdn.azul.com/zulu/bin/$name.zip \
    4a6351f3ceda1c7705a59d454b6274f57e33091132f6d0a3f8e70ad4f3761545
  install_tool "$fetched" $name
  export JAVA_HOME=$tools/$name/Contents/Home
  export PATH=$JAVA_HOME/bin:$PATH
}

need_ant() {
  fetch https://archive.apache.org/dist/ant/binaries/apache-ant-1.10.18-bin.zip \
    f86d7b263bc7c6903a91532943f1c8ecccc17dd999851a796617e79795908d7a666cbe999b9ecf06735cc7e830f50dca9f49b37bb5f6f02a0a3803cd22b558b0
  install_tool "$fetched" ant-1.10.18
  export PATH=$tools/ant-1.10.18/bin:$PATH
}

# Maven 3.10 may need a newer Java than 8.
need_maven() {
  fetch https://archive.apache.org/dist/maven/maven-3/3.9.16/binaries/apache-maven-3.9.16-bin.zip \
    ed41650d42485cfc243fad22158caf9cbb5dc408ce7a09ddb94dd42a019de929ca43065bfa450612cf12bf78b5cafa3884b96c090de326ff590448c933454af3
  install_tool "$fetched" maven-3.9.16
  export PATH=$tools/maven-3.9.16/bin:$PATH
}
# maven ARG...: with its own repository instead of ~/.m2, and -C: a wrong checksum is an error
maven() { mvn -B -q -C -Dmaven.repo.local="$tools/maven-repository" "$@"; }

# Premake 5.0.0-beta7 is the only release that is both arm64 (beta6 is x86_64) and accepts sysincludedirs (beta8 does not).
need_premake() {
  fetch https://github.com/premake/premake-core/releases/download/v5.0.0-beta7/premake-5.0.0-beta7-macosx.tar.gz \
    f7a6d4978960aefbc0b2c522f211eedf014e6a2783b04a096c3716213c1bff67
  install_tool "$fetched" premake-5.0.0-beta7
  export PATH=$tools/premake-5.0.0-beta7:$PATH
}

need_cmake() {
  fetch https://github.com/Kitware/CMake/releases/download/v4.5.2/cmake-4.5.2-macos-universal.tar.gz \
    55d0cc30ab949dfa074a84cce5b90b45554ed035e032cd6470bc8dae09e86778
  install_tool "$fetched" cmake-4.5.2
  export PATH=$tools/cmake-4.5.2/CMake.app/Contents/bin:$PATH
}

# GNU autotools for libffi (in JNA): macOS has none, and Apple's m4 is too old. Each one is built with those before it.
need_autotools() {
  local prefix=$tools/autotools spec name options
  export PATH=$prefix/bin:$PATH
  [ ! -f "$prefix/complete" ] || return 0
  rm -rf "$prefix"
  for spec in \
    m4/m4-1.4.19:63aede5c6d33b6d9b13511cd0be2cac046f2e70fd0a07aa9573a04a82783af96 \
    autoconf/autoconf-2.72:ba885c1319578d6c94d46e9b0dceb4014caafe2490e437a0dbca3f270a223f5a \
    automake/automake-1.16.5:f01d58cd6d9d77fbdca9eb4bbd5ead1988228fdb73d6f7a201f5f8d6b118b469 \
    libtool/libtool-2.4.7:4f7f217f057ce655ff22559ad221a0fd8ef84ad1fc5fcb6990cecc333aa1635d; do
    name=$(basename "${spec%%:*}")
    fetch "https://ftpmirror.gnu.org/gnu/${spec%%:*}.tar.xz" "${spec##*:}"
    unpack "$fetched" "$src/$name"
    # the prefix g keeps GNU libtool from hiding Apple's libtool
    options=(--prefix="$prefix")
    case $name in libtool*) options+=(--program-prefix=g);; esac
    (cd "$src/$name" && ./configure "${options[@]}" && make -j4 && make install)
  done
  # libffi builds its manual with makeinfo; nobody needs it
  printf '#!/bin/sh\nexit 0\n' > "$prefix/bin/makeinfo"
  chmod +x "$prefix/bin/makeinfo"
  touch "$prefix/complete"
}
