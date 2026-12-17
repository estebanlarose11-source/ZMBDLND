#!/usr/bin/env python3
"""R2 : les papiers qui traînent dans les rues (atlas de 4 × 2 feuilles, 1024 × 512) → godot/assets/rues/papiers.png

Tout est inventé pour le jeu (2026, en français, aucune marque) : avis d'évacuation de la préfecture, page de journal,
tract « disparus », ticket de caisse, feuille de cahier, carton plié, prospectus, enveloppe. Froissés, salis, mouillés.
"""
import pathlib
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / 'assets' / 'fonts'
C = 256
rng = random.Random(2026)


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def lines(d, x, y, w, n, step, col, h=3):
    for k in range(n):
        ln = int(w * rng.uniform(0.55, 1.0))
        d.rectangle([x, y + k * step, x + ln, y + k * step + h], fill=col)


def sheet(kind):
    im = Image.new('RGBA', (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if kind == 'avis':
        d.rectangle([20, 8, 236, 248], fill=(236, 234, 226, 255))
        d.rectangle([20, 8, 236, 40], fill=(32, 52, 110, 255))
        d.text((30, 14), "PRÉFECTURE", font=font('Inter-Bold.otf', 18), fill=(240, 240, 240, 255))
        d.text((30, 50), "AVIS D'ÉVACUATION", font=font('Inter-Black.otf', 18), fill=(170, 20, 20, 255))
        d.text((30, 78), "Quartier de la Gare · 3 octobre 2026", font=font('Inter-Regular.otf', 11), fill=(40, 40, 40, 255))
        lines(d, 30, 100, 190, 8, 11, (70, 70, 70, 255), 2)
        d.text((30, 196), "Point de regroupement :", font=font('Inter-SemiBold.otf', 12), fill=(30, 30, 30, 255))
        d.text((30, 212), "STADE MUNICIPAL", font=font('Inter-Bold.otf', 16), fill=(30, 30, 30, 255))
    elif kind == 'journal':
        d.rectangle([12, 18, 244, 238], fill=(214, 209, 194, 255))
        d.text((22, 24), "L'ÉCHO DE LA VALLÉE", font=font('Inter-Black.otf', 19), fill=(25, 25, 25, 255))
        d.line([22, 50, 234, 50], fill=(25, 25, 25, 255), width=2)
        d.text((22, 56), "ÉPIDÉMIE : LE QUARTIER", font=font('Inter-Bold.otf', 15), fill=(25, 25, 25, 255))
        d.text((22, 74), "BOUCLÉ PAR L'ARMÉE", font=font('Inter-Bold.otf', 15), fill=(25, 25, 25, 255))
        d.rectangle([22, 98, 120, 160], fill=(120, 118, 110, 255))
        for col in (130, 190):
            lines(d, col, 98, 52, 12, 8, (60, 60, 60, 255), 2)
        lines(d, 22, 168, 210, 8, 8, (60, 60, 60, 255), 2)
    elif kind == 'disparus':
        d.rectangle([28, 10, 228, 246], fill=(240, 238, 230, 255))
        d.text((44, 16), "DISPARUE", font=font('Inter-Black.otf', 30), fill=(20, 20, 20, 255))
        d.rectangle([60, 58, 196, 168], fill=(150, 146, 140, 255))
        d.ellipse([104, 72, 152, 120], fill=(110, 104, 98, 255))
        d.rectangle([92, 118, 164, 168], fill=(96, 92, 88, 255))
        d.text((44, 176), "Léa, 9 ans · vue le 2 octobre", font=font('Inter-SemiBold.otf', 12), fill=(20, 20, 20, 255))
        d.text((44, 196), "près de l'école des Tilleuls", font=font('Inter-Regular.otf', 12), fill=(20, 20, 20, 255))
        d.text((44, 218), "06 · · · · · · · ·", font=font('Inter-Bold.otf', 14), fill=(20, 20, 20, 255))
    elif kind == 'ticket':
        d.rectangle([88, 4, 168, 252], fill=(242, 240, 236, 255))
        d.text((96, 10), "SUPERMARCHÉ", font=font('Inter-Bold.otf', 10), fill=(30, 30, 30, 255))
        for k in range(16):
            d.text((96, 30 + k * 12), rng.choice(["EAU 6x1,5L", "PÂTES", "PILES AA", "CONSERVE", "LAIT", "RIZ 1KG"]),
                   font=font('Inter-Regular.otf', 8), fill=(50, 50, 50, 255))
            d.text((146, 30 + k * 12), "%d,%02d" % (rng.randint(0, 9), rng.randint(0, 99)), font=font('Inter-Regular.otf', 8), fill=(50, 50, 50, 255))
        d.text((96, 228), "TOTAL  87,40", font=font('Inter-Bold.otf', 10), fill=(30, 30, 30, 255))
    elif kind == 'cahier':
        d.rectangle([16, 26, 240, 230], fill=(236, 236, 228, 255))
        for k in range(18):
            d.line([16, 40 + k * 11, 240, 40 + k * 11], fill=(150, 170, 210, 255), width=1)
        d.line([44, 26, 44, 230], fill=(220, 90, 90, 255), width=1)
        lines(d, 52, 36, 170, 9, 11, (40, 50, 110, 255), 2)
    elif kind == 'carton':
        d.rectangle([6, 30, 250, 226], fill=(168, 130, 88, 255))
        for k in range(0, 250, 7):
            d.line([6 + k, 30, 6 + k, 226], fill=(150, 114, 76, 255), width=1)
        d.line([128, 30, 128, 226], fill=(120, 90, 60, 255), width=3)
        d.text((24, 60), "FRAGILE", font=font('Inter-Black.otf', 22), fill=(90, 40, 30, 255))
    elif kind == 'prospectus':
        d.rectangle([40, 20, 216, 236], fill=(230, 196, 60, 255))
        d.text((52, 30), "GRANDE", font=font('Inter-Black.otf', 26), fill=(160, 20, 20, 255))
        d.text((52, 60), "BRADERIE", font=font('Inter-Black.otf', 26), fill=(160, 20, 20, 255))
        d.text((52, 98), "samedi 10 octobre", font=font('Inter-SemiBold.otf', 13), fill=(30, 30, 30, 255))
        lines(d, 52, 124, 150, 7, 12, (60, 50, 20, 255), 3)
    else:   # enveloppe
        d.rectangle([24, 60, 232, 196], fill=(226, 222, 210, 255))
        d.line([24, 60, 128, 130], fill=(180, 176, 166, 255), width=2)
        d.line([232, 60, 128, 130], fill=(180, 176, 166, 255), width=2)
        d.rectangle([180, 70, 218, 104], fill=(140, 60, 60, 255))
        lines(d, 60, 140, 110, 3, 12, (40, 40, 50, 255), 2)
    # froissé, sali, mouillé
    a = np.array(im).astype(np.float32)
    n = np.array(Image.effect_noise((C, C), 40).filter(ImageFilter.GaussianBlur(6))).astype(np.float32) / 255.0
    fine = np.array(Image.effect_noise((C, C), 60)).astype(np.float32) / 255.0
    shade = 0.72 + 0.4 * n + 0.08 * (fine - 0.5)
    a[..., :3] *= shade[..., None]
    stain = np.array(Image.effect_noise((C, C), 90).filter(ImageFilter.GaussianBlur(14))).astype(np.float32) / 255.0
    st = np.clip((stain - 0.55) * 4.0, 0, 1)
    a[..., :3] = a[..., :3] * (1 - 0.45 * st[..., None]) + np.array([70, 60, 40]) * 0.45 * st[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def main():
    kinds = ['avis', 'journal', 'disparus', 'ticket', 'cahier', 'carton', 'prospectus', 'enveloppe']
    atlas = Image.new('RGBA', (C * 4, C * 2), (0, 0, 0, 0))
    for k, kind in enumerate(kinds):
        atlas.paste(sheet(kind), ((k % 4) * C, (k // 4) * C))
    out = ROOT / 'assets' / 'rues'
    out.mkdir(parents=True, exist_ok=True)
    atlas.save(out / 'papiers.png')
    print('papiers.png', atlas.size)


if __name__ == '__main__':
    main()
