#!/bin/sh
# Fabrique la version Windows : build/windows/ZMBLAND.exe + .pck, puis l'installateur build/ZMBLAND-demo-installation.exe
# (Godot 4.8 + modèles d'export Windows, makensis). Lancer depuis le dossier godot/.
set -e
cd "$(dirname "$0")/.."
mkdir -p ../build/windows
godot --headless --import >/dev/null 2>&1 || true
godot --headless --export-release "Windows" ../build/windows/ZMBLAND.exe
cd installer && makensis -V2 -DSRC=../../build/windows zmbland.nsi
ls -la ../../build
