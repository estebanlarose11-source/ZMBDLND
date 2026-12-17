#!/usr/bin/env python3
"""Les images du souterrain (étape 14 bis e) : tout en français, tout inventé, vieilli.

    python3 godot/tools/souterrain_textures.py      → godot/assets/souterrain/*.jpg

- bandeau_rame.jpg, plan_rame.jpg : les bandeaux au-dessus des fenêtres et le plan de la ligne, dans la rame (à la place
  des images d'origine du modèle, de vraies affiches et un plan en anglais, retirées du fichier) ;
- plan_ligne.jpg : le plan de la ligne sur les murs des quais ;
- station.jpg : le nom de la station, plaque émaillée blanc sur bleu ;
- affiche_1.jpg à affiche_4.jpg : les grandes affiches du quai (l'histoire de l'épidémie) ;
- plaque_1.jpg à plaque_4.jpg : les plaques bleues des noms de rue, dans les égouts ;
- sortie.jpg : le panneau « SORTIE » vert éclairé.
"""
import math, pathlib, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops, ImageOps

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'souterrain'
FONTS = ROOT / 'assets' / 'fonts'
SYS = pathlib.Path('/usr/share/fonts/truetype')
R = random.Random(14)

STATION = 'BELLEVIGNE'
LIGNE = [  # la ligne 4 (inventée), d'ouest en est
    'Champ-de-Foire', 'Les Tanneurs', 'Gare Centrale', 'Les Tilleuls', 'Bellevigne', 'Hôpital Bellerive',
    'Place du Marché', 'Quai Rambert', 'Les Aubiers', 'Porte-Neuve']


def font(name, size):
    for p in (FONTS / name, SYS / 'liberation' / name, SYS / 'dejavu' / name):
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.truetype(str(SYS / 'dejavu' / 'DejaVuSans-Bold.ttf'), size)


BOLD = lambda s: font('Inter-Black.otf', s)
SEMI = lambda s: font('Inter-SemiBold.otf', s)
REG = lambda s: font('Inter-Regular.otf', s)
SERIF = lambda s: font('LiberationSerif-Bold.ttf', s)
SANS = lambda s: font('LiberationSans-Bold.ttf', s)


