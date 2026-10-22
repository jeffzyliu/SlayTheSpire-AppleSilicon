# Slay the Spire arm64 recompilation

## Purpose

This project builds arm64 versions of the native libraries of Slay the Spire. The patched game then runs as a native binary on Apple Silicon Macs. It does not need Rosetta 2.

## How to read this document

- Each task lists numbered steps. Do the steps in the order shown.
- A step that starts with "Check" gives a command and an expected result. If the result is different, stop. Tell the user.
- If any command fails, stop. Report the error to the user.
- All commands use bash syntax. Run all commands in one bash or zsh session. `$PATH` and `JAVA_HOME` stay set only in that session.
- Run every command from the root. A command that needs another directory runs in a subshell: `(cd <directory> && <command>)`. The subshell does not change the directory of the next step.
- Put every downloaded file in `./downloads`. Unpack source archives in the root, except the autotools archives (Task 2, step 17). Tools go in `./bin`.
- A path that starts with `./` is relative to the root.

## Terms

Each term below has one meaning in this document.

- **root**: the directory that contains this file.
- **app**: the directory `./SlayTheSpireArm.app`. It is a Mac application bundle.
- **original**: an unchanged file of the app. Task 0 puts a copy of each original in `./backup-x64`.
- **patched**: changed to arm64 by the steps in this document.
- **game jar**: `SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar`.
- **MTS jar**: `SlayTheSpireArm.app/Contents/Resources/mts-launcher.jar`. The app runs it when the user starts the game with mods.
- **library**: a Mac library file. Its name ends with `.dylib` or `.jnilib`.
- **eight libraries**: `libgdx.dylib`, `libgdx-controllers-desktop.dylib`, `libgdx-freetype.dylib`, `liblwjgl.dylib`, `openal.dylib`, `libsteamworks4j.dylib`, `libjinput-osx.jnilib`, and `com/sun/jna/darwin/libjnidispatch.jnilib`.
- **64 libraries**: `libgdx64.dylib`, `libgdx-freetype64.dylib` and `libgdx-controllers-desktop64.dylib`. "Other work" lists the other libraries that stay x86_64.
- **SDK 1.53a** and **SDK 1.39**: two versions of the Steamworks SDK. The user provides them as zip files.
- **task**: a section with the title "Task N". **group**: a section with the title "Group X". Groups are parts of Task 3. **step**: a numbered item of a task or a group.
- **top-level entry**: an entry of a jar that has no directory in its name.
- **JRE**: the Java runtime inside the app. **JDK**: the Java development kit in `./zulu8-jdk`.

## Rules for the agent

1. Do the tasks in the order of this document.
2. After each task and after each group of Task 3, stop and wait. The user discusses the work, approves it and reviews it.
3. If a better workflow exists, tell the user.
4. If the user's plan seems wrong, say so and give the reason.

## Project structure

### The app

The app is a copy of the original x86_64 Steam app, renamed to `SlayTheSpireArm.app`. The user provides it. The tasks change it in place.


### Files that the user provides

The user puts these files in the root.

- `steamworks_sdk_153a.zip` and `steamworks_sdk_139.zip`. They contain SDK 1.53a and SDK 1.39. Nobody can download them without a Steam login. The user must get both before the Steamworks tasks.
  - SDK 1.53a supplies the headers and the `libsteam_api.dylib` for steamworks4j 1.9.0 (the game).
  - SDK 1.39 supplies only the headers for steamworks4j 1.6.2 (the MTS jar).
- `build-apple-silicon.sh`: the build script for the three libgdx libraries. See Group A.
- `build-osx-arm64.lua`: the premake configuration for the steamworks4j builds.
- `build-osx.sh`: the build script for the steamworks4j builds.
- `build-jinput-osx.sh`: the build script for the JInput library. See Group D.
- `build-jna-osx.sh`: the build script for the JNA library. See Group E.
- `launcher.c`: the source of the arm64 launcher. See Task 5.
- `fix-intp.sh`: the script that fixes 32-bit pointer casts in the generated steamworks4j 1.6.2 C++. See Task 6.

## Task 0: Back up the originals

1. If `./backup-x64` exists, never overwrite it. Do steps 7 and 8 only, before any other task changes the app.
2. Create `./backup-x64`.
3. Copy `SlayTheSpireArm.app/Contents/MacOS/SlayTheSpire` to `./backup-x64/SlayTheSpire`.
4. Copy the game jar to `./backup-x64/desktop-1.0.jar`.
5. Copy the MTS jar to `./backup-x64/mts-launcher.jar`.
6. Copy the whole directory `SlayTheSpireArm.app/Contents/Resources/jre` to `./backup-x64/jre`.
7. Check: `diff -r backup-x64/jre SlayTheSpireArm.app/Contents/Resources/jre` and `cmp` of each of the three copied files with its source print nothing.
8. Check: `file backup-x64/SlayTheSpire backup-x64/jre/bin/java` prints `x86_64` for both.

## Task 1: Java

Replace the x86_64 JRE of the app with an arm64 JRE. Use Zulu 8.

