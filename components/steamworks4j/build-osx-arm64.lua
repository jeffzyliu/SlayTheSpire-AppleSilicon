solution "steamworks4j-arm64"
	configurations { "ReleaseDLL" }

	buildoptions { "-std=c++0x", "-Wall", "--target=aarch64-apple-macos11.0" }

	sysincludedirs {
		"../java-wrapper/src/main/native",
		"../java-wrapper/src/main/native/include/jni",
		"../java-wrapper/src/main/native/include/jni/mac",
		"../sdk/public",
		"../sdk/public/steam"
	}

	-- X64BITS: without it, the headers of SDK 1.39 cut pointers to 32 bits on arm64
	defines { "NDEBUG", "MACOSX", "X64BITS" }
	optimize "On"
	-- -S: no debug information, which holds local paths
	linkoptions { "-Wl,-S", "-framework CoreFoundation", "--target=aarch64-apple-macos11.0" }
	architecture "aarch64"

	project "steamworks4j-arm64"
		kind "SharedLib"
		language "C++"
		files { "../java-wrapper/src/main/native/**.h", "../java-wrapper/src/main/native/**.cpp" }
		libdirs { "../sdk/redistributable_bin/osx" }
		links { "steam_api" }