def noise(size, scale, seed):
    """Bruit doux (taches, saleté) : du bruit blanc agrandi et flouté."""
    r = random.Random(seed)
    w, h = max(2, size[0] // scale), max(2, size[1] // scale)
    im = Image.new('L', (w, h))
    im.putdata([r.randint(0, 255) for _ in range(w * h)])
    return im.resize(size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(scale / 3))


def age(im, dirt=0.35, fade=0.25, seed=0, stains=6):
    """Vieillir : couleurs passées, saleté en nappes, coulures, taches, grain."""
    im = im.convert('RGB')
    w, h = im.size
    grey = ImageOps.grayscale(im).convert('RGB')
    im = Image.blend(im, grey, fade)                                     # couleurs passées
    im = Image.blend(im, Image.new('RGB', im.size, (226, 214, 188)), fade * 0.35)   # papier jauni
    n = noise(im.size, 48, seed)
    dark = Image.new('RGB', im.size, (52, 44, 34))
    mask = n.point(lambda v: int(max(0, v - 125) * dirt * 1.4)).filter(ImageFilter.GaussianBlur(max(w, h) / 80))
    im = Image.composite(dark, im, mask)                                 # saleté en nappes
    r = random.Random(seed)
    d = ImageDraw.Draw(im, 'RGBA')
    for _ in range(stains):                                              # taches d'humidité
        x, y, s = r.randint(0, w), r.randint(0, h), r.randint(w // 30, w // 9)
        d.ellipse([x - s, y - s * 0.7, x + s, y + s * 0.7], fill=(70, 58, 40, r.randint(10, 28)))
    for _ in range(int(w / 40)):                                         # coulures verticales
        x = r.randint(0, w)
        y0 = r.randint(0, h // 3)
        d.line([x, y0, x + r.randint(-3, 3), y0 + r.randint(h // 6, h // 2)], fill=(60, 50, 36, r.randint(25, 70)), width=r.randint(1, 4))
    g = noise(im.size, 2, seed + 1).point(lambda v: (v - 128) // 6 + 128)
    im = ImageChops.add(im, Image.merge('RGB', (g, g, g)), 1.0, -128)   # grain
    return im


def tear(im, seed, bottom=True, n=7):
    """Bords déchirés (laisse voir le fond)."""
    w, h = im.size
    r = random.Random(seed)
    mask = Image.new('L', im.size, 255)
    d = ImageDraw.Draw(mask)
    pts = [(0, h)]
    for i in range(n + 1):
        pts.append((w * i / n, h - r.randint(0, h // 5) if bottom else r.randint(0, h // 5)))
    pts.append((w, h if bottom else 0))
    if not bottom:
        pts = [(0, 0)] + pts[1:-1] + [(w, 0)]
    d.polygon(pts, fill=0)
    return mask


def text_c(d, xy, t, f, fill, anchor='mm'):
    d.text(xy, t, font=f, fill=fill, anchor=anchor)


# ------------------------------------------------------------------ les affiches (format 4 × 3, portrait 3 × 4)
def affiche_depistage(size=(768, 1024)):
    im = Image.new('RGB', size, (238, 238, 232)); d = ImageDraw.Draw(im); w, h = size
    d.rectangle([0, 0, w, h * 0.16], fill=(20, 60, 120))
    text_c(d, (w / 2, h * 0.06), 'PRÉFECTURE · INFORMATION SANITAIRE', SEMI(30), (255, 255, 255))
    text_c(d, (w / 2, h * 0.115), 'URGENT', BOLD(44), (255, 210, 60))
    for i, t in enumerate(['CENTRE DE', 'DÉPISTAGE', 'GRATUIT']):
        text_c(d, (w / 2, h * (0.27 + i * 0.1)), t, BOLD(92), (20, 60, 120))
    text_c(d, (w / 2, h * 0.58), 'Hôpital Bellerive · Hall des urgences', SEMI(34), (30, 30, 30))
    text_c(d, (w / 2, h * 0.63), 'tous les jours de 7 h à 22 h', REG(32), (30, 30, 30))
    for i, t in enumerate(['Fièvre, morsure, griffure ?', 'Ne restez pas chez vous.', 'Présentez-vous sans attendre.']):
        text_c(d, (w / 2, h * (0.72 + i * 0.05)), t, SEMI(36), (170, 20, 20) if i == 0 else (30, 30, 30))
    d.rectangle([0, h * 0.9, w, h], fill=(20, 60, 120))
    text_c(d, (w / 2, h * 0.95), 'Numéro vert 0 800 40 40 40', SEMI(34), (255, 255, 255))
    return im


def affiche_couvre_feu(size=(768, 1024)):
    im = Image.new('RGB', size, (250, 246, 236)); d = ImageDraw.Draw(im); w, h = size
    d.rectangle([24, 24, w - 24, h - 24], outline=(20, 20, 20), width=6)
    text_c(d, (w / 2, h * 0.09), 'RÉPUBLIQUE FRANÇAISE', SERIF(40), (20, 20, 20))
    text_c(d, (w / 2, h * 0.15), 'ARRÊTÉ PRÉFECTORAL N° 2026-0412', SERIF(30), (20, 20, 20))
    text_c(d, (w / 2, h * 0.3), 'COUVRE-FEU', BOLD(104), (160, 16, 16))
    text_c(d, (w / 2, h * 0.4), 'de 20 h à 6 h', BOLD(70), (20, 20, 20))
    lines = ['Tout déplacement est interdit hors', 'autorisation des forces de l\'ordre.', '',
             'Le réseau de métro est fermé', 'jusqu\'à nouvel ordre.', '',
             'Les habitants des quartiers Nord', 'se rendent au camp médical', 'par l\'avenue de la Gare.']
    for i, t in enumerate(lines):
        text_c(d, (w / 2, h * (0.52 + i * 0.045)), t, SERIF(34), (20, 20, 20))
    text_c(d, (w / 2, h * 0.94), 'Le Préfet', SERIF(34), (20, 20, 20))
    return im


def affiche_disparue(size=(768, 1024)):
    im = Image.new('RGB', size, (246, 244, 240)); d = ImageDraw.Draw(im); w, h = size
    text_c(d, (w / 2, h * 0.08), 'AVEZ-VOUS VU', BOLD(84), (10, 10, 10))
    text_c(d, (w / 2, h * 0.16), 'LUCIE ?', BOLD(110), (180, 20, 20))
    # une « photo » floue : une silhouette d'enfant en noir et blanc
    ph = Image.new('L', (int(w * 0.62), int(h * 0.42)), 150); pd = ImageDraw.Draw(ph)
    pw, phh = ph.size
    pd.ellipse([pw * 0.32, phh * 0.12, pw * 0.68, phh * 0.52], fill=70)
    pd.rectangle([pw * 0.22, phh * 0.5, pw * 0.78, phh], fill=55)
    pd.ellipse([pw * 0.28, phh * 0.04, pw * 0.72, phh * 0.36], fill=40)
    ph = ph.filter(ImageFilter.GaussianBlur(6))
    im.paste(ph.convert('RGB'), (int(w * 0.19), int(h * 0.23)))
    for i, t in enumerate(['7 ans · cheveux châtains', 'blouson rouge, cartable bleu', 'vue le 9 avril',
                           'à la sortie de l\'école des Tilleuls']):
        text_c(d, (w / 2, h * (0.71 + i * 0.05)), t, SEMI(38), (20, 20, 20))
    text_c(d, (w / 2, h * 0.93), '06 41 27 88 13', BOLD(56), (180, 20, 20))
    return im


def affiche_concert(size=(768, 1024)):
    im = Image.new('RGB', size, (24, 20, 40)); d = ImageDraw.Draw(im); w, h = size
    for i in range(14):
        c = (200 - i * 10, 60 + i * 6, 140 + i * 4)
        d.ellipse([w / 2 - 40 * i, h * 0.42 - 40 * i, w / 2 + 40 * i, h * 0.42 + 40 * i], outline=c, width=5)
    text_c(d, (w / 2, h * 0.1), 'LES NUITS', BOLD(96), (255, 220, 90))
    text_c(d, (w / 2, h * 0.2), 'DU QUAI', BOLD(96), (255, 220, 90))
    text_c(d, (w / 2, h * 0.68), 'SAMEDI 18 AVRIL · 20 H 30', SEMI(40), (255, 255, 255))
    text_c(d, (w / 2, h * 0.74), 'Salle des Tanneurs', SEMI(40), (255, 255, 255))
    text_c(d, (w / 2, h * 0.86), 'ANNULÉ', BOLD(150), (230, 30, 30))
    return im


def affiche_evacuation(size=(1024, 768)):
    im = Image.new('RGB', size, (255, 214, 0)); d = ImageDraw.Draw(im); w, h = size
    for i in range(-10, 30):
        d.polygon([(i * 60, 0), (i * 60 + 30, 0), (i * 60 - 40, 70), (i * 60 - 70, 70)], fill=(20, 20, 20))
        d.polygon([(i * 60, h - 70), (i * 60 + 30, h - 70), (i * 60 - 40, h), (i * 60 - 70, h)], fill=(20, 20, 20))
    text_c(d, (w / 2, h * 0.28), 'ÉVACUATION', BOLD(120), (20, 20, 20))
    for i, t in enumerate(['Station fermée par ordre de la préfecture.', 'Rejoignez le camp médical Nord à pied.',
                           'Ne descendez pas sur les voies.']):
        text_c(d, (w / 2, h * (0.48 + i * 0.1)), t, SEMI(42), (20, 20, 20))
    return im


def affiche(name, fn, seed, rot=False):
    im = fn()
    im = age(im, dirt=0.45, fade=0.3, seed=seed, stains=10)
    if R.random() < 0.8:
        m = tear(im, seed, bottom=True, n=6)
        bg = Image.new('RGB', im.size, (120, 112, 98))
        bg = age(bg, dirt=0.6, fade=0.0, seed=seed + 7)
        im = Image.composite(im, bg, m)
    im.save(OUT / name, quality=90)


# ------------------------------------------------------------------ le panneau d'affiches de la rame (1024 × 512)
def affiches_rame():
    w, h = 1024, 512
    im = Image.new('RGB', (w, h), (200, 198, 190))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w, h], outline=(150, 150, 146), width=22)
    parts = [affiche_depistage(), affiche_couvre_feu(), affiche_disparue(), affiche_concert()]
    x = 40
    for i, p in enumerate(parts):
        pw = 230
        p = p.resize((pw, int(pw * 1.33)))
        p = age(p, dirt=0.35, fade=0.3, seed=40 + i, stains=4)
        y = 40 + R.randint(-10, 20)
        m = tear(p, 50 + i, bottom=True, n=5)
        im.paste(p, (x, y), m.resize(p.size))
        x += pw + 12
    im = age(im, dirt=0.3, fade=0.1, seed=3, stains=3)
    im.save(OUT / 'affiches_rame.jpg', quality=90)


# ------------------------------------------------------------------ le plan de la ligne (1024 × 512, bande au-dessus des fenêtres)
def plan_ligne():
    w, h = 1024, 512
    im = Image.new('RGB', (w, h), (240, 238, 230)); d = ImageDraw.Draw(im)
    col = (122, 46, 140)
    d.ellipse([24, 30, 124, 130], fill=col); text_c(d, (74, 80), '4', BOLD(70), (255, 255, 255))
    text_c(d, (150, 80), 'LIGNE 4  ·  Champ-de-Foire  ↔  Porte-Neuve', SEMI(34), (20, 20, 20), 'lm')
    y = 330; x0, x1 = 70, w - 190
    d.line([x0, y, x1, y], fill=col, width=18)
    for i, s in enumerate(LIGNE):
        x = x0 + (x1 - x0) * i / (len(LIGNE) - 1)
        here = s == 'Bellevigne'
        d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=(255, 255, 255), outline=col, width=7)
        if here:
            d.ellipse([x - 10, y - 10, x + 10, y + 10], fill=(220, 40, 30))
        txt = Image.new('RGBA', (260, 40), (0, 0, 0, 0))
        ImageDraw.Draw(txt).text((0, 20), s, font=SEMI(28) if not here else BOLD(30), fill=(20, 20, 20), anchor='lm')
        txt = txt.rotate(40, expand=True, resample=Image.BICUBIC)
        im.paste(txt, (int(x - 14), int(y - 40 - txt.size[1])), txt)
    text_c(d, (w / 2, 440), 'Vous êtes ici : Bellevigne  ·  Correspondance bus 12 et 31', REG(26), (60, 60, 60))
    im = age(im, dirt=0.35, fade=0.15, seed=9, stains=5)
    im.save(OUT / 'plan_ligne.jpg', quality=90)


# ------------------------------------------------------------------ le nom de la station (plaque émaillée, 2048 × 384)
def station():
    w, h = 2048, 384
    im = Image.new('RGB', (w, h), (232, 230, 222)); d = ImageDraw.Draw(im)
    d.rounded_rectangle([10, 10, w - 10, h - 10], radius=40, fill=(18, 44, 96))
    d.rounded_rectangle([30, 30, w - 30, h - 30], radius=30, outline=(232, 230, 222), width=8)
    text_c(d, (w / 2, h / 2 + 6), STATION.title(), SANS(230), (240, 240, 236))
    # émail écaillé : éclats où le métal noir apparaît
    r = random.Random(5)
    for _ in range(14):
        x, y, s = r.randint(0, w), r.choice([r.randint(8, 40), r.randint(h - 40, h - 8)]), r.randint(3, 12)
        d.ellipse([x - s, y - s * 0.7, x + s, y + s * 0.7], fill=(28, 24, 20))
    im = age(im, dirt=0.4, fade=0.12, seed=11, stains=8)
    im.save(OUT / 'station.jpg', quality=92)


# ------------------------------------------------------------------ les plaques bleues des égouts (1024 × 256)
def plaque(i, l1, l2):
    w, h = 1024, 256
    im = Image.new('RGB', (w, h), (20, 50, 110)); d = ImageDraw.Draw(im)
    d.rectangle([8, 8, w - 8, h - 8], outline=(225, 225, 220), width=10)
    text_c(d, (w / 2, h * 0.38), l1, SANS(92), (235, 235, 230))
    text_c(d, (w / 2, h * 0.76), l2, SANS(54), (235, 235, 230))
    r = random.Random(20 + i)
    for _ in range(10):
        x, y, s = r.randint(0, w), r.choice([r.randint(10, 40), r.randint(h - 40, h - 10), r.randint(0, h)]), r.randint(2, 6)
        d.ellipse([x - s, y - s, x + s, y + s], fill=(r.randint(60, 110), r.randint(40, 70), 26))   # rouille
    im = age(im, dirt=0.55, fade=0.15, seed=30 + i, stains=6)
    im.save(OUT / f'plaque_{i}.jpg', quality=90)


def sortie():
    w, h = 512, 192
    im = Image.new('RGB', (w, h), (10, 120, 60)); d = ImageDraw.Draw(im)
    text_c(d, (w * 0.64, h / 2), 'SORTIE', SANS(88), (240, 255, 240))
    d.polygon([(40, h / 2), (110, h / 2 - 50), (110, h / 2 - 20), (160, h / 2 - 20), (160, h / 2 + 20), (110, h / 2 + 20), (110, h / 2 + 50)], fill=(240, 255, 240))
    im = age(im, dirt=0.25, fade=0.05, seed=77, stains=2)
    im.save(OUT / 'sortie.jpg', quality=92)


# ------------------------------------------------------------------ dans la rame : bandeaux au-dessus des fenêtres (3 sortes) et plan
def bandeau_rame():
    w, h = 1024, 180
    out = Image.new('RGB', (w, h * 3))
    designs = [
        ((26, 70, 130), 'EN CAS D\'ALERTE, SUIVEZ LES CONSIGNES DU PERSONNEL', 'Préfecture · numéro vert 0 800 40 40 40', (255, 255, 255)),
        ((235, 225, 205), 'LA VILLE DE BELLEVIGNE RECRUTE', 'agents d\'entretien · chauffeurs · infirmiers', (30, 30, 30)),
        ((170, 30, 30), 'GARDEZ VOS DISTANCES', 'toussez dans votre coude · lavez-vous les mains', (255, 255, 255))]
    for i, (bg, t1, t2, fg) in enumerate(designs):
        im = Image.new('RGB', (w, h), bg); d = ImageDraw.Draw(im)
        text_c(d, (w / 2, h * 0.4), t1, BOLD(46), fg)
        text_c(d, (w / 2, h * 0.75), t2, SEMI(30), fg)
        im = age(im, dirt=0.3, fade=0.2, seed=60 + i, stains=3)
        out.paste(im, (0, i * h))
    out.save(OUT / 'bandeau_rame.jpg', quality=90)


def plan_rame():
    w, h = 512, 660
    im = Image.new('RGB', (w, h), (240, 238, 230)); d = ImageDraw.Draw(im)
    col = (122, 46, 140)
    d.ellipse([20, 18, 100, 98], fill=col); text_c(d, (60, 58), '4', BOLD(56), (255, 255, 255))
    text_c(d, (118, 46), 'LIGNE 4', BOLD(40), (20, 20, 20), 'lm')
    text_c(d, (118, 80), 'direction Porte-Neuve', SEMI(24), (60, 60, 60), 'lm')
    x = 90; y0, y1 = 140, 620
    d.line([x, y0, x, y1], fill=col, width=14)
    for i, st in enumerate(LIGNE):
        y = y0 + (y1 - y0) * i / (len(LIGNE) - 1)
        here = st == 'Bellevigne'
        d.ellipse([x - 13, y - 13, x + 13, y + 13], fill=(255, 255, 255), outline=col, width=6)
        if here: d.ellipse([x - 8, y - 8, x + 8, y + 8], fill=(220, 40, 30))
        text_c(d, (x + 32, y), st, BOLD(30) if here else SEMI(28), (20, 20, 20), 'lm')
    im = age(im, dirt=0.35, fade=0.15, seed=19, stains=4)
    im.save(OUT / 'plan_rame.jpg', quality=90)


if __name__ == '__main__':
    bandeau_rame()
    plan_rame()
    OUT.mkdir(parents=True, exist_ok=True)

    plan_ligne()
    station()
    affiche('affiche_1.jpg', affiche_depistage, 101)
    affiche('affiche_2.jpg', affiche_couvre_feu, 102)
    affiche('affiche_3.jpg', affiche_disparue, 103)
    affiche('affiche_4.jpg', affiche_evacuation, 104)
    affiche('affiche_5.jpg', affiche_concert, 105)
    for i, (a, b) in enumerate([('RUE DES TILLEULS', 'côté des numéros pairs'), ('AVENUE DE LA GARE', 'collecteur principal'),
                                ('BOULEVARD BELLERIVE', 'vers l\'hôpital'), ('RUE DES TANNEURS', 'déversoir d\'orage')], 1):
        plaque(i, a, b)
    sortie()
    print('ok', sorted(p.name for p in OUT.glob('*.jpg')))