1. Download Zulu 8 from `https://cdn.azul.com/zulu/bin/zulu8.96.0.205-ca-jdk8.0.504-macosx_aarch64.zip`. Put the file in `./downloads` as `zulu8-macosx_aarch64.zip`. The SHA-256 is `4a6351f3ceda1c7705a59d454b6274f57e33091132f6d0a3f8e70ad4f3761545`.
2. Unzip the file into `./downloads/zulu-extract`. The zip contains one top-level directory.
3. Move the directory `Contents/Home` of that top-level directory to `./zulu8-jdk`. After the move, `./zulu8-jdk/bin/java` exists.
4. Delete `SlayTheSpireArm.app/Contents/Resources/jre`.
5. Copy `./zulu8-jdk/jre` to `SlayTheSpireArm.app/Contents/Resources/jre`.
6. Add the absolute path of `./zulu8-jdk/bin` to `$PATH`. The next tasks use `java` and `javah` from this JDK.
7. Set `JAVA_HOME` to the absolute path of `./zulu8-jdk`.
8. Check: `file SlayTheSpireArm.app/Contents/Resources/jre/bin/java` prints `arm64`. `java -version` reports Zulu 8 and `aarch64`.
9. Check: `realpath "$(command -v jar)"` prints the absolute path of `./zulu8-jdk/bin/jar`. Every `jar uf` command in this document uses this `jar`. The `jar` of a newer JDK rewrites `META-INF/versions/9/module-info.class` in the game jar.

## Task 2: Tools

Install the build tools in `./bin`. Do Task 1 first, because `ant` and `mvn` need Java.

Background:

- Premake 5.0.0-beta7 is a universal binary (x86_64 and arm64). It runs natively. It accepts the keyword `sysincludedirs` that `build-osx-arm64.lua` uses. It prints a deprecation warning.
- Premake beta8 and premake 5.0.0 (final) are arm64. They fail on `sysincludedirs` with this error: `attempt to call a nil value (global 'sysincludedirs')`.
- Premake beta6 and older are x86_64 only. They need Rosetta.
- Maven 3.10 may need a newer Java than Zulu 8. Use Maven 3.9.x.
- macOS has no autotools, and the Apple `m4` (1.4.6) is too old. Only Group E (JNA) needs the autotools, because libffi needs `autoreconf`.

Steps:

1. Add the absolute path of `./bin` to `$PATH` for the whole project.
2. Create `./downloads`.
3. Download `https://archive.apache.org/dist/ant/binaries/apache-ant-1.10.18-bin.zip` into `./downloads`. The SHA-512 is `f86d7b263bc7c6903a91532943f1c8ecccc17dd999851a796617e79795908d7a666cbe999b9ecf06735cc7e830f50dca9f49b37bb5f6f02a0a3803cd22b558b0`.
4. Check: `shasum -a 512 downloads/apache-ant-1.10.18-bin.zip` prints the SHA-512 above.
5. Unzip it into `./bin`. The result is `./bin/apache-ant-1.10.18`. Link it: `ln -sf apache-ant-1.10.18/bin/ant bin/ant`.
6. Check: `ant -version` prints `Apache Ant(TM) version 1.10.18`.
7. Download `https://archive.apache.org/dist/maven/maven-3/3.9.16/binaries/apache-maven-3.9.16-bin.zip` into `./downloads`. The SHA-512 is `ed41650d42485cfc243fad22158caf9cbb5dc408ce7a09ddb94dd42a019de929ca43065bfa450612cf12bf78b5cafa3884b96c090de326ff590448c933454af3`.
8. Check: `shasum -a 512 downloads/apache-maven-3.9.16-bin.zip` prints the SHA-512 above.
9. Unzip it into `./bin`. The result is `./bin/apache-maven-3.9.16`. Link it: `ln -sf apache-maven-3.9.16/bin/mvn bin/mvn`.
10. Check: `mvn -version` prints `Apache Maven 3.9.16` in its first line.
11. Download `https://github.com/premake/premake-core/releases/download/v5.0.0-beta7/premake-5.0.0-beta7-macosx.tar.gz` into `./downloads`. The SHA-256 is `f7a6d4978960aefbc0b2c522f211eedf014e6a2783b04a096c3716213c1bff67`.
12. Check: `shasum -a 256 downloads/premake-5.0.0-beta7-macosx.tar.gz` prints the SHA-256 above.
13. Run `tar -xzf downloads/premake-5.0.0-beta7-macosx.tar.gz -C bin premake5`.
14. Check: `premake5 --version` prints a version, and `lipo -archs bin/premake5` includes `arm64`.
15. Download these files from `https://ftpmirror.gnu.org/gnu/` into `./downloads`:
    - `m4/m4-1.4.19.tar.xz`, SHA-256 `63aede5c6d33b6d9b13511cd0be2cac046f2e70fd0a07aa9573a04a82783af96`.
    - `autoconf/autoconf-2.72.tar.xz`, SHA-256 `ba885c1319578d6c94d46e9b0dceb4014caafe2490e437a0dbca3f270a223f5a`.
    - `automake/automake-1.16.5.tar.xz`, SHA-256 `f01d58cd6d9d77fbdca9eb4bbd5ead1988228fdb73d6f7a201f5f8d6b118b469`.
    - `libtool/libtool-2.4.7.tar.xz`, SHA-256 `4f7f217f057ce655ff22559ad221a0fd8ef84ad1fc5fcb6990cecc333aa1635d`.
