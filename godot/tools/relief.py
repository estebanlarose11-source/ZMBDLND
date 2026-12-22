#!/usr/bin/env python3
"""Monte les morceaux du Bois des Pins (assets/quartiers/*.glb) sur la colline de scripts/relief.gd (même formule).

Les triangles des deux pentes sont coupés tous les 1,2 m (le sol d'origine n'a que de grands triangles), puis chaque
sommet monte de h(x, z) et sa normale suit la pente. Au-delà des murs du quartier (forêt autour), la colline
redescend doucement. Un morceau déjà monté est reconnu (asset.extras.relief) et laissé tel quel.
À relancer après tools/quartiers.py. Usage : python3 tools/relief.py"""
import glob, json, os, struct, sys
import numpy as np

ICI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
XE, P1, P2, C = -76.0, (16.5, 1.5, 2.6), (-14.5, -33.0, 4.6), .24

def rampe(t):
    t = np.clip(t, 0, 1)
    return np.where(t < C, t * t / (2 * C * (1 - C)), np.where(t > 1 - C, 1 - (1 - t) ** 2 / (2 * C * (1 - C)), (t - C / 2) / (1 - C)))

def h(x, z):
    y = P1[2] * rampe((P1[0] - z) / (P1[0] - P1[1])) + P2[2] * rampe((P2[0] - z) / (P2[0] - P2[1]))
    return np.where(x > XE + .6, 0, y)                      # le mur est (x = -76, épais de 0,6 m) monte aussi

COUPES = np.concatenate([np.arange(P1[1], P1[0] + .01, 1.25), np.arange(P2[1], P2[0] + .01, 1.2333)])

def coupe(V, T):
    """V : sommets (n, k colonnes, position d'abord) ; T : triangles. Coupe aux plans z = COUPES."""
    for zc in COUPES:
        z = V[:, 2][T]; bas = z.min(1) < zc - 1e-4; haut = z.max(1) > zc + 1e-4
        m = bas & haut
        if not m.any(): continue
        garde = [T[~m]]; ajout = []; n = len(V); vus = {}
        for t in T[m]:
            s = np.sign(np.where(abs(V[t, 2] - zc) < 1e-4, 0, V[t, 2] - zc))
            poly = {1: [], -1: []}
            for i in range(3):
                a, b = int(t[i]), int(t[(i + 1) % 3]); sa, sb = s[i], s[(i + 1) % 3]
                if sa >= 0: poly[1].append(a)
                if sa <= 0: poly[-1].append(a)
                if sa * sb < 0:
                    c = (min(a, b), max(a, b))
                    if c not in vus:
                        k = (zc - V[c[0], 2]) / (V[c[1], 2] - V[c[0], 2]); vus[c] = n + len(ajout); ajout.append(V[c[0]] + (V[c[1]] - V[c[0]]) * k)
                    poly[1].append(vus[c]); poly[-1].append(vus[c])
            for q in poly.values():
                for i in range(1, len(q) - 1): garde.append(np.array([[q[0], q[i], q[i + 1]]]))
        T = np.concatenate(garde); V = np.concatenate([V, np.array(ajout)]) if ajout else V
    return V, T

TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NB = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

def main():
    for f in sorted(glob.glob(ICI + '/assets/quartiers/q_*.glb')):
        b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); bin_ = b[20 + n + 8:]
        if j['asset'].get('extras', {}).get('relief'): continue
        def lit(i):
            a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = TYPES[a['componentType']]; k = NB[a['type']]
            pas = v.get('byteStride', 0) or k * t().itemsize; o = v.get('byteOffset', 0) + a.get('byteOffset', 0)
            r = np.ndarray((a['count'], k), t, bin_, o, (pas, t().itemsize)).copy()
            if a.get('normalized') and t is not np.float32: r = r.astype(np.float64) / np.iinfo(t).max
            return r
        touche = False; sortie = bytearray(); vues = []; acc = []
        def ecrit(a, genre, borne=False):
            while len(sortie) % 4: sortie.append(0)
            vues.append({'buffer': 0, 'byteOffset': len(sortie), 'byteLength': a.nbytes, 'target': 34963 if genre == 'SCALAR' else 34962}); sortie.extend(a.tobytes())
            e = {'bufferView': len(vues) - 1, 'componentType': 5125 if a.dtype == np.uint32 else 5126, 'count': len(a), 'type': genre}
            if borne: e['min'] = [float(x) for x in a.min(0)]; e['max'] = [float(x) for x in a.max(0)]
            acc.append(e); return len(acc) - 1
        for nd in j['nodes']:
            assert not any(k in nd for k in ('translation', 'rotation', 'scale', 'matrix')), (f, 'noeud déplacé')
        for me in j['meshes']:
            for p in me['primitives']:
                noms = list(p['attributes']); noms.sort(key=lambda x: x != 'POSITION')
                cols = [lit(p['attributes'][k]).astype(np.float64) for k in noms]; larg = [c.shape[1] for c in cols]
                V = np.concatenate(cols, 1); T = lit(p['indices']).reshape(-1, 3).astype(np.int64)
                zone = (V[:, 0].min() < XE + .6) and V[:, 2].min() < P1[0]
                if zone:
                    touche = True
                    loin = V[:, 0][T].min(1) > XE + .6
                    V, T2 = coupe(V, T[~loin]); T = np.concatenate([T[loin], T2])
                    x, z = V[:, 0], V[:, 2]; y0 = h(x, z)
                    V[:, 1] += y0
                    g = (h(x, z + .3) - h(x, z - .3)) / .6; o = larg[0]
                    for k, l in zip(noms[1:], larg[1:]):
                        if k == 'NORMAL':
                            V[:, o + 2] -= g * V[:, o + 1]; V[:, o:o + 3] /= np.maximum(np.linalg.norm(V[:, o:o + 3], axis=1), 1e-9)[:, None]
                        if k == 'TANGENT':
                            V[:, o + 1] += g * V[:, o + 2]; V[:, o:o + 3] /= np.maximum(np.linalg.norm(V[:, o:o + 3], axis=1), 1e-9)[:, None]
                        o += l
                o = 0
                for k, l in zip(noms, larg): p['attributes'][k] = ecrit(np.ascontiguousarray(V[:, o:o + l]).astype(np.float32), 'VEC%d' % l, k == 'POSITION'); o += l
                p['indices'] = ecrit(np.ascontiguousarray(T.reshape(-1, 1)).astype(np.uint32), 'SCALAR')
        if not touche: continue
        assert 'images' not in j, f
        j['accessors'], j['bufferViews'] = acc, vues
        while len(sortie) % 4: sortie.append(0)
        j['buffers'] = [{'byteLength': len(sortie)}]; j['asset'].setdefault('extras', {})['relief'] = 1
        t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
        open(f, 'wb').write(struct.pack('<4sIIII', b'glTF', 2, 28 + len(t) + len(sortie), len(t), 0x4E4F534A) + t + struct.pack('<II', len(sortie), 0x004E4942) + sortie)
        print(os.path.basename(f), len(b) // 1024, '→', os.path.getsize(f) // 1024, 'Ko')

if __name__ == '__main__': main()
