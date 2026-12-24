#!/usr/bin/env python3
"""Inscriptions des véhicules de la ville refaites en français (les modèles Sketchfab ont celles d'une ville américaine) :
- police : « 911 EMERGENCY » → « 17 URGENCE » (le numéro de la police en France) ;
- pompiers : « EMERGENCY / FIRE DEPARTMENT / 33 911 / ENGINE » → « SECOURS / SAPEURS-POMPIERS / 33 18 / INCENDIE » ;
- bus : girouette « CENTRAL LINE 88 » → « HOPITAL NORD 26 » (points lumineux comme la vraie) ;
- fenetres.png : les vitres des maisons dans la texture de la ville (city.gdshader en allume une partie la nuit) :
  rouge = vitre, vert = numéro de la fenêtre × rouge (le shader divise : le numéro reste juste au bord, même filtré).
Les images des .glb sont rangées à l'envers (retournées de haut en bas) : on les remet à l'endroit, on écrit, on les retourne.
Le jeu remplace les textures au chargement du modèle (act2.gd, VILLE_TEX). Sortie : assets/ville_fr/ (à relancer après un nouvel
import des véhicules, il faut les .webp extraits des .glb dans assets/ville/).
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "ville"
OUT = ROOT / "assets" / "ville_fr"          # versionné (assets/ville/*.webp est extrait des .glb à l'import, non versionné)
BOLD = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"
FLIP = Image.Transpose.FLIP_TOP_BOTTOM


def fit(d, box, text, fill, stroke=0, stroke_fill=None, path=BOLD):
    """Texte centré dans la boîte, à la plus grande taille qui tient."""
    x0, y0, x1, y1 = box
    size = int((y1 - y0) * 1.5)
    while size > 6:
        f = ImageFont.truetype(path, size)
        b = d.textbbox((0, 0), text, font=f, stroke_width=stroke)
        if b[2] - b[0] <= x1 - x0 and b[3] - b[1] <= y1 - y0:
            break
        size -= 1
    f = ImageFont.truetype(path, size)
    b = d.textbbox((0, 0), text, font=f, stroke_width=stroke)
    x = x0 + (x1 - x0 - (b[2] - b[0])) / 2 - b[0]
    y = y0 + (y1 - y0 - (b[3] - b[1])) / 2 - b[1]
    d.text((x, y), text, font=f, fill=fill, stroke_width=stroke, stroke_fill=stroke_fill)


def clear(im, box):
    """Efface une zone d'une image d'inscriptions (fond transparent)."""
    im.paste((0, 0, 0, 0), box)


def police():
    im = Image.open(SRC / "police_4.webp").convert("RGBA").transpose(FLIP)
    clear(im, (90, 296, 470, 525))
    d = ImageDraw.Draw(im)
    fit(d, (105, 306, 450, 345), "URGENCE", (233, 233, 233, 255))
    fit(d, (150, 360, 370, 515), "17", (233, 233, 233, 255))
    im.transpose(FLIP).save(OUT / "police_4_fr.webp", lossless=True)


def pompiers():
    im = Image.open(SRC / "pompiers_4.webp").convert("RGBA").transpose(FLIP)
    W = (240, 240, 240, 255)
    K = (0, 0, 0, 255)
    for box, text in [((14, 26, 240, 80), "INCENDIE"), ((240, 124, 500, 238), "18"),
                      ((12, 296, 500, 350), "SAPEURS-POMPIERS"), ((14, 426, 350, 480), "SECOURS")]:
        clear(im, (12, box[1], 500, box[3]) if box[0] < 20 else box)
        d = ImageDraw.Draw(im)
        x0, y0, x1, y1 = box
        fit(d, (x0 + 6, y0 + 5, x1 - 6, y1 - 5), text, W, 3, K)
    im.transpose(FLIP).save(OUT / "pompiers_4_fr.webp", lossless=True)


# chiffres et lettres de la girouette (5 × 7 points)
DOTS = {
    "H": "10001 10001 10001 11111 10001 10001 10001", "O": "01110 10001 10001 10001 10001 10001 01110",
    "P": "11110 10001 10001 11110 10000 10000 10000", "I": "01110 00100 00100 00100 00100 00100 01110",
    "T": "11111 00100 00100 00100 00100 00100 00100", "A": "01110 10001 10001 11111 10001 10001 10001",
    "L": "10000 10000 10000 10000 10000 10000 11111", "N": "10001 11001 10101 10011 10001 10001 10001",
    "R": "11110 10001 10001 11110 10100 10010 10001", "D": "11100 10010 10001 10001 10001 10010 11100",
    "2": "01110 10001 00001 00010 00100 01000 11111", "6": "00110 01000 10000 11110 10001 10001 01110",
    " ": "00000 00000 00000 00000 00000 00000 00000",
}


def dots(im, x0, y0, text, pitch, col):
    """Écrit en points lumineux, avec un léger halo."""
    glow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    d = ImageDraw.Draw(im)
    r = pitch * 0.36
    for k, ch in enumerate(text):
        rows = DOTS[ch].split()
        for j, row in enumerate(rows):
            for i, v in enumerate(row):
                if v == "1":
                    cx = x0 + (k * 6 + i) * pitch + pitch / 2
                    cy = y0 + j * pitch + pitch / 2
                    g.ellipse((cx - r * 1.8, cy - r * 1.8, cx + r * 1.8, cy + r * 1.8), fill=col[:3] + (90,))
                    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=col)
    glow = glow.filter(ImageFilter.GaussianBlur(pitch * 0.4))
    base = Image.new("RGBA", im.size, (0, 0, 0, 0))
    base.alpha_composite(glow)
    base.alpha_composite(im)
    return base


def bus():
    im = Image.open(SRC / "bus_4.webp").convert("RGBA").transpose(FLIP)
    clear(im, (10, 228, 505, 292))
    col = (255, 214, 40, 255)
    im = dots(im, 18, 242, "HOPITAL NORD", 4.6, col)
    im = dots(im, 432, 242, "26", 4.6, col)
    im.transpose(FLIP).save(OUT / "bus_4_fr.webp", lossless=True)


def fenetres():
    """Vitres de la texture de la ville, seulement là où elle sert de mur (scratch/ville_murs.bin, fait par tools/ville_murs.gd) :
    sombres (souvent un peu bleues), petites, presque rectangulaires, entourées de clair (mur ou encadrement blanc)."""
    import cv2
    im = np.asarray(Image.open(SRC / "ville_0.png").convert("RGB")).astype(int)
    H, W = im.shape[:2]
    wall = np.ones((H, W), np.uint8)
    murs = ROOT / "scratch" / "ville_murs.bin"
    if murs.exists():
        d = np.fromfile(murs, dtype=np.float32).reshape(-1, 8)
        wall[:] = 0
        for t in d[np.abs(d[:, 6]) < 0.3]:
            # les UV de la ville sont en v négatif (texture répétée)
            pts = np.array([[t[0] * W, (t[1] % 1.0) * H], [t[2] * W, (t[3] % 1.0) * H], [t[4] * W, (t[5] % 1.0) * H]])
            cv2.fillPoly(wall, [pts.astype(np.int32)], 1)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    m = (((lum < 125) & (b >= r + 3) & (lum > 15)) | ((lum < 70) & (lum > 5))).astype(np.uint8) & wall
    n, lab, st, _ = cv2.connectedComponentsWithStats(m, 8)
    rng = np.random.default_rng(26)
    out = np.zeros((H, W, 3), np.uint8)
    k = 0
    for i in range(1, n):
        x, y, w, h, a = st[i]
        if not (10 <= a <= 4000 and w >= 3 and h >= 3 and a / (w * h) >= 0.45 and 0.15 < w / h < 6):
            continue
        x0, y0, x1, y1 = max(0, x - 4), max(0, y - 4), min(W, x + w + 4), min(H, y + h + 4)
        ring = lum[y0:y1, x0:x1][lab[y0:y1, x0:x1] != i]
        if np.median(ring) > 110:
            out[y:y + h, x:x + w, 0] = 255
            out[y:y + h, x:x + w, 1] = int(rng.uniform(0.08, 1.0) * 255)
            k += 1
    Image.fromarray(out).save(OUT / "fenetres.png", optimize=True)
    print(k, "fenêtres", "(murs lus)" if murs.exists() else "(sans la carte des murs)")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    police()
    pompiers()
    bus()
    fenetres()
    print("textures écrites dans", OUT)