16. Check: `shasum -a 256` of each file prints the SHA-256 above.
17. Build and install the four packages in the order m4, autoconf, automake, libtool. For each package do these three actions:
    1. Unpack the file into `./.build-tmp/autotools`. The result is a directory such as `./.build-tmp/autotools/m4-1.4.19`.
    2. Run `(cd <unpacked directory> && ./configure --prefix=$ROOT/bin/autotools && make && make install)`. `$ROOT` is the absolute path of the root. For libtool add `--program-prefix=g`. The libtool tools are then `glibtool` and `glibtoolize`, so they do not hide Apple's `libtool`.
    3. Run the link command: `for f in bin/autotools/bin/*; do ln -sf "autotools/bin/$(basename "$f")" "bin/$(basename "$f")"; done`.
18. Create the file `./bin/autotools/bin/makeinfo`. It contains `#!/bin/sh` and `exit 0`, and has the execute permission. libffi builds its documentation with `makeinfo`, which JNA does not use. Run the link command again.
19. Check: `autoreconf --version` prints a version. `command -v glibtoolize makeinfo` prints two paths.

Background for the link command:

- It links every file of `./bin/autotools/bin` into `./bin`, with relative links, in the same way as `ant`.
- After the link command, the build of autoconf finds the new `m4` through `./bin` in `$PATH`. The build of automake finds the new `autoconf` the same way.

## Task 3: Libraries in the game jar

The eight libraries are files in the game jar. Five groups replace them. Each group updates the game jar with `jar uf`. Use one `-C <dir> <file>` pair for each file.

| Group | Libraries |
|---|---|
| A: LibGDX | `libgdx.dylib`, `libgdx-controllers-desktop.dylib`, `libgdx-freetype.dylib` |
| B: lwjgl | `liblwjgl.dylib`, `openal.dylib` |
| C: Steamworks | `libsteamworks4j.dylib` |
| D: JInput | `libjinput-osx.jnilib` |
| E: JNA | `com/sun/jna/darwin/libjnidispatch.jnilib` |

Replace only the eight libraries. Do not change the 64 libraries. Do not change any `.sha1` file in the game jar.

Background:

- LibGDX 1.9.5 has a class `SharedLibraryLoader`. It requests the names with `64` only when `os.arch` is exactly `amd64` or `x86_64`.
- On an arm64 JRE, `os.arch` is `aarch64`. The loader then requests the names without `64`.
- The loader names its temporary extraction directory with a CRC32 of the library bytes. It does not read `.sha1` files.
- Because of this, the game uses a changed library without a change to its `.sha1` file.

### Group A: LibGDX

This group builds `libgdx.dylib`, `libgdx-freetype.dylib` and `libgdx-controllers-desktop.dylib`.

1. Download `https://github.com/libgdx/libgdx/archive/refs/tags/1.9.5.zip` into `./downloads` as `libgdx-1.9.5.zip`. The SHA-256 is `d373dcf84b56cc2d4bfc6d529570efcc2fdeb805af08cee5ddf245f374ef4dba`.
2. Check: `shasum -a 256 downloads/libgdx-1.9.5.zip` prints the SHA-256 above.
3. Unzip it in the root. The result is `./libgdx-1.9.5`.
4. Copy `./build-apple-silicon.sh` to `./libgdx-1.9.5/`.
5. Check: `realpath "$(command -v java)"` prints the absolute path of `./zulu8-jdk/bin/java` (Task 1, step 6), and `ant -version` prints a version (Task 2, step 6).
6. Run `(cd libgdx-1.9.5 && ./build-apple-silicon.sh)`. The script uses `ant` from `$PATH`.
7. Check: `./libgdx-1.9.5/bin` contains `libgdx.dylib`, `libgdx-freetype.dylib` and `libgdx-controllers-desktop.dylib`. The names have no `64`. `file` prints `arm64` for each.
8. Add the three libraries to the game jar:

```
jar uf SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar -C libgdx-1.9.5/bin libgdx.dylib -C libgdx-1.9.5/bin libgdx-freetype.dylib -C libgdx-1.9.5/bin libgdx-controllers-desktop.dylib
```

What `build-apple-silicon.sh` does. It does these actions for each of the three modules `gdx`, `gdx-freetype` and `gdx-controllers-desktop`:

- It creates `build-macosx-arm.xml` from the adjacent `build-macosx64.xml`. It does this only if `build-macosx-arm.xml` does not exist. The new file has these changes: library names without `64`, `-arch arm64` instead of `-arch x86_64`, and minimum macOS version 10.11.
- It runs `ant`.
- It copies the new libraries to `bin`.

In the `gdx-freetype` module it also comments out the `#if` on line 218 and the `#endif` on line 220 of `extensions/gdx-freetype/jni/freetype-2.6.2/src/gzip/zconf.h`. Freetype does not compile without this change. The script makes this change. The agent does not edit the file.

### Group B: lwjgl

This group installs `liblwjgl.dylib` and `openal.dylib`. They are prebuilt arm64 files.

