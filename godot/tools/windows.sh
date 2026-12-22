#!/bin/sh
# Fabrique la version Windows : build/windows/ZMBLAND.exe + ZMBLAND.pck + ZMBLAND_textures.pck, l'essaie,
# puis l'installateur build/ZMBLAND-installation.exe (un seul fichier, rien à télécharger ensuite).
# Il faut Godot 4.8 (GODOT=chemin), ses modèles d'export Windows et makensis.
set -e
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
mkdir -p ../build/windows
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Windows" ../build/windows/ZMBLAND.exe
"$GODOT" --headless --path . --export-pack "Windows textures" ../build/windows/ZMBLAND_textures.pck
# le paquet exporté doit démarrer (tools/ n'y est pas : un preload oublié et le jeu ne se lance plus)
"$GODOT" --headless --main-pack ../build/windows/ZMBLAND.pck -- --check --textures="$PWD/../build/windows/ZMBLAND_textures.pck" > ../build/essai.log 2>&1 || true
if grep -q "SCRIPT ERROR\|Failed to load" ../build/essai.log || ! grep -q "^CHECK" ../build/essai.log || ! grep -q "fichiers absents \[\]" ../build/essai.log; then
	grep -A2 "SCRIPT ERROR\|Failed to load" ../build/essai.log | head -20; echo "le jeu exporté ne démarre pas : arrêt"; exit 1; fi
cd installer && makensis -V2 -DSRC=../../build/windows zmbland.nsi
ls -la ../../build
