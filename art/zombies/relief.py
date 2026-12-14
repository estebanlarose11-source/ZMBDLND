# Zombies en 3D : chaque image détourée devient un vrai volume (devant + dos), à la manière d'une pâte gonflée.
#   - le corps (tête, buste, jambes) et chaque bras sont des volumes séparés (un bras peut passer devant le corps) ;
#   - l'épaisseur vient de la distance au bord de la silhouette (profil arrondi, tête et bottes plus épaisses) ;
#   - chaque point a ses 2 os (squelette de puppet.js), sans « toile » entre le bras et le corps ;
#   - carte de relief (normal map) tirée des détails de l'image : plis, déchirures, muscles.
# Lancer après pose.py et make.py (qui fabrique les textures) :  python3 art/zombies/relief.py
# Sortie : src/game/zgen.js (squelette + volumes) et assets/zombies/<id>-n.webp (relief).
import json, base64, struct, numpy as np
from PIL import Image
from scipy import ndimage as nd

IDS = ['civil', 'femme', 'tactique', 'brute', 'soldat']
HM = {'civil': 1.80, 'femme': 1.70, 'soldat': 1.82, 'tactique': 1.86, 'brute': 2.18}   # = ZTYPES de puppet.js
BONES = ['root', 'pelvis', 'chest', 'head', 'shL', 'elL', 'shR', 'elR', 'hipL', 'knL', 'hipR', 'knR']
BI = {b: i for i, b in enumerate(BONES)}
NY = 96                        # rangées de points (≈ 1,9 cm)
CUT = 0.42                     # = alphaTest du matériau
pose = json.load(open('art/zombies/out/pose.json'))


def segdist(P, a, b):
    """Distance de chaque point P (N×2) au segment [a, b]."""
    ab = b - a; t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-6), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)


def profile(d, r0=0.055, k=0.42):
    """Épaisseur (m) d'un côté selon la distance au bord d (m) : quart de cercle puis pente douce."""
    d = np.maximum(d, 0)
    return np.where(d < r0, np.sqrt(np.maximum(2 * r0 * d - d * d, 0)), r0 + k * (d - r0))