1. Download these two files into `./downloads`. They come from the repository `https://github.com/ankleBowl/m1-multimc-hack-1.8/tree/3ce8d234dc44d68597bf5a4d1e2873613b54fde2/lwjglnatives`. The URLs name the commit `3ce8d234dc44d68597bf5a4d1e2873613b54fde2`:
   - `https://raw.githubusercontent.com/ankleBowl/m1-multimc-hack-1.8/3ce8d234dc44d68597bf5a4d1e2873613b54fde2/lwjglnatives/liblwjgl.dylib`, saved as `liblwjgl.dylib`. The SHA-256 is `635418fde4ca91fd7b19f381fabf70a0b26bd82cd804143b47dcd7a7d71c3919`.
   - `https://raw.githubusercontent.com/ankleBowl/m1-multimc-hack-1.8/3ce8d234dc44d68597bf5a4d1e2873613b54fde2/lwjglnatives/libopenal.dylib`, saved as `openal.dylib`. The SHA-256 is `c6f9fef7c547e46991b03edee34ba56a5cc83659cd88faae7b089d8a78556a29`.
2. Check: `shasum -a 256` of each file prints the SHA-256 above.
3. Check: `file` prints `arm64` for `./downloads/liblwjgl.dylib` and for `./downloads/openal.dylib`.
4. Add both files to the game jar:

```
jar uf SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar -C downloads liblwjgl.dylib -C downloads openal.dylib
```

Background notes:

- The commit history of the repository says the binaries come from Lunar Client. Its README says "Apple Silicon native libraries from lunar client". No independent source supports this. The binaries have no license. They are third-party binaries. Nobody audited them.
- `liblwjgl.dylib` exports the same 2,357 JNI symbols as the original x86_64 build of the game.
- `openal.dylib` is OpenAL Soft 1.21.0. It exports every OpenAL symbol that the original exports.
- The arm64 Zulu 8 JRE runs the game's own LWJGL 2.9.2 classes. With these libraries, the native-version check passes. `AL.create()` opens the default audio device.

Alternatives. These are not part of the build. The user can choose them later.

- Option 1 (current): the prebuilt files above.
- Option 2: build `liblwjgl.dylib` from source. Use the shadowfacts fork `https://github.com/shadowfacts/lwjgl2-arm64`. The fork is upstream LWJGL 2 master plus one arm64 commit.
  - The agent built it in `./lwjgl-shadowfacts/lwjgl` with a Zulu 17 JDK.
  - The commands are `ant generate-all compile`, then `ant compile_native`. The result is `libs/macosx/liblwjgl.dylib`.
  - It exports 2,358 JNI symbols. These are the 2,357 original symbols plus `MacOSXSysImplementation_openURL` from the fork.
  - The fork wraps AppKit calls in `dispatch_sync`. It also disables high-DPI mode. This may affect the Retina settings.
- Option 3: build OpenAL Soft for arm64 from source. The original is a custom build from `kcat/openal-soft`. The fork does not help here. Its committed `libs/macosx/openal.dylib` is OpenAL Soft 1.15.1 (2013). It contains only i386 and x86_64 code.

### Group C: Steamworks (the game)

This group builds `libsteamworks4j.dylib` from steamworks4j 1.9.0 and SDK 1.53a.

1. Check: `steamworks_sdk_153a.zip` is in the root. If it is not, stop and tell the user.
2. Download `https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.9.0.zip` into `./downloads` as `steamworks4j-1.9.0.zip`. The SHA-256 is `96b42fad3806695fa850bb20ba36ecc2643daa7670b0380ae20b52b47df5bc12`.
3. Check: `shasum -a 256 downloads/steamworks4j-1.9.0.zip` prints the SHA-256 above.
4. Unzip it in the root. The result is `./steamworks4j-1.9.0`.
5. Extract `steamworks_sdk_153a.zip` into `./steamworks-sdk-153a`. The result is `./steamworks-sdk-153a/sdk`.
6. Create `./steamworks4j-1.9.0/sdk`.
7. Copy `./steamworks-sdk-153a/sdk/public` to `./steamworks4j-1.9.0/sdk/public`. Copy the whole directory.
8. Copy `./steamworks-sdk-153a/sdk/redistributable_bin` to `./steamworks4j-1.9.0/sdk/redistributable_bin`. Copy the whole directory.
9. Check: `mvn -version` prints Maven 3.9.x (Task 2, step 10), and `premake5 --version` prints a version (Task 2, step 14).
10. Run `(cd steamworks4j-1.9.0 && mvn compile)`. Compile the whole project. Do not use `-pl`. The result is the directory `steamworks4j-1.9.0/java-wrapper/target/classes`.
11. Run `(cd steamworks4j-1.9.0 && mvn -pl jnigen exec:java -Dexec.mainClass="com.codedisaster.steamworks.jnigen.JNICodeGenerator")`.
12. Check: `ls steamworks4j-1.9.0/java-wrapper/src/main/native/*.cpp | wc -l` prints `38`.
13. Edit `steamworks4j-1.9.0/java-wrapper/src/main/native/com.codedisaster.steamworks.SteamUtilsNative.cpp`. Line 223 is in the body of `dismissFloatingGamepadTextInput`. Replace `return SteamUtils()->DismissFloatingGamepadTextInput();` with `return false;`.
14. Check: `grep -n 'return false;' steamworks4j-1.9.0/java-wrapper/src/main/native/com.codedisaster.steamworks.SteamUtilsNative.cpp` prints exactly one line, and that line is 223.
15. Copy `./build-osx-arm64.lua` and `./build-osx.sh` to `./steamworks4j-1.9.0/build-natives`. This replaces the existing `build-osx.sh`.
16. Run `(cd steamworks4j-1.9.0/build-natives && ./build-osx.sh)`. `premake5` must be in `$PATH`.
17. Check: `lipo -archs` on the build output `steamworks4j-1.9.0/build-natives/bin/ReleaseDLL/libsteamworks4j.dylib` prints `arm64` and nothing else. The JNI exports must also match the original x86_64 library. There are 347 exports. Use these commands:

