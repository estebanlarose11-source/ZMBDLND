#!/usr/bin/env python3
"""Plan vu de dessus de la carte agrandie (étape 14 bis), pour la proposition au propriétaire (HISTOIRE.md).

Usage : python3 tools/plan_carte.py <grille.png> <sortie.png>
<grille.png> vient du jeu : godot --headless --path . -- --check --grille=<grille.png>
(1 pixel = 1 m, depuis x = -76, z = -70). Le nord (le camp médical, +z) est en haut.
"""
import sys
from PIL import Image, ImageDraw, ImageFont

GRILLE, OUT = sys.argv[1], sys.argv[2]
FONTS = __file__.rsplit("/", 2)[0] + "/assets/fonts/"
OX, OZ = -76, -70
X0, X1, Z0, Z1 = -40, 96, 12, 154        # le morceau de ville montré
K = 6                                      # pixels par mètre
ML, MT = 30, 90                            # marges
W_MAP, H_MAP = (X1 - X0) * K, (Z1 - Z0) * K
PANEL = 620
W, H = ML + W_MAP + 30 + PANEL + 20, MT + H_MAP + 40


def f(name, size):
    return ImageFont.truetype(FONTS + name, size)


F_T = f("Inter-Black.otf", 34)
F_B = f("Inter-Bold.otf", 17)
F_S = f("Inter-SemiBold.otf", 14)
F_R = f("Inter-Regular.otf", 14)
F_N = f("Inter-Black.otf", 20)


def P(x, z):
    """Monde (x, z) → pixel : le nord (+z) en haut ; vu d'au-dessus, +x est alors à gauche."""
    return ML + (X1 - x) * K, MT + (Z1 - z) * K


def R(x0, z0, x1, z1):
    a, b = P(x1, z1), P(x0, z0)
    return [a[0], a[1], b[0], b[1]]


img = Image.new("RGB", (W, H), (24, 24, 26))
d = ImageDraw.Draw(img, "RGBA")

# ---- fond : la grille du jeu (rues claires, bâtiments sombres, grillage jaune)
g = Image.open(GRILLE).convert("RGB")
crop = g.crop((X0 - OX, Z0 - OZ, X1 - OX, Z1 - OZ)).transpose(Image.Transpose.ROTATE_180)
crop = crop.resize((W_MAP, H_MAP), Image.Resampling.NEAREST)
px = crop.load()
for j in range(H_MAP):
    for i in range(W_MAP):
        r, gg, b = px[i, j]
        if r > 150 and gg > 150 and b > 150:      # sol libre : rue
            px[i, j] = (196, 194, 186)
        elif r < 30:                              # bâtiment
            px[i, j] = (92, 92, 98)
        elif r > 200 and b < 80:                  # grillage
            px[i, j] = (230, 180, 40)
        elif r > 100 and b < 70:                  # obstacle bas (épave, bidon…)
            px[i, j] = (150, 130, 112)
img.paste(crop, (ML, MT))

# hors de la zone de jeu : voilé
d.rectangle(R(X0, Z0, -38, Z1), fill=(20, 20, 22, 150))
d.rectangle(R(94, Z0, X1, Z1), fill=(20, 20, 22, 150))
d.rectangle(R(X0, 151, X1, Z1), fill=(20, 20, 22, 150))
d.rectangle(R(X0, Z0, X1, 17), fill=(20, 20, 22, 190))


def label(x, z, text, font=F_B, fill=(255, 255, 255), bg=(0, 0, 0, 170), anchor="mm"):
    p = P(x, z)
    bb = d.textbbox(p, text, font=font, anchor=anchor)
    d.rectangle([bb[0] - 4, bb[1] - 3, bb[2] + 4, bb[3] + 3], fill=bg)
    d.text(p, text, font=font, fill=fill, anchor=anchor)


def place(r, col, name, sub=None, lz=None):
    d.rectangle(R(*r), fill=col + (205,), outline=(255, 255, 255, 230), width=2)
    cx, cz = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
    if lz is not None: cz = lz
    label(cx, cz + (1.6 if sub else 0), name, F_B, (255, 255, 255), (0, 0, 0, 0))
    if sub:
        label(cx, cz - 2.2, sub, F_S, (255, 255, 255), (0, 0, 0, 0))


