#!/usr/bin/env python3
"""R2 d bis : le lierre qui monte sur les murs → godot/assets/rues/lierre.png (RGBA 1024 × 1024, deux plaques de
512 × 1024 côte à côte, chacune 2 × 4 m environ).

Fait avec les feuilles de lierre photographiées d'ambientCG (LeafSet029 et LeafSet017, CC0, téléchargées par
`tools/fetch.py` dans assets/ph/acg) : des tiges qui montent depuis le pied du mur en se ramifiant, des feuilles en
couches (les plus au fond plus sombres), plus clairsemé vers le haut, quelques feuilles mortes (automne).
"""
import math
import pathlib
import random

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
ACG = ROOT / 'assets' / 'ph' / 'acg'
W, H = 512, 1024
rng = random.Random(7)


def leaves():
    out = []
    for name, cols, rows in (('LeafSet029', 3, 3), ('LeafSet017', 2, 3)):
        col = Image.open(ACG / f'{name}_Color.jpg').convert('RGB')
        op = Image.open(ACG / f'{name}_Opacity.jpg').convert('L')
        cw, ch = col.width // cols, col.height // rows
        for r in range(rows):
            for c in range(cols):
                box = (c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)
                o = op.crop(box)
                bb = o.point(lambda v: 255 if v > 128 else 0).getbbox()
                if not bb:
                    continue
                leaf = col.crop(box).crop(bb).convert('RGBA')
                leaf.putalpha(o.crop(bb))
                leaf.thumbnail((96, 96), Image.LANCZOS)
                if name == 'LeafSet029' and r == 2 and c > 0:
                    continue                                       # les deux feuilles tachées : trop jaunes en masse
                if name == 'LeafSet017':
                    rgb = ImageEnhance.Brightness(leaf.convert('RGB')).enhance(0.72)
                    leaf = Image.merge('RGBA', (*rgb.split(), leaf.split()[3]))
                out.append(leaf)
    return out


def hw(y):
    """Demi-largeur de la plaque à la hauteur y : large au pied, en pointe vers le haut (bords jamais droits)."""
    h = 1.0 - y / H
    return W * 0.46 * (1.0 - 0.3 * h)


def vine(d, x, y, depth, pts, top):
    """Une tige qui monte en zigzag ; garde les points pour y accrocher les feuilles."""
    ang = -math.pi / 2 + rng.uniform(-0.4, 0.4)
    length = rng.uniform(0.3, 0.97) * H * (0.75 ** depth)
    step = 6.0
    for _ in range(int(length / step)):
        ang += rng.uniform(-0.3, 0.3)
        ang = -math.pi / 2 + max(-1.1, min(1.1, ang + math.pi / 2))
        if abs(x - W / 2) > hw(y) - 14:                       # revient vers le milieu de la plaque
            ang += 0.3 if (x > W / 2) == (math.cos(ang) > 0) and x > W / 2 else -0.3 if x < W / 2 and math.cos(ang) < 0 else 0.0
            ang = -math.pi / 2 + (0.5 if x < W / 2 else -0.5)
        nx, ny = x + math.cos(ang) * step, y + math.sin(ang) * step
        d.line([(x, y), (nx, ny)], fill=(78, 62, 44, 255), width=max(1, 3 - depth))
        x, y = nx, ny
        pts.append((x, y, depth))
        if depth < 3 and rng.random() < 0.035:
            vine(d, x, y, depth + 1, pts, top)
        if y < max(10, top(x) - rng.uniform(10, 50)) or x < 4 or x > W - 4:
            break


def patch(src):
    ph = [rng.uniform(0, 6.3) for _ in range(3)]
    top = lambda x: H * (0.22 + 0.16 * math.sin(x * 0.013 + ph[0]) + 0.1 * math.sin(x * 0.037 + ph[1]) + 0.05 * math.sin(x * 0.09 + ph[2]))
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = []
    for _ in range(rng.randint(6, 9)):
        vine(d, W / 2 + rng.uniform(-0.5, 0.5) * hw(H), H - 2, 0, pts, top)
    # trois couches : fond sombre, milieu, devant clair
    for layer, (dark, keep) in enumerate(((0.45, 0.75), (0.7, 0.55), (1.0, 0.4))):
        for (x, y, depth) in pts:
            hgt = 1.0 - y / H
            if rng.random() > keep * (1.0 - 0.7 * hgt) or abs(x - W / 2) > hw(y) + 4 or y < top(x) + rng.uniform(-40, 40):
                continue
            leaf = rng.choice(src)
            s = rng.uniform(16, 30) * (1.0 - 0.25 * hgt)
            lf = leaf.resize((int(s * leaf.width / max(leaf.size)) + 1, int(s * leaf.height / max(leaf.size)) + 1), Image.LANCZOS)
            lf = lf.rotate(rng.uniform(-70, 70) + 180 * (rng.random() < 0.15), expand=True, resample=Image.BICUBIC)
            k = dark * rng.uniform(0.75, 1.05)
            rgb = ImageEnhance.Brightness(lf.convert('RGB')).enhance(k)
            rgb = ImageEnhance.Color(rgb).enhance(0.62)
            if rng.random() < 0.025:                               # feuille morte
                rgb = Image.blend(rgb, Image.new('RGB', rgb.size, (120, 84, 40)), 0.6)
            lf = Image.merge('RGBA', (*rgb.split(), lf.split()[3]))
            ox, oy = rng.uniform(-14, 14), rng.uniform(-10, 10)
            px = int(max(6, min(W - 6 - lf.width, x + ox - lf.width / 2)))
            py = int(max(6, min(H - 2 - lf.height, y + oy - lf.height / 2)))
            im.alpha_composite(lf, (px, py))
    # ombre portée douce sous les feuilles (le mur derrière s'assombrit) : dans l'alpha, une frange semi-opaque
    a = np.array(im.split()[3]).astype(np.float32)
    halo = np.array(im.split()[3].filter(ImageFilter.GaussianBlur(4))).astype(np.float32)
    rgb = np.array(im.convert('RGB')).astype(np.float32)
    shadow = (halo > a + 8) & (a < 20)
    rgb[shadow] = (14, 14, 12)
    a[shadow] = np.minimum(halo[shadow] * 0.5, 90)
    return Image.fromarray(np.dstack([rgb, a]).astype(np.uint8), 'RGBA')


def main():
    src = leaves()
    atlas = Image.new('RGBA', (W * 2, H), (0, 0, 0, 0))
    for i in range(2):
        atlas.paste(patch(src), (i * W, 0))
    out = ROOT / 'assets' / 'rues'
    atlas.save(out / 'lierre.png')
    print('lierre.png', len(src), 'feuilles')


if __name__ == '__main__':
    main()