```
unzip -p backup-x64/desktop-1.0.jar libsteamworks4j.dylib > /tmp/orig.dylib
nm -arch x86_64 -gU /tmp/orig.dylib | awk '{print $3}' | grep _Java_ | sort > /tmp/orig.txt
nm -gU steamworks4j-1.9.0/build-natives/bin/ReleaseDLL/libsteamworks4j.dylib | awk '{print $3}' | grep _Java_ | sort > /tmp/new.txt
diff /tmp/orig.txt /tmp/new.txt && wc -l < /tmp/new.txt
```

The `diff` prints nothing. The `wc -l` prints `347`.

18. Add the library to the game jar:

```
jar uf SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar -C steamworks4j-1.9.0/build-natives/bin/ReleaseDLL libsteamworks4j.dylib
```

Background:

- The native build needs the headers in `sdk/public/steam` and the file `sdk/redistributable_bin/osx/libsteam_api.dylib`.
- The Maven `pom.xml` files also name files of other platforms. These files are in `sdk/redistributable_bin` and `sdk/public/steam/lib`. For this reason, steps 7 and 8 copy both directories whole. The other parts of the SDK are not used.
- The generator does not change a `.cpp` file that already exists. If the agent runs it again, the edit in step 13 stays in place.

### Group D: JInput

The game jar contains JInput 2.0.5 (gdx-controllers-desktop uses it for controllers). Its Mac library is `libjinput-osx.jnilib`. It is a top-level entry of the game jar. The original has the architectures ppc, i386 and x86_64, so the arm64 JRE cannot load it. JInput then finds no controllers. This group builds an arm64 version.

Background:

- GitHub has no tag for JInput 2.0.5. Maven Central has `jinput-2.0.5-sources.jar`. It contains the C sources of the Mac library and the generated JNI headers.
- The sources jar has no build file for the native library. `build-jinput-osx.sh` holds the `clang` command. It compiles the four Mac C files and `plugins/common/src/native/util.c`. The Mac C files need `util.c` for `newJObject` and `throwIOException`. It links CoreFoundation, IOKit and CoreServices. It does not link `JavaVM.framework`, which the original library links.
- `macosxutil.c` uses `AbsoluteToNanoseconds`. It is deprecated since macOS 10.8. The script switches off the warning. The agent did not test the event timestamps on Apple Silicon.
- Some devices fail to open with `Device open failed: -536870203` (`kIOReturnNotPermitted`). The agent thinks this is the macOS Input Monitoring permission. The agent did not test a game controller.

Steps:

1. Download `https://repo1.maven.org/maven2/net/java/jinput/jinput/2.0.5/jinput-2.0.5-sources.jar` into `./downloads`. The SHA-1 is `82604cfeb87b9ab70ed70aa19a137de8ceb21504` (published by Maven Central). The SHA-256 is `4683e1a256f1512224157dd55c1422127c3a07985842a47e203361df8bdc1e2d`.
2. Unzip it into `./jinput-2.0.5`.
3. Check: `./jinput-2.0.5/plugins/OSX/src/native/macosxutil.c` and `./jinput-2.0.5/plugins/common/src/native/util.c` exist.
4. Check: `echo "$JAVA_HOME"` prints the absolute path of `./zulu8-jdk` (Task 1, step 7).
5. Run `./build-jinput-osx.sh`. The result is `./jinput-2.0.5/build/libjinput-osx.jnilib`.
6. Check: `lipo -archs` on the build output prints `arm64` and nothing else. The JNI exports must also match the original x86_64 library. There are 17 exports. Use these commands:

```
unzip -p backup-x64/desktop-1.0.jar libjinput-osx.jnilib > /tmp/orig-jinput.jnilib
nm -arch x86_64 -gU /tmp/orig-jinput.jnilib | awk '{print $3}' | grep _Java_ | sort > /tmp/orig-jinput.txt
nm -gU jinput-2.0.5/build/libjinput-osx.jnilib | awk '{print $3}' | grep _Java_ | sort > /tmp/new-jinput.txt
diff /tmp/orig-jinput.txt /tmp/new-jinput.txt && wc -l < /tmp/new-jinput.txt
```

The `diff` prints nothing. The `wc -l` prints `17`.

7. Add the library to the game jar.

```
jar uf SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar -C jinput-2.0.5/build libjinput-osx.jnilib
```

Notes (not steps):

Status: the game jar contains this library. The agent ran JInput's `DefaultControllerEnvironment` on the arm64 Zulu 8 JRE with this library in `java.library.path`. It loaded the OSX plugin and listed the keyboards and mice. The agent did not test it inside the game.

### Group E: JNA

The game jar contains JNA 4.5.1 (the discord-rpc wrapper uses it). Its Mac library is `com/sun/jna/darwin/libjnidispatch.jnilib`. The original has the architectures i386 and x86_64, so the arm64 JRE cannot load it. This group builds an arm64 version. The Java classes of JNA do not change.

Background:

