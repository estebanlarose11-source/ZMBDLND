#!/usr/bin/env python3
"""Les quartiers autour du bourg → godot/assets/quartiers et godot/data/quartiers.json.

    python3 godot/tools/quartiers.py        (Python 3, numpy, Pillow ; refait tout)

Source : le plan (Extension/construire.py : positions, portes, points de fouille, golf) et les bâtiments construits par
unreal/Outils/construire_quartiers.py (Import/Carte : morceaux de 64 m, meubles et voitures, herbes). Ici : les morceaux
sont recopiés, les matières traduites, les obstacles (murs de 24 cm, meubles, voitures, arbres) écrits en rectangles.
"""
import json, os, shutil, struct, sys, math
import numpy as np
from PIL import Image
ICI = os.path.dirname(os.path.abspath(__file__)); GD = os.path.dirname(ICI); R = os.path.dirname(GD)
sys.path[:0] = [os.path.join(R, 'Extension'), os.path.join(R, 'unreal', 'Outils')]
import construire as plan  # noqa: E402
CARTE = os.path.join(R, 'unreal/Import/Carte'); TEX = os.path.join(R, 'unreal/Import/Textures')
OUT = os.path.join(GD, 'assets/quartiers'); shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT + '/tex')
A = json.load(open(R + '/unreal/ZMBLAND/Content/Data/apparence_ue.json')); L = json.load(open(CARTE + '/layout_ue.json'))
plan.plan()

def glb(f):
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]
def boite(f):
    """Boîte englobante d'un GLB (nœuds compris)."""
    d, _ = glb(f); lo, hi = np.full(3, 1e9), np.full(3, -1e9)
    def mat(n):
        if 'matrix' in n: return np.array(n['matrix'], float).reshape(4, 4).T
        M = np.eye(4); x, y, z, w = n.get('rotation', (0, 0, 0, 1)); s = n.get('scale', (1, 1, 1))
        M[:3, :3] = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]) * s
        M[:3, 3] = n.get('translation', (0, 0, 0)); return M
    def va(i, M):
        nonlocal lo, hi
        n = d['nodes'][i]; M = M @ mat(n)
        if 'mesh' in n:
            for p in d['meshes'][n['mesh']]['primitives']:
                a = d['accessors'][p['attributes']['POSITION']]
                for c in range(8):
                    q = M @ np.array([(a['max'] if c >> k & 1 else a['min'])[k] for k in range(3)] + [1.0])
                    lo, hi = np.minimum(lo, q[:3]), np.maximum(hi, q[:3])
        for k in n.get('children', ()): va(k, M)
    for r in d['scenes'][d.get('scene', 0)]['nodes']: va(r, np.eye(4))
    return lo, hi

J = {'version': 1, 'morceaux': [], 'poses': [], 'multiples': [], 'lumieres': [], 'rects': [], 'spots': [], 'sites': [], 'noms': [], 'zones': [], 'routes': plan.routes, 'arbres': []}
mats = set()
for m in L['morceaux']:
    if m['groupe'] != 'Quartiers': continue
    n = os.path.basename(m['fichier']).replace('quartiers_', 'q_'); shutil.copy(f"{CARTE}/{m['fichier']}", f'{OUT}/{n}')
    mats |= set(m['matieres']); J['morceaux'].append(n[:-4])
for m in L['multiples']:
    if m['groupe'] != 'Quartiers': continue
    n = os.path.basename(m['fichier']); shutil.copy(f"{CARTE}/{m['fichier']}", f'{OUT}/{n}'); d, _ = glb(f'{OUT}/{n}')
    mats |= {x['name'][3:] for x in d['materials']}; J['multiples'].append([n[:-4], [[round(v, 3) for v in p[:12]] for p in m['poses']]])