def blocked(x0, z0, x1, z1, text, tx, tz, col=(210, 40, 30)):
    d.rectangle(R(x0, z0, x1, z1), fill=col + (120,))
    a = P(x1, z1); b = P(x0, z0)
    d.line([a, b], fill=col + (255,), width=4)
    d.line([(a[0], b[1]), (b[0], a[1])], fill=col + (255,), width=4)
    label(tx, tz, text, F_S, (255, 235, 230), (120, 10, 5, 220))


# ---- les lieux
place((38, 37, 78, 53), (200, 160, 30), "L'ÉCOLE", "classes · cantine · gymnase")
place((0, 58, 18, 73), (40, 160, 90), "PHARMACIE", "réserve à clé")
place((-20, 57, -2, 72), (40, 90, 190), "COMMISSARIAT", "armurerie")
place((61, 59, 75, 70), (150, 120, 90), "MAISON", "Valcourt")
place((-20, 97, 18, 113), (220, 110, 30), "SUPERMARCHÉ", "rayons · caisses · réserve")
place((-36, 98, -24, 110), (220, 110, 30), "STATION", "carburant")
place((40, 97, 78, 113), (200, 60, 70), "L'HÔPITAL", "urgences · bloc · labo")
place((-16, 116, 17, 134), (120, 70, 170), "MÉTRO", "station fermée")
place((13, 141, 22, 148), (235, 235, 235), "", None)
label(17.5, 144.5, "CAMP", F_S, (20, 20, 20), (0, 0, 0, 0))
for r in [(33.8, 135.6, 38.2, 141.6), (40.3, 135.6, 44.7, 141.6)]:
    d.rectangle(R(*r), fill=(235, 235, 235, 220), outline=(255, 255, 255))
label(17, 151.8, "CAMP MÉDICAL DE L'ARMÉE (livrer le vaccin)", F_S, (255, 255, 255), (20, 90, 40, 230))

# zone d'atterrissage proposée (côté camp)
c = P(70, 142)
d.ellipse([c[0] - 7 * K, c[1] - 7 * K, c[0] + 7 * K, c[1] + 7 * K], outline=(110, 255, 90), width=4)
d.text(c, "H", font=F_T, fill=(110, 255, 90), anchor="mm")
label(70, 133.2, "hélicoptère (fin)", F_S, (190, 255, 170), (0, 0, 0, 190))

# le monument (repère)
label(27, 86, "monument", F_R, (40, 40, 40), (0, 0, 0, 0))

# ---- le barrage de l'armée : coupe la ville en deux (le camp est derrière)
for x0, x1 in [(-38, -20), (18, 40), (78, 94)]:
    d.rectangle(R(x0, 114, x1, 116.5), fill=(170, 20, 20, 255))
    for x in range(x0, x1, 3):
        a = P(x + 1.5, 115.2)
        d.line([(a[0] - 7, a[1] - 7), (a[0] + 7, a[1] + 7)], fill=(255, 220, 220), width=2)
label(4, 115.2, "BARRAGE DE L'ARMÉE : on ne passe pas", F_S, (255, 255, 255), (150, 15, 15, 235))

# ---- rues bloquées et dangers
blocked(18, 54, 38, 58, "", 28, 56)
label(28, 60.5, "épaves et incendie", F_S, (255, 235, 230), (120, 10, 5, 220))
blocked(78, 54, 94, 58, "", 86, 56)
label(86, 60.5, "bus couché", F_S, (255, 235, 230), (120, 10, 5, 220))
blocked(40, 94.5, 78, 97, "", 59, 95.5, col=(150, 40, 30))
label(59, 92.4, "urgences condamnées (sacs de sable)", F_S, (255, 235, 230), (120, 10, 5, 220))
# la horde, entassée contre le barrage
import random
random.seed(4)
for _ in range(70):
    x, z = random.uniform(20, 38), random.uniform(99, 112.5)
    p = P(x, z)
    d.ellipse([p[0] - 4, p[1] - 4, p[0] + 4, p[1] + 4], fill=(150, 30, 160, 230))
label(29, 106, "LA HORDE", F_B, (255, 255, 255), (90, 10, 100, 230))

# ---- le chemin principal (quêtes 3 à 8) : flèches numérotées
GOLD = (255, 200, 40, 255)