- JNA 4.5.1 expects a native library that matches its own API (`jni.md5 74e8f8e3...`, native version 5.2.0). A library from a newer JNA release does not fit. Therefore the agent builds the library from the JNA 4.5.1 source.
- The libffi of JNA 4.5.1 has no arm64 macOS support. `build-jna-osx.sh` replaces it with libffi 3.4.4 from the JNA 5.14.0 source. It also replaces the native `Makefile` with the one from JNA 5.8.0, which has the arm64 macOS section. It sets the deployment target in it to 11.0.
- libffi needs `autoreconf`. macOS does not have it. See Task 2 for the autotools in `./bin`. The script stops if `autoreconf`, `glibtoolize` or `makeinfo` is not in `$PATH`.
- The assembler of the current Xcode rejects the `.cfi` directives in the aarch64 assembly of libffi (`invalid CFI advance_loc expression`). The script sets `gcc_cv_as_cfi_pseudo_op=no`, so libffi builds without them. The agent did not check whether this changes stack unwinding through libffi frames.
- `ant native` also builds the JNA test library. It does not compile with the current Xcode. The script ignores the exit status of `ant` and checks that `libjnidispatch.jnilib` exists.

Steps:

1. Download these three files into `./downloads`, and unzip each one into the root. The results are `./jna-4.5.1`, `./jna-5.8.0` and `./jna-5.14.0`.
   - `https://github.com/java-native-access/jna/archive/refs/tags/4.5.1.zip`. The SHA-256 is `77ccf60a7baf28065eb323ec1ad9341a3bf19afc09740d9c6dfbf607a9a2b43a`.
   - `https://github.com/java-native-access/jna/archive/refs/tags/5.8.0.zip`. The SHA-256 is `edc464931ca8d8b775f4d89ff2859c7884ededd60c527425aecd11e5ed0098f1`.
   - `https://github.com/java-native-access/jna/archive/refs/tags/5.14.0.zip`. The SHA-256 is `337711728335f1e0be0dcdb7df40ce89c1ecc3bf889eb228036f816502bd8b97`.
2. Check: `echo "$JAVA_HOME"` prints the absolute path of `./zulu8-jdk` (Task 1, step 7).
3. Run `./build-jna-osx.sh`. The result is `./jna-4.5.1/build/jar-stage/com/sun/jna/darwin/libjnidispatch.jnilib`.
4. Check: `lipo -archs` on the build output prints `arm64` and nothing else. The JNI exports must also match the original library. There are 70 exports. Use these commands:

```
unzip -p backup-x64/desktop-1.0.jar com/sun/jna/darwin/libjnidispatch.jnilib > /tmp/orig-jna.jnilib
nm -arch x86_64 -gU /tmp/orig-jna.jnilib | awk '{print $3}' | grep Java_ | sort > /tmp/orig-jna.txt
nm -gU jna-4.5.1/build/jar-stage/com/sun/jna/darwin/libjnidispatch.jnilib | awk '{print $3}' | grep Java_ | sort > /tmp/new-jna.txt
diff /tmp/orig-jna.txt /tmp/new-jna.txt && wc -l < /tmp/new-jna.txt
```

The `diff` prints nothing. The `wc -l` prints `70`.

5. Add the library to the game jar. Do not change the `.sha1` files.

```
jar uf SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar -C jna-4.5.1/build/jar-stage com/sun/jna/darwin/libjnidispatch.jnilib
```

6. Check: `unzip -p SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar com/sun/jna/darwin/libjnidispatch.jnilib | file -` prints `arm64`.

Notes (not steps):

Status: the game jar contains this library. The agent ran a test program on the arm64 Zulu 8 JRE. The class path had this library first, then the JNA classes of the game jar. The program printed `JNA 4.5.1 native 5.2.0`, called `getpid` from libc, and sorted an array with `qsort` and a Java callback. The callback is a libffi closure. The agent did not test it inside the game.


## Task 4: Check the game jar

1. Check: `unzip -p SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar META-INF/MANIFEST.MF` prints a line that starts with `Main-Class`.
2. Run these commands:

```
unzip -v SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar | awk 'NR>3 && NF>=8 {print $7, $8}' | sort > /tmp/new-jar.txt
unzip -v backup-x64/desktop-1.0.jar | awk 'NR>3 && NF>=8 {print $7, $8}' | sort > /tmp/orig-jar.txt
diff /tmp/orig-jar.txt /tmp/new-jar.txt
```

3. Check: the `diff` lists exactly the eight libraries. Each library appears twice: once with `<` and once with `>`.
4. Check: for each library `<name>`, run `unzip -p SlayTheSpireArm.app/Contents/Resources/desktop-1.0.jar <name> | file -`. It prints `arm64` for each of the eight libraries. For each of `libgdx64.dylib`, `libgdx-freetype64.dylib` and `libgdx-controllers-desktop64.dylib`, it prints `x86_64`.

## Task 5: Native launcher

The file `SlayTheSpireArm.app/Contents/MacOS/SlayTheSpire` is the launcher of the app.

- The original launcher is a thin x86_64 Mach-O file. It runs `jre/bin/java -jar desktop-1.0.jar`. The file `Contents/MacOS/launcher_opts.toml` configures this command.
- If the launcher stays x86_64, macOS shows the app as an Intel app. The app needs Rosetta although the JRE is native.
- The original launcher is a closed-source Rust program. Therefore `launcher.c` replaces it.