out = {}
for i in IDS:
    p = pose[i]; x0, y0, x1, y1 = p['box']; x0 -= 4; x1 += 4; y0 = max(0, y0 - 4); y1 += 2   # même cadre que make.py
    W, H = x1 - x0, y1 - y0
    tex = Image.open(f'assets/zombies/{i}.webp').convert('RGBA'); TW, TH = tex.size
    rgba = np.asarray(tex).astype(np.float32) / 255
    A = rgba[..., 3]
    kx, ky = TW / W, TH / H                          # px du cadre → px de la texture
    mpp = HM[i] / TH                                 # mètres par px de texture (en hauteur)
    q = {k: np.array(v[:2]) - [x0, y0] for k, v in p.items() if k != 'box'}
    cx = (q['anL'][0] + q['anR'][0]) / 2
    sh = (q['shL'] + q['shR']) / 2; hip = (q['hipL'] + q['hipR']) / 2
    neck = q['nose'] + (sh - q['nose']) * 0.62
    chest = sh + (hip - sh) * 0.12
    joints = {'root': [cx, H], 'pelvis': hip, 'chest': chest, 'head': neck, 'shL': q['shL'], 'elL': q['elL'], 'shR': q['shR'], 'elR': q['elR'],
              'hipL': q['hipL'], 'knL': q['knL'], 'hipR': q['hipR'], 'knR': q['knR']}
    ext = lambda a, b, k: b + (b - a) * k
    SEG = {  # os : segments (dans le cadre), rayon
        'head': [(np.array([neck[0], 0.0]), neck, 0.075 * H)],
        'shL': [(q['shL'], q['elL'], 0.045 * H)], 'elL': [(q['elL'], ext(q['elL'], q['wrL'], 0.55), 0.045 * H)],
        'shR': [(q['shR'], q['elR'], 0.045 * H)], 'elR': [(q['elR'], ext(q['elR'], q['wrR'], 0.55), 0.045 * H)],
        'hipL': [(q['hipL'], q['knL'], 0.07 * H)], 'knL': [(q['knL'], ext(q['knL'], q['anL'], 0.35), 0.065 * H)],
        'hipR': [(q['hipR'], q['knR'], 0.07 * H)], 'knR': [(q['knR'], ext(q['knR'], q['anR'], 0.35), 0.065 * H)],
    }
    tws, twh = (q['shL'][0] - q['shR'][0]) / 2 * 0.8, (q['hipL'][0] - q['hipR'][0]) / 2 * 1.12

    def bone_d(P):
        """Distance « normalisée » de chaque point (px du cadre) à chaque os ; le buste est une bande verticale."""
        d = {b: np.min([segdist(P, a, e) / r for a, e, r in L], axis=0) for b, L in SEG.items()}
        ty = np.clip((P[:, 1] - sh[1]) / (hip[1] - sh[1]), 0, 1); tw_ = tws + (twh - tws) * ty
        over = np.maximum(np.maximum(sh[1] - P[:, 1], P[:, 1] - hip[1]), 0)
        dt = np.hypot(np.abs(P[:, 0] - hip[0] - (sh[0] - hip[0]) * (1 - ty)) / tw_, over / (0.06 * H))
        wa = np.clip((P[:, 1] - (sh[1] + hip[1]) / 2) / (0.14 * H) + 0.5, 0, 1)
        return d, dt, wa

    # ---------------------------------------------------------------- régions : corps, bras gauche, bras droit
    M = A > CUT
    holes, nh = nd.label(nd.binary_fill_holes(M) & ~M)                               # bouche les petits trous
    if nh: M |= np.isin(holes, 1 + np.nonzero(nd.sum(np.ones_like(holes), holes, range(1, nh + 1)) < 300)[0])
    yy, xx = np.mgrid[0:TH, 0:TW]
    Pall = np.stack([(xx.ravel() + 0.5) / kx, (yy.ravel() + 0.5) / ky], 1)
    d, dt, _ = bone_d(Pall)
    dArmL = np.minimum(d['shL'], d['elL']); dArmR = np.minimum(d['shR'], d['elR'])
    dBody = np.min([dt, d['head'], d['hipL'], d['knL'], d['hipR'], d['knR']], axis=0)
    R = np.zeros(TH * TW, np.int8)
    R[(dArmL < dBody * 0.9) & (dArmL < dArmR)] = 1
    R[(dArmR < dBody * 0.9) & (dArmR <= dArmL)] = 2
    R = R.reshape(TH, TW); R[~M] = -1
    for r in (1, 2):                                  # un seul morceau par bras ; le reste retourne au corps
        lab, n = nd.label(R == r)
        if n > 1:
            big = 1 + np.argmax(nd.sum(np.ones_like(lab), lab, range(1, n + 1)))
            R[(lab > 0) & (lab != big)] = 0
    lab, n = nd.label(R == 0)                         # petits bouts de corps isolés dans un bras → bras
    if n > 1:
        sizes = nd.sum(np.ones_like(lab), lab, range(1, n + 1)); big = 1 + np.argmax(sizes)
        for k in range(1, n + 1):
            if k != big and sizes[k - 1] < 4000:
                ring = nd.binary_dilation(lab == k, iterations=2) & (R > 0)
                R[lab == k] = np.bincount(R[ring]).argmax() if ring.any() else 0

    # ---------------------------------------------------------------- épaisseur de chaque région
    yc = (yy + 0.5) / ky                                       # hauteur dans le cadre
    headK = 1 + 0.38 * np.clip((neck[1] + 0.02 * H - yc) / (0.05 * H), 0, 1)          # tête plus épaisse
    an = (q['anL'][1] + q['anR'][1]) / 2
    boot = np.clip((yc - (an - 0.035 * H)) / (0.05 * H), 0, 1)                         # bottes : plus épaisses, vers l'avant
    SD, ZF, ZB = [], [], []
    for r in (0, 1, 2):
        ins = R == r
        sd = np.where(ins, nd.distance_transform_edt(ins) - 0.5, -(nd.distance_transform_edt(~ins) - 0.5)) * mpp   # m
        z = profile(sd)
        if r == 0: z = z * headK * (1 + 0.3 * boot)
        else: z = z * 0.95
        # adoucit les arêtes du milieu (sans toucher au bord, où l'avant et le dos doivent se rejoindre)
        w = ins.astype(np.float32)
        zs = nd.gaussian_filter(z * w, 4) / np.maximum(nd.gaussian_filter(w, 4), 1e-4)
        a = np.clip(sd / (10 * mpp), 0, 1); z = z * (1 - a) + zs * a
        slope = profile(np.array(8 * mpp)) / (8 * mpp)
        z = np.where(sd > 0, z, sd * slope)                        # dehors : l'avant passe derrière, le dos devant
        c = 0.045 * boot if r == 0 else 0
        SD.append(sd); ZF.append(c + z); ZB.append(c - z)

    # ---------------------------------------------------------------- grille de points et carreaux
    NX = round((NY - 1) * TW / TH) + 1                          # carreaux presque carrés
    gx = np.arange(NX) / (NX - 1) * (TW - 1); gy = np.arange(NY) / (NY - 1) * (TH - 1)
    GY, GX = np.meshgrid(gy, gx, indexing='ij')
    samp = lambda F: nd.map_coordinates(F, [GY.ravel(), GX.ravel()], order=1, mode='nearest').reshape(NY, NX)
    # nombre de px de chaque région dans chaque carreau (et un peu autour) → le carreau est dessiné pour elle
    vbytes, quads, counts = bytearray(), [], []
    sx_c = (TW - 1) / (NX - 1); sy_c = (TH - 1) / (NY - 1)
    for r in (0, 1, 2):
        sd_v, zf_v, zb_v = samp(SD[r]), samp(ZF[r]), samp(ZB[r])
        ins = nd.binary_dilation(R == r, iterations=2)
        cells = []
        for rr in range(NY - 1):
            ya, yb = int(rr * sy_c), int(np.ceil((rr + 1) * sy_c)) + 1
            row = ins[ya:yb]
            for cc in range(NX - 1):
                xa, xb = int(cc * sx_c), int(np.ceil((cc + 1) * sx_c)) + 1
                if row[:, xa:xb].any(): cells.append((cc, rr))
        used = sorted({(cc + a, rr + b) for cc, rr in cells for a in (0, 1) for b in (0, 1)}, key=lambda t: (t[1], t[0]))
        # poids des os de ces points (corps : jamais les bras ; bras : épaule, coude, un peu le buste en haut)
        Pv = np.array([[c / (NX - 1) * W, rr / (NY - 1) * H] for c, rr in used])
        dv, dtv, wav = bone_d(Pv)
        raw = {k: np.exp(-5 * v * v) for k, v in dv.items()}
        wt = np.exp(-5 * dtv * dtv); raw['chest'] = wt * (1 - wav); raw['pelvis'] = wt * wav
        allowed = ['chest', 'pelvis', 'head', 'hipL', 'knL', 'hipR', 'knR'] if r == 0 else (['shL', 'elL', 'chest'] if r == 1 else ['shR', 'elR', 'chest'])
        if r: raw['chest'] = raw['chest'] * 0.25
        for k, (c, rr) in enumerate(used):
            items = sorted(((raw[b][k], BI[b]) for b in allowed), reverse=True)[:2]
            s = items[0][0] + items[1][0]
            w0 = 1.0 if s < 1e-12 else items[0][0] / s
            f = lambda v: int(np.clip(round(v * 10000), -32767, 32767))
            vbytes += struct.pack('<BBhhhBBB', c, rr, f(zf_v[rr, c]), f(zb_v[rr, c]), f(sd_v[rr, c]), items[0][1], items[1][1], int(round(w0 * 255)))
        quads += [struct.pack('<BB', cc, rr) for cc, rr in cells]
        counts.append([len(used), len(cells)])
        print(i, 'région', r, len(used), 'points', len(cells), 'carreaux')

    # ---------------------------------------------------------------- couleur du crâne (pour le dos de la tête)
    top = (yc < neck[1] - 0.04 * H) & (yc > neck[1] - 0.12 * H) & M & (R == 0)
    col = rgba[..., :3][top]; red = (col[:, 0] - np.maximum(col[:, 1], col[:, 2])) > 0.25
    scalp = np.median(col[~red], axis=0) if (~red).sum() > 20 else np.array([0.3, 0.27, 0.25])

    # ---------------------------------------------------------------- carte de relief (normal map), moitié de la taille
    L = (0.3 * rgba[..., 0] + 0.59 * rgba[..., 1] + 0.11 * rgba[..., 2]) * (A > 0.1)
    hgt = nd.gaussian_filter(L, 1.2) - 0.6 * nd.gaussian_filter(L, 12)        # détails fins, pas les grandes taches
    gxn = nd.sobel(hgt, axis=1); gyn = nd.sobel(hgt, axis=0)
    st = 2.2
    n = np.stack([-gxn * st, gyn * st, np.ones_like(hgt)], -1)                  # v monte vers le haut de l'image
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    nimg = Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), 'RGB').resize((TW // 2, TH // 2), Image.LANCZOS)
    nimg.save(f'assets/zombies/{i}-n.webp', quality=82, method=6)

    out[i] = {'w': W, 'h': H, 'j': {k: [round(float(v[0]), 1), round(float(v[1]), 1)] for k, v in joints.items()},
              'wr': {s: [round(float(q[s][0]), 1), round(float(q[s][1]), 1)] for s in ('wrL', 'wrR', 'anL', 'anR', 'nose')},
              'nx': NX, 'ny': NY, 'cnt': counts, 'scalp': [round(float(v), 3) for v in scalp],
              'v': base64.b64encode(bytes(vbytes)).decode(), 'q': base64.b64encode(b''.join(quads)).decode()}

    # contrôle : régions et épaisseur
    dbg = np.zeros((TH, TW, 3), np.uint8)
    zz = np.where(R == 0, ZF[0], np.where(R == 1, ZF[1], ZF[2])); zz = np.clip(zz / 0.15, 0, 1) * (R >= 0)
    dbg[..., 0] = (zz * 255).astype(np.uint8); dbg[..., 1] = ((R == 1) * 160 + zz * 90).astype(np.uint8); dbg[..., 2] = ((R == 2) * 160 + zz * 90).astype(np.uint8)
    Image.fromarray(dbg).resize((TW // 2, TH // 2)).save(f'art/zombies/out/{i}-relief.png')

js = '// Fabriqué par art/zombies/relief.py : ne pas modifier à la main.\n'
js += f'export const ZBONES = {json.dumps(BONES)};\nexport const ZGEN = {json.dumps(out, separators=(",", ":"))};\n'
open('src/game/zgen.js', 'w').write(js)
print('zgen.js', len(js) // 1024, 'Ko')
