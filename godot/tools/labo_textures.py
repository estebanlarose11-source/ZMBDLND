#!/usr/bin/env python3
"""Textures du mobilier du labo refaites en français (les modèles Sketchfab gardent les leurs) :
- panneaux_virus : « ZONE RESTREINTE / ACCÈS INTERDIT » et « DANGER / RISQUE BIOLOGIQUE » (pictogrammes et salissures gardés) ;
- ordinateur : un écran d'analyse du virus à la place du bureau d'un autre logiciel, + une carte d'émission (seul l'écran s'allume).
Le jeu remplace les textures en chargeant le modèle (level.gd, LABO_TEX). Sortie : assets/labo_fr/ (à relancer après un nouvel import des modèles, il faut les .webp extraits des .glb).
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
LABO = ROOT / "assets" / "labo"
OUT = ROOT / "assets" / "labo_fr"          # versionné (assets/labo/*.webp est extrait des .glb à l'import, non versionné)
T = Image.Transpose
BOLD = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"
REG = "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"


def font(path, size):
    return ImageFont.truetype(path, size)


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def fit_text(d, box, lines, path, fill, max_size, gap=0.12):
    """Écrit les lignes centrées dans la boîte, à la plus grande taille qui tient."""
    x0, y0, x1, y1 = box
    size = max_size
    while size > 8:
        f = font(path, size)
        ws = [d.textbbox((0, 0), s, font=f) for s in lines]
        h = sum(b[3] - b[1] for b in ws) + gap * size * (len(lines) - 1)
        if max(b[2] - b[0] for b in ws) <= x1 - x0 and h <= y1 - y0:
            break
        size -= 1
    f = font(path, size)
    ws = [d.textbbox((0, 0), s, font=f) for s in lines]
    h = sum(b[3] - b[1] for b in ws) + gap * size * (len(lines) - 1)
    y = y0 + (y1 - y0 - h) / 2
    for s, b in zip(lines, ws):
        d.text((x0 + (x1 - x0 - (b[2] - b[0])) / 2 - b[0], y - b[1]), s, font=f, fill=fill)
        y += b[3] - b[1] + gap * size


def fit_left(d, box, lines, paths, fill, max_size, gap=0.18):
    """Lignes alignées à gauche (une police par ligne), même taille pour toutes."""
    x0, y0, x1, y1 = box
    size = max_size
    while size > 8:
        fs = [font(p, size) for p in paths]
        ws = [d.textbbox((0, 0), s, font=f) for s, f in zip(lines, fs)]
        h = sum(b[3] - b[1] for b in ws) + gap * size * (len(lines) - 1)
        if max(b[2] - b[0] for b in ws) <= x1 - x0 and h <= y1 - y0:
            break
        size -= 1
    fs = [font(p, size) for p in paths]
    ws = [d.textbbox((0, 0), s, font=f) for s, f in zip(lines, fs)]
    h = sum(b[3] - b[1] for b in ws) + gap * size * (len(lines) - 1)
    y = y0 + (y1 - y0 - h) / 2
    for s, b, f in zip(lines, ws, fs):
        d.text((x0 - b[0], y - b[1]), s, font=f, fill=fill)
        y += b[3] - b[1] + gap * size


def text_mask(img, box, text_px, grow=7):
    """Masque de l'ancien texte (élargi : les bords adoucis des lettres partent aussi)."""
    x0, y0, x1, y1 = box
    m = Image.new("L", img.size, 0)
    p, pm = img.load(), m.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            if text_px(p[x, y]):
                pm[x, y] = 255
    return m.filter(ImageFilter.MaxFilter(grow))


def regrime(new, old, box, keep, mask):
    """Remet les salissures de l'ancienne image (pixels choisis par keep, hors de l'ancien texte)."""
    x0, y0, x1, y1 = box
    po, pn, pm = old.load(), new.load(), mask.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            if pm[x, y] == 0 and keep(po[x, y]) and lum(pn[x, y]) > 170:
                pn[x, y] = po[x, y]


def clear(img, mask, base=None):
    """Efface l'ancien texte (masque) en le bouchant avec ce qui l'entoure (taches et usure comprises)."""
    import cv2
    import numpy as np
    arr = cv2.cvtColor(np.array(img), cv2.COLOR_RGB2BGR)
    out = cv2.inpaint(arr, np.array(mask), 9, cv2.INPAINT_TELEA)
    img.paste(Image.fromarray(cv2.cvtColor(out, cv2.COLOR_BGR2RGB)))