# --- matières
def tex(t, sorte):
    if t.startswith('v4:'):                                          # pack GraphicsV3 (2K)
        n = f'{t[3:]}_{sorte}.jpg'
        if not os.path.exists(f'{OUT}/tex/{n}'):
            d = f'{R}/GraphicsV3/ZMBLAND/textures/{t[3:]}/'; c = d + {'diff': 'Diffuse', 'nor': 'nor_gl', 'arm': 'arm'}[sorte] + '.jpg'
            if os.path.exists(c): im = Image.open(c).convert('RGB')
            elif sorte == 'nor' and os.path.exists(d + 'nor_dx.jpg'):
                q = np.array(Image.open(d + 'nor_dx.jpg').convert('RGB')); q[..., 1] = 255 - q[..., 1]; im = Image.fromarray(q)
            else: return None
            im.save(f'{OUT}/tex/{n}', quality=88)
        return 'res://assets/quartiers/tex/' + n
    if os.path.exists(f'{GD}/assets/{t}'): return 'res://assets/' + t
    n = t.replace('/', '_'); im = Image.open(f'{TEX}/{t}')
    if max(im.size) > 2048: im = im.resize((2048, 2048), Image.LANCZOS)
    if sorte == 'nor':                                               # DirectX → OpenGL
        a = np.array(im.convert('RGB')); a[..., 1] = 255 - a[..., 1]; im = Image.fromarray(a)
    im.save(f'{OUT}/tex/{n}', quality=92) if n.endswith('jpg') else im.save(f'{OUT}/tex/{n}')
    return 'res://assets/quartiers/tex/' + n
J['matieres'] = {}
for m in sorted(mats):
    a = A[m]; e = {'teinte': a.get('teinte', [1, 1, 1]), 'rug': a.get('rug', 1), 'metal': a.get('metal', 0)}
    for k, s in (('bc', 'diff'), ('n', 'nor'), ('orm', 'arm')):
        if k in a and (q := tex(a[k], s)): e[k] = q
    for k in ('ech', 'double', 'sommets', 'emission', 'normale_fixe'):
        if a.get(k): e[k] = a[k]
    if a.get('maitre') == 'masque': e['masque'] = 1
    J['matieres'][m] = e
# --- meubles, voitures ; obstacles
manque = set(); boites = {}
PASSE = ('papier', 'pile_papiers', 'wall_clock', 'sconce', 'camera', 'trashbag', 'binder', 'affiche', 'cable')
def rect(x0, z0, x1, z1, h, y0=0.0, m=0): J['rects'].append([round(v, 3) for v in (x0, z0, x1, z1, h)] + ([m] if m else []))
def tourne(cx, cz, ux, uz, hx, hz, h, m=0):
    """Rectangle tourné : découpé en petits carrés droits s'il est de biais."""
    if min(abs(ux), abs(uz)) < .12:
        if abs(uz) > abs(ux): hx, hz = hz, hx
        rect(cx - hx, cz - hz, cx + hx, cz + hz, h, m=m); return
    n = max(1, round(max(hx, hz) / max(min(hx, hz), .35))); a = hx >= hz
    for i in range(n):
        t = (2 * i + 1) / n - 1; px, pz = (t * hx, 0) if a else (0, t * hz); r = min(hx, hz) * .88 if n > 1 else max(hx, hz) * .85
        x, z = cx + px * ux - pz * uz, cz + px * uz + pz * ux; rect(x - r, z - r, x + r, z + r, h, m=m)
for p in L['poses']:
    if p['groupe'] != 'Quartiers': continue
    i, t = p['id'], p['t']; J['poses'].append([i, [round(v, 4) for v in t]])
    if i not in boites:
        f = f"{CARTE}/modeles/{i.replace('/', '__')}.glb"; boites[i] = boite(f) if os.path.exists(f) else None
        if boites[i] is None: manque.add(i)
    if boites[i] is None or any(k in i for k in PASSE): continue
    lo, hi = boites[i]; B = np.array(t[:9]).reshape(3, 3).T; o = np.array(t[9:])
    c = B @ ((lo + hi) / 2) + o; e = np.linalg.norm(B, axis=0); hx, hy, hz = (hi - lo) / 2 * e
    bas, top = c[1] - hy, c[1] + hy
    if bas > 1.5 or top < .32 or max(hx, hz) < .1: continue          # au mur, ou trop bas pour gêner
    v = i.startswith('ville/'); s = .9 if v else 1.0; u = B[:, 0] / e[0]
    if 'lamp' in i: hx = hz = .12
    tourne(c[0], c[2], u[0], u[2], hx * s, hz * s, float(top), 1 if v or 'metal' in i or 'barrel' in i.lower() else 0)
MAT = {'acier': 1, 'kaki': 1, 'bois': 2, 'sapin': 2}
for m, x, z, y, w, d, h, col, inte in plan.pieces:
    if m == 'sapin': J['arbres'].append([x, z, h]); rect(x - .28, z - .28, x + .28, z + .28, 2.4, m=2); continue
    if not col or m == 'terrain' or m == 'toit': continue
    if y - h / 2 > 1.9 or h < .3: continue
    rect(x - w / 2, z - d / 2, x + w / 2, z + d / 2, y + h / 2, m=MAT.get(m, 0))
