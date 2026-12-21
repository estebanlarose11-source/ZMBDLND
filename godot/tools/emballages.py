#!/usr/bin/env python3
"""R5 a : les emballages des rayons (atlas 8 × 5 cases de 256, 2048 × 1280) → godot/assets/ville/emballages.png

Chaque case est une boîte « dépliée » : bande de gauche (u 0 → 0,2) = le flanc et, en haut de cette bande, le dessus ;
le reste (u 0,22 → 1) = la face avant, l'étiquette. Les noms sont inventés (aucune marque), les médicaments portent
des noms de molécules génériques.
Rangée 0 : pharmacie · 1 : épicerie (boîtes et conserves) · 2 : cartons de réserve · 3 : bureau (archives, classeurs,
ramettes) puis verre dépoli (case 5), plateau de cantine (case 6) et feuille volante (case 7) · 4 : dessins d'enfants
(maison, soleil, famille, arbre, fleurs, arc-en-ciel, chat, bateau), au feutre et au crayon, dans la partie avant.
Vieillis : couleurs passées, poussière, coins écrasés, taches.
"""
import pathlib
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / 'assets' / 'fonts'
C = 256
SIDE = int(C * 0.2)
FX = int(C * 0.22)          # début de la face avant
rng = random.Random(2026)


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def ctext(d, text, cy, f, fill, x0=FX, x1=C):
    w = d.textlength(text, font=f)
    d.text(((x0 + x1) / 2 - w / 2, cy), text, font=f, fill=fill)


def fit(d, text, cy, name, size, fill, x0=FX + 8, x1=C - 8):
    while size > 8 and d.textlength(text, font=font(name, size)) > x1 - x0:
        size -= 1
    ctext(d, text, cy, font(name, size), fill, x0, x1)


def base(front, side=None, top=None):
    im = Image.new('RGB', (C, C), front)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, SIDE, C], fill=side or front)
    d.rectangle([0, 0, SIDE, int(C * 0.18)], fill=top or side or front)
    return im, d


def barcode(d, x, y, w=40, h=18):
    xx = x
    while xx < x + w:
        bw = rng.choice([1, 1, 2, 3])
        d.rectangle([xx, y, xx + bw - 1, y + h], fill=(20, 20, 20))
        xx += bw + rng.choice([1, 2])


# ------------------------------------------------------------------ pharmacie
PHARMA = [
    ("PARACÉTAMOL", "500 mg", "16 comprimés", (32, 92, 168)),
    ("IBUPROFÈNE", "400 mg", "20 comprimés", (196, 64, 40)),
    ("AMOXICILLINE", "1 g", "12 comprimés", (40, 132, 92)),
    ("SÉRUM PHYSIO", "5 ml", "30 unidoses", (60, 150, 200)),
    ("COMPRESSES", "stériles", "10 × 10 cm", (90, 90, 96)),
    ("VITAMINE C", "1000 mg", "effervescent", (226, 140, 30)),
    ("SIROP", "toux sèche", "flacon 150 ml", (120, 70, 150)),
    ("BANDE", "de crêpe", "4 m × 10 cm", (150, 40, 70)),
]


def pharma(i):
    name, dose, qty, col = PHARMA[i]
    white = (232, 233, 228)
    im, d = base(white, side=tuple(int(c * 0.85 + 30) for c in col), top=white)
    d.rectangle([FX, 0, C, 64], fill=col)                          # bandeau
    d.polygon([(FX, 64), (C, 40), (C, 64)], fill=tuple(int(c * 0.7) for c in col))
    fit(d, name, 82, 'Inter-Black.otf', 34, (30, 32, 36))
    ctext(d, dose, 124, font('Inter-Bold.otf', 30), col)
    ctext(d, qty, 166, font('Inter-Regular.otf', 18), (70, 72, 76))
    d.rectangle([FX + 10, 200, FX + 30, 220], outline=(150, 30, 30), width=2)   # vignette médicament
    d.text((FX + 38, 202), "Médicament", font=font('Inter-Regular.otf', 13), fill=(90, 90, 90))
    barcode(d, C - 58, 226)
    for k in range(5):                                                         # texte du flanc
        d.line([(6, 60 + k * 30), (SIDE - 6, 60 + k * 30)], fill=(250, 250, 250), width=3)
    return im