`launcher.c` is a small C program. It does these actions:

- It reads `launcher_opts.toml`. The keys are `program`, `args` and `working_dir`. It uses the defaults of the original launcher.
- It changes directory to `working_dir`.
- It runs the JRE with `exec`. It passes extra command-line arguments to the JRE.

It does not write `launcher.log`.

Steps:

1. Run `clang -Wall -O2 -arch arm64 -mmacosx-version-min=11.0 launcher.c -o SlayTheSpire`. This creates `./SlayTheSpire` in the root.
2. Run `cp SlayTheSpire SlayTheSpireArm.app/Contents/MacOS/SlayTheSpire`.
3. Check: `file SlayTheSpireArm.app/Contents/MacOS/SlayTheSpire` prints `arm64`.
4. Ask the user to start `SlayTheSpireArm.app`.
5. Check: the user reports that the main menu of the game appears.

Notes (not steps):

Status: the app contains this launcher. The game runs with it. The originals are in `./backup-x64`.

## Task 6: ModTheSpire launcher (the MTS jar)

The app runs the MTS jar when the user starts the game with mods.

Background:

- The MTS jar contains its own older steamworks4j. Its version is 1.6.2. The version can be read in `META-INF/maven/.../pom.properties` inside the MTS jar. The game uses steamworks4j 1.9.0.
- The JNI function names of the two versions are different. Therefore the 1.9.0 `libsteamworks4j.dylib` does not fit the MTS jar. The agent must build `libsteamworks4j.dylib` from the 1.6.2 source.
- steamworks4j 1.6.2 builds with SDK 1.39 headers. steamworks4j 1.9.0 needs SDK 1.53a headers.
- The MTS jar also contains an old `libsteam_api.dylib`. It has only i386 and x86_64 code. The agent must replace it with the `libsteam_api.dylib` of SDK 1.53a. That file has an arm64 slice. The `libsteam_api.dylib` of SDK 1.39 has no arm64 slice.

Use the tools of Task 1 and Task 2. Before step 1, check: `command -v java mvn premake5` prints three paths, and `JAVA_HOME` is the absolute path of `./zulu8-jdk`.

Steps:

1. Download `https://github.com/code-disaster/steamworks4j/archive/refs/tags/1.6.2.zip` into `./downloads` as `steamworks4j-1.6.2.zip`. The SHA-256 is `6fed86c4d124ebf94e9f2b2d4a4ea5956cd0bd959bf2b17cf8956133b3253b42`.
2. Check: `shasum -a 256 downloads/steamworks4j-1.6.2.zip` prints the SHA-256 above.
3. Unzip it in the root. The result is `./steamworks4j-1.6.2`.
4. Extract `steamworks_sdk_139.zip` into `./steamworks-sdk-139`.
5. Copy `./steamworks-sdk-139/sdk/public` into `./steamworks4j-1.6.2/sdk/public`. Copy the whole directory.
6. Copy `./steamworks-sdk-153a/sdk/redistributable_bin/osx/libsteam_api.dylib` to `./steamworks4j-1.6.2/sdk/redistributable_bin/osx/libsteam_api.dylib`. This file is from SDK 1.53a.
7. Check: `lipo -archs` on the new `libsteam_api.dylib` lists `arm64`.
8. Run `(cd steamworks4j-1.6.2 && mvn -q compile)`.
9. Generate the JNI C++. In steamworks4j 1.6.2, `mvn exec:java` does not work. The generator uses paths relative to the working directory. Run these two commands:

```
(cd steamworks4j-1.6.2 && mvn -q -pl jnigen dependency:build-classpath -Dmdep.outputFile="$PWD/jnigen.cp")
(cd steamworks4j-1.6.2/java-wrapper && java -cp "$(cat ../jnigen.cp):../jnigen/target/classes" com.codedisaster.steamworks.jnigen.JNICodeGenerator)
```

10. Check: the directory `steamworks4j-1.6.2/java-wrapper/src/main/native` now contains files named `com.codedisaster.steamworks.*.cpp`.
11. Run `./fix-intp.sh steamworks4j-1.6.2/java-wrapper/src/main/native`. Run it again after every run of step 9. The section "Why `fix-intp.sh` is necessary" explains it.
12. Copy `./build-osx-arm64.lua` and `./build-osx.sh` to `./steamworks4j-1.6.2/build-natives`. This replaces the existing `build-osx.sh`.
13. Run `(cd steamworks4j-1.6.2/build-natives && ./build-osx.sh)`.
14. Check: `lipo -archs` on the build output `steamworks4j-1.6.2/build-natives/bin/ReleaseDLL/libsteamworks4j.dylib` prints `arm64` and nothing else. The JNI exports must also match the original x86_64 library. There are 330 exports. Use these commands:

```
unzip -p backup-x64/mts-launcher.jar libsteamworks4j.dylib > /tmp/orig-mts.dylib
nm -arch x86_64 -gU /tmp/orig-mts.dylib | awk '{print $3}' | grep _Java_ | sort > /tmp/orig-mts.txt
nm -gU steamworks4j-1.6.2/build-natives/bin/ReleaseDLL/libsteamworks4j.dylib | awk '{print $3}' | grep _Java_ | sort > /tmp/new-mts.txt
diff /tmp/orig-mts.txt /tmp/new-mts.txt && wc -l < /tmp/new-mts.txt
```