for l in L['lumieres']:
    if l['groupe'] == 'Quartiers': J['lumieres'].append([l['t'][9:12], l['couleur'], l['energie'], l['portee']])
for b in plan.butin: J['spots'].append(b)
J['sites'] = [list(s) for s in plan.sites]; J['zones'] = [list(z) for z in plan.zones]
J['noms'] = [list(n) for n in plan.noms]; J['lieux'] = [list(l) for l in plan.lieux]
print('manquants', manque); print({k: len(v) for k, v in J.items() if hasattr(v, '__len__')})
json.dump(J, open(GD + '/data/quartiers.json', 'w'), ensure_ascii=False, separators=(',', ':'))

# --- la carte du sol (2 cases par mètre) : hauteur sous les pieds et dessin de la mini-carte
import construire_quartiers as cq  # noqa: E402
M = cq.carte_des_sols(); Image.fromarray(M).save(GD + '/assets/quartiers_sol.png')
# la même, floutée, pour fondre les sols entre eux (shaders/sol_quartier.gdshader) : R herbe, V sous-bois, B terre, reste bitume ;
# sous les maisons et les trottoirs, le sol le plus proche (l'herbe reste de l'herbe jusqu'à la bordure)
from scipy import ndimage as nd  # noqa: E402
K = np.select([M == 1, M == 2, M == 6, (M == 3) | (M == 5)], [1, 2, 3, 4], 0)
K = K[tuple(nd.distance_transform_edt(K == 0, return_distances=False, return_indices=True))]
W = np.stack([nd.gaussian_filter((K == k).astype(float), 1.3) for k in (1, 2, 3, 4)], -1); W /= W.sum(-1, keepdims=True)
Image.fromarray((W[..., :3] * 255).round().astype(np.uint8)).save(GD + '/assets/quartiers_fondu.png')

# --- le sol du bourg s'arrête où commencent les quartiers : sol.glb recoupé au rectangle du bourg, avec ses tangentes
BOURG = (-76.0, 17.0, 132.0, 192.0)
def couper(V, U, I):
    """Triangles recoupés au rectangle (Sutherland-Hodgman), sommets regroupés."""
    P, T, I2, vu = [], [], [], {}
    def s(p):
        k = tuple(np.round(p, 4))
        if k not in vu: vu[k] = len(P); P.append(p[:3]); T.append(p[3:])
        return vu[k]
    for t in I.reshape(-1, 3):
        q = [np.r_[V[i], U[i]] for i in t]
        for ax, b, sg in ((0, BOURG[0], 1), (0, BOURG[2], -1), (2, BOURG[1], 1), (2, BOURG[3], -1)):
            r = []
            for a, c in zip(q, q[1:] + q[:1]):
                da, dc = sg * (a[ax] - b), sg * (c[ax] - b)
                if da >= 0: r.append(a)
                if (da >= 0) != (dc >= 0): r.append(a + (c - a) * da / (da - dc))
            q = r
            if not q: break
        for k in range(1, len(q) - 1):
            a, b, c = s(q[0]), s(q[k]), s(q[k + 1])
            if len({a, b, c}) == 3: I2 += [a, b, c]
    return np.array(P, np.float32), np.array(T, np.float32), np.array(I2, np.uint32)
