#!/usr/bin/env bash
# Runs the test suite in the engine. Without a window or sound
cd "$(dirname "$0")" || exit 1

engine=${NEKOMATA:-nekomata}

# Warns when the engine is older than .nekomata-version, or has a newer major version.
needed=$(<.nekomata-version)
installed=$("$engine" --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1)
oldest=$(printf '%s\n' "$needed" "$installed" | sort -V | head -n 1)
if [[ $oldest != "$needed" || ${installed%%.*} != "${needed%%.*}" ]]; then
   echo "WARNING: the game needs Nekomata $needed or a later ${needed%%.*}.x, and this is ${installed:-unknown}" >&2
fi

output=$(timeout "${1:-30}" "$engine" check tests.lua 2>&1)
if grep -q "^TESTS OK" <<<"$output"; then
   grep "^TESTS" <<<"$output"
else
   grep -v "^ALSA" <<<"$output"
   exit 1
fi
