"""Images calculées pour la ville (Import/Textures/sol et ville) : ce que les shaders Godot dessinaient à la volée.

  sol/chaussee.png  4096² : route.gdshader        R feuilles mortes · G bitume abîmé · B peinture blanche usée · A ton (0,5 = neutre)
  sol/trottoir.png  2048² : sol_ville.gdshader    R feuilles mortes · G pelouse · B allée en béton rainuré · A ton
  ville/fenetres_{bc,orm}.png 2048² : vitre.gdshader, 16 fenêtres (4 × 4) ; ville/fenetres.json : le genre de chaque case
  ville/feu.png 1024² : flammes, 16 images
  ville/grillage.png 256² : maille losange du cordon de l'armée (transparente entre les fils)

Entrée : sol.png (carte du sol tirée de l'ancien plan, tools/rues.py). Python 3 + numpy + Pillow + scipy.
    python3 unreal/Outils/textures_ville.py chemin/vers/sol.png
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ICI = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(ICI, "..", "Import", "Textures")
BOITE = (-110.0, 17.0, 170.0, 222.0)
AX, AZ, DEMI = (-31.0, 29.0, 89.0), (25.0, 85.0, 145.0), 6.0


def bruit(graine, n=1024, octaves=6):
    """Bruit raccordable 0..1 (somme d'octaves), comme la texture NOISE du jeu."""
    r = np.random.default_rng(graine)
    a = np.zeros((n, n), np.float32)
    for o in range(octaves):
        k = 4 << o
        g = r.random((k, k), np.float32)
        a += ndimage.zoom(np.pad(g, 2, mode="wrap"), n / k, order=3, mode="grid-wrap", grid_mode=True)[
            2 * n // k:2 * n // k + n, 2 * n // k:2 * n // k + n] * 0.5 ** o
    a = (a - a.mean()) / a.std()
    return np.clip(0.5 + a * 0.17, 0, 1)


NOISE = bruit(7)


def lu(x, z):
    h = NOISE.shape[0]
    return NOISE[(np.mod(z, 1) * h).astype(np.int32) % h, (np.mod(x, 1) * h).astype(np.int32) % h]


def n1(x, z):
    """Deux lectures tournées à des échelles sans rapport simple : le motif ne se répète plus à l'œil."""
    x, z = np.asarray(x, np.float32), np.asarray(z, np.float32)
    a = lu(x * .37, z * .37)
    b = lu(x * .283 * .8 - z * .283 * .6 + .37, x * .283 * .6 + z * .283 * .8 + .11)
    return np.clip(.5 + (a + b - 1) * .72, 0, 1)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grille(n):
    x = BOITE[0] + (np.arange(n, dtype=np.float32) + .5) / n * (BOITE[2] - BOITE[0])
    z = BOITE[1] + (np.arange(n, dtype=np.float32) + .5) / n * (BOITE[3] - BOITE[1])
    return np.meshgrid(x, z)


def lire_plan(chemin, n, canal):
    im = Image.open(chemin).convert("RGBA").getchannel(canal).resize((n, n), Image.BILINEAR)
    return np.asarray(im, np.float32) / 255.0


def ecrire(nom, canaux):
    os.makedirs(os.path.dirname(os.path.join(TEX, nom)), exist_ok=True)
    a = np.stack(canaux, -1)
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(TEX, nom))
    print(nom, a.shape, os.path.getsize(os.path.join(TEX, nom)) // 1024, "Ko")


def chaussee(plan):
    n = 4096
    X, Z = grille(n)
    dk = lire_plan(plan, n, "A") * 25.5
    dmg = np.clip(ss(.6, .68, n1(X * .021 + 3.1, Z * .021 + 3.1)) * .85 + ss(.72, .78, n1(X * .06, Z * .06)) * .4, 0, 1)
    peint = np.zeros_like(X)

    def bande(d, w):
        return 1 - ss(w * .5 - .03, w * .5 + .03, np.abs(d))

    for i in range(3):
        for d, long, autres in ((X - AX[i], Z, AZ), (Z - AZ[i], X, AX)):
            dedans = np.abs(d) < DEMI
            dc = np.min([np.abs(long - a) for a in autres], 0) - DEMI
            tirets = bande(d, .15) * (np.mod(long / 6.5, 1) < .46) * (dc > 7.5)
            zebres = (dc > 1.2) * (dc < 5.2) * (np.abs(d) < DEMI - .7) * (np.mod(d + .25, 1) < .5)
            peint += dedans * (tirets + zebres)
    peint = np.clip(peint, 0, 1) * (dk > .3)
    usure = ss(.22, .72, n1(X * .5, Z * .5) * .6 + n1(X * 2.3, Z * 2.3) * .4)
    peint *= usure * .8
    fe = (1 - ss(.15, .9 + .6 * n1(X * .05, Z * .05), dk)) * ss(.4, .62, n1(X * .17 + 1.3, Z * .17 + 1.3))
    fe = np.maximum(fe, ss(.8, .86, n1(X * .11 + 5, Z * .11 + 5)) * .35) * .7
    ton = .86 + .18 * n1(X * .031, Z * .031)
    c0, c1 = np.floor(X / 7), np.floor(Z / 11)
    hh = np.mod(np.sin(c0 * 12.9898 + c1 * 78.233) * 43758.5453, 1)
    fx, fz = np.mod(X / 7, 1), np.mod(Z / 11, 1)
    ton *= 1 - .3 * ((hh > .82) & (fx > .15) & (fx < .35 + .35 * np.mod(hh * 7, 1)) & (fz > .2) & (fz < .75))
    ton *= 1 - .3 * ss(.6, .75, n1(X * .09 + 7.7, Z * .09 + 7.7)) * (1 - peint)
    pn = n1(X * .045, Z * .045) * .65 + n1(X * .17, Z * .17) * .35
    ton *= 1 - .22 * ss(.5, .6, pn)                              # bitume humide par endroits
    ton *= 1 + .16 * (1 - ss(.28, .36, dk)) * (dk > 0)           # caniveau en béton, plus clair
    ecrire("sol/chaussee.png", [fe, dmg, peint, ton * .5])


def trottoir(plan):
    n = 2048
    X, Z = grille(n)
    dk = lire_plan(plan, n, "B") * 25.5
    mr, mg = lire_plan(plan, n, "R"), lire_plan(plan, n, "G")
    marche = 1 - ss(2.65, 2.95, dk + (n1(X * .4, Z * .4) - .5) * .25)
    pel = np.clip(mr * 1.3 - .15 + (n1(X * .3, Z * .3) - .5) * .4, 0, 1) * (1 - marche)
    allee = np.clip(mg * 1.3 - .15, 0, 1) * (1 - marche) * (1 - pel)
    bord = pel * (1 - pel) * 4
    fe = ss(.5, .72, n1(X * .13 + 2, Z * .13 + 2)) * (.25 + bord * .7)
    fe = np.clip(np.maximum(fe, ss(.76, .84, n1(X * .08 + 9, Z * .08 + 9)) * .5), 0, 1) * .75
    ton = (.84 + .2 * n1(X * .029, Z * .029)) * (1 - .25 * ss(.55, .7, n1(X * .05 + 1.7, Z * .05 + 1.7)) * .35 * (1 - pel))
    ton *= 1 - .2 * ss(.62, .78, n1(X * .07 + 4, Z * .07 + 4)) * marche
    ecrire("sol/trottoir.png", [fe, pel, allee, ton * .5])


def fenetres():
    """Cases 0-5 : rideau, 6-11 : pièce sombre, 12-15 : vitre cassée. Haut de l'image = haut de la fenêtre."""
    r = np.random.default_rng(11)
    c = 512
    bc = np.zeros((4 * c, 4 * c, 3), np.float32)
    orm = np.zeros((4 * c, 4 * c, 3), np.float32)
    v, u = np.meshgrid((np.arange(c) + .5) / c, (np.arange(c) + .5) / c, indexing="ij")
    for k in range(16):
        nz = n1(u * .7 + k * .37, v * .9 + k * .61)
        piece = np.array([.035, .034, .032]) * ((.6 + .8 * (1 - v)) * (.7 + .6 * r.random()))[..., None]
        # au fond de la pièce : un meuble, une porte à peine visibles
        for _ in range(3):
            x0, w, y0 = r.random() * .8, .1 + r.random() * .25, .35 + r.random() * .4
            m = (u > x0) & (u < x0 + w) & (v > y0)
            piece[m] *= .55 + .5 * r.random()
        dos = piece
        if k < 6:
            pli = .8 + .2 * np.sin(u * 46 + nz * 5) + .05 * np.sin(u * 113)
            tis = np.array([(.62, .6, .55), (.42, .33, .25), (.36, .4, .42), (.55, .5, .4), (.5, .45, .42), (.3, .33, .28)][k])
            o = .12 + .3 * r.random()
            couv = [u > o, u < 1 - o, np.abs(u - .5) > .5 - o * .9][k % 3]
            couv = ndimage.gaussian_filter(couv.astype(np.float32), 1.5)
            dos = piece * (1 - couv[..., None]) + (tis * .3 * (pli * (.75 + .25 * (1 - v)))[..., None]) * couv[..., None]
        coul = n1(u * 4 + k, v * .3)
        sale = np.clip(ss(.35, .9, nz) * .5 + v * .25 + ss(.6, .95, coul) * .3, 0, 1)
        alb = dos + np.array([.11, .105, .095]) * sale[..., None]
        rug = .06 + .5 * sale
        if k >= 12:
            cx, cy = .45 + .2 * r.random() - .05, .45 + .15 * r.random()
            a = np.arctan2(v - cy, u - cx)
            d = np.hypot(u - cx, (v - cy) * .85)
            nb = 11
            q = (a / (2 * np.pi) + .5) * nb
            i = np.floor(q).astype(int) % nb
            pic = r.random(nb + 1) * .2 + .2
            jag = pic[i] + (np.abs(q - np.floor(q) - .5) * 2) ** 1.5 * .16
            trou = d < jag
            fis = ss(.988, 1, np.abs(np.sin(a * nb / 2 + 1))) * ss(.3, 0, d - jag) * ~trou
            bordv = ss(.012, 0, np.abs(d - jag))
            alb = np.where(trou[..., None], piece * .5, alb + .22 * fis[..., None]) + .18 * bordv[..., None]
            rug = np.where(trou, 1, np.maximum(rug, fis * .8))
        y, x = divmod(k, 4)
        s = np.s_[y * c:(y + 1) * c, x * c:(x + 1) * c]
        bc[s] = np.where(alb <= .0031308, alb * 12.92, 1.055 * np.clip(alb, 0, 1) ** (1 / 2.4) - .055)
        orm[s] = np.stack([np.ones_like(rug), rug, np.zeros_like(rug)], -1)
    ecrire("ville/fenetres_bc.png", [bc[..., i] for i in range(3)])
    ecrire("ville/fenetres_orm.png", [orm[..., i] for i in range(3)])


def grillage():
    n, s = 256, 4
    y, x = np.mgrid[0:n * s, 0:n * s] / (n * s)
    # 8 losanges de 6 cm par demi-mètre ; l'image couvre 0,5 m
    a, b = np.mod((x + y) * 8, 1), np.mod((x - y) * 8, 1)
    d = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b))
    al = Image.fromarray(((d < .085) * 255).astype(np.uint8)).resize((n, n), Image.LANCZOS)
    g = np.asarray(Image.fromarray(((1 - d / .085).clip(0, 1) * 255).astype(np.uint8)).resize((n, n), Image.BOX), np.float32) / 255
    r = NOISE[:n, :n]
    ton = .38 + .25 * g
    rouille = ss(.55, .75, r)[..., None]
    c = ton[..., None] * (np.array([.95, .97, 1.]) * (1 - rouille) + np.array([.62, .38, .24]) * rouille)
    ecrire("ville/grillage.png", [c[..., 0], c[..., 1], c[..., 2], np.asarray(al, np.float32) / 255])


