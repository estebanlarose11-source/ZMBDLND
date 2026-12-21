#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
src=unreal/ZMBLAND/Source/ZMBLAND
for t in unreal/Tests/test_*.cpp; do
    c++ -std=c++17 -Wall -Wextra -Werror -I"$src" -I"$src/Monde" -I"$src/Zombies" "$t" -o "$d/essai"
    "$d/essai"
done
python3 unreal/Tests/verifier_reprise.py
python3 unreal/Tests/verifier_import_leger.py
