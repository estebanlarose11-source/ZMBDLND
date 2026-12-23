"""Affiches de l'aéroport : 8 affiches 512 × 768 (voyages, parfum, sûreté, avis sanitaire, évacuation, plan) sur une planche 4 × 2."""
import os, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageColor
import numpy as np
R = random.Random(3); np.random.seed(3); L, H = 512, 768
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets'); F = P + '/fonts/'
def pol(k, s): return ImageFont.truetype(F + {'n': 'Inter-Black.otf', 'b': 'Inter-Bold.otf', 'r': 'Inter-Regular.otf', 's': 'LiberationSerif-Bold.ttf', 'i': 'LiberationSerif-Italic.ttf'}[k], s)
def t(d, x, y, s, k, n, c, w=0, a='la'):
    while w and n > 9 and d.textlength(s, font=pol(k, n)) > w: n -= 1
    d.text((x, y), s, font=pol(k, n), fill=c, anchor=a)
def ciel(cs, h=H):
    cs = [np.array(ImageColor.getrgb(c), float) for c in cs]; a = np.zeros((h, L, 3))
    for y in range(h):
        u = y / (h - 1) * (len(cs) - 1); i = min(int(u), len(cs) - 2); a[y] = cs[i] + (cs[i + 1] - cs[i]) * (u - i)
    return Image.fromarray(np.uint8(np.clip(a + np.random.normal(0, 2.5, a.shape), 0, 255)))
def crete(im, y0, amp, c, seed, rug=1.0):
    r = random.Random(seed); f = [(r.uniform(.4, 1.6), r.uniform(0, 7), 1.0), (r.uniform(2, 4), r.uniform(0, 7), .45), (r.uniform(6, 9), r.uniform(0, 7), .18 * rug), (r.uniform(16, 24), r.uniform(0, 7), .07 * rug)]
    p = [(x, y0 - amp * sum(math.sin(x / L * q * math.pi + o) * k for q, o, k in f)) for x in range(0, L + 1, 4)]
    ImageDraw.Draw(im).polygon(p + [(L, H), (0, H)], fill=c)
def soleil(im, x, y, r, c):
    g = Image.new('L', (L, H)); ImageDraw.Draw(g).ellipse([x - r * 3, y - r * 3, x + r * 3, y + r * 3], fill=90); g = g.filter(ImageFilter.GaussianBlur(r)); im.paste(Image.new('RGB', (L, H), c), (0, 0), g); ImageDraw.Draw(im).ellipse([x - r, y - r, x + r, y + r], fill=c)
def avion(d, x, y, s, c, a=-.18):
    pts = [(-50, 0), (-46, -4), (30, -5), (48, -1), (50, 2), (40, 5), (-38, 5)]; aile = [(-4, 2), (10, 2), (-14, 30), (-22, 30)]; aile2 = [(0, -3), (9, -3), (-6, -20), (-12, -20)]; der = [(-50, 0), (-40, -3), (-52, -20), (-60, -20)]
    for q in (aile2, pts, aile, der): d.polygon([(x + (u * math.cos(a) - v * math.sin(a)) * s, y + (u * math.sin(a) + v * math.cos(a)) * s) for u, v in q], fill=c)