# ------------------------------------------------------------------ épicerie
FOOD = [
    ("COQUILLETTES", "pâtes de blé dur", (232, 196, 60), (200, 50, 40)),
    ("RIZ LONG", "grain · 1 kg", (240, 236, 220), (40, 90, 160)),
    ("CAFÉ MOULU", "pur arabica", (60, 36, 26), (210, 160, 70)),
    ("BISCUITS SECS", "au beurre", (210, 70, 50), (250, 220, 150)),
    ("SUCRE", "en morceaux", (240, 240, 240), (36, 70, 140)),
    ("HARICOTS VERTS", "extra-fins", (60, 120, 60), (240, 230, 200)),
    ("SOUPE", "de légumes", (210, 120, 40), (250, 240, 220)),
    ("LAIT UHT", "demi-écrémé", (230, 238, 245), (40, 110, 200)),
]


def food(i):
    name, sub, bg, fg = FOOD[i]
    im, d = base(bg, side=tuple(int(c * 0.9) for c in bg))
    d.text((FX + 10, 10), "LE PANIER", font=font('BebasNeue.woff2', 26), fill=fg)
    d.ellipse([FX + 40, 70, C - 40, 170], fill=tuple(int((a + b) / 2) for a, b in zip(bg, fg)))
    if i == 0:
        for k in range(14):
            x = FX + 60 + rng.randint(0, 100); y = 90 + rng.randint(0, 60)
            d.arc([x, y, x + 22, y + 22], 200, 340, fill=(250, 220, 90), width=6)
    elif i == 2:
        for k in range(10):
            x = FX + 60 + rng.randint(0, 100); y = 90 + rng.randint(0, 60)
            d.ellipse([x, y, x + 16, y + 11], fill=(90, 50, 30))
    elif i == 5:
        for k in range(9):
            x = FX + 60 + k * 11
            d.line([(x, 90), (x + 8, 156)], fill=(80, 160, 70), width=5)
    elif i == 6:
        d.ellipse([FX + 70, 90, C - 70, 150], fill=(200, 80, 30))
    fit(d, name, 178, 'Inter-Black.otf', 28, fg)
    ctext(d, sub, 214, font('Inter-Regular.otf', 16), fg)
    barcode(d, 6, 200, 36, 30)
    return im


# ------------------------------------------------------------------ cartons
def carton(i):
    kraft = [(170, 128, 82), (150, 112, 72), (182, 146, 98), (160, 120, 80), (210, 205, 195), (120, 118, 112),
             (176, 134, 86), (156, 116, 76)][i]
    im, d = base(kraft, side=tuple(int(c * 0.88) for c in kraft))
    ink = (40, 34, 30) if i != 5 else (220, 220, 220)
    # ruban adhésif
    tape = (200, 180, 140) if i % 2 else (196, 190, 176)
    d.rectangle([FX + 70, 0, FX + 110, 40], fill=tape)
    d.rectangle([0, 0, SIDE, 22], fill=tape)
    if i in (0, 3, 6):
        for k in range(2):
            x = FX + 30 + k * 60
            d.polygon([(x, 120), (x + 16, 96), (x + 32, 120)], fill=ink)
            d.rectangle([x + 11, 118, x + 21, 146], fill=ink)
        ctext(d, "CE CÔTÉ EN HAUT", 156, font('Inter-Bold.otf', 16), ink)
    if i in (1, 4, 7):
        ctext(d, "FRAGILE", 70, font('Inter-Black.otf', 36), (170, 36, 30))
        d.rectangle([FX + 60, 120, FX + 100, 160], outline=ink, width=4)          # verre
        d.line([(FX + 80, 160), (FX + 80, 180)], fill=ink, width=4)
    if i in (2, 5):
        ctext(d, "LOT 0" + str(rng.randint(1000, 9999)), 70, font('Inter-Bold.otf', 22), ink)
        ctext(d, "MATÉRIEL MÉDICAL", 110, font('Inter-Regular.otf', 16), ink)
    d.rectangle([FX + 120, 190, C - 12, 240], fill=(236, 234, 226))               # étiquette d'expédition
    for k in range(3):
        d.line([(FX + 126, 200 + k * 12), (C - 18 - rng.randint(0, 30), 200 + k * 12)], fill=(60, 60, 60), width=2)
    return im


