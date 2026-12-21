#!/bin/sh
# Fabrique la version Windows : build/windows/ZMBLAND.exe + .pck + ZMBLAND_textures.pck, puis l'installateur build/ZMBLAND-demo-installation.exe
# (Godot 4.8 + modèles d'export Windows, makensis). Lancer depuis le dossier godot/.
set -e
cd "$(dirname "$0")/.."
mkdir -p ../build/windows
godot --headless --import >/dev/null 2>&1 || true
godot --headless --export-release "Windows" ../build/windows/ZMBLAND.exe
# les textures du décor à part (un fichier de plus de 2 Go ne passe ni dans makensis ni sur GitHub) ; g.gd le charge
# TEXTURES=garder : reprendre le fichier déjà publié dans telechargement/ (textures inchangées : pas de nouveau
# téléchargement de 1,8 Go pour le joueur qui réinstalle par-dessus, l'installateur voit que la taille est bonne)
if [ "$TEXTURES" = "garder" ] && [ -f ../telechargement/ZMBLAND_textures.pck ]; then
	ln -sf "$(realpath ../telechargement/ZMBLAND_textures.pck)" ../build/windows/ZMBLAND_textures.pck
else
	godot --headless --export-pack "Windows textures" ../build/windows/ZMBLAND_textures.pck
fi
# stat -L : le fichier peut être un lien (TEXTURES=garder) ; sans -L, c'est la taille du lien (54 octets) qui partait
# dans l'installateur, qui effaçait alors les textures bien téléchargées (bug des installateurs 8 et 9)
TEXSIZE=$(stat -L -c %s ../build/windows/ZMBLAND_textures.pck)
if [ "$TEXSIZE" -lt 100000000 ]; then echo "ZMBLAND_textures.pck trop petit ($TEXSIZE octets) : arrêt"; exit 1; fi
echo "TEXSIZE $TEXSIZE"
cd installer && makensis -V2 -DSRC=../../build/windows -DTEXSIZE=$TEXSIZE zmbland.nsi
ls -la ../../build
