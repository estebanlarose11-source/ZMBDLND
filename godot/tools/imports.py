#!/usr/bin/env python3
"""Réglages d'importation des images pour la 3D (après un premier `godot --headless --import`) :
compression carte graphique (VRAM) et mipmaps pour toutes les textures, mode « normal map » pour les reliefs.
Godot ne le devine que dans l'éditeur ; ici on le fixe une fois pour toutes. Renvoie le nombre de fichiers changés."""
import pathlib, re, sys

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
    want = {
        'compress/mode': '2',
        'mipmaps/generate': 'true',
        'detect_3d/compress_to': '0',
        'compress/high_quality': 'false',
        'compress/normal_map': '1' if re.search(r'(_nor|-n)\b|_nor_|_normal', src) else '0',
    }
    want['process/size_limit'] = '0'   # pleine taille partout (installateur ≈ 620 Mo, mis en ligne sur GitHub)
    n = t
    for k, v in want.items():
        n = re.sub(rf'^{re.escape(k)}=.*$', f'{k}={v}', n, flags=re.M)
    if n != t:
        imp.write_text(n)
        changed += 1
print(changed)