# ------------------------------------------------------------------ bureau
def bureau(i):
    if i <= 1:                                    # boîte d'archives
        bg = (226, 218, 196) if i == 0 else (196, 206, 214)
        im, d = base(bg, side=tuple(int(c * 0.9) for c in bg))
        ctext(d, "ARCHIVES", 30, font('Inter-Bold.otf', 26), (60, 60, 70))
        d.rectangle([FX + 20, 80, C - 20, 190], fill=(246, 244, 236), outline=(90, 90, 90), width=2)
        d.text((FX + 30, 92), "Année : 20" + str(rng.randint(15, 25)), font=font('LiberationSerif-Italic.ttf', 20), fill=(30, 40, 120))
        d.text((FX + 30, 130), "Dossiers " + rng.choice(["A–F", "G–M", "N–Z", "1–40"]), font=font('LiberationSerif-Italic.ttf', 20), fill=(30, 40, 120))
        d.ellipse([FX + 90, 206, FX + 130, 246], fill=tuple(int(c * 0.6) for c in bg))
        return im
    if i <= 3:                                    # classeur (dos)
        bg = [(40, 70, 130), (150, 40, 40)][i - 2]
        im, d = base(bg)
        d.rectangle([FX + 40, 30, C - 40, 120], fill=(240, 238, 230))
        d.text((FX + 52, 50), rng.choice(["Factures", "Courrier", "Comptes"]), font=font('LiberationSerif-Italic.ttf', 24), fill=(20, 20, 60))
        d.ellipse([FX + 80, 170, FX + 130, 220], fill=(30, 30, 30))
        d.ellipse([FX + 92, 182, FX + 118, 208], fill=bg)
        return im
    if i == 4:                                    # ramette de papier
        im, d = base((236, 236, 232), side=(250, 250, 248))
        d.rectangle([FX, 60, C, 180], fill=(40, 120, 70))
        ctext(d, "PAPIER A4", 84, font('Inter-Black.otf', 30), (250, 250, 250))
        ctext(d, "80 g · 500 feuilles", 130, font('Inter-Regular.otf', 16), (230, 240, 230))
        for k in range(0, C, 4):
            d.line([(0, k), (SIDE, k)], fill=(226, 226, 222))
        return im
    if i == 5:                                    # verre dépoli (éclats)
        im = Image.new('RGB', (C, C), (150, 175, 180))
        return im
    if i == 6:                                    # plateau de cantine
        im, d = base((50, 100, 140))
        d.rounded_rectangle([FX + 16, 20, C - 16, C - 20], 18, outline=(36, 80, 115), width=8)
        d.rounded_rectangle([FX + 30, 40, FX + 110, 130], 12, fill=(42, 90, 128))
        return im
    im = Image.new('RGB', (C, C), (232, 230, 220))      # feuille volante, écrite à la main
    d = ImageDraw.Draw(im)
    for k in range(18):
        y = 20 + k * 13
        d.line([(10, y), (C - 10, y)], fill=(170, 190, 220))
        if k > 1 and rng.random() < 0.8:
            d.line([(16, y - 3), (16 + rng.randint(60, 220), y - 3)], fill=(40, 50, 110), width=2)
    return im


