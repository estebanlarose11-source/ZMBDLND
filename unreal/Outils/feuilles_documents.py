#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Refait l'image d'une feuille posée dans le décor (unreal/Import/Documents/<id>.png) à partir de son texte dans
Content/Data/documents.json : papier (taché, plié, bords salis), entête en gras, texte, tampon CONFIDENTIEL, lignes du
carnet, bandeau rouge des dossiers. Même rendu que l'outil d'origine (voir historique/), pour corriger un texte sans
tout refaire.

  python3 unreal/Outils/feuilles_documents.py d04 d06 d09 d19     les feuilles nommées
  python3 unreal/Outils/feuilles_documents.py                     toutes les feuilles (sauf photos et dictaphones)

Puis dans l'éditeur : zmb_import_documents.main(reimporter=True), ou relancer zmb_import_carte.py.
Polices : unreal/Import/Sources/fonts (Inter, Liberation Serif). Besoin de Pillow et numpy.
"""
import json
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

RACINE = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONTS = os.path.join(RACINE, "unreal", "Import", "Sources", "fonts")
OUT = os.path.join(RACINE, "unreal", "Import", "Documents")
DATA = os.path.join(RACINE, "unreal", "ZMBLAND", "Content", "Data", "documents.json")


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), size)


def paper(rng, w, h, base, noise=10, stain=True):
    a = np.ones((h, w, 3)) * np.array(base, float)
    a += np.random.default_rng(rng.randint(0, 9999)).normal(0, noise, (h, w, 1))
    yy, xx = np.mgrid[0:h, 0:w]
    if stain:
        for _ in range(rng.randint(1, 3)):
            cx, cy, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(30, 120)
            d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
            ring = np.exp(-((d - r) / 6.0) ** 2) * 0.12 + (d < r) * 0.04
            a -= ring[..., None] * np.array([40, 60, 90])
    a -= (np.exp(-((yy - h * 0.5) / 2.5) ** 2) * 18)[..., None]            # pli au milieu
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    a -= (np.clip(1 - edge / 18.0, 0, 1) ** 2 * 35)[..., None]             # bords salis
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def wrap(d, text, f, width):
    out = []
    for para in text.split("\n"):
        ln = ""
        for wd in para.replace("**", "").split(" "):
            t = (ln + " " + wd).strip()
            if d.textlength(t, font=f) > width and ln:
                out.append(ln)
                ln = wd
            else:
                ln = t
        out.append(ln)
    return out


def feuille(doc):
    """La feuille telle qu'on la voit posée dans le décor (lisible de près : le vrai début du texte)."""
    rng = random.Random(doc["id"])         # même papier à chaque fois pour un même document
    k = doc["kind"]
    W, H = 384, 544
    base = {"note": (236, 226, 170), "carnet": (232, 228, 214), "lettre": (238, 234, 222), "dossier": (226, 236, 240),
            "avis": (240, 238, 230)}.get(k, (238, 236, 230))
    im = paper(rng, W, H, base)
    d = ImageDraw.Draw(im)
    hand = k in ("note", "carnet", "lettre")
    ink = (30, 36, 70) if hand else (28, 28, 30)
    if k == "carnet":
        for y in range(70, H - 20, 22):
            d.line([(18, y), (W - 18, y)], fill=(150, 175, 210), width=1)
        d.line([(52, 0), (52, H)], fill=(210, 120, 120), width=1)
    y = 26
    if not hand:
        fh = font("Inter-Bold.otf", 15)
        for ln in doc.get("entete", "").split("\n"):
            for l2 in wrap(d, ln, fh, W - 52):
                d.text((26, y), l2, font=fh, fill=(20, 20, 24))
                y += 19
        d.line([(26, y + 4), (W - 26, y + 4)], fill=(60, 60, 60), width=2)
        y += 16
    f = font("LiberationSerif-Italic.ttf", 19) if hand else font("Inter-Regular.otf", 13)
    step = 22 if hand else 17
    x0 = 60 if k == "carnet" else 26
    texte, sep, ajout = doc.get("texte", "").partition("Ajout au stylo, ")
    for ln in wrap(d, texte.rstrip(), f, W - x0 - 22):
        if y > H - 30:
            break
        d.text((x0 + (rng.uniform(-1, 1) if hand else 0), y), ln, font=f, fill=ink)
        y += step
    if sep:
        stylo = font("LiberationSerif-Italic.ttf", 19)
        y += 14
        for ln in wrap(d, ajout, stylo, W - 62):
            d.text((30 + rng.uniform(-1, 1), y), ln, font=stylo, fill=(34, 52, 104))
            y += 21
        if y > H - 10:
            raise ValueError("Annotation trop longue pour " + doc["id"])
    if k == "rapport" and "CONFIDENTIEL" in doc.get("entete", ""):
        st = Image.new("RGBA", (220, 60), (0, 0, 0, 0))
        sd = ImageDraw.Draw(st)
        sd.rectangle([2, 2, 217, 57], outline=(170, 30, 30, 200), width=4)
        sd.text((14, 12), "CONFIDENTIEL", font=font("Inter-Black.otf", 28), fill=(170, 30, 30, 190))
        st = st.rotate(14, expand=True, resample=Image.BICUBIC)
        im.paste(st, (W - st.width - 12, H - st.height - 40), st)
    if k == "dossier":
        d.rectangle([0, 0, W - 1, 8], fill=(200, 60, 50))
    return im


def main(ids):
    with open(DATA, encoding="utf-8") as f:
        docs = {x["id"]: x for x in json.load(f)["docs"]}
    choix = ids or [i for i, x in docs.items() if x["kind"] not in ("photo", "dictaphone")]
    for i in choix:
        doc = docs.get(i)
        if doc is None or doc["kind"] in ("photo", "dictaphone"):
            print("ignoré : %s (inconnu, photo ou dictaphone)" % i)
            continue
        p = os.path.join(OUT, i + ".png")
        feuille(doc).save(p)
        print("feuille : %s" % p)


if __name__ == "__main__":
    main(sys.argv[1:])
