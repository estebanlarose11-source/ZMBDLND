#!/bin/sh
# Le Colosse (boss de la quête 5) : modèle Sketchfab « GORETHAX // The Chainbound Devourer » par Atahan3D (CC BY 4.0,
# voir CREDITS.md), donné par le propriétaire en .glb : un seul maillage de 310 000 triangles, sans squelette.
#   1. allégé à ~97 000 triangles en gardant les coutures de texture (gltfpack, sans les UV 1 et 2 ni la texture
#      métal / rugosité, qui multipliaient les coutures) ;
#   2. recalé sur le squelette du soldat (squelette.py) : la chaleur des os échoue sur ce corps (chaînes, épaulières),
#      donc poids à la distance des os (« poids »: « distance ») ; cou et tête placés à la main (« Jg », coordonnées
#      du fichier source) : il est voûté, la tête basse et en avant ;
#   3. exporté à 50 000 triangles (export.py) → assets/zombies3d/colosse.glb.
# usage (depuis godot/) : BL=bl/bin/python sh tools/blender/zombies/colosse.sh <gorethax.glb>
#   gltfpack : npm i gltfpack (npx gltfpack)
set -e
BL=${BL:-python3}
W=${ZB_WORK:-/tmp/zombies}
D=$(dirname "$0")
SRC=$1
mkdir -p $W
python3 - "$SRC" $W/colosse_uv0.glb <<'PY'
import json, struct, sys
b = open(sys.argv[1], 'rb').read(); l = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + l])
j['materials'][0]['pbrMetallicRoughness'] = {'baseColorTexture': {'index': 0}, 'metallicFactor': 0.15, 'roughnessFactor': 0.72}
for m in j['meshes']:
    for p in m['primitives']:
        for k in ('TEXCOORD_1', 'TEXCOORD_2'): p['attributes'].pop(k, None)
js = json.dumps(j).encode(); js += b' ' * ((4 - len(js) % 4) % 4); rest = b[20 + l:]
open(sys.argv[2], 'wb').write(struct.pack('<III', 0x46546C67, 2, 20 + len(js) + len(rest)) + struct.pack('<II', len(js), 0x4E4F534A) + js + rest)
PY
npx gltfpack -i $W/colosse_uv0.glb -o $W/colosse_97k.glb -si 0.15 -noq
[ -f $W/donor.blend ] || $BL $D/donneur.py -- assets/zombies3d/soldat.glb $W/donor.blend
$BL $D/squelette.py -- $W/colosse_97k.glb colosse 1.9 $W \
  '{"poids":"distance","voxel":0.02,"Jg":{"Spine3_014":[0,0.34,-0.02],"Neck_053":[0,0.46,0.08],"Head_054":[0,0.6,0.26]}}'
$BL $D/export.py -- $W/colosse.blend assets/zombies3d/colosse.glb 50000
# contrôle : $BL $D/controle.py -- $W/colosse.blend /tmp/ctl "repos:0,zombie_02_Walk:8,zombie_02_Attack:30,zombie_02_Death:100"
# puis : godot --headless --import && python3 tools/imports.py && godot --headless --import
