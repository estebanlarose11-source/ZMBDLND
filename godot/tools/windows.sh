#!/bin/sh
# Fabrique la version Windows : build/windows/TheLastBreath.exe + TheLastBreath.pck + TheLastBreath_textures.pck, l'essaie,
# puis l'installateur build/TheLastBreath-installation.exe (un seul fichier, rien à télécharger ensuite).
# Il faut Godot 4.8 (GODOT=chemin), ses modèles d'export Windows et makensis.
set -e
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
mkdir -p ../build/windows
# les sons ne sont pas dans le dépôt : sans eux, la version part muette
[ -f assets/sfx/shot_xd_0.wav ] || [ -f assets/sfx/zdie_0.wav ] || python3 tools/sfx.py
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Windows" ../build/windows/TheLastBreath.exe
"$GODOT" --headless --path . --export-pack "Windows textures" ../build/windows/TheLastBreath_textures.pck
# le paquet exporté doit démarrer (tools/ n'y est pas : un preload oublié et le jeu ne se lance plus)
"$GODOT" --headless --main-pack ../build/windows/TheLastBreath.pck -- --check --textures="$PWD/../build/windows/TheLastBreath_textures.pck" > ../build/essai.log 2>&1 || true
if grep -q "SCRIPT ERROR\|Failed to load" ../build/essai.log || ! grep -q "^CHECK" ../build/essai.log || ! grep -q "fichiers absents \[\]" ../build/essai.log; then
	grep -A2 "SCRIPT ERROR\|Failed to load" ../build/essai.log | head -20; echo "le jeu exporté ne démarre pas : arrêt"; exit 1; fi
if ! grep -q "^CHECK sons .* manquants \[\]" ../build/essai.log; then grep "^CHECK sons" ../build/essai.log; echo "il manque des sons : arrêt"; exit 1; fi
cd installer && makensis -V2 -DSRC=../../build/windows jeu.nsi
ls -la ../../build
