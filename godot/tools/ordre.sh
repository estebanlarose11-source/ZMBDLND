#!/bin/sh
# L'ordre dans lequel le jeu lit ses fichiers au lancement → tools/ordre.txt (pour tools/fluide.py). À refaire quand on
# ajoute des objets. Il faut strace.
set -e
cd "$(dirname "$0")/.."
T=$(mktemp); ICI=$(pwd)
strace -f -e trace=openat -o "$T" "${GODOT:-godot}" --headless --path . -- --check --quality=1 >/dev/null 2>&1 || true
grep -o "\"$ICI/[^\"]*\".*= [0-9]" "$T" | sed "s#^\"$ICI/##; s#\".*##" | awk '!v[$0]++' | grep -v "^tools/\|\.uid$" > tools/ordre.txt
rm -f "$T"; wc -l tools/ordre.txt