O = []
im = ciel(['#2f7fb8', '#8fd0e0', '#f7e6b8']); soleil(im, 370, 300, 44, '#fff3c4'); d = ImageDraw.Draw(im); d.rectangle([0, 440, L, H], fill='#1f8f9f')
for y in range(446, H, 7): x = R.randint(0, L); d.line([x, y, x + R.randint(30, 160), y], fill='#58c2c4', width=2)
crete(im, 452, 34, '#2b6b5a', 5); d = ImageDraw.Draw(im); d.rectangle([0, 486, L, 640], fill='#1f98a6'); d.polygon([(0, 640), (150, 610), (330, 650), (L, 604), (L, H), (0, H)], fill='#f0dcae'); avion(d, 170, 190, 1.7, '#ffffff')
t(d, 34, 30, 'Les îles à deux heures', 's', 54, '#fff', L - 60); t(d, 34, 690, 'NORDSUD', 'n', 40, '#1f5b50'); t(d, L - 30, 700, 'tous les matins, porte B4', 'b', 18, '#5a4a2a', 0, 'ra'); O.append(im)
im = ciel(['#1b2350', '#6a3f7a', '#e8785a', '#f8c070']); soleil(im, 150, 430, 60, '#ffe2a0'); crete(im, 520, 60, '#5a3560', 2); crete(im, 590, 50, '#38264a', 8); crete(im, 670, 34, '#1d1830', 11); d = ImageDraw.Draw(im); avion(d, 330, 250, 2.0, '#ffffff', -.3)
t(d, 34, 34, 'PARTEZ', 'n', 92, '#fff'); t(d, 34, 128, 'AVANT LA NUIT', 'n', 50, '#ffd9a0'); t(d, 34, 700, 'LUMIA', 'n', 42, '#fff'); t(d, L - 30, 714, 'vols de nuit vers le Sud', 'b', 18, '#e8c8b0', 0, 'ra'); O.append(im)
im = ciel(['#c8dce8', '#eef4f4', '#ffffff']); crete(im, 380, 130, '#8aa8bc', 21, 2.4); crete(im, 470, 90, '#5f8098', 23, 2); crete(im, 560, 50, '#e8f0f4', 25); crete(im, 650, 30, '#ffffff', 27); d = ImageDraw.Draw(im)
for i in range(26):
    x = R.randint(0, L); y = R.randint(590, 740); s = (y - 540) / 90
    for k in range(3): d.polygon([(x, y - 46 * s + k * 12 * s), (x - (9 + k * 5) * s, y - 20 * s + k * 12 * s), (x + (9 + k * 5) * s, y - 20 * s + k * 12 * s)], fill='#2c4a44')
