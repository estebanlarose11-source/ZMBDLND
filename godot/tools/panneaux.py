#!/usr/bin/env python3
"""R2 d bis : les panneaux de la ville (atlas 4 × 2 cases de 256, 1024 × 512) → godot/assets/rues/panneaux.png

Panneaux routiers à la française (formes et couleurs du code de la route, dessinés ici) et plaques de rue émaillées
aux noms inventés pour le jeu. Vieillis : couleurs passées, crasse, coulures de rouille, éclats, traces d'autocollants.
Cases : 0 stop · 1 sens interdit · 2 cédez le passage · 3 limitation à 30 · 4 passage pour piétons · 5 sens unique ·
6 et 7 : trois plaques de rue chacune (bandes de 85 px), dans l'ordre de RUES.
"""
import math
import pathlib
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / 'assets' / 'fonts'
C = 256
rng = random.Random(1926)
RED = (178, 32, 36, 255)
BLUE = (22, 66, 140, 255)
WHITE = (236, 234, 228, 255)
BLACK = (24, 24, 26, 255)
# dans l'ordre de Rues.AX (rues du nord au sud, x = -31, 29, 89) puis de Rues.AZ (z = 25, 85, 145)
RUES = ["RUE DES TILLEULS", "RUE DE LA GARE", "RUE DU MARCHÉ", "RUE DES ÉCOLES", "AVENUE DES PLATANES", "RUE DES LILAS"]


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def poly(cx, cy, r, n, rot):
    return [(cx + r * math.cos(rot + k * 2 * math.pi / n), cy + r * math.sin(rot + k * 2 * math.pi / n)) for k in range(n)]


def centered(d, text, cy, f, fill, cx=C / 2):
    w = d.textlength(text, font=f)
    d.text((cx - w / 2, cy), text, font=f, fill=fill)


def walker(d, cx, cy, s, fill):
    """Un piéton qui marche (silhouette du panneau), dessiné en traits épais."""
    w = int(9 * s)
    head = (cx + 4 * s, cy - 40 * s)
    d.ellipse([head[0] - 9 * s, head[1] - 9 * s, head[0] + 9 * s, head[1] + 9 * s], fill=fill)
    hip = (cx, cy + 6 * s)
    neck = (cx + 3 * s, cy - 26 * s)
    d.line([neck, hip], fill=fill, width=w)
    d.line([hip, (cx - 16 * s, cy + 28 * s), (cx - 26 * s, cy + 46 * s)], fill=fill, width=w, joint='curve')
    d.line([hip, (cx + 12 * s, cy + 26 * s), (cx + 26 * s, cy + 44 * s)], fill=fill, width=w, joint='curve')
    d.line([(cx + 2 * s, cy - 20 * s), (cx - 14 * s, cy - 4 * s), (cx - 22 * s, cy + 10 * s)], fill=fill, width=int(7 * s))
    d.line([(cx + 2 * s, cy - 20 * s), (cx + 18 * s, cy - 6 * s), (cx + 26 * s, cy + 8 * s)], fill=fill, width=int(7 * s))