The `diff` prints nothing. The `wc -l` prints `330`.

15. Add both libraries to the MTS jar. Do not change the `.sha1` files in the MTS jar.

```
jar uf SlayTheSpireArm.app/Contents/Resources/mts-launcher.jar -C steamworks4j-1.6.2/build-natives/bin/ReleaseDLL libsteamworks4j.dylib -C steamworks-sdk-153a/sdk/redistributable_bin/osx libsteam_api.dylib
```

16. Check: for each name `<name>`, run `unzip -p SlayTheSpireArm.app/Contents/Resources/mts-launcher.jar <name> | file -`. For `libsteamworks4j.dylib` it prints `arm64`. For `libsteam_api.dylib` the output includes `arm64`.

### Why `fix-intp.sh` is necessary

- The generated C++ returns pointers with the cast `(intp)`.
- The SDK 1.39 headers define `intp` as a 32-bit `int`.
- Because of this, clang stops with the error `cast from pointer to smaller type 'intp'`.
- The Java side holds these pointers as `long`.
- Therefore `./fix-intp.sh` changes each `(intp)` cast to `(jlong)(intptr_t)`. This type has the width of a pointer.
- The script prints how many files it changed. The script is safe to run again.


## Other work

- Libraries that stay x86_64:
  - `mts-launcher.jar`: `openal.dylib`. The MTS jar works with this library. It needs no replacement.
  - `mod-uploader.jar`: `libsteamworks4j.dylib`, `libsteam_api.dylib` and `openal.dylib`. They have no arm64 code. Most users do not need this jar. It is out of scope.
  - `desktop-1.0.jar`: `darwin/libdiscord-rpc.dylib` (see the next item). The agent did not test the features that use it.
- discord-rpc: the game jar still has `darwin/libdiscord-rpc.dylib`. It is an x86_64 library. It can be replaced in future work. It also depends on the JNA native library for arm64, supplied in Group E.

- Code signing is optional. You do not need it to run the game on this Mac. The agent tested this: the game runs when the app has no bundle-level signature.
- Apple Silicon requires a signature on all arm64 code. Every arm64 binary has one:
  - The linker adds an ad-hoc signature to the launcher and to the libraries that the agent builds.
  - Azul signs the Zulu JRE.
  - Valve signs `libsteam_api.dylib`.
- macOS does not check the bundle seal when the user starts the app on this Mac. The signature of the original app covers only the Mach-O file (`Info.plist=not bound`). Therefore `codesign -v` fails with "invalid Info.plist" before any of our changes.
- Sign the app only to share it with other Macs. A downloaded app has the quarantine flag. Gatekeeper checks it. A proper release needs a Developer ID signature and notarization. This project does not set up either one.
- Do not use `codesign --deep`. It replaces the valid signatures of Azul and Valve with ad-hoc signatures.
- The command `codesign --force -s - SlayTheSpireArm.app` signs the plist and the resources of the bundle. It keeps the nested signatures. The agent did not test this command.

## Automated build (`build-all.sh`)

The script `build-all.sh` does Task 0 to Task 6, except the step that starts the game (Task 5, step 4).

How to run it:

- Put `SlayTheSpireArm.app` and all provided files in the root.
- Run `./build-all.sh` from the root.
- The script asks no questions. It does the tasks in the order of this document. The order is Task 0, Task 1, Task 2, Task 3 (Groups A to E), Task 4, Task 5, Task 6.
- It ends with the patched app.

The script writes these directories in the root: `./backup-x64`, `./bin`, `./downloads`, `./logs`, `./zulu8-jdk`, `./steamworks-sdk-153a`, `./steamworks-sdk-139`, `./.build-tmp` and the unpacked source directories. 

Guardrails:

- Before it changes anything, the script checks for these items: an Apple Silicon Mac, full Xcode, `curl`, `unzip`, `tar`, the provided files and the two SDK zip files. It also checks `make` and `perl`, which the autotools build needs. If one is missing, the script stops with a message.
- If the app is already patched, the script stops. It changes nothing.
- The script copies the originals to `./backup-x64` before it changes the app. It never overwrites a backup. An existing backup must be identical to the app. If it is not, the script stops. This protects against a backup of another game version.
- The script checks the SHA-256 of each download. The agent recorded some hashes (the GitHub source archives and the JInput source jar) on the first download. The script pins the LWJGL files to one commit. If a checksum is wrong, the script stops.
- The script checks that `jar` is the one from the Zulu 8 JDK before it changes any jar.
- The script unpacks each archive in a temporary directory and then moves the result. An interrupted run does not leave a half-filled directory.
- Each Check step in this document is an assertion in the script. This includes the architectures, the export counts (347, 17, 70 and 330), the edit `return false;`, and the entries of the game jar. The game jar must have the same entries as the original. Only the eight libraries may differ. The first failure stops the script.
- Build output goes to `./logs/<step>.log`. If a step fails, the script prints the last lines of its log.

If a run fails, the app can be partly patched. The app is only a copy, so this is acceptable. To run the script again, do one of these actions first:

- Restore the originals from `./backup-x64` into the app.
- Use a fresh copy of the app.

The script reuses the downloads and the extracted sources.

The script does not start the game. The script does not sign the app.