t(d, L // 2, 40, 'Le silence', 'i', 82, '#24405c', 0, 'ma'); t(d, L // 2, 124, 'des hauteurs', 'i', 60, '#24405c', 0, 'ma'); t(d, L // 2, 196, 'BORÉALE · trois vols par jour', 'b', 22, '#3d6684', 0, 'ma'); O.append(im)
im = ciel(['#0a0a0e', '#1c1a26', '#3a2a20']); d = ImageDraw.Draw(im); g = Image.new('L', (L, H)); ImageDraw.Draw(g).ellipse([90, 250, 420, 640], fill=150); im.paste(Image.new('RGB', (L, H), '#a86a30'), (0, 0), g.filter(ImageFilter.GaussianBlur(70))); d = ImageDraw.Draw(im)
d.rounded_rectangle([166, 330, 346, 590], 22, fill='#2a1c12', outline='#e8cf94', width=3); d.rounded_rectangle([180, 400, 332, 576], 14, fill='#b8742c'); d.rectangle([222, 276, 290, 330], fill='#15120f', outline='#e8cf94', width=2); d.rectangle([184, 344, 190, 570], fill='#f8dca8'); t(d, 256, 470, 'NOCTURNE', 's', 27, '#1a120a', 0, 'ma')
t(d, 256, 70, 'Nocturne', 'i', 100, '#e8cf94', 0, 'ma'); t(d, 256, 190, 'l’eau de parfum', 'i', 34, '#c8ae78', 0, 'ma'); t(d, 256, 690, 'EN VENTE AVANT L’EMBARQUEMENT', 'b', 20, '#c8ae78', 0, 'ma'); O.append(im)
im = Image.new('RGB', (L, H), '#f2f1ea'); d = ImageDraw.Draw(im); d.rectangle([0, 0, L, 120], fill='#1d3f5c'); t(d, 28, 34, 'EN CABINE', 'n', 52, '#fff'); y = 150
for i, (a, b) in enumerate([('Liquides', 'flacons de 100 ml, dans un sac transparent'), ('Objets coupants', 'à placer dans la valise en soute'), ('Appareils', 'sortis du sac, dans un bac à part'), ('Médicaments', 'avec l’ordonnance'), ('Batteries', 'jamais en soute')]):
    d.ellipse([28, y, 104, y + 76], fill='#1d3f5c' if i != 1 else '#b3261e'); t(d, 66, y + 14, str(i + 1), 'n', 40, '#fff', 0, 'ma'); t(d, 126, y + 8, a, 'n', 30, '#1d2a33'); t(d, 126, y + 46, b, 'r', 20, '#40505a', 360); y += 104
d.rectangle([0, 694, L, H], fill='#e0ad1e'); t(d, 256, 714, 'Bagage oublié ? Prévenez un agent.', 'b', 24, '#1d2326', 470, 'ma'); O.append(im)
im = Image.new('RGB', (L, H), '#f4f1e8'); d = ImageDraw.Draw(im); d.rectangle([0, 0, L, 150], fill='#a5281f'); t(d, 256, 26, 'AVIS SANITAIRE', 'n', 54, '#fff', 470, 'ma'); t(d, 256, 96, 'Préfecture · décembre 2026', 'b', 24, '#ffd9d0', 0, 'ma'); y = 180
for s, k, n in [('Fièvre au-dessus de 39° ?', 'n', 30), ('Toux, yeux rouges, propos confus ?', 'n', 26), ('Vous ne pouvez pas embarquer.', 'n', 30), ('', 'r', 10), ('Restez où vous êtes. Portez un masque.', 'r', 24), ('Ne touchez pas une personne mordue.', 'b', 25), ('Présentez-vous au poste de sûreté,', 'r', 24), ('niveau 0, porte jaune.', 'r', 24), ('', 'r', 8), ('Tous les vols sont suspendus', 'b', 25), ('jusqu’à nouvel ordre.', 'b', 25)]: t(d, 34, y, s, k, n, '#a5281f' if k == 'n' else '#23292d', 450); y += n + 16
d.ellipse([356, 610, 476, 730], outline='#38506a', width=6); t(d, 416, 646, 'REÇU', 'n', 26, '#38506a', 0, 'ma'); t(d, 416, 676, '19 DÉC.', 'b', 18, '#38506a', 0, 'ma'); O.append(im)
im = Image.new('RGB', (L, H), '#e9efe9'); d = ImageDraw.Draw(im); d.rectangle([0, 0, L, 110], fill='#1d7a4a'); t(d, 256, 30, 'ÉVACUATION', 'n', 52, '#fff', 0, 'ma')
d.rectangle([60, 170, 452, 330], outline='#1d2a33', width=5)
for x in (140, 256, 372): d.rectangle([x - 26, 330, x + 26, 560], outline='#1d2a33', width=4)
for x in (110, 200, 312, 402): d.line([x, 250, x, 176], fill='#1d9a5a', width=8); d.polygon([(x - 14, 188), (x + 14, 188), (x, 160)], fill='#1d9a5a')
for x in (140, 256, 372): d.line([x, 540, x, 270], fill='#1d9a5a', width=6)
d.ellipse([240, 236, 272, 268], fill='#c0261e'); t(d, 256, 284, 'vous êtes ici', 'b', 17, '#c0261e', 0, 'ma')
for i, s in enumerate(['1. Laissez vos bagages.', '2. Suivez les flèches vertes.', '3. Ne prenez pas l’ascenseur.', '4. Rassemblement : parvis des départs.']): t(d, 40, 590 + i * 38, s, 'b', 24, '#1d2a33', 440)
O.append(im)
im = ciel(['#23180f', '#6a4424', '#d89a50']); d = ImageDraw.Draw(im); d.rectangle([60, 330, 452, 640], fill='#1a1410')
for j in range(4):
    for i in range(9): d.rectangle([76 + i * 42, 350 + j * 72, 104 + i * 42, 398 + j * 72], fill='#ffd48a' if R.random() < .7 else '#3a2c1e')
t(d, 256, 292, 'HÔTEL LE ZÉNITH', 'n', 30, '#ffe0a0', 0, 'ma'); t(d, 256, 50, 'Dormez', 'i', 96, '#ffe8c0', 0, 'ma'); t(d, 256, 156, 'au-dessus des pistes', 'i', 48, '#ffe8c0', 0, 'ma'); t(d, 256, 676, 'Terminal 2 · ascenseur vitré, niveau départs', 'b', 21, '#23180f', 470, 'ma'); avion(d, 400, 250, .8, '#fff2d8'); O.append(im)
A = Image.new('RGB', (L * 4, H * 2))
for i, im in enumerate(O): A.paste(im, (i % 4 * L, i // 4 * H))
A.save(P + '/aero_tex/affiches.jpg', quality=88); A.thumbnail((1400, 1400)); A.save('/tmp/dl/v.png')

# ---- papiers.jpg : ce qui traîne par terre (4 × 2 cases de 256)
S = 256; B = Image.new('RGB', (S * 4, S * 2), '#eee')
def lignes(d, x, y, w, n, c='#666', pas=9):
    for i in range(n): d.line([x, y + i * pas, x + w * R.uniform(.55, 1), y + i * pas], fill=c, width=2)
def put(i, im): B.paste(im, (i % 4 * S, i // 4 * S))
def f(c='#f3f1ea'): im = Image.new('RGB', (S, S), c); return im, ImageDraw.Draw(im)
im, d = f(); lignes(d, 24, 60, 200, 20); t(d, 24, 22, 'Compte rendu', 'b', 22, '#222'); put(0, im)
im, d = f('#e9e4d6'); t(d, 128, 6, 'LA GAZETTE', 's', 40, '#111', 0, 'ma'); d.line([8, 52, 248, 52], fill='#111', width=2); t(d, 128, 58, 'LES VOLS SUSPENDUS', 's', 22, '#111', 0, 'ma'); d.rectangle([14, 92, 120, 160], fill='#8a867a'); lignes(d, 132, 94, 106, 17, '#555'); lignes(d, 14, 170, 106, 8, '#555'); put(1, im)
im, d = f('#fbfbf8'); d.rectangle([0, 0, S, 70], fill='#1f5b50'); t(d, 14, 18, 'CARTE D’EMBARQUEMENT', 'b', 18, '#fff'); t(d, 14, 90, 'NS 214', 'n', 40, '#222'); t(d, 14, 140, 'LISBONNE', 'b', 26, '#222'); t(d, 14, 180, 'Porte A06  Siège 14C', 'r', 19, '#333'); d.line([196, 76, 196, 256], fill='#aaa', width=2)
for y in range(84, 246, 5): d.rectangle([206, y, 246, y + R.choice([1, 2, 3])], fill='#111')
put(2, im)
c = P + '/aero_tex/carte.png'
im = Image.open(c).convert('RGB').crop((500, 300, 1900, 1500)).resize((S, S)) if os.path.exists(c) else f()[0]; d = ImageDraw.Draw(im); d.rectangle([0, 0, S, 30], fill='#1d3f5c'); t(d, 8, 5, 'PLAN DE L’AÉROPORT', 'b', 17, '#fff'); put(3, im)
im, d = f('#fbf7e8'); d.rectangle([40, 120, 130, 210], fill='#c8553a'); d.polygon([(34, 120), (85, 70), (136, 120)], fill='#5a7ab0'); d.ellipse([180, 26, 226, 72], fill='#f0c030'); d.rectangle([0, 210, S, S], fill='#7aa84a')
for x in (160, 190, 212): d.line([x, 150, x, 190], fill='#222', width=4); d.ellipse([x - 9, 132, x + 9, 150], outline='#222', width=4); d.line([x - 13, 164, x + 13, 164], fill='#222', width=4)
put(4, im)
im, d = f('#f2e9b8'); t(d, 128, 26, 'DISPARUE', 'n', 34, '#a5281f', 0, 'ma'); d.rectangle([78, 72, 178, 178], fill='#6a6258'); d.ellipse([108, 88, 148, 134], fill='#c8a890'); d.pieslice([92, 134, 164, 210], 180, 360, fill='#38506a'); d.rectangle([78, 178, 178, 256], fill='#f2e9b8'); t(d, 128, 186, 'Camille, 9 ans', 'b', 22, '#222', 0, 'ma'); t(d, 128, 214, 'vue porte D7', 'r', 19, '#222', 0, 'ma'); put(5, im)
im, d = f('#fff'); t(d, 128, 16, 'REÇU', 'b', 26, '#222', 0, 'ma'); lignes(d, 40, 60, 170, 12, '#777', 12); d.line([40, 210, 210, 210], fill='#222', width=2); t(d, 210, 216, '18,40 €', 'b', 24, '#222', 0, 'ra'); put(6, im)
im, d = f('#a5281f'); t(d, 128, 40, 'STOP', 'n', 70, '#fff', 0, 'ma'); t(d, 128, 130, 'ZONE CONTAMINÉE', 'n', 24, '#ffe0a0', 0, 'ma'); t(d, 128, 170, 'sur ordre de la préfecture', 'r', 17, '#fff', 0, 'ma'); put(7, im)
B.save(P + '/aero_tex/papiers.jpg', quality=88); B.save('/tmp/dl/v.png')