def feu():
    """Flammes : 16 images (4 × 4) en boucle, couleur = chaleur, transparence = flamme. Le maître multiplie par l'émission."""
    c = 256
    out = np.zeros((4 * c, 4 * c, 4), np.float32)
    v, u = np.meshgrid((np.arange(c) + .5) / c, (np.arange(c) + .5) / c, indexing="ij")
    h = 1 - v
    for k in range(16):
        t = k / 16
        a, b = lu(u * .55 + .1, v * .4 + t), lu(u * 1.1 + .43, v * .8 + 2 * t)      # le bruit monte, raccord après 16 images
        x = u - .5 + (a - .5) * .5 * h
        larg = .4 * (1 - h) ** .6 * (.75 + .5 * b)
        corps = 1 - np.abs(x) / np.maximum(larg, 1e-3)
        f = np.clip(corps * 1.6 + (b - .5) * 1.5 - h * .55, 0, 1) * ss(0, .05, h) * ss(1, .8, h)
        y, q = divmod(k, 4)
        ch = np.clip(f * 1.5, 0, 1)
        out[y * c:(y + 1) * c, q * c:(q + 1) * c] = np.stack([.55 + .45 * ch, .45 + .5 * ch ** 1.3, .3 + .6 * ch ** 2.5, ss(.12, .4, f)], -1)
    ecrire("ville/feu.png", [out[..., i] for i in range(4)])


if __name__ == "__main__":
    for f in sys.argv[2:] or ("chaussee", "trottoir", "fenetres", "grillage", "feu"):
        globals()[f](*sys.argv[1:2] if f in ("chaussee", "trottoir") else ())
