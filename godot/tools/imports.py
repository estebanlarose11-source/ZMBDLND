#!/usr/bin/env python3
"""Réglages d'importation des images pour la 3D (après un premier `godot --headless --import`) :
compression carte graphique (VRAM) et mipmaps pour toutes les textures, mode « normal map » pour les reliefs.
Godot ne le devine que dans l'éditeur ; ici on le fixe une fois pour toutes. Renvoie le nombre de fichiers changés."""
import os, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
changed = 0

for imp in ROOT.glob('assets/**/*.import'):
    src = imp.name[:-len('.import')]
    if not re.search(r'\.(jpg|jpeg|png|webp)$', src, re.I):
        continue
    t = imp.read_text()
    if 'importer="texture"' not in t:
        continue
    if src == 'fenetres.png':      # masque des vitres de la ville : numéros cachés dans les couleurs, doit rester exact
        continue
    if src == 'pelouse.png' or src.endswith('_photo.png'):   # pelouses (lues par nature.gd) ; photos des documents (étape 22, en grand dans l'interface) : exactes, sans mipmaps
        n = re.sub(r'^compress/mode=.*$', 'compress/mode=0', t, flags=re.M)
        n = re.sub(r'^mipmaps/generate=.*$', 'mipmaps/generate=false', n, flags=re.M)
        if n != t:
            imp.write_text(n)
            changed += 1
        continue
    want = {
        'compress/mode': '2',
        'mipmaps/generate': 'true',
        'detect_3d/compress_to': '0',
        'compress/high_quality': 'false',
        'compress/normal_map': '1' if re.search(r'(_nor|-n)\b|_nor_|_normal|_n\.(jpg|png)', src) else '0',
    }
    # Le PC du propriétaire a 4 Go de mémoire vidéo : 2048 points au plus, et 1024 pour les cartes de rugosité (on ne
    # voit pas la différence, et le jeu ne saccade plus en changeant de lieu).
    want['process/size_limit'] = '1024' if re.search(r'(_arm|_orm|_rough|_ao|_metal)\b', os.path.splitext(src)[0]) else '2048'
    if 'tex4k' in str(imp): want['process/size_limit'] = '2048' if '_nor' in imp.name else '0'          # seulement en ULTRA (level.gd) ; reliefs en 2K (place)
    if re.search(r'loin_col|herbe_col|TreeAtlas_baseColor|BranchMat_diffuse|fern_02|shrub_0\d|grass_medium|moss_01', src):
        # aiguilles des sapins (transparence découpée) : les petites versions gardent autant d'aiguilles (sinon les
        # arbres maigrissent et deviennent transparents au loin)
        want['mipmaps/preserve_alpha_test_coverage'] = 'true'
        want['mipmaps/alpha_test_threshold'] = '0.42'
    n = t
    for k, v in want.items():
        n = re.sub(rf'^{re.escape(k)}=.*$', f'{k}={v}', n, flags=re.M)
    if n != t:
        imp.write_text(n)
        changed += 1
# zombies de la horde (tools/horde_res.gd) : le shader remplace chaque sommet par sa place dans l'animation (2e UV =
# numéro du sommet) ; les maillages d'ombre (sommets fusionnés, sans UV) et les niveaux de détail le casseraient
for imp in ROOT.glob('assets/horde/*.glb.import'):
    t = imp.read_text()
    n = re.sub(r'^meshes/create_shadow_meshes=.*$', 'meshes/create_shadow_meshes=false', t, flags=re.M)
    n = re.sub(r'^meshes/generate_lods=.*$', 'meshes/generate_lods=false', n, flags=re.M)
    if n != t:
        imp.write_text(n)
        changed += 1
print(changed)
