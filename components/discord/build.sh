#!/usr/bin/env bash
# libdiscord-rpc 3.4.0, with RapidJSON 1.1.0, as upstream builds it.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
fetch https://github.com/discord/discord-rpc/archive/refs/tags/v3.4.0.tar.gz \
  e13427019027acd187352dacba6c65953af66fdf3c35fcf38fc40b454a9d7855 discord-rpc-3.4.0.tar.gz
unpack "$fetched" "$src/discord"
fetch https://github.com/Tencent/rapidjson/archive/refs/tags/v1.1.0.tar.gz \
  bf7ced29704a1e696fbccf2a2b4ea068e7774fa37f6d7dd4039d0787f8bed98e rapidjson-1.1.0.tar.gz
unpack "$fetched" "$src/rapidjson"
rpc=$src/discord/src
flags=(-arch arm64 -mmacosx-version-min=11.0 -O2 -DNDEBUG -fPIC -DDISCORD_OSX -DDISCORD_DYNAMIC_LIB -DDISCORD_BUILDING_SDK
  -I"$src/discord/include" -isystem "$src/rapidjson/include")
clang "${flags[@]}" -c "$rpc/discord_register_osx.m" -o "$src/discord/register.o"
clang++ -std=c++14 "${flags[@]}" -dynamiclib "$rpc"/{discord_rpc,rpc_connection,serialization,connection_unix}.cpp "$src/discord/register.o" \
  -framework AppKit -install_name @rpath/libdiscord-rpc.dylib -o "$src/discord/libdiscord-rpc.dylib"
deliver "$src/discord/libdiscord-rpc.dylib" "$game_jar" darwin/libdiscord-rpc.dylib
