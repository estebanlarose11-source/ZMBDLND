#!/bin/sh
# Les zombies « civil », « femme », « blouse », « brute », « costume », « ouvrier », « policier » et « employee » : modèles Sketchfab sans squelette (CC BY, voir CREDITS.md),
# recalés sur le squelette du soldat et animés avec ses animations, puis exportés dans assets/zombies3d/.
#   python3 -m venv bl && bl/bin/pip install bpy==5.3.1      (Blender en module Python)
#   BL=bl/bin/python sh tools/blender/zombies/faire.sh       (depuis godot/)
# Ensuite : godot --headless --import && python3 tools/imports.py && godot --headless --import
set -e
BL=${BL:-python3}
W=${ZB_WORK:-/tmp/zombies}
D=$(dirname "$0")
mkdir -p $W
$BL $D/donneur.py -- assets/zombies3d/soldat.glb $W/donor.blend
#    nom     uid Sketchfab                         hauteur  dossier
for z in "civil  f40dda49b8b94f2faedf58679f676763 1.78" \
         "femme  ce037bf3c08e40eea92df46e4ec32b16 1.70" \
         "blouse 9457320a7ab94d819877c48f1e131709 1.78" \
         "brute  c8ff306e9898424691ae516d2d151b28 2.18" \
         "costume  66c454fa8eb84ee099197f2ffdc6b5cd 1.80 30000" \
         "ouvrier  549da820841b4c4d82d7f8b879cfa682 1.82 30000" \
         "policier d6831709893d438db66d41f50bed3de5 1.76 30000" \
         "employee cc477591cc2840beac0a5d964060ae58 1.68 30000"; do
  set -- $z
  [ -f $W/dl/$1/scene.gltf ] || python3 $D/telecharger.py $2 $W/dl/$1
  $BL $D/squelette.py -- $W/dl/$1/scene.gltf $1 $3 $W
  $BL $D/export.py -- $W/$1.blend assets/zombies3d/$1.glb ${4:-40000}
done
# textures sorties par Godot à l'import : la brute passe d'écorché rouge vif à cadavre gris (après le 1er import)
godot --headless --import >/dev/null 2>&1 || true
python3 $D/peau.py assets/zombies3d/brute_male_zbrush_baseColor.webp
python3 $D/peau.py assets/zombies3d/policier_PackedMaterial0_diffuse.webp vert      # peau vert vif → gris cadavre
# la horde (zombies figés en textures, scripts/horde.gd) : voir REPRENDRE.md (horde.py, horde_res.gd, puis peau.py
# sur assets/horde/brute_male_zbrush_baseColor.webp et « vert » sur assets/horde/policier_PackedMaterial0_diffuse.webp)
# contrôle en images : $BL $D/controle.py -- $W/civil.blend /tmp/ctl "repos:0,zombie_02_Walk:8,zombie_02_Attack:30"