def sign_zone():
    src = Image.open(LABO / "panneaux_virus_0.webp").convert("RGB").transpose(T.TRANSVERSE)
    old = src.copy()
    img = src.copy()
    red = (196, 16, 22)
    band = (34, 170, 480, 296)
    # bande rouge : le texte blanc disparaît
    mb = text_mask(old, band, lambda c: lum(c) > 120 and c[1] > 90)
    clear(img, mb, red)
    d = ImageDraw.Draw(img)
    fit_text(d, (52, 176, 462, 292), ["ZONE", "RESTREINTE"], BOLD, (250, 250, 246), 64, gap=0.1)
    regrime(img, old, band, lambda c: lum(c) < 60, mb)
    # partie blanche : l'ancien texte noir disparaît (le pictogramme à droite reste)
    white = (238, 238, 234)
    txt = (30, 326, 318, 466)
    mt = text_mask(old, txt, lambda c: lum(c) < 110 and abs(c[0] - c[1]) < 40)
    clear(img, mt, white)
    d = ImageDraw.Draw(img)
    fit_left(d, (40, 334, 312, 460), ["ACCÈS INTERDIT", "PERSONNEL AUTORISÉ", "UNIQUEMENT"], [BOLD, REG, REG], (16, 16, 16), 40)
    regrime(img, old, txt, lambda c: 130 < lum(c) < 215, mt)
    img.transpose(T.TRANSVERSE).save(OUT / "panneaux_virus_0_fr.webp", quality=92)


def sign_bio():
    src = Image.open(LABO / "panneaux_virus_3.webp").convert("RGB").transpose(T.FLIP_TOP_BOTTOM)
    old = src.copy()
    img = src.copy()
    yel = (246, 196, 20)
    box = (52, 374, 344, 470)
    m = text_mask(old, box, lambda c: lum(c) < 150)
    clear(img, m, yel)
    d = ImageDraw.Draw(img)
    fit_text(d, (60, 380, 336, 466), ["RISQUE", "BIOLOGIQUE"], BOLD, (22, 18, 12), 52, gap=0.08)
    regrime(img, old, box, lambda c: lum(c) > 215, m)
    img.transpose(T.FLIP_TOP_BOTTOM).save(OUT / "panneaux_virus_3_fr.webp", quality=92)


def screen(w, h):
    """Écran du poste d'analyse : séquence du virus, courbe de propagation, alerte de confinement."""
    img = Image.new("RGB", (w, h), (6, 14, 26))
    d = ImageDraw.Draw(img)
    rnd = random.Random(26)
    cyan, teal, red, amber = (60, 220, 255), (40, 160, 190), (255, 60, 50), (255, 180, 40)
    # barre de titre
    d.rectangle((0, 0, w, 26), fill=(14, 40, 66))
    d.text((8, 5), "BRÈCHE-26  ·  ANALYSE DE LA SOUCHE ZMB", font=font(MONO, 13), fill=cyan)
    d.text((w - 70, 5), "04:17", font=font(MONO, 13), fill=cyan)
    # double hélice à gauche
    hx, hy, hh = 18, 40, h - 96
    for i in range(0, hh, 3):
        t = i / 18.0
        a = math.sin(t) * 26
        b = -a
        y = hy + i
        c1 = tuple(int(v * (0.55 + 0.45 * math.cos(t))) for v in cyan)
        d.ellipse((hx + 30 + a - 2, y - 2, hx + 30 + a + 2, y + 2), fill=c1)
        d.ellipse((hx + 30 + b - 2, y - 2, hx + 30 + b + 2, y + 2), fill=(200, 80, 220))
        if i % 9 == 0:
            d.line((hx + 30 + a, y, hx + 30 + b, y), fill=(40, 90, 120), width=1)
    # séquence
    f = font(MONO, 11)
    x0 = 96
    for k in range(9):
        s = "".join(rnd.choice("ACGT") for _ in range(26))
        col = red if k in (3, 6) else teal
        d.text((x0, 38 + k * 14), s, font=f, fill=col)
    # courbe de propagation
    gx0, gy0, gx1, gy1 = x0, 172, w - 12, h - 62
    d.rectangle((gx0, gy0, gx1, gy1), outline=(30, 70, 100))
    for k in range(1, 5):
        y = gy0 + k * (gy1 - gy0) / 5
        d.line((gx0, y, gx1, y), fill=(16, 40, 60))
    pts = []
    for i in range(0, 61):
        u = i / 60
        v = 1 / (1 + math.exp(-10 * (u - 0.55)))
        pts.append((gx0 + u * (gx1 - gx0), gy1 - v * (gy1 - gy0) * 0.92 - rnd.random() * 2))
    d.line(pts, fill=amber, width=2)
    d.text((gx0 + 6, gy0 + 4), "PROPAGATION  +312 %", font=font(MONO, 11), fill=amber)
    # alerte
    d.rectangle((0, h - 50, w, h), fill=(70, 8, 8))
    d.rectangle((0, h - 50, w, h - 47), fill=red)
    fit_text(d, (10, h - 44, w - 10, h - 4), ["⚠ CONFINEMENT ROMPU — NIVEAU 4"], "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", (255, 210, 200), 22)
    # lignes de balayage + léger flou (écran)
    sc = Image.new("RGB", (w, h), (0, 0, 0))
    sd = ImageDraw.Draw(sc)
    for y in range(0, h, 3):
        sd.line((0, y, w, y), fill=(255, 255, 255))
    img = Image.blend(img, Image.composite(img, Image.new("RGB", (w, h)), sc.convert("L")), 0.25)
    return img.filter(ImageFilter.GaussianBlur(0.4))


