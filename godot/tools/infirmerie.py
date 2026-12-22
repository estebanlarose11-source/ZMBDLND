#!/usr/bin/env python3
"""L'infirmerie du Bois des Pins était posée au milieu de la route qui monte au mini-golf : on la pousse de 9 m vers
l'ouest (murs, meubles, obstacles, points de fouille, carte) et on refait la route dessous.
À lancer une fois, après tools/relief.py (ne fait rien si c'est déjà fait). Usage : python3 tools/infirmerie.py"""
import json, os, struct
import numpy as np
from PIL import Image
ICI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DX, Y, BOITE = -9.0, 2.6, (-125.3, -106.4, -15.3, 1.3)
SOLS = ('quartier_herbe', 'quartier_sousbois', 'quartier_terre', 'quartier_asphalte', 'quartier_paves')
dans = lambda x, z: BOITE[0] < x < BOITE[1] and BOITE[2] < z < BOITE[3]

def morceau(f):
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); bi = b[20 + n + 8:]
    assert j['asset']['extras']['relief']
    NB = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
    def lit(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
        return np.frombuffer(bi, np.uint32 if a['componentType'] == 5125 else np.float32, a['count'] * NB[a['type']], v['byteOffset']).reshape(a['count'], -1).copy()
    out = bytearray(); vues = []; acc = []
    def ecrit(a, borne=False):
        ind = a.dtype == np.uint32
        vues.append({'buffer': 0, 'byteOffset': len(out), 'byteLength': a.nbytes, 'target': 34963 if ind else 34962}); out.extend(a.tobytes())
        e = {'bufferView': len(vues) - 1, 'componentType': 5125 if ind else 5126, 'count': len(a), 'type': 'SCALAR' if ind else 'VEC%d' % a.shape[1]}
        if borne: e['min'] = [float(x) for x in a.min(0)]; e['max'] = [float(x) for x in a.max(0)]
        acc.append(e); return len(acc) - 1
    bouge = 0; pose_route = pose_blanc = f.endswith('q_-2_-1.glb')
    for me in j['meshes']:
        for p in me['primitives']:
            m = j['materials'][p['material']]['name'][3:]; A = {k: lit(i) for k, i in p['attributes'].items()}; V = A['POSITION']; T = lit(p['indices']).reshape(-1, 3)
            if m not in SOLS:
                t = V[T]; ok = (t[..., 0].min(1) > BOITE[0]) & (t[..., 0].max(1) < BOITE[1]) & (t[..., 2].min(1) > BOITE[2]) & (t[..., 2].max(1) < BOITE[3])
                haut = t[..., 1].max(1) - Y > .2
                if m != 'batiments_plank_in': ok &= haut | (m not in ('batiments_blanc', 'rue_bordure', 'quartier_enseignes'))
                if ok.any():
                    bouge += int(ok.sum()); n0 = len(V); nv, inv = np.unique(T[ok], return_inverse=True)      # des sommets à part : rien d'autre ne suit
                    for k in A: A[k] = np.concatenate([A[k], A[k][nv]])
                    A['POSITION'][n0:, 0] += DX; T[ok] = (n0 + inv.reshape(-1, 3)).astype(np.uint32)
            def dalle(x0, x1, z0, z1, y):
                nonlocal T
                n0 = len(A['POSITION']); q = np.array([[x0, y, z0], [x1, y, z0], [x1, y, z1], [x0, y, z1]], np.float32)
                for k in A:
                    c = A[k].shape[1]; A[k] = np.concatenate([A[k], q if k == 'POSITION' else np.tile(np.array({'NORMAL': [0, 1, 0], 'TANGENT': [1, 0, 0, 1]}.get(k, [1] * c), np.float32), (4, 1))])
                T = np.concatenate([T, np.array([[n0, n0 + 2, n0 + 1], [n0, n0 + 3, n0 + 2]], np.uint32)])
            if m == 'quartier_asphalte' and pose_route: dalle(-125, -106, -15, 1, Y - .012); pose_route = False
            if m == 'batiments_blanc' and pose_blanc:
                for z in (-11.5, -5.5, .0): dalle(-111.07, -110.93, z, z + 3, Y + .012)
                pose_blanc = False
            p['attributes'] = {k: ecrit(v.astype(np.float32), k == 'POSITION') for k, v in A.items()}; p['indices'] = ecrit(np.ascontiguousarray(T.reshape(-1, 1)).astype(np.uint32))
    j['accessors'], j['bufferViews'], j['buffers'] = acc, vues, [{'byteLength': len(out)}]
    t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
    open(f, 'wb').write(struct.pack('<4sIIII', b'glTF', 2, 28 + len(t) + len(out), len(t), 0x4E4F534A) + t + struct.pack('<II', len(out), 0x004E4942) + out)
    print(os.path.basename(f), bouge, 'triangles déplacés')

def image(nom, k, route, herbe):
    im = Image.open(ICI + '/assets/' + nom); a = np.array(im); X = lambda x: int(round((x + 197) * k)); Z = lambda z: int(round((z + 85) * k))
    bloc = a[Z(-15):Z(1), X(-125):X(-107)].copy(); a[Z(-15):Z(1), X(-125):X(-107)] = herbe
    a[Z(-15):Z(1), X(-114):X(-108)] = route
    bloc_route = (bloc == np.array(route)).reshape(bloc.shape[0], bloc.shape[1], -1).all(2); bloc[bloc_route] = herbe
    a[Z(-15):Z(1), X(-134):X(-116)] = bloc; Image.fromarray(a, im.mode).save(ICI + '/assets/' + nom)

def main():
    p = ICI + '/data/quartiers.json'; q = json.load(open(p, encoding='utf-8'))
    s = next(s for s in q['sites'] if s[2] == 'Infirmerie')
    if s[0] != -116: return print('déjà fait')
    s[0] += DX
    for e in q['noms']:
        if e[0] == 'Infirmerie': e[1] += DX
    for e in q['spots']:
        if dans(e['x'], e['z']): e['x'] = round(e['x'] + DX, 3); e['avant_x'] = round(e['avant_x'] + DX, 3)
    for e in q['rects']:
        if dans(e[0], e[1]) and dans(e[2], e[3]): e[0] = round(e[0] + DX, 3); e[2] = round(e[2] + DX, 3)
    for e in q['poses']:
        if dans(e[1][9], e[1][11]): e[1][9] = round(e[1][9] + DX, 4)
    for m in q['multiples']: m[1] = [t for t in m[1] if not (-134.5 < t[9] < -107 and -15.5 < t[11] < 1.5)]
    q['arbres'] = [a for a in q['arbres'] if not (-136 < a[0] < -114 and -17 < a[1] < 3)]
    json.dump(q, open(p, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    for f in ('q_-2_-1', 'q_-2_0', 'q_-3_-1'): morceau(ICI + '/assets/quartiers/%s.glb' % f)
    a = np.array(Image.open(ICI + '/assets/quartiers_carte.png')); c = lambda x, z: a[int((z + 85) * 3), int((x + 197) * 3)].copy()
    image('quartiers_sol.png', 2, 3, 1); image('quartiers_carte.png', 3, c(-111, -40), c(-100, -8))
    f = np.array(Image.open(ICI + '/assets/quartiers_fondu.png')); k = f.shape[1] / 450.0; d = lambda x, z: f[int((z + 85) * k), int((x + 197) * k)].copy()
    print('fondu', f.shape, k, d(-111, -40), d(-100, -8)); image('quartiers_fondu.png', k, d(-111, -40), d(-100, -8))

if __name__ == '__main__': main()