f = GD + '/assets/rues/sol.glb'; j, b = None, open(f, 'rb').read()
n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); bn = b[28 + n:]
if not j['asset'].get('extras', {}).get('recoupe'):
    def va(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; d = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a['componentType']]
        c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(bn, d, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
    blob, acc, vues, meshes = b'', [], [], []
    def pose(a, typ, cible):
        global blob
        vues.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': a.nbytes, 'target': cible}); blob += a.tobytes() + b'\0' * (-a.nbytes % 4)
        d = {'bufferView': len(vues) - 1, 'componentType': 5125 if typ == 'SCALAR' else 5126, 'count': len(a), 'type': typ}
        if typ == 'VEC3': d['min'], d['max'] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d); return len(acc) - 1
    for m in j['meshes']:
        p = m['primitives'][0]; V, U, I = couper(va(p['attributes']['POSITION']).astype(float), va(p['attributes']['TEXCOORD_0']).astype(float), va(p['indices']).ravel())
        N = np.zeros_like(V); Tg = np.zeros_like(V); t = I.reshape(-1, 3)
        e1, e2 = V[t[:, 1]] - V[t[:, 0]], V[t[:, 2]] - V[t[:, 0]]; u1, u2 = U[t[:, 1]] - U[t[:, 0]], U[t[:, 2]] - U[t[:, 0]]
        fn = np.cross(e1, e2); r = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]; r = np.where(abs(r) < 1e-9, 1, r)
        ft = (e1 * u2[:, 1:] - e2 * u1[:, 1:]) / r[:, None]
        for k in range(3): np.add.at(N, t[:, k], fn); np.add.at(Tg, t[:, k], ft)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        if m['name'] == 'trottoirs': N[:] = (0, 1, 0); Tg[:] = (1, 0, 0)
        Tg -= N * (N * Tg).sum(1, keepdims=True); l = np.linalg.norm(Tg, axis=1, keepdims=True); Tg = np.where(l < 1e-6, [1, 0, 0], Tg / np.maximum(l, 1e-6))
        T4 = np.c_[Tg, np.ones(len(Tg))].astype(np.float32)
        meshes.append({'name': m['name'], 'primitives': [{'attributes': {'POSITION': pose(V, 'VEC3', 34962), 'NORMAL': pose(N, 'VEC3', 34962),
            'TANGENT': pose(T4, 'VEC4', 34962), 'TEXCOORD_0': pose(U, 'VEC2', 34962)}, 'indices': pose(I, 'SCALAR', 34963), 'mode': 4, 'material': 0}]})
        print('sol', m['name'], len(V), 'sommets')
    j['asset'].setdefault('extras', {})['recoupe'] = 1
    for k in ('images', 'textures', 'samplers'): j.pop(k, None)
    j['materials'] = [{'name': 'sol'}]                      # les matières sont posées par rues.gd
    j.update(meshes=meshes, accessors=acc, bufferViews=vues, buffers=[{'byteLength': len(blob)}])
    t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
    open(f, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(blob)) + struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(blob), b'BIN\0') + blob)

# --- le fond de la mini-carte (3 points par mètre) : rues, trottoirs, pelouses, et les bâtiments des quartiers
K = 3; Z0X, Z0Z, W, HH = -197, -85, 450, 400
COUL = {0: (58, 60, 64), 1: (44, 52, 44), 2: (34, 44, 36), 3: (122, 124, 126), 4: (82, 84, 86), 5: (68, 68, 66), 6: (74, 66, 56)}
c = np.zeros((HH * K, W * K, 4), np.uint8); lut = np.array([COUL[k] for k in range(7)], np.uint8)
zz, xx = np.mgrid[0:HH * K, 0:W * K]; mx, mz = (xx + .5) / K + Z0X, (zz + .5) / K + Z0Z
c[..., :3] = lut[M[((mz - Z0Z) * 2).astype(int), ((mx - Z0X) * 2).astype(int)]]; c[..., 3] = 245
b = (mx >= BOURG[0]) & (mx < BOURG[2]) & (mz < BOURG[3]); c[b] = 0
S4 = np.array(Image.open(GD + '/assets/rues/sol.png').convert('RGBA')); b &= mz >= 17
p = S4[((mz[b] - 17) * 4).astype(int).clip(0, 819), ((mx[b] + 110) * 4).astype(int).clip(0, 1119)]
t = np.where(p[:, 3] > 0, 3, np.where(p[:, 2] == 0, 5, np.where(p[:, 2] < 28, 4, np.where(p[:, 0] > 60, 1, 5))))
q = np.zeros((len(p), 4), np.uint8); q[:, :3] = lut[t]; q[:, 3] = 245; c[b] = q
for r in J['rects']:
    x0, z0, x1, z1 = [int(round(v)) for v in ((r[0] - Z0X) * K, (r[1] - Z0Z) * K, (r[2] - Z0X) * K, (r[3] - Z0Z) * K)]
    haut = r[4] >= 1.7; c[max(z0, 0):max(z1, z0 + 1), max(x0, 0):max(x1, x0 + 1)] = (196, 188, 168, 255) if haut and max(r[2] - r[0], r[3] - r[1]) > 1 else (104, 100, 92, 255)
Image.fromarray(c).save(GD + '/assets/quartiers_carte.png')
