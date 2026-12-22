#!/usr/bin/env python3
"""Relève sur les maisons photographiées du bourg (assets/bourg/*.glb) : taille, vitres de chaque face, hauteur du toit → data/bourg.json.
    python3 tools/bourg.py [--planche dossier]
La vitre se reconnaît à sa matière (lisse, alors que tout le reste est mat). Chaque face est peinte sans perspective (40 points au
mètre) ; les taches de verre voisines font une fenêtre. bourg.gd y pose un carreau invisible, qui se voit quand il est cassé."""
import glob, io, json, struct, sys, os
import numpy as np
from PIL import Image
from scipy import ndimage
ICI = os.path.dirname(os.path.abspath(__file__)); K = 40.0
T = {5120: 'i1', 5121: 'u1', 5122: 'i2', 5123: 'u2', 5125: 'u4', 5126: 'f4'}; N = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

def lire(p):
    b = open(p, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); d = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = np.dtype('<' + T[a['componentType']]); c = N[a['type']]
        s = v.get('byteStride') or t.itemsize * c; o = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        r = np.ndarray((a['count'], c), t, d, o, (s, t.itemsize)).astype('f8')
        if a.get('normalized'): r /= np.iinfo(t).max
        return r
    def image(i):
        t = j['textures'][i]; s = t.get('source', t.get('extensions', {}).get('EXT_texture_webp', {}).get('source')); v = j['bufferViews'][j['images'][s]['bufferView']]
        return np.asarray(Image.open(io.BytesIO(d[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])).convert('RGB'))
    def mat(nd):
        if 'matrix' in nd: return np.array(nd['matrix']).reshape(4, 4).T
        m = np.eye(4); x, y, z, w = nd.get('rotation', [0, 0, 0, 1])
        m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(nd.get('scale', [1, 1, 1]))
        m[:3, 3] = nd.get('translation', [0, 0, 0]); return m
    P, U, I = [], [], []; k = 0
    def va(i, m):
        nonlocal k
        nd = j['nodes'][i]; m = m @ mat(nd)
        if 'mesh' in nd:
            for q in j['meshes'][nd['mesh']]['primitives']:
                p3 = acc(q['attributes']['POSITION']); P.append(p3 @ m[:3, :3].T + m[:3, 3]); U.append(acc(q['attributes']['TEXCOORD_0']))
                I.append((acc(q['indices']).astype(int).reshape(-1, 3) if 'indices' in q else np.arange(len(p3)).reshape(-1, 3)) + k); k += len(p3)
        for c in nd.get('children', []): va(c, m)
    for r in j['scenes'][0]['nodes']: va(r, np.eye(4))
    M = j['materials'][0]['pbrMetallicRoughness']
    return np.vstack(P), np.vstack(U), np.vstack(I), image(M['metallicRoughnessTexture']['index'])[..., 1], image(M['baseColorTexture']['index'])

def face(P, U, I, f):
    """→ profondeur, u, v peints ; repère : a (droite, vu de face), y, w (vers celui qui regarde)."""
    a, w = {'av': (P[:, 0], P[:, 2]), 'ar': (-P[:, 0], -P[:, 2]), 'dr': (-P[:, 2], P[:, 0]), 'ga': (P[:, 2], -P[:, 0])}[f]
    a0, y0 = a.min(), 0.0; L = int((a.max() - a0) * K) + 2; H = int(P[:, 1].max() * K) + 2
    Z = np.full((H, L), -1e9); UU = np.zeros((H, L)); VV = np.zeros((H, L))
    X = (a - a0) * K; Y = P[:, 1] * K
    for t in I:
        x, y = X[t], Y[t]; d = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if abs(d) < 1e-6: continue
        i0, i1, j0, j1 = max(0, int(x.min())), min(L - 1, int(x.max()) + 1), max(0, int(y.min())), min(H - 1, int(y.max()) + 1)
        if i1 < i0 or j1 < j0: continue
        gx, gy = np.meshgrid(np.arange(i0, i1 + 1) + .5, np.arange(j0, j1 + 1) + .5)
        l0 = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / d; l1 = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / d; l2 = 1 - l0 - l1
        z = l0 * w[t[0]] + l1 * w[t[1]] + l2 * w[t[2]]; s = np.s_[j0:j1 + 1, i0:i1 + 1]
        ok = (l0 >= -1e-3) & (l1 >= -1e-3) & (l2 >= -1e-3) & (z > Z[s])
        Z[s][ok] = z[ok]; UU[s][ok] = (l0 * U[t[0], 0] + l1 * U[t[1], 0] + l2 * U[t[2], 0])[ok]; VV[s][ok] = (l0 * U[t[0], 1] + l1 * U[t[1], 1] + l2 * U[t[2], 1])[ok]
    return a0, Z, UU, VV

