#!/bin/sh
# Temps de calcul de chaque image en jouant (essai --fluide), avec un chronomètre sur les fonctions données, dans une copie :
#   sh tools/fluide.sh main.gd:_process fx.gd:tick
cd "$(dirname "$0")/.."; ICI=$(pwd); C=${COPIE:-/tmp/fluide-copie}; rm -rf "$C"; mkdir -p "$C/.godot"
for f in *; do [ "$f" = scripts ] || ln -s "$ICI/$f" "$C/$f"; done; cp -r scripts "$C/"
for f in .godot/*; do [ -d "$f" ] && ln -s "$ICI/$f" "$C/$f" || cp "$f" "$C/$f"; done
python3 tools/chrono.py "$C" "${@:-main.gd:_process}"
timeout "${T:-110}" "${GODOT:-godot}" --headless --path "$C" -- --fluide --quality=${Q:-0} > "$C.log" 2>&1; grep -A9 "^FLUIDE\|^mode\|SCRIPT ERROR\|Parse Error" "$C.log"