def computer():
    atlas = Image.open(LABO / "ordinateur_0.webp").convert("RGB")
    box = (734, 20, 1014, 485)
    w, h = box[3] - box[1], box[2] - box[0]          # écran à l'endroit : 465 × 280
    scr = screen(w, h).transpose(T.TRANSVERSE)
    atlas.paste(scr, box[:2])
    atlas.save(OUT / "ordinateur_0_fr.webp", quality=92)
    em = Image.new("RGB", atlas.size, (0, 0, 0))
    em.paste(scr, box[:2])
    em.save(OUT / "ordinateur_em.webp", quality=90)


def wall_screen():
    """Écran mural des salles récentes : état des secteurs, plan simplifié, alerte de confinement."""
    w, h = 1024, 576
    img = Image.new("RGB", (w, h), (5, 12, 22))
    d = ImageDraw.Draw(img)
    cyan, dim, red, amber = (70, 215, 255), (34, 90, 120), (255, 64, 52), (255, 182, 46)
    d.rectangle((0, 0, w, 56), fill=(12, 36, 60))
    d.text((24, 12), "BRÈCHE-26  ·  CENTRE DE RECHERCHE", font=font(BOLD, 30), fill=cyan)
    d.rectangle((w - 196, 10, w - 20, 46), fill=(120, 14, 10))
    fit_text(d, (w - 190, 12, w - 26, 44), ["ALERTE"], BOLD, (255, 225, 215), 28)
    # plan simplifié des secteurs
    px, py = 36, 86
    d.text((px, py), "PLAN DU COMPLEXE", font=font(MONO, 18), fill=dim)
    zones = [(px + 10, py + 40, px + 170, py + 160, "A", "SAS", amber), (px + 190, py + 40, px + 300, py + 110, "", "GALERIES", dim),
             (px + 190, py + 130, px + 420, py + 300, "B", "LABO 1", red), (px + 10, py + 190, px + 170, py + 300, "C", "ÉNERGIE", red),
             (px + 10, py + 320, px + 200, py + 420, "C", "PLAN", amber), (px + 220, py + 320, px + 420, py + 420, "", "SALLE FORTE", dim)]
    for x0, y0, x1, y1, k, name, col in zones:
        d.rectangle((x0, y0, x1, y1), outline=col, width=3)
        d.rectangle((x0 + 3, y0 + 3, x1 - 3, y1 - 3), fill=tuple(int(c * 0.14) for c in col))
        if k:
            d.text((x0 + 10, y0 + 6), k, font=font(BOLD, 26), fill=col)
        d.text((x0 + 10, y1 - 28), name, font=font(MONO, 16), fill=col)
    # état des secteurs
    sx = 500
    rows = [("SECTEUR A · SAS D'ENTRÉE", "SORTIE EFFONDRÉE", amber), ("GALERIES DE SERVICE", "ACCÈS RESTREINT", dim),
            ("SECTEUR B · LABORATOIRES", "CONTAMINÉ", red), ("SECTEUR C · ÉNERGIE", "HORS LIGNE", red),
            ("MONTE-CHARGE DE SECOURS", "SANS COURANT", amber), ("SOUCHE ZMB · PROPAGATION", "+312 %", red)]
    for i, (a_, b_, col) in enumerate(rows):
        y = 96 + i * 62
        d.rectangle((sx, y, w - 28, y + 50), fill=(10, 26, 42))
        d.rectangle((sx, y, sx + 6, y + 50), fill=col)
        d.text((sx + 20, y + 6), a_, font=font(MONO, 17), fill=(170, 205, 225))
        d.text((sx + 20, y + 27), b_, font=font(BOLD, 19), fill=col)
    d.rectangle((0, h - 70, w, h), fill=(80, 8, 8))
    d.rectangle((0, h - 70, w, h - 64), fill=red)
    fit_text(d, (20, h - 60, w - 20, h - 8), ["⚠  CONFINEMENT ROMPU — RESTEZ DANS LES ZONES SÉCURISÉES"],
             "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", (255, 215, 205), 30)
    sc = Image.new("L", (w, h), 0)
    sd = ImageDraw.Draw(sc)
    for y in range(0, h, 3):
        sd.line((0, y, w, y), fill=255)
    img = Image.blend(img, Image.composite(img, Image.new("RGB", (w, h)), sc), 0.22)
    img.filter(ImageFilter.GaussianBlur(0.5)).save(OUT / "ecran_mural.webp", quality=90)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    sign_zone()
    sign_bio()
    computer()
    wall_screen()
    print("textures du labo écrites dans", OUT)