def path(pts, col=GOLD, w=5, dash=False):
    q = [P(x, z) for x, z in pts]
    if not dash:
        d.line(q, fill=col, width=w, joint="curve")
        return
    for a, b in zip(q, q[1:]):
        L = ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2) ** 0.5
        n = max(1, int(L / 16))
        for k in range(n):
            if k % 2: continue
            t0, t1 = k / n, min(1, (k + 1) / n)
            d.line([(a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0),
                    (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)], fill=col, width=w)


def num(x, z, n, col=(255, 200, 40)):
    p = P(x, z)
    d.ellipse([p[0] - 15, p[1] - 15, p[0] + 15, p[1] + 15], fill=col + (255,), outline=(0, 0, 0), width=2)
    d.text(p, str(n), font=F_N, fill=(0, 0, 0), anchor="mm")


# 3 : le portail → maison : par le raccourci de l'école (dangereux) ou le grand tour par l'ouest
path([(27, 19), (27, 30), (50, 30), (50, 37)])
path([(50, 53), (50, 56), (59, 56), (59, 76), (67, 76), (67, 70)])
path([(50, 37), (50, 53)], col=(255, 120, 40, 255), dash=True)
label(64, 33, "raccourci dangereux", F_S, (255, 255, 255), (170, 70, 10, 230))
path([(24, 30), (-30, 30), (-30, 85), (60, 85)], col=(255, 200, 40, 150), w=3, dash=True)
label(-29, 40, "le grand tour", F_S, (60, 40, 0), (255, 215, 90, 210))
# 4 : maison → pharmacie
path([(64, 78), (9, 78), (9, 73)])
# 5 : pharmacie → hôpital par la rue est et l'arrière (quai de livraison)
path([(12, 80), (86, 80), (86, 112), (68, 112), (68, 113)])
label(68, 118.6, "quai de livraison", F_S, (255, 255, 255), (0, 0, 0, 190))
# 6 : hôpital → commissariat
path([(84, 90), (-11, 90), (-11, 72)])
# 7 : la bouche d'égout devant le commissariat, puis sous la ville jusqu'au métro
path([(-6, 86), (-6, 95), (-1, 118), (24, 126)], col=(60, 170, 255, 255), w=5, dash=True)
label(-24, 124, "sous la ville :", F_S, (255, 255, 255), (20, 70, 140, 230))
label(-24, 120.8, "égouts puis métro", F_S, (255, 255, 255), (20, 70, 140, 230))
m = P(-6, 84)
d.ellipse([m[0] - 9, m[1] - 9, m[0] + 9, m[1] + 9], fill=(20, 20, 20), outline=(60, 170, 255), width=3)
e = P(25, 125)
d.rectangle([e[0] - 12, e[1] - 9, e[0] + 12, e[1] + 9], fill=(20, 20, 20), outline=(60, 170, 255), width=3)
label(30, 128.6, "sortie : escalier", F_S, (255, 255, 255), (20, 70, 140, 230))
# 8 : sortie du métro → camp
path([(26, 128), (26, 138), (21, 140)])

num(27, 24, 3); num(64, 76.5, 3)
num(12, 77.5, 4)
num(86, 104, 5)
num(-11, 77, 6)
num(-6, 92, 7, (60, 170, 255))
num(28, 140, 8)
num(76, 142, "F", (110, 255, 90))
# l'entrée depuis le complexe
label(27, 14.6, "GRAND PORTAIL (sortie du complexe)", F_S, (255, 255, 255), (60, 60, 60, 230))

# boussole
c = (ML + W_MAP - 40, MT + 40)
d.polygon([(c[0], c[1] - 26), (c[0] - 10, c[1] + 4), (c[0] + 10, c[1] + 4)], fill=(255, 255, 255))
d.text((c[0], c[1] + 18), "N", font=F_B, fill=(255, 255, 255), anchor="mm")
# échelle : 20 m
a = P(-12, 148)
d.line([a, (a[0] + 20 * K, a[1])], fill=(255, 255, 255), width=3)
d.text((a[0] + 10 * K, a[1] - 12), "20 m", font=F_S, fill=(255, 255, 255), anchor="mm")

# ---- titre
d.text((ML, 22), "ZMBLAND · LA CARTE AGRANDIE (étape 14 bis) · proposition", font=F_T, fill=(240, 230, 210))
d.text((ML, 64), "La ville vue de dessus, nord en haut. Les quêtes 1 et 2 (le complexe) ne changent pas.",
       font=F_R, fill=(200, 200, 200))

# ---- panneau de droite : légende et le souterrain
x = ML + W_MAP + 30
y = MT


