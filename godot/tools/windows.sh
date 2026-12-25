#!/bin/sh
# Fabrique la version Windows : build/windows/TheLastBreath.exe + .pck + -hd1.bin, -hd2.bin (grandes textures, lues pendant
# la partie : tools/fluide.py), l'essaie, puis l'installateur build/TheLastBreath-installation.exe (un seul fichier).
# Il faut Godot 4.8 (GODOT=chemin), ses modèles d'export Windows et makensis. SANS_INSTALLATEUR=1 : s'arrête avant.
set -e
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}; B=../build/windows
mkdir -p $B
# les sons ne sont pas dans le dépôt : sans eux, la version part muette
[ -f assets/sfx/shot_xd_0.wav ] || [ -f assets/sfx/zdie_0.wav ] || python3 tools/sfx.py
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
# les calculs du chargement, faits une fois pour toutes (data/garde/, une version par qualité)
rm -f data/garde/*.bin
for q in 0 1; do "$GODOT" --headless --path . -- --garde --quality=$q >/dev/null 2>&1 & done; wait
for q in 2 3; do "$GODOT" --headless --path . -- --garde --quality=$q >/dev/null 2>&1 & done; wait
[ "$(ls data/garde/*.bin | wc -l)" = 4 ] || { echo "calculs du chargement manquants : arrêt"; exit 1; }
python3 tools/presets.py
# export avec un écran virtuel et Vulkan (mesa-vulkan-drivers, xvfb) : les shaders sont compilés ici, pas chez le joueur
xvfb-run -a "$GODOT" --path . --rendering-driver vulkan --editor --export-release "Windows" $B/TheLastBreath.exe > ../build/export.log 2>&1
[ "$(grep -c "shader_cache/SceneForward" ../build/export.log)" -gt 50 ] || { echo "shaders non compilés à l'export : arrêt"; exit 1; }
"$GODOT" --headless --path . --export-pack "Windows textures" $B/TheLastBreath_textures.pck >/dev/null 2>&1
rm -f $B/*.bin; python3 tools/fluide.py $B
# le paquet exporté doit démarrer (tools/ n'y est pas : un preload oublié et le jeu ne se lance plus)
# lancé depuis un dossier VIDE : depuis le projet, un fichier oublié serait lu sur le disque et la panne passerait inaperçue (version 20)
BB=$(realpath $B); VIDE=$(mktemp -d)
for c in 1 2; do (cd "$VIDE" && "$GODOT" --headless --main-pack "$BB/TheLastBreath.pck" -- --check --chapitre=$c --hd="$BB") > ../build/essai$c.log 2>&1 & done; wait
for E in ../build/essai1.log ../build/essai2.log; do
	if grep -q "SCRIPT ERROR\|Failed to load\|No loader found\|Failed loading" $E || ! grep -q "^CHECK" $E || ! grep -q "fichiers absents \[\]" $E; then
		grep -A2 "SCRIPT ERROR\|Failed to load\|No loader found\|Failed loading" $E | head -20; echo "le jeu exporté ne démarre pas ($E) : arrêt"; exit 1; fi
done
if ! grep -q "^CHECK sons .* manquants \[\]" ../build/essai1.log; then grep "^CHECK sons" ../build/essai1.log; echo "il manque des sons : arrêt"; exit 1; fi
[ -n "$SANS_INSTALLATEUR" ] && exit 0
cd installer && makensis -V2 -DSRC=../../build/windows jeu.nsi
# 2 Go : la limite de l'installateur et de GitHub (LFS) pour un seul fichier
[ "$(stat -c %s ../../build/TheLastBreath-installation.exe)" -lt 2147483648 ] || { echo "installateur trop gros (plus de 2 Go) : arrêt"; exit 1; }
ls -la ../../build
