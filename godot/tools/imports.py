#!/usr/bin/env python3
"""Réglages d'importation des images pour la 3D (après un premier `godot --headless --import`) :
compression carte graphique (VRAM) et mipmaps pour toutes les textures, mode « normal map » pour les reliefs.
Godot ne le devine que dans l'éditeur ; ici on le fixe une fois pour toutes. Renvoie le nombre de fichiers changés."""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
changed = 0

# Petits objets (moins de 0,9 m) : relief en 512 px, bien assez à cette taille ; garde l'installateur sous 400 Mo.
import json
SMALL = set()
for g in ROOT.glob('assets/ph/models/*/*.gltf'):
    d = json.loads(g.read_text())
    big = 0.0
    for m in d.get('meshes', []):
        for p in m['primitives']:
            a = d['accessors'][p['attributes']['POSITION']]
            if 'max' in a:
                big = max(big, max(abs(a['max'][i] - a['min'][i]) for i in range(3)))
    if big < 0.9:
        SMALL.add(g.parent.name)
for imp in ROOT.glob('assets/**/*.import'):
    src = imp.name[:-len('.import')]
    if not re.search(r'\.(jpg|jpeg|png|webp)$', src, re.I):
        continue
    t = imp.read_text()
    if 'importer="texture"' not in t:
        continue
    want = {
        'compress/mode': '2',
        'mipmaps/generate': 'true',
        'detect_3d/compress_to': '0',
        'compress/high_quality': 'false',
        'compress/normal_map': '1' if re.search(r'(_nor|-n)\b|_nor_|_normal', src) else '0',
    }
    nor = re.search(r'(_nor|-n)\b|_nor_|_normal', src)
    rel = imp.relative_to(ROOT).parts
    small = nor and len(rel) > 3 and rel[:3] == ('assets', 'ph', 'models') and rel[3] in SMALL
    want['process/size_limit'] = '512' if small else '0'
    n = t
    for k, v in want.items():
        n = re.sub(rf'^{re.escape(k)}=.*$', f'{k}={v}', n, flags=re.M)
    if n != t:
        imp.write_text(n)
        changed += 1
print(changed)
