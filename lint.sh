#!/usr/bin/env bash
# Runs the Lua linter on this repository, or on the full copy of it in the folder given. Fails on any warning
cd "$(dirname "$0")" || exit 1

linter=${LUA_LANGUAGE_SERVER:-lua-language-server}
pinned=$(<.lua-language-server-version)
download=https://github.com/LuaLS/lua-language-server/releases/tag/$pinned

if ! command -v "$linter" >/dev/null; then
   echo "The linter, lua-language-server, isn't installed. Get $pinned from" >&2
   echo "$download and add its bin folder to PATH." >&2
   exit 1
fi

# Another version can report other warnings than CI does.
installed=$("$linter" --version)
if [[ $installed != "$pinned" ]]; then
   echo "WARNING: CI uses lua-language-server $pinned, and this is ${installed:-unknown}: $download" >&2
fi

logs=$(mktemp -d) || exit 1
trap 'rm -rf "$logs"' EXIT
folder=${1:-$PWD}
output=$("$linter" --check="$folder" --checklevel=Warning --check_format=pretty --logpath="$logs" 2>&1)
status=$?
# Leaves out the progress bar, the colors and the folder.
tr '\r' '\n' <<<"$output" | sed $'s/\e\\[[0-9;]*m//g' | sed "s|^$folder/||" | grep -vE '^ *$|^>+=* |^Initializing'
exit "$status"
