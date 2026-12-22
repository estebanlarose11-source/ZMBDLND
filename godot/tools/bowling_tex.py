#!/usr/bin/env python3
"""Les images du bowling « Le Cosmos » (assets/bowling/tex) : pistes, moquette, fresque, affiches, écrans, planche aux esprits.
Tout est dessiné ici : python3 tools/bowling_tex.py"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
O = R + '/assets/bowling/tex/'; os.makedirs(O, exist_ok=True)
F = lambda n, t: ImageFont.truetype(R + '/assets/fonts/' + {'k': 'Inter-Black.otf', 'b': 'Inter-Bold.otf', 's': 'LiberationSerif-Bold.ttf', 'i': 'LiberationSerif-Italic.ttf'}[n], t)
rnd = random.Random(7); npr = np.random.default_rng(7)
def bruit(w, h, ech, seed=0):
    r = np.random.default_rng(seed); g = r.random((max(2, h // ech), max(2, w // ech))).astype('f4')
    return np.asarray(Image.fromarray((g * 255).astype('u1')).resize((w, h), Image.BICUBIC)).astype('f4') / 255
def centre(d, xy, t, f, c, **k): d.text(xy, t, font=f, fill=c, anchor='mm', **k)
def lueur(im, dessin, r=14, force=1.6):
    """Un trait de néon : son halo, puis lui."""
    c = Image.new('RGB', im.size); dessin(ImageDraw.Draw(c))
    h = np.asarray(c.filter(ImageFilter.GaussianBlur(r))).astype('f4') * force + np.asarray(c.filter(ImageFilter.GaussianBlur(r * 3))).astype('f4') * force * 0.7
    return Image.fromarray(np.clip(np.asarray(im).astype('f4') + h + np.asarray(c), 0, 255).astype('u1'))

def quille(d, x, y, h, c, bande=None, a=0.0):
    """Le contour d'une quille debout, le pied en (x, y), penchée de a."""
    p = [(0.0, .070), (.02, .075), (.12, .125), (.30, .160), (.45, .150), (.60, .095), (.70, .068), (.78, .072), (.86, .092), (.93, .088), (.98, .055), (1.0, .0)]
    q = [(-w, t) for t, w in p] + [(w, t) for t, w in reversed(p)]
    f = lambda u, v: (x + h * (u * math.cos(a) + v * math.sin(a)), y - h * (v * math.cos(a) - u * math.sin(a)))
    d.polygon([f(u, v) for u, v in q], fill=c)
    if bande:
        for v0, v1, w in ((.655, .69, .078), (.72, .755, .071)): d.polygon([f(-w, v0), f(w, v0), f(w, v1), f(-w, v1)], fill=bande)

