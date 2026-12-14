# Zombies en « marionnettes » : chaque image détourée (pose.py) devient une feuille déformée par un petit squelette.
# Sortie : assets/zombies/<id>.webp (texture) et src/game/zgen.js (articulations + poids de chaque point de la grille).
import json, base64, numpy as np
from PIL import Image
IDS = ['civil', 'femme', 'tactique', 'brute', 'soldat']
NX, NY = 22, 46                      # points de la grille (colonnes, rangées)
BONES = ['root', 'pelvis', 'chest', 'head', 'shL', 'elL', 'shR', 'elR', 'hipL', 'knL', 'hipR', 'knR']
pose = json.load(open('art/zombies/out/pose.json'))
out = {}
for i in IDS:
    p = pose[i]; x0, y0, x1, y1 = p['box']; x0 -= 4; x1 += 4; y0 = max(0, y0 - 4); y1 += 2
    im = Image.open(f'art/zombies/out/{i}.png').crop((x0, y0, x1, y1))
    W, H = x1 - x0, y1 - y0
    tw = round(W * 1024 / H) // 4 * 4
    im.resize((tw, 1024), Image.LANCZOS).save(f'assets/zombies/{i}.webp', quality=86, method=6)
    q = {k: np.array(v[:2]) - [x0, y0] for k, v in p.items() if k != 'box'}   # px dans le cadre
    cx = (q['anL'][0] + q['anR'][0]) / 2
    sh = (q['shL'] + q['shR']) / 2; hip = (q['hipL'] + q['hipR']) / 2
    neck = q['nose'] + (sh - q['nose']) * 0.62
    chest = sh + (hip - sh) * 0.12
    joints = {'root': [cx, H], 'pelvis': hip, 'chest': chest, 'head': neck, 'shL': q['shL'], 'elL': q['elL'], 'shR': q['shR'], 'elR': q['elR'],
              'hipL': q['hipL'], 'knL': q['knL'], 'hipR': q['hipR'], 'knR': q['knR']}
    ext = lambda a, b, k: b + (b - a) * k
    segs = [  # (os, a, b, rayon)
        ('head', np.array([neck[0], 0.0]), neck, 0.075 * H),
        ('shL', q['shL'], q['elL'], 0.045 * H), ('elL', q['elL'], ext(q['elL'], q['wrL'], 0.55), 0.045 * H),
        ('shR', q['shR'], q['elR'], 0.045 * H), ('elR', q['elR'], ext(q['elR'], q['wrR'], 0.55), 0.045 * H),
        ('hipL', q['hipL'], q['knL'], 0.07 * H), ('knL', q['knL'], ext(q['knL'], q['anL'], 0.35), 0.065 * H),
        ('hipR', q['hipR'], q['knR'], 0.07 * H), ('knR', q['knR'], ext(q['knR'], q['anR'], 0.35), 0.065 * H),
    ]
    tws, twh = (q['shL'][0] - q['shR'][0]) / 2 * 0.8, (q['hipL'][0] - q['hipR'][0]) / 2 * 1.12
    def dseg(pt, a, b):
        ab = b - a; t = np.clip(np.dot(pt - a, ab) / max(np.dot(ab, ab), 1e-6), 0, 1); return np.linalg.norm(pt - (a + ab * t))
    skin = bytearray()
    for r in range(NY):
        for c in range(NX):
            pt = np.array([c / (NX - 1) * W, r / (NY - 1) * H])
            d = {}
            for b, a, e, rad in segs:
                d[b] = min(d.get(b, 9), dseg(pt, a, e) / rad)
            # tronc : bande verticale entre épaules et hanches, plus large en bas
            ty = np.clip((pt[1] - sh[1]) / (hip[1] - sh[1]), 0, 1); tw_ = tws + (twh - tws) * ty
            over = max(sh[1] - pt[1], pt[1] - hip[1], 0)
            dt = np.hypot(abs(pt[0] - hip[0] - (sh[0] - hip[0]) * (1 - ty)) / tw_, over / (0.06 * H))
            wa = np.clip((pt[1] - (sh[1] + hip[1]) / 2) / (0.14 * H) + 0.5, 0, 1)   # chest → pelvis
            raw = {k: np.exp(-5 * v * v) for k, v in d.items()}
            wt = np.exp(-5 * dt * dt); raw['chest'] = wt * (1 - wa); raw['pelvis'] = wt * wa
            items = sorted(((v, BONES.index(k)) for k, v in raw.items()), reverse=True)[:2]
            s = items[0][0] + items[1][0]
            w0 = 1.0 if s < 1e-12 else items[0][0] / s
            skin += bytes([items[0][1], items[1][1], int(round(w0 * 255))])
    out[i] = {'w': W, 'h': H, 'j': {k: [round(float(v[0]), 1), round(float(v[1]), 1)] for k, v in joints.items()},
              'wr': {s: [round(float(q[s][0]), 1), round(float(q[s][1]), 1)] for s in ('wrL', 'wrR', 'anL', 'anR', 'nose')},
              'skin': base64.b64encode(bytes(skin)).decode()}
    print(i, W, H, tw)
    # contrôle : couleur de l'os dominant sur l'image
    import colorsys
    dbg = im.convert('RGBA').copy(); px = dbg.load(); sk = bytes(skin)
    for yy in range(0, H, 3):
        for xx in range(0, W, 3):
            c, r_ = min(NX - 1, round(xx / W * (NX - 1))), min(NY - 1, round(yy / H * (NY - 1)))
            bi = sk[(r_ * NX + c) * 3]
            col = tuple(int(255 * v) for v in colorsys.hsv_to_rgb(bi / len(BONES), 1, 1))
            o = px[xx, yy]; px[xx, yy] = ((o[0] + col[0]) // 2, (o[1] + col[1]) // 2, (o[2] + col[2]) // 2, 255)
    dbg.resize((W // 2, H // 2)).save(f'art/zombies/out/{i}-poids.png')
js = '// Fabriqué par art/zombies/make.py : ne pas modifier à la main.\n'
js += f'export const ZGRID = [{NX}, {NY}];\nexport const ZBONES = {json.dumps(BONES)};\nexport const ZGEN = {json.dumps(out, separators=(",", ":"))};\n'
open('src/game/zgen.js', 'w').write(js)
