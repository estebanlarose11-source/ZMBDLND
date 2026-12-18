#!/bin/sh
# Fabrique la version Windows : build/windows/ZMBLAND.exe + .pck + ZMBLAND_textures.pck, puis l'installateur build/ZMBLAND-demo-installation.exe
# (Godot 4.8 + modèles d'export Windows, makensis). Lancer depuis le dossier godot/.
set -e
cd "$(dirname "$0")/.."
mkdir -p ../build/windows
godot --headless --import >/dev/null 2>&1 || true
godot --headless --export-release "Windows" ../build/windows/ZMBLAND.exe
# les textures du décor à part (un fichier de plus de 2 Go ne passe ni dans makensis ni sur GitHub) ; g.gd le charge
godot --headless --export-pack "Windows textures" ../build/windows/ZMBLAND_textures.pck
cd installer && makensis -V2 -DSRC=../../build/windows -DTEXSIZE=$(stat -c %s ../../build/windows/ZMBLAND_textures.pck) zmbland.nsi
ls -la ../../build
