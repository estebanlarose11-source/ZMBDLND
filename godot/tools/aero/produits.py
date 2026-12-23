"""Atlas des produits des boutiques de l'aéroport (boîtes de médicaments, magazines, livres, parfums, encas, souvenirs) : 8 × 8 cases de
256 px, marques inventées. Les couvertures des magazines utilisent des images du jeu (dossier passé en argument)."""
import sys, random, glob, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance
R = random.Random(7); C = 256
A = Image.new('RGB', (C * 8, C * 8), '#888')
F = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'fonts')
fonts = [f for f in sorted(glob.glob(F + '/*.ttf') + glob.glob(F + '/*.otf'))]
def police(k, s):
    for f in fonts:
        if k in os.path.basename(f).lower(): return ImageFont.truetype(f, s)
    return ImageFont.truetype(fonts[0], s)
def ecrit(d, xy, t, k, s, c, w=None, a='la'):
    while w and s > 8 and d.textlength(t, font=police(k, s)) > w: s -= 1
    d.text(xy, t, font=police(k, s), fill=c, anchor=a)
def barres(d, x, y, w, h):
    d.rectangle([x - 3, y - 3, x + w + 3, y + h + 3], fill='#fff'); p = x
    while p < x + w: e = R.choice([1, 1, 2, 3]); d.rectangle([p, y, p + e - 1, y + h], fill='#111'); p += e + R.choice([1, 2, 3])
def degr(a, b):
    from PIL import ImageColor
    a, b = ImageColor.getrgb(a), ImageColor.getrgb(b); im = Image.new('RGB', (1, C))
    for y in range(C): im.putpixel((0, y), tuple(int(a[i] + (b[i] - a[i]) * y / C) for i in range(3)))
    return im.resize((C, C))