def sign(kind):
    im = Image.new('RGBA', (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if kind == 'stop':
        d.polygon(poly(128, 128, 124, 8, math.pi / 8), fill=WHITE)
        d.polygon(poly(128, 128, 114, 8, math.pi / 8), fill=RED)
        centered(d, "STOP", 86, font('Inter-Black.otf', 72), WHITE)
    elif kind == 'interdit':
        d.ellipse([4, 4, 252, 252], fill=WHITE)
        d.ellipse([10, 10, 246, 246], fill=RED)
        d.rectangle([40, 108, 216, 148], fill=WHITE)
    elif kind == 'cedez':
        d.polygon([(4, 22), (252, 22), (128, 244)], fill=RED)
        d.polygon([(40, 42), (216, 42), (128, 198)], fill=WHITE)
    elif kind == '30':
        d.ellipse([4, 4, 252, 252], fill=RED)
        d.ellipse([30, 30, 226, 226], fill=WHITE)
        centered(d, "30", 64, font('Inter-Bold.otf', 104), BLACK)
    elif kind == 'pieton':
        d.rounded_rectangle([6, 6, 250, 250], 18, fill=WHITE)
        d.rounded_rectangle([14, 14, 242, 242], 12, fill=BLUE)
        d.polygon([(128, 34), (230, 216), (26, 216)], fill=WHITE)
        for k in range(4):                                      # les bandes du passage
            d.polygon([(70 + k * 30, 210), (88 + k * 30, 210), (96 + k * 30, 198), (78 + k * 30, 198)], fill=BLACK)
        walker(d, 128, 140, 0.95, BLACK)
    elif kind == 'unique':
        d.rounded_rectangle([6, 66, 250, 190], 10, fill=WHITE)
        d.rounded_rectangle([12, 72, 244, 184], 6, fill=BLUE)
        d.rectangle([36, 116, 176, 140], fill=WHITE)
        d.polygon([(170, 92), (226, 128), (170, 164)], fill=WHITE)
    elif kind.startswith('plaque'):
        k = int(kind[-1])
        for half in range(3):
            y0 = half * 85
            d.rounded_rectangle([4, y0 + 8, 252, y0 + 78], 9, fill=BLUE)
            d.rounded_rectangle([10, y0 + 14, 246, y0 + 72], 6, outline=WHITE, width=3)
            name = RUES[k * 3 + half]
            f = font('Inter-Bold.otf', 24)
            while d.textlength(name, font=f) > 212:
                f = font('Inter-Bold.otf', f.size - 1)
            centered(d, name, y0 + 43 - f.size * 0.62, f, WHITE)
            for x in (17, 239):                                 # les vis
                d.ellipse([x - 3, y0 + 40, x + 3, y0 + 46], fill=(150, 150, 150, 255))
    return im


def age(im, strength, sticker=True):
    """Couleurs passées, crasse en bas, éclats d'émail, coulures de rouille sous les vis, autocollant arraché."""
    a = np.array(im).astype(np.float32)
    rgb, al = a[..., :3], a[..., 3:4]
    big = np.array(Image.effect_noise((C, C), 60).filter(ImageFilter.GaussianBlur(10))).astype(np.float32)[..., None] / 255.0
    fine = np.array(Image.effect_noise((C, C), 70)).astype(np.float32)[..., None] / 255.0
    yy = np.linspace(0, 1, C, dtype=np.float32)[:, None, None]
    grey = rgb.mean(axis=2, keepdims=True)
    rgb = rgb * (1 - 0.22 * strength) + grey * 0.22 * strength      # passé au soleil
    dirt = np.clip((big - 0.45) * 1.6 + yy * 0.5, 0, 1) * 0.42 * strength
    rgb = rgb * (1 - dirt) + np.array([70, 62, 52], np.float32) * dirt
    rgb *= 0.9 + 0.12 * fine
    rust = np.zeros((C, C), np.float32)
    rimg = Image.new('L', (C, C), 0)
    rd = ImageDraw.Draw(rimg)
    for _ in range(int(3 + 6 * strength)):                           # éclats d'émail rouillés
        x, y = rng.uniform(10, 246), rng.uniform(10, 246)
        r = rng.uniform(2, 7)
        rd.ellipse([x - r, y - r, x + r * rng.uniform(1, 2), y + r], fill=255)
    for _ in range(int(2 + 3 * strength)):                           # coulures
        x, y = rng.uniform(20, 236), rng.uniform(10, 140)
        rd.line([(x, y), (x + rng.uniform(-3, 3), y + rng.uniform(30, 90))], fill=rng.randint(90, 180), width=rng.randint(2, 5))
    rust = np.array(rimg.filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32)[..., None] / 255.0
    rgb = rgb * (1 - rust) + np.array([96, 52, 26], np.float32) * rust * (0.7 + 0.5 * fine)
    if sticker and rng.random() < 0.5 * strength:                             # reste d'autocollant
        x, y = rng.uniform(40, 170), rng.uniform(40, 170)
        s = Image.new('L', (C, C), 0)
        ImageDraw.Draw(s).rectangle([x, y, x + rng.uniform(30, 60), y + rng.uniform(18, 40)], fill=255)
        s = np.array(s.rotate(rng.uniform(-30, 30), center=(x, y))).astype(np.float32)[..., None] / 255.0 * (fine > 0.35)
        rgb = rgb * (1 - s) + np.array([214, 210, 196], np.float32) * s
    out = np.concatenate([np.clip(rgb, 0, 255), al], axis=2).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


def main():
    kinds = ['stop', 'interdit', 'cedez', '30', 'pieton', 'unique', 'plaque0', 'plaque1']
    atlas = Image.new('RGBA', (C * 4, C * 2), (0, 0, 0, 0))
    for i, k in enumerate(kinds):
        im = age(sign(k), 0.8 if not k.startswith("plaque") else 0.6, not k.startswith("plaque"))
        atlas.paste(im, ((i % 4) * C, (i // 4) * C))
    out = ROOT / 'assets' / 'rues'
    out.mkdir(parents=True, exist_ok=True)
    atlas.save(out / 'panneaux.png')
    print('panneaux.png', atlas.size)


if __name__ == '__main__':
    main()