def dessin(i):
    """Dessin d'enfant au feutre sur papier blanc (dans la partie avant de la case, u 0,22 → 1)."""
    im = Image.new('RGB', (C, C), (236, 233, 222))
    d = ImageDraw.Draw(im)
    X0 = FX + 6
    def wob(pts, col, w=5):
        q = [(x + rng.randint(-2, 2), y + rng.randint(-2, 2)) for x, y in pts]
        d.line(q, fill=col, width=w, joint='curve')
    sun = (240, 190, 30)
    if i in (0, 1, 5):
        d.ellipse([C - 64, 10, C - 18, 56], fill=sun)
        for k in range(8):
            a = k * 0.785
            import math
            wob([(C - 41 + 30 * math.cos(a), 33 + 30 * math.sin(a)), (C - 41 + 42 * math.cos(a), 33 + 42 * math.sin(a))], sun, 4)
    d.rectangle([FX, 214, C, C], fill=(90, 170, 70))                              # l'herbe
    if i in (0, 3):                                                               # maison
        d.rectangle([X0 + 30, 120, X0 + 130, 214], outline=(200, 40, 40), width=5)
        d.polygon([(X0 + 22, 122), (X0 + 80, 70), (X0 + 138, 122)], outline=(120, 60, 30), fill=(200, 80, 50))
        d.rectangle([X0 + 66, 160, X0 + 92, 214], fill=(110, 70, 40))
        d.rectangle([X0 + 40, 134, X0 + 60, 154], outline=(40, 80, 200), width=4)
    if i in (1, 2, 6):                                                            # personnages (famille, enfant, chat)
        for k in range(3 if i == 2 else 1):
            x = X0 + 40 + k * 50
            col = [(40, 80, 200), (220, 60, 120), (240, 140, 30)][k]
            d.ellipse([x - 14, 110, x + 14, 138], outline=(30, 30, 30), width=3)
            wob([(x, 138), (x, 180)], col, 6)
            wob([(x - 22, 150), (x + 22, 150)], col, 5)
            wob([(x, 180), (x - 14, 212)], (30, 30, 30), 4)
            wob([(x, 180), (x + 14, 212)], (30, 30, 30), 4)
        if i == 6:
            d.ellipse([X0 + 110, 170, X0 + 170, 212], fill=(60, 60, 60))
            d.polygon([(X0 + 150, 172), (X0 + 158, 150), (X0 + 166, 176)], fill=(60, 60, 60))
    if i == 3 or i == 4:                                                          # arbre, fleurs
        d.rectangle([C - 70, 140, C - 54, 214], fill=(110, 70, 40))
        d.ellipse([C - 100, 80, C - 24, 150], fill=(50, 140, 60))
        for k in range(5):
            x = X0 + 20 + k * 30
            wob([(x, 214), (x, 180)], (40, 120, 40), 4)
            d.ellipse([x - 10, 166, x + 10, 186], fill=[(220, 40, 60), (240, 200, 40), (160, 60, 200), (240, 120, 40), (60, 120, 220)][k])
    if i == 5:                                                                    # arc-en-ciel
        for k, col in enumerate([(220, 40, 40), (240, 140, 30), (240, 210, 40), (60, 160, 60), (50, 90, 210), (130, 60, 180)]):
            d.arc([X0 + 4 + k * 9, 60 + k * 9, C - 20 - k * 9, 300 - k * 9], 180, 360, fill=col, width=9)
    if i == 7:                                                                    # bateau sur la mer
        d.rectangle([FX, 160, C, C], fill=(60, 110, 200))
        d.polygon([(X0 + 30, 160), (C - 30, 160), (C - 50, 190), (X0 + 50, 190)], fill=(150, 60, 30))
        wob([(X0 + 110, 160), (X0 + 110, 70)], (60, 40, 20), 5)
        d.polygon([(X0 + 114, 72), (X0 + 114, 150), (X0 + 170, 150)], fill=(240, 240, 240), outline=(40, 40, 40))
    names = ["LÉA", "TOM", "INÈS", "NOAH", "JADE", "HUGO", "LOU", "SACHA"]
    d.text((X0 + 4, 8), names[i], font=font('Inter-Bold.otf', 20), fill=(40, 40, 140))
    return im