def poser(n, im): A.paste(im.resize((C, C)), (n % 8 * C, n // 8 * C))
photos = [f for n in 'e1 e2 e4 e5 e7 d2 d3 d4 c1 c2 c3 b1 b3 b5 a1 a3'.split() for f in glob.glob(sys.argv[1] + '/' + n + '.png')] if len(sys.argv) > 1 else []
# 0-15 : pharmacie
noms = [('DOLIVEX', '500 mg', 'Douleur et fièvre'), ('IBURANE', '200 mg', 'Anti-inflammatoire'), ('GASTRILIA', '', 'Brûlures d’estomac'), ('TUSSIDIN', 'sirop', 'Toux sèche'), ('NAUZEVOL', '15 mg', 'Mal des transports'), ('VITALMA C', '1000', '20 comprimés effervescents'),
        ('PANSOMED', '40', 'Pansements assortis'), ('OCULYS', '10 ml', 'Collyre'), ('DERMALYNE', 'crème', 'Peaux irritées'), ('SOMNÉA', 'plantes', 'Sommeil'), ('RHINOPUR', 'spray', 'Nez bouché'), ('BÉTASEPT', '125 ml', 'Antiseptique'), ('SOLÉANE 50', '', 'Protection solaire'), ('MAGNÉSOL', 'B6', 'Fatigue passagère'), ('GAZE STÉRILE', '10 × 10', '12 compresses'), ('ALLERGIX', '10 mg', 'Rhume des foins')]
cols = ['#1f6fb2', '#c0392b', '#2d8a57', '#8e5a2b', '#e0912f', '#f08a1d', '#3aa6a0', '#4a6fd0', '#d9789b', '#4b3f8f', '#2a9bc4', '#b5651d', '#f2b705', '#6a4fa3', '#4f7f8f', '#3f9f4f']
for i, (n, q, s) in enumerate(noms):
    im = Image.new('RGB', (C, C), '#f4f4f0'); d = ImageDraw.Draw(im); c = cols[i]
    k = i % 4
    if k == 0: d.rectangle([0, 0, C, 78], fill=c); d.polygon([(0, 78), (C, 78), (C, 112)], fill=c)
    elif k == 1: d.ellipse([130, -60, 330, 140], fill=c); d.rectangle([0, 214, C, C], fill=c)
    elif k == 2: d.rectangle([0, 0, 44, C], fill=c); d.rectangle([50, 0, 56, C], fill=c)
    else: d.rectangle([0, 150, C, C], fill=c); d.rectangle([0, 140, C, 145], fill=c)
    ty = 118 if k in (0,) else (100 if k != 3 else 62)
    tx = 16 if k != 2 else 68
    ecrit(d, (tx, ty), n, 'inter_k', 40, '#16324a', C - tx - 12); ecrit(d, (tx, ty + 46), s, 'inter', 17, '#444' if k != 3 else '#444', C - tx - 12)
    if q: ecrit(d, (C - 14, 14 if k != 1 else 60), q, 'inter_b', 26, '#fff' if k in (0, 1) else c, 100, 'ra')
    if k != 1: barres(d, C - 84, C - 40, 66, 24)
    d.rectangle([0, 0, C - 1, C - 1], outline='#c9c9c4'); poser(i, im)
# 16-31 : magazines (images du jeu en couverture)
titres = ['HORIZON', 'ESCALE', 'L’HEBDO', 'AUTO PASSION', 'JARDINS', 'CUISINE DU SUD', 'SCIENCES+', 'VOL DE NUIT', 'LA GAZETTE', 'MAISON BLEUE', 'SPORT TOTAL', 'HISTOIRE VIVE', 'NATURE SAUVAGE', 'LE VOYAGEUR', 'CINÉ GRAND', 'MOTS CROISÉS']
acc = ['Spécial vacances', '12 pages : que se passe-t-il à Bellevigne ?', 'Fièvre : les hôpitaux débordés', 'Partir sans se ruiner', 'Le guide des îles', 'Hiver 2026', 'Enquête : le laboratoire du silence', 'Nos recettes du soir']
for i, t in enumerate(titres):
    if photos:
        p = Image.open(photos[i % len(photos)]).convert('RGB'); w, h = p.size; x = R.randint(0, max(0, w - int(h * .75))); p = p.crop((x, 0, x + int(h * .75), int(h * .88)))
        im = ImageEnhance.Color(p.resize((C, C))).enhance(1.35)
    else: im = degr('#7a9ab0', '#d8b080')
    d = ImageDraw.Draw(im, 'RGBA'); c = R.choice(['#ffffff', '#ffe14a', '#ff4d3d', '#ffffff'])
    if i == 15:
        im = Image.new('RGB', (C, C), '#fff'); d = ImageDraw.Draw(im); d.rectangle([0, 0, C, 60], fill='#d33')
        for a in range(10):
            for b in range(8): d.rectangle([28 + a * 20, 74 + b * 20, 47 + a * 20, 93 + b * 20], fill='#111' if R.random() < .22 else '#fff', outline='#333')
        c = '#ffffff'
    if i == 8:
        im = Image.new('RGB', (C, C), '#e9e4d6'); d = ImageDraw.Draw(im); ecrit(d, (C // 2, 6), t, 'serif_b', 44, '#111', C - 16, 'ma'); d.line([8, 58, C - 8, 58], fill='#111', width=2)
        ecrit(d, (C // 2, 64), 'L’AÉROPORT FERME CE SOIR', 'serif_b', 24, '#111', C - 16, 'ma')
        if photos: im.paste(Image.open(photos[3 % len(photos)]).convert('L').convert('RGB').resize((140, 84)), (10, 100))
        for y in range(100, 246, 6):
            for x in ([158, 206] if y < 188 else [10, 60, 110, 158, 206]): d.line([x, y, x + R.randint(30, 42), y], fill='#555')
        poser(16 + i, im); continue
    ecrit(d, (C // 2, 4), t, R.choice(['inter_k', 'serif_b', 'bebas']), 62, c, C - 14, 'ma')
    if i != 15:
        for y in (120, 158): ecrit(d, (12, y + R.randint(-6, 12)), R.choice(acc), 'inter_b', 17, '#fff', 200)
        d.rectangle([0, C - 30, 120, C - 8], fill=(200, 30, 30, 230)); ecrit(d, (8, C - 28), 'N° %d · 4,90 €' % R.randint(80, 900), 'inter_b', 14, '#fff', 108); barres(d, C - 60, C - 38, 46, 26)
    poser(16 + i, im)
# 32-39 : livres
liv = [('La Nuit du delta', 'P. Aubry'), ('Le Dernier Col', 'M. Lestrade'), ('Cendres', 'I. Moreau'), ('Une île sans nom', 'J. Vasseur'), ('L’Horloger', 'C. Delmas'), ('Le Quai numéro neuf', 'R. Saunier'), ('Sel', 'A. Brume'), ('Mémoires d’un pilote', 'H. Carel')]
for i, (t, a) in enumerate(liv):
    c1, c2 = R.choice([('#1c2b3a', '#6d8aa0'), ('#5a1f1f', '#c9764a'), ('#24382a', '#a8b27a'), ('#e8e0cc', '#cbb98e'), ('#201c2c', '#7a5f86')]); im = degr(c1, c2); d = ImageDraw.Draw(im)
    cl = '#f4ecd8' if c1 != '#e8e0cc' else '#3a2a1a'
    d.rectangle([14, 14, C - 14, C - 14], outline=cl); mots = t.split(' '); l = ['']
    for m in mots:
        if len(l[-1]) + len(m) > 10 and l[-1]: l.append('')
        l[-1] = (l[-1] + ' ' + m).strip()
    for k, m in enumerate(l): ecrit(d, (C // 2, 50 + k * 42), m, 'serif_b', 36, cl, C - 44, 'ma')
    ecrit(d, (C // 2, C - 52), a, 'serif_i', 22, cl, C - 44, 'ma'); poser(32 + i, im)
# 40-47 : parfums et soins
par = [('NOCTURNE', 'eau de parfum'), ('ambre 17', 'eau de toilette'), ('LYS & SEL', 'eau de parfum'), ('Orage', 'pour homme'), ('RIVAGE', 'eau fraîche'), ('Vétiver Roi', 'cologne'), ('ROSE D’HIVER', 'eau de parfum'), ('MÉTAL', 'pour homme')]
for i, (t, s) in enumerate(par):
    c1, c2 = [('#101014', '#2c2c36'), ('#d9a65a', '#7a4c1c'), ('#e9ece8', '#bfccc4'), ('#24405c', '#0d1826'), ('#8fc4d4', '#e8f2f0'), ('#31442c', '#728a4c'), ('#f0ccd0', '#c98a98'), ('#a8adb4', '#5a6068')][i]; im = degr(c1, c2); d = ImageDraw.Draw(im)
    cl = '#e8cf94' if i in (0, 3, 5) else ('#222' if i in (2, 4, 6, 7) else '#fff'); d.rectangle([20, 20, C - 20, C - 20], outline=cl, width=2)
    ecrit(d, (C // 2, 96), t, 'serif_b', 44, cl, C - 60, 'ma'); ecrit(d, (C // 2, 150), s, 'serif_i', 21, cl, C - 60, 'ma'); ecrit(d, (C // 2, 206), '100 ml', 'inter', 14, cl, 90, 'ma'); poser(40 + i, im)
# 48-55 : encas et boissons
enc = [('CROC’SEL', 'Chips de campagne', '#e0a020', '#b05010'), ('PÉPITO', '', '#7a4a20', '#3a2010'), ('NOUGATINE', 'Barre aux amandes', '#c03a3a', '#7a1f1f'), ('Source Claire', 'Eau minérale', '#bfe0f0', '#5aa0c8'), ('ZESTE', 'Citron pétillant', '#f0e040', '#70b030'), ('BISCUITS DU PORT', 'Pur beurre', '#f0d8a0', '#c89848'), ('CAFÉ MOULU', 'Arabica 250 g', '#40281a', '#1c100a'), ('FRUITS SECS', 'Mélange', '#8a9a40', '#4a5a20')]
for i, (t, s, a, b) in enumerate(enc):
    if t == 'PÉPITO': t = 'CACAOTINE'; s = 'Biscuits fourrés'
    im = degr(a, b); d = ImageDraw.Draw(im); d.ellipse([18, 60, C - 18, 168], fill='#fffaf0'); ecrit(d, (C // 2, 88), t, 'inter_k', 38, b, C - 62, 'ma'); ecrit(d, (C // 2, 134), s, 'inter_b', 16, '#444', C - 80, 'ma')
    for k in range(14): x, y, r = R.randint(0, C), R.randint(180, C), R.randint(6, 16); d.ellipse([x - r, y - r, x + r, y + r], fill=R.choice([a, '#e8c070', '#c08030']), outline=b)
    d.rectangle([0, 0, C, 10], fill='#ddd'); poser(48 + i, im)
# 56-63 : souvenirs, cartons, bagagerie
for i in range(8):
    if i < 3:
        im = degr(['#c8a878', '#b8946a', '#d0b088'][i], '#a8845a'); d = ImageDraw.Draw(im); d.rectangle([108, 0, 146, C], fill='#d8c49a'); ecrit(d, (12, 190), ['FRAGILE', 'HAUT ↑', 'LOT 418'][i], 'inter_k', 30, '#4a2e18', 160); d.rectangle([160, 20, 240, 76], fill='#f0f0ec'); barres(d, 168, 30, 60, 30)
    else:
        a, b, t = [('#d8e8f0', '#4a90b8', 'PONT AÉRIEN'), ('#e8e0d0', '#9a3a30', 'SOUVENIR'), ('#f0f0e8', '#c8a040', 'J’AIME LE SUD'), ('#24405c', '#0d1826', 'VOYAGE'), ('#e8d8c0', '#4a6a4a', 'SAVON D’OLIVE')][i - 3]; im = degr(a, b); d = ImageDraw.Draw(im); d.ellipse([88, 100, 168, 180], fill='#ffe9a8'); d.polygon([(0, C), (0, 200), (70, 176), (140, 206), (200, 180), (C, 204), (C, C)], fill='#f4f4ec')
        ecrit(d, (C // 2, 26), t, 'inter_k', 34, '#fff' if i == 6 else '#20303c', C - 30, 'ma')
    poser(56 + i, im)
A.save(os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'aero_tex', 'produits.jpg'), quality=88); A.save('/tmp/dl/v.png')
