#!/usr/bin/env bash
# libdiscord-rpc 3.4.0, with RapidJSON 1.1.0, as upstream builds it.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/../../scripts/lib.sh"
fetch_source discord-rpc-3.4.0 https://github.com/discord/discord-rpc/archive/refs/tags/v3.4.0.tar.gz \
  e13427019027acd187352dacba6c65953af66fdf3c35fcf38fc40b454a9d7855
fetch_source rapidjson-1.1.0 https://github.com/Tencent/rapidjson/archive/refs/tags/v1.1.0.tar.gz \
  bf7ced29704a1e696fbccf2a2b4ea068e7774fa37f6d7dd4039d0787f8bed98e
discord=$src/discord-rpc-3.4.0
flags=("${mac_flags[@]}" -O2 -DNDEBUG -fPIC -DDISCORD_OSX -DDISCORD_DYNAMIC_LIB -DDISCORD_BUILDING_SDK
  -I"$discord/include" -isystem "$src/rapidjson-1.1.0/include")
clang "${flags[@]}" -c "$discord/src/discord_register_osx.m" -o "$discord/register.o"
clang++ -std=c++14 "${flags[@]}" -dynamiclib "$discord"/src/{discord_rpc,rpc_connection,serialization,connection_unix}.cpp "$discord/register.o" \
  -framework AppKit -install_name @rpath/libdiscord-rpc.dylib -o "$discord/libdiscord-rpc.dylib"
deliver "$discord/libdiscord-rpc.dylib" "$game_jar" darwin/libdiscord-rpc.dylib