def age(im, strength):
    a = np.asarray(im).astype(np.float32)
    big = np.array(Image.effect_noise((C, C), 60).filter(ImageFilter.GaussianBlur(12))).astype(np.float32)[..., None] / 255.0
    fine = np.array(Image.effect_noise((C, C), 80)).astype(np.float32)[..., None] / 255.0
    a = a * (1 - 0.25 * strength) + np.array([150, 140, 120], np.float32) * 0.25 * strength      # passé
    a *= 1 - strength * 0.35 * np.clip(big - 0.45, 0, 1) * 2                                        # crasse
    a *= 0.94 + 0.08 * fine
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    for _ in range(int(3 * strength)):                                                             # taches, éraflures
        x, y = rng.randint(FX, C - 20), rng.randint(0, C - 20)
        r = rng.randint(4, 14)
        d.ellipse([x, y, x + r, y + r * 0.8], fill=(110, 96, 74))
    for _ in range(int(4 * strength)):
        x, y = rng.randint(FX, C), rng.randint(0, C)
        d.line([(x, y), (x + rng.randint(-30, 30), y + rng.randint(-6, 6))], fill=(200, 196, 186), width=1)
    d.line([(FX - 1, 0), (FX - 1, C)], fill=(60, 56, 50), width=2)                               # pli entre flanc et face
    return img.filter(ImageFilter.GaussianBlur(0.5))


def verre():
    """Verre sale (512², RGBA) : voile de poussière plus épais en bas, traces de doigts et de pluie, coulures."""
    N = 512
    big = np.array(Image.effect_noise((N, N), 70).filter(ImageFilter.GaussianBlur(18))).astype(np.float32) / 255.0
    fine = np.array(Image.effect_noise((N, N), 90).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255.0
    y = np.linspace(0, 1, N)[:, None]
    a = 0.10 + 0.22 * np.clip(big - 0.35, 0, 1) * 2 + 0.06 * fine + 0.10 * y ** 3
    streak = Image.new('L', (N, N), 0)
    d = ImageDraw.Draw(streak)
    for _ in range(70):                                   # coulures de pluie
        x = rng.randint(0, N); y0 = rng.randint(0, N // 2)
        d.line([(x, y0), (x + rng.randint(-6, 6), y0 + rng.randint(60, 260))], fill=rng.randint(30, 80), width=rng.randint(1, 3))
    for _ in range(14):                                   # traces de mains
        x, yy = rng.randint(0, N), rng.randint(N // 3, N)
        d.ellipse([x, yy, x + rng.randint(20, 40), yy + rng.randint(30, 50)], fill=rng.randint(25, 60))
    a += np.array(streak.filter(ImageFilter.GaussianBlur(2)), np.float32) / 255.0 * 0.6
    a = np.clip(a, 0, 0.85)
    rgb = np.stack([0.80 + 0.1 * big, 0.80 + 0.08 * big, 0.76 + 0.06 * big], -1)
    img = np.concatenate([rgb, a[..., None]], -1)
    return Image.fromarray((img * 255).astype(np.uint8), 'RGBA')


def main():
    atlas = Image.new('RGB', (C * 8, C * 5))
    rows = [pharma, food, carton, bureau, dessin]
    for r, f in enumerate(rows):
        for c in range(8):
            im = f(c)
            if not (r == 3 and c == 5):
                im = age(im, 0.7 if r == 2 else 0.3 if r == 4 else 0.45)
            atlas.paste(im, (c * C, r * C))
    out = ROOT / 'assets' / 'ville'
    atlas.save(out / 'emballages.png')
    print('emballages →', out / 'emballages.png')
    verre().save(out / 'verre_sale.png')
    print('verre sale →', out / 'verre_sale.png')


if __name__ == '__main__':
    main()
