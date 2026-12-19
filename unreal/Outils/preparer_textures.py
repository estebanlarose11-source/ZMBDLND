#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Copie les textures dont la carte exportée a besoin (liste « textures » de unreal/Import/Carte/layout_ue.json) depuis
godot/assets vers unreal/Import/Textures, réduites à 2048 px au plus (provisoire : la direction artistique fournira
les textures HD). Les chemins gardent leur forme : res://assets/ph/tex/X_diff.jpg -> Import/Textures/ph/tex/X_diff.jpg

  python3 unreal/Outils/preparer_textures.py
"""
import json
import os
import sys

from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LAYOUT = os.path.join(RACINE, "unreal", "Import", "Carte", "layout_ue.json")
SORTIE = os.path.join(RACINE, "unreal", "Import", "Textures")
MAX = 2048


def main():
    with open(LAYOUT, encoding="utf-8") as f:
        textures = json.load(f).get("textures", [])
    faits, manquants, octets = 0, [], 0
    for res in sorted(textures):
        if not res.startswith("res://assets/"):
            continue
        rel = res[len("res://assets/"):]
        src = os.path.join(RACINE, "godot", "assets", rel)
        dst = os.path.join(SORTIE, rel)
        if not os.path.exists(src):
            manquants.append(rel)
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        im = Image.open(src)
        if max(im.size) > MAX:
            k = MAX / max(im.size)
            im = im.resize((max(1, round(im.size[0] * k)), max(1, round(im.size[1] * k))), Image.LANCZOS)
        if dst.lower().endswith((".jpg", ".jpeg")):
            im.convert("RGB").save(dst, quality=90, optimize=True)
        else:
            im.save(dst, optimize=True)
        faits += 1
        octets += os.path.getsize(dst)
    print("textures : %d copiées (%.0f Mo), %d manquantes %s" % (faits, octets / 2 ** 20, len(manquants), manquants[:5]))
    return 0 if not manquants else 1


if __name__ == "__main__":
    sys.exit(main())