def line(t, font=F_R, col=(225, 225, 225), dy=21):
    global y
    d.text((x, y), t, font=font, fill=col)
    y += dy


line("LE CHEMIN", F_B, (255, 210, 80), 26)
for t in ["3  Maison de la docteure : le vaccin n'est pas fini",
          "4  Pharmacie : le stabilisant, clé sur un zombie",
          "5  Hôpital : le labo finit le vaccin (tenir)",
          "6  Commissariat : plan et clé des égouts",
          "7  Égouts et métro : passer sous le barrage",
          "8  Camp médical : livrer le vaccin, le Colosse",
          "F  Fin : l'hélicoptère (étape 13)"]:
    line(t, F_S)
y += 8
line("À CÔTÉ (au choix)", F_B, (255, 210, 80), 26)
line("Supermarché et station : carburant pour les", F_S)
line("   projecteurs du camp (combat du Colosse)", F_S)
line("École : un survivant caché dans le gymnase", F_S)
line("   (il donne le code de l'armurerie)", F_S)
y += 8
line("LÉGENDE", F_B, (255, 210, 80), 26)
for col, t in [((210, 40, 30), "rue bloquée : il faut faire un détour"),
               ((170, 20, 20), "barrage de l'armée"),
               ((150, 30, 160), "horde : elle dort tant qu'on ne fait pas de bruit"),
               ((255, 120, 40), "raccourci dangereux"),
               ((60, 170, 255), "sous la ville (égouts, métro)")]:
    d.rectangle([x, y + 3, x + 16, y + 17], fill=col)
    d.text((x + 26, y), t, font=F_S, fill=(225, 225, 225))
    y += 23
y += 12

# le souterrain, en schéma
line("LE SOUTERRAIN (schéma, pas à l'échelle)", F_B, (120, 190, 255), 30)
sx, sy, sw, sh = x, y, PANEL - 10, 300
d.rectangle([sx, sy, sx + sw, sy + sh], fill=(14, 16, 20), outline=(60, 90, 130), width=2)
BL = (60, 170, 255)
WAT = (40, 90, 120)


def gal(pts, w=14, col=(70, 74, 82)):
    d.line([(sx + a, sy + b) for a, b in pts], fill=col, width=w, joint="curve")


def t(a, b, s, font=F_S, col=(230, 230, 230), anchor="mm"):
    d.text((sx + a, sy + b), s, font=font, fill=col, anchor=anchor)


# égouts : collecteur, branches, salle des pompes
gal([(30, 40), (30, 120), (200, 120), (200, 200), (330, 200)])
gal([(30, 120), (30, 190)]); gal([(110, 120), (110, 60), (160, 60)])
gal([(200, 160), (150, 160)])
gal([(30, 40), (30, 120), (200, 120), (200, 200), (330, 200)], 4, WAT)
d.rectangle([sx + 140, sy + 30, sx + 205, sy + 80], fill=(70, 74, 82))
t(172, 55, "pompes", F_R)
t(30, 22, "échelle", F_S, BL)
t(30, 205, "éboulé", F_R, (230, 120, 110))
t(135, 172, "grille", F_R, (230, 120, 110))
t(115, 138, "égouts : eau, noir, la lampe compte", F_R, (200, 200, 200))
t(268, 186, "mur cassé", F_R, (200, 200, 200))
# métro : quai, rame, escaliers
d.rectangle([sx + 330, sy + 60, sx + 520, sy + 250], fill=(60, 58, 66))
d.rectangle([sx + 345, sy + 120, sx + 505, sy + 150], fill=(150, 150, 160))
t(425, 135, "rame arrêtée", F_R, (20, 20, 20))
t(425, 205, "quai", F_R)
t(425, 75, "STATION", F_S, (230, 200, 255))
for i, (ex, ok) in enumerate([(350, False), (425, False), (500, True)]):
    col = (110, 255, 90) if ok else (230, 90, 80)
    d.rectangle([sx + ex - 14, sy + 252, sx + ex + 14, sy + 272], fill=col)
t(425, 287, "3 escaliers : 2 bloqués, 1 ouvert → sortie près du camp", F_R)
y = sy + sh + 14
line("Égouts : on découvre d'où sortent les zombies des bouches d'égout.", F_R)
line("Coupures de lumière et apparitions (rythme de peur).", F_R)

img.save(OUT)
print("plan :", OUT, img.size)