def main():
    out = {}; dos = sys.argv[sys.argv.index('--planche') + 1] if '--planche' in sys.argv else ''
    for p in sorted(glob.glob(ICI + '/../assets/bourg/*.glb')):
        nom = os.path.basename(p)[:-4]; P, U, I, R, C = lire(p); vit = []; h, l = R.shape
        for f in ('av', 'dr', 'ar', 'ga'):
            a0, Z, UU, VV = face(P, U, I, f); plein = Z > -1e8
            ui = (np.floor((UU % 1) * l).astype(int) % l); vi = (np.floor((VV % 1) * h).astype(int) % h)
            ver = plein & (R[vi, ui] < 110)
            ver &= np.abs(np.gradient(np.where(plein, Z, 0), axis=0)) < 0.02        # un mur, pas un toit
            lab, n = ndimage.label(ndimage.binary_dilation(ver, iterations=5))
            for k, s in enumerate(ndimage.find_objects(lab)):
                m = ver[s] & (lab[s] == k + 1); ys, xs = np.nonzero(m)
                if len(ys) < 0.12 * K * K: continue
                y0, y1, x0, x1 = s[0].start + ys.min(), s[0].start + ys.max() + 1, s[1].start + xs.min(), s[1].start + xs.max() + 1
                if (y1 - y0) < 0.35 * K or (x1 - x0) < 0.25 * K or len(ys) < 0.2 * (y1 - y0) * (x1 - x0): continue
                z = Z[y0:y1, x0:x1][m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]]; zz = float(np.percentile(z, 98))
                # la place dans la texture : affine (moindres carrés) ; gardée si elle colle
                yy, xx = np.nonzero(m); A = np.c_[xx + s[1].start + .5, yy + s[0].start + .5, np.ones(len(xx))]
                uv = []; ec = 0
                for G in (UU, VV):
                    b = G[yy + s[0].start, xx + s[1].start]; c = np.linalg.lstsq(A, b, rcond=None)[0]; ec = max(ec, np.abs(A @ c - b).max())
                    uv.append([float(c @ [x0, y0, 1]), float(c @ [x1, y0, 1]), float(c @ [x0, y1, 1])])
                vit.append([f] + [round(float(q), 3) for q in (a0 + x0 / K, y0 / K, a0 + x1 / K, y1 / K, zz)] + ([[round(q, 5) for q in g] for g in uv] if ec < 0.02 else []))
            if dos:
                im = C[vi, ui].copy(); im[~plein] = 40; im = Image.fromarray(im); from PIL import ImageDraw; D = ImageDraw.Draw(im)
                for v in vit:
                    if v[0] == f: D.rectangle([(v[1] - a0) * K, v[2] * K, (v[3] - a0) * K, v[4] * K], outline=(255, 0, 0) if len(v) > 6 else (255, 0, 255), width=3)
                im.transpose(Image.FLIP_TOP_BOTTOM).save(f'{dos}/bv_{nom}_{f}.png')
        # le faîtage : le plus haut point du toit au milieu, hors cheminée
        lum = float((((C / 255.0) ** 2.2) @ [0.21, 0.72, 0.07]).mean())
        out[nom] = {'lum': round(lum, 3), 'taille': [round(float(np.ptp(P[:, i])), 3) for i in range(3)], 'min': [round(float(P[:, i].min()), 3) for i in range(3)], 'vitres': vit}
        print(nom, out[nom]['taille'], len(vit), 'vitres', {f: sum(v[0] == f for v in vit) for f in ('av', 'dr', 'ar', 'ga')}, 'sans place', sum(len(v) < 7 for v in vit))
    json.dump(out, open(ICI + '/../data/bourg.json', 'w'), separators=(',', ':'))
main()