def piste():
    W, H = 512, 2048; a = np.zeros((H, W, 3), 'f4'); n = 20
    for k in range(n):
        x0, x1 = W * k // n, W * (k + 1) // n; y = rnd.randint(-700, 0)
        while y < H:
            L = rnd.randint(700, 1300); t = rnd.uniform(.86, 1.08); y0, y1 = max(0, y), min(H, y + L)
            if y1 > y0:
                col = np.array([214, 164, 104], 'f4') * t; g = bruit(x1 - x0, y1 - y0, 3, rnd.randint(0, 9999))
                fil = np.asarray(Image.fromarray((npr.random((max(2, (y1 - y0) // 90), x1 - x0)) * 255).astype('u1')).resize((x1 - x0, y1 - y0), Image.BICUBIC)).astype('f4') / 255
                a[y0:y1, x0:x1] = col * (0.86 + 0.1 * g + 0.14 * fil)[..., None]
                a[max(0, y1 - 2):y1, x0:x1] *= .55
            y += L
        a[:, x0:x0 + 1] *= .6
    a *= (0.93 + 0.1 * bruit(W, H, 200, 3))[..., None]
    Image.fromarray(np.clip(a, 0, 255).astype('u1')).save(O + 'piste.jpg', quality=90)

def moquette():
    N = 1024; im = Image.new('RGB', (N, N), (15, 12, 36)); d = ImageDraw.Draw(im); C = [(255, 60, 172), (50, 226, 240), (255, 206, 48), (140, 92, 255), (92, 240, 130), (255, 120, 50)]
    def rep(f):
        for ox in (-N, 0, N):
            for oy in (-N, 0, N): f(ox, oy)
    for k in range(260):
        x, y, r = rnd.randrange(N), rnd.randrange(N), rnd.choice([1, 1, 2, 3]); c = rnd.choice(C); rep(lambda a, b: d.ellipse([x + a - r, y + b - r, x + a + r, y + b + r], fill=c))
    pts = []
    for i in range(4):
        for j in range(4): pts.append((i * 256 + rnd.randint(40, 215), j * 256 + rnd.randint(40, 215), (i + 2 * j + j // 2) % 6))
    for x, y, s in pts:
        c, c2 = rnd.sample(C, 2); t = rnd.uniform(0, 6.28); R0 = rnd.randint(42, 64)
        def f(a, b):
            X, Y = x + a, y + b
            if s == 0:                               # une planète et son anneau
                d.ellipse([X - R0 * .7, Y - R0 * .7, X + R0 * .7, Y + R0 * .7], fill=c)
                e = [(X + R0 * 1.35 * math.cos(u) * math.cos(t) - R0 * .34 * math.sin(u) * math.sin(t), Y + R0 * 1.35 * math.cos(u) * math.sin(t) + R0 * .34 * math.sin(u) * math.cos(t)) for u in np.linspace(-.35, 3.5, 40)]; d.line(e, fill=c2, width=9, joint='curve')
            elif s == 1: quille(d, X - R0 * .5, Y + R0, R0 * 2, c, c2, t % 1.2 - .6)
            elif s == 2: d.line([(X + (u - 30) * 3.4 * math.cos(t) - 20 * math.sin(u / 4) * math.sin(t), Y + (u - 30) * 3.4 * math.sin(t) + 20 * math.sin(u / 4) * math.cos(t)) for u in range(60)], fill=c, width=10, joint='curve')
            elif s == 3: d.polygon([(X + R0 * math.cos(t + k * 2.094), Y + R0 * math.sin(t + k * 2.094)) for k in range(3)], outline=c, width=9)
            elif s == 4:
                d.ellipse([X - R0 * .75, Y - R0 * .75, X + R0 * .75, Y + R0 * .75], fill=c)
                for k, l in ((-.25, -.3), (.05, -.42), (.1, -.1)): d.ellipse([X + R0 * k - 6, Y + R0 * l - 6, X + R0 * k + 6, Y + R0 * l + 6], fill=(15, 12, 36))
            else:
                q = [(X + R0 * (1 if k % 2 == 0 else .42) * math.cos(t + k * math.pi / 5), Y + R0 * (1 if k % 2 == 0 else .42) * math.sin(t + k * math.pi / 5)) for k in range(10)]; d.polygon(q, fill=c)
        rep(f)
    a = np.asarray(im).astype('f4'); g = npr.random((N, N)).astype('f4'); a = a * (.62 + .38 * g)[..., None] * .8 + 4
    Image.fromarray(np.clip(a, 0, 255).astype('u1')).save(O + 'moquette.jpg', quality=88)

def ciel(W, H, seed):
    a = np.zeros((H, W, 3), 'f4'); y = np.linspace(0, 1, H)[:, None]; n1, n2 = bruit(W, H, max(40, H // 2), seed), bruit(W, H, max(16, H // 6), seed + 1)
    a[..., 0] = 26 + 120 * (n1 * n2) ** 1.5 * 1.6 + 30 * y; a[..., 1] = 10 + 34 * n2 * n1; a[..., 2] = 60 + 110 * n1 * (1 - .3 * y)
    im = Image.fromarray(np.clip(a, 0, 255).astype('u1')); d = ImageDraw.Draw(im); r = random.Random(seed)
    for k in range(W * H // 1800):
        x, yy, c = r.randrange(W), r.randrange(H), r.randint(120, 255); d.point((x, yy), fill=(c, c, 255)); 
        if r.random() < .06: d.ellipse([x - 1, yy - 1, x + 2, yy + 2], fill=(255, 255, 255))
    return im
def planete(im, x, y, r, c, anneau=None, t=-.3):
    X, Y = np.meshgrid(np.arange(im.width), np.arange(im.height)); u, v = (X - x) / r, (Y - y) / r; m = u * u + v * v < 1; z = np.sqrt(np.clip(1 - u * u - v * v, 0, 1)); l = np.clip(-.55 * u - .5 * v + .67 * z, .04, 1)
    b = .82 + .18 * np.sin((v * math.cos(t) - u * math.sin(t)) * 11 + 2 * np.sin(u * 3)); a = np.asarray(im).astype('f4').copy(); a[m] = (np.array(c, 'f4') * (l * b)[..., None])[m]; im.paste(Image.fromarray(np.clip(a, 0, 255).astype('u1')))
    if anneau:
        d = ImageDraw.Draw(im)
        for k, w in ((1.45, 7), (1.65, 4), (1.8, 9)): d.line([(x + r * k * math.cos(q) * math.cos(t) - r * k * .25 * math.sin(q) * math.sin(t), y + r * k * math.cos(q) * math.sin(t) + r * k * .25 * math.sin(q) * math.cos(t)) for q in np.linspace(-.45, 3.6, 60)], fill=anneau, width=max(2, int(w * r / 130)), joint='curve')

def fresque():
    W, H = 4096, 460; im = ciel(W, H, 21); planete(im, 520, 250, 150, (255, 140, 70), (255, 214, 140)); planete(im, 3620, 210, 120, (90, 200, 255), None, .5); planete(im, 2980, 380, 60, (240, 90, 190)); planete(im, 1180, 110, 46, (150, 255, 170))
    d = ImageDraw.Draw(im)
    for x, y, h, a in ((1440, 420, 280, -.5), (1560, 450, 300, .1), (1690, 420, 270, .7), (3260, 430, 260, -.2), (3380, 440, 250, .5), (150, 440, 230, .3)): quille(d, x, y, h, (240, 238, 232), (214, 40, 60), a)
    for k in range(40): d.line([(860 + k * 6, 330 - k * 2), (1330 + k * 1.2, 290)], fill=(255, 160 + k * 2, 60 + k * 4), width=2)
    planete(im, 1370, 300, 74, (60, 60, 230)); d = ImageDraw.Draw(im)
    for u, v in ((-20, -24), (6, -34), (4, -8)): d.ellipse([1370 + u - 8, 300 + v - 8, 1370 + u + 8, 300 + v + 8], fill=(8, 8, 40))
    im = lueur(im, lambda d: centre(d, (2310, 215), 'LE COSMOS', F('k', 200), (255, 70, 190)), 12, .8)
    im = lueur(im, lambda d: centre(d, (2310, 370), 'BOWLING  ·  DEPUIS 1974', F('b', 62), (60, 226, 240)), 7, .8)
    im.save(O + 'fresque.jpg', quality=90)

def affiche(n, haut, titre, lignes, seed, dessin):
    W, H = 600, 840; im = ciel(W, H, seed); dessin(im); d = ImageDraw.Draw(im); centre(d, (W / 2, 62), haut, F('b', 27), (255, 236, 190))
    t = 100
    while max(d.textlength(l, font=F('k', t)) for l in titre) > W - 70: t -= 4
    y = 130
    for l in titre: centre(d, (W / 2 + 5, y + 5), l, F('k', t), (20, 6, 30)); centre(d, (W / 2, y), l, F('k', t), (255, 206, 60)); y += t * 1.02
    y = H - 34 - 38 * len(lignes); d.rectangle([0, y - 22, W, H], fill=(18, 10, 34))
    for l in lignes: centre(d, (W / 2, y + 10), l, F('b', 25), (240, 238, 232)); y += 38
    a = np.asarray(im).astype('f4') * (.86 + .14 * bruit(W, H, 60, seed + 5))[..., None]; im = Image.fromarray(np.clip(a, 0, 255).astype('u1')); d = ImageDraw.Draw(im)
    for x in (W * .5, W * .02, W * .98): d.line([(x, 0), (x + 2, H)], fill=(70, 60, 80), width=1)
    im.save(O + n + '.jpg', quality=88)
def affiches():
    def a1(im): planete(im, 300, 480, 150, (255, 90, 170), (120, 240, 255)); d = ImageDraw.Draw(im); [quille(d, 300 + k * 100, 690, 240, (244, 240, 232), (220, 40, 60), k * .16) for k in (-2, -1, 0, 1, 2)]
    affiche('affiche1', 'TOUS LES SAMEDIS', ['NUIT', 'COSMIQUE'], ['Lumière noire · Sono · Boules fluo', '8 pistes, 2 parties, 1 crêpe : 14 €', 'Chaussures obligatoires. Oui, même vous.'], 31, a1)
    def a2(im):
        d = ImageDraw.Draw(im); d.ellipse([170, 260, 430, 520], fill=(255, 206, 60)); d.ellipse([240, 330, 360, 470], fill=(24, 14, 30)); d.polygon([(130, 700), (190, 500), (300, 470), (410, 500), (470, 700)], fill=(24, 14, 30)); planete(im, 445, 560, 58, (220, 50, 60))
    affiche('affiche2', 'FINALE RÉGIONALE  ·  12 JUIN 1987', ['RAYMOND', '« LA FOUDRE »'], ['Onze strikes à la suite', 'Il ne lui manque qu’UN lancer', 'Entrée 20 francs'], 41, a2)
    def a3(im): planete(im, 300, 500, 170, (90, 220, 130)); d = ImageDraw.Draw(im); [d.ellipse([300 + x - 26, 500 + y - 26, 300 + x + 26, 500 + y + 26], fill=(6, 30, 14)) for x, y in ((-60, -70), (20, -95), (15, -15))]
    affiche('affiche3', 'ANNIVERSAIRES', ['FÊTE TES', '8 ANS ICI'], ['Goûter + boule légère + rampe', 'La direction décline toute', 'responsabilité pour les orteils'], 51, a3)
    W, H = 600, 840; im = Image.new('RGB', (W, H), (226, 220, 204)); d = ImageDraw.Draw(im); d.rectangle([24, 24, W - 24, H - 24], outline=(160, 24, 24), width=8); centre(d, (W / 2, 90), 'AVIS', F('k', 90), (160, 24, 24)); y = 200      # l'armée est passée par là
    for l in ['RÉQUISITION', 'OPÉRATION CENDRES', '', 'Ce bâtiment sert de point', 'de tri pour les civils.', 'Déposez vos affaires', 'au comptoir à chaussures.', '', 'Les personnes MORDUES', 'attendent piste 8.', '', 'Restez calmes. Un car', 'viendra vous chercher.']: centre(d, (W / 2, y), l, F('k' if l.isupper() else 'b', 40 if l.isupper() else 34), (30, 28, 30)); y += 42
    d.text((70, 762), 'quel car ?', font=F('i', 46), fill=(40, 50, 140)); im.save(O + 'affiche4.jpg', quality=88)
    im = Image.new('RGB', (900, 620), (206, 198, 176)); d = ImageDraw.Draw(im); centre(d, (450, 58), 'TARIFS', F('k', 60), (150, 30, 60)); y = 130       # le tableau du comptoir
    for a, b in (('La partie', '6,50 €'), ('Location de chaussures', '2,50 €'), ('Chaussures propres', '4,00 €'), ('Croque-monsieur', '5,00 €'), ('Barquette de frites', '3,50 €'), ('Frites qui touchent la moquette', 'offertes'), ('Réclamation', 'piste 9')): d.text((60, y), a, font=F('b', 36), fill=(40, 34, 40)); d.text((840, y), b, font=F('k', 36), fill=(150, 30, 60), anchor='ra'); y += 62
    im.save(O + 'tarifs.jpg', quality=88)

def ecrans():
    for n, (t, s, c, seed) in enumerate((('ZOMBI PANIK', 'INSÉRER UNE PIÈCE', (120, 255, 110), 61), ('TONDEUSE 3000', '1 JOUEUR · 2 JOUEURS', (255, 170, 50), 62), ('PLANÈTE FROMAGE', 'RECORD : GÉGÉ 99 999', (255, 90, 200), 63))):
        im = Image.new('RGB', (320, 256), (6, 6, 16)); d = ImageDraw.Draw(im); r = random.Random(seed)
        for k in range(60): d.rectangle([(x := r.randrange(80) * 4), (y := r.randrange(64) * 4), x + 3, y + 3], fill=tuple(v // r.choice([2, 3, 5]) for v in c))
        for k in range(5):                         # des bonshommes en gros carrés
            m = [[r.random() < .55 for _ in range(4)] for _ in range(7)]; X = 26 + k * 58
            for j, l in enumerate(m):
                for i, v in enumerate(l + l[::-1]):
                    if v: d.rectangle([X + i * 5, 130 + j * 5, X + i * 5 + 4, 134 + j * 5], fill=c if k % 2 else (255, 255, 255))
        f = 44
        while d.textlength(t, font=F('k', f)) > 296: f -= 2
        centre(d, (163, 73), t, F('k', f), tuple(v // 3 for v in c)); centre(d, (160, 70), t, F('k', f), c); centre(d, (160, 214), s, F('b', 20), (255, 255, 255))
        a = np.asarray(im).astype('f4'); a[::3] *= .55; Image.fromarray(a.astype('u1')).resize((640, 512), Image.NEAREST).save(O + 'ecran%d.jpg' % (n + 1), quality=86)

def ouija():
    """Notre planche : l'arc des lettres, les chiffres, OUI, NON, AU REVOIR. Bois clair brûlé au fer."""
    W, H = 1536, 1024; a = np.zeros((H, W, 3), 'f4'); g = np.asarray(Image.fromarray((npr.random((60, 24)) * 255).astype('u1')).resize((W, H), Image.BICUBIC)).astype('f4') / 255; f = np.asarray(Image.fromarray((npr.random((H // 2, 12)) * 255).astype('u1')).resize((W, H), Image.BICUBIC)).astype('f4') / 255
    a[:] = np.array([176, 122, 70], 'f4'); a *= (.70 + .22 * g + .22 * f)[..., None]; X, Y = np.meshgrid(np.linspace(-1, 1, W), np.linspace(-1, 1, H)); a *= np.clip(1.12 - .55 * (X ** 4 + Y ** 4), .25, 1)[..., None]
    im = Image.fromarray(np.clip(a, 0, 255).astype('u1')); enc = (26, 12, 8); e = Image.new('L', (W, H), 0); d = ImageDraw.Draw(e)
    def arc(t, R0, cy, a0, a1, taille):
        for k, l in enumerate(t):
            an = a0 + (a1 - a0) * k / (len(t) - 1); c = Image.new('L', (200, 200)); centre(ImageDraw.Draw(c), (100, 100), l, F('s', taille), 255); c = c.rotate(-math.degrees(an), Image.BICUBIC); e.paste(255, (int(W / 2 + R0 * math.sin(an)) - 100, int(cy - R0 * math.cos(an)) - 100), c)
    arc('ABCDEFGHIJKLM', 1050, 1370, -.55, .55, 112); arc('NOPQRSTUVWXYZ', 880, 1370, -.60, .60, 112)
    for k, l in enumerate('1234567890'): centre(d, (W / 2 + (k - 4.5) * 92, 735), l, F('s', 84), 255)
    centre(d, (215, 150), 'OUI', F('s', 96), 255); centre(d, (W - 215, 150), 'NON', F('s', 96), 255); centre(d, (W / 2, 885), 'AU  REVOIR', F('s', 92), 255)
    for r in (22, 34): d.rounded_rectangle([r, r, W - r, H - r], 40, outline=255, width=5)
    for x, y in ((120, 890), (W - 120, 890)):                 # deux quilles croisées dans les coins du bas
        quille(d, x - 40, y + 60, 130, 255, 0, .5); quille(d, x + 40, y + 60, 130, 255, 0, -.5)
    d.ellipse([W / 2 - 62, 62, W / 2 + 62, 186], outline=255, width=6); d.ellipse([W / 2 - 24, 100, W / 2 + 24, 148], fill=255); [d.line([(W / 2 + 70 * math.cos(t), 124 + 70 * math.sin(t)), (W / 2 + 92 * math.cos(t), 124 + 92 * math.sin(t))], fill=255, width=5) for t in np.linspace(0, 2 * math.pi, 17)]
    e = np.asarray(e.filter(ImageFilter.GaussianBlur(1.1))).astype('f4') / 255; brule = np.asarray(Image.fromarray((e * 255).astype('u1')).filter(ImageFilter.GaussianBlur(9))).astype('f4') / 255
    a = np.asarray(im).astype('f4') * (1 - .45 * brule)[..., None]; a = a * (1 - .93 * e)[..., None] + np.array(enc, 'f4') * (.93 * e)[..., None]; Image.fromarray(np.clip(a, 0, 255).astype('u1')).save(O + 'ouija.jpg', quality=92)

if __name__ == '__main__':
    for f in (piste, moquette, fresque, affiches, ecrans, ouija): f()
    print(sorted(os.listdir(O)))
