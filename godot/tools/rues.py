#!/usr/bin/env python3
"""R2 : le plan de la ville réaliste, tiré une fois pour toutes du modèle « Low Poly City v2 ».

    python3 godot/tools/rues.py      → godot/data/rues.json (+ godot/tools/rues.png pour vérifier)

On garde du modèle ce qui fait le jeu : le tracé des rues, les trottoirs, les emprises des maisons (donc la grille
ville.json, les collisions, les chemins des zombies et les positions des quêtes ne changent pas). Tout ce qui se voit
est refait dans le jeu par scripts/rues.gd :
- bordures de trottoir (le long des contours de la chaussée) ;
- maisons (un ou plusieurs rectangles par maison, hauteur de l'égout du toit et du faîte) ;
- clôtures et murets (segments), haies.
Mêmes transformations que tools/ville.py : 1 unité = 20 m, centre (29, 85), hauteurs basses tassées.
Dépendances : trimesh, numpy, scipy, scikit-image, Pillow.
"""
import json
import pathlib
import re

import numpy as np
import trimesh
from PIL import Image
from scipy import ndimage
from skimage import measure
from shapely.geometry import Polygon, box as sbox, LineString
from shapely.ops import unary_union

ROOT = pathlib.Path(__file__).resolve().parent.parent
S, OXC, OZC = 20.0, 29.0, 85.0
LOW, K = 0.06, 0.13
R = 4                                           # 4 pixels par mètre
X0, X1, Z0, Z1 = -110, 170, 17, 222             # la partie du modèle au nord du mur du complexe


def load():
    sc = trimesh.load(ROOT / 'assets' / 'ville' / 'ville.glb')
    m = sc.to_geometry()
    V = np.array(m.vertices, dtype=np.float64)
    y = V[:, 1]
    V[:, 1] = np.where(y < LOW, y * K, y - (LOW - LOW * K))
    V *= S
    V[:, 0] += OXC
    V[:, 2] += OZC
    uv = np.array(m.visual.uv)
    tex = np.array(m.visual.material.baseColorTexture.convert('RGB'))
    return V, np.array(m.faces), uv, tex


def raster(V, F, uv, tex):
    W, H = (X1 - X0) * R, (Z1 - Z0) * R
    top = np.full((H, W), -99.0)
    col = np.zeros((H, W, 3), np.uint8)
    th, tw = tex.shape[:2]
    for f in F:
        a, b, c = V[f]
        cu = uv[f].mean(0)
        cc = tex[int((1 - cu[1]) % 1 * th) % th, int(cu[0] % 1 * tw) % tw]
        xs, zs = (a[0], b[0], c[0]), (a[2], b[2], c[2])
        i0, i1 = max(0, int((min(xs) - X0) * R)), min(W - 1, int((max(xs) - X0) * R) + 1)
        j0, j1 = max(0, int((min(zs) - Z0) * R)), min(H - 1, int((max(zs) - Z0) * R) + 1)
        if i0 > i1 or j0 > j1:
            continue
        ii, jj = np.meshgrid(np.arange(i0, i1 + 1), np.arange(j0, j1 + 1))
        px, pz = X0 + (ii + 0.5) / R, Z0 + (jj + 0.5) / R
        d = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2])
        if abs(d) < 1e-9:
            continue
        l1 = ((b[2] - c[2]) * (px - c[0]) + (c[0] - b[0]) * (pz - c[2])) / d
        l2 = ((c[2] - a[2]) * (px - c[0]) + (a[0] - c[0]) * (pz - c[2])) / d
        l3 = 1 - l1 - l2
        ins = (l1 >= -1e-6) & (l2 >= -1e-6) & (l3 >= -1e-6)
        hy = l1 * a[1] + l2 * b[1] + l3 * c[1]
        up = ins & (hy > top[jj, ii])
        top[jj[up], ii[up]] = hy[up]
        col[jj[up], ii[up]] = cc
    return top, col


def classes(top, col):
    c = col.astype(np.int32)
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    grey = (np.abs(r - g) < 14) & (np.abs(g - b) < 18) & (r > 95) & (r < 150)
    road = grey & (top < 0.05) & (top > -1.0)
    green = (g > r + 6) & (g > b + 30)
    beige = (r > 170) & (r > b + 25) & (r < 225)
    walk = beige & (top > 0.08) & (top < 0.3)
    path = beige & (top <= 0.08) & (top > -1.0)
    grass = green & (top < 0.3)
    bld = top > 1.8
    low = (top > 0.3) & (top <= 1.8)
    return road, walk, path, grass, bld, low


def to_xz(i, j):
    return round(X0 + i / R, 2), round(Z0 + j / R, 2)


def kerbs(road):
    m = ndimage.binary_opening(road, iterations=2)
    m = ndimage.binary_closing(m, iterations=3)
    out = []
    for cnt in measure.find_contours(m.astype(float), 0.5):
        if len(cnt) < 40:
            continue
        poly = measure.approximate_polygon(cnt, tolerance=0.6)
        pts = [to_xz(p[1] + 0.5, p[0] + 0.5) for p in poly]
        out.append(pts)
    return out


def rects_of(mask):
    """Couvre un masque par des rectangles (le plus grand d'abord), jusqu'à 96 % de la surface."""
    m = mask.copy()
    total = m.sum()
    out = []
    while m.sum() > total * 0.04:
        # plus grand rectangle plein (histogramme par lignes)
        h = np.zeros(m.shape[1], int)
        best = (0, None)
        for j in range(m.shape[0]):
            h = np.where(m[j], h + 1, 0)
            st = []
            for i in range(m.shape[1] + 1):
                cur = h[i] if i < m.shape[1] else 0
                s0 = i
                while st and st[-1][1] >= cur:
                    s0, hh = st.pop()
                    area = hh * (i - s0)
                    if area > best[0]:
                        best = (area, (j - hh + 1, s0, j + 1, i))
                st.append((s0, cur))
        if best[1] is None or best[0] < 6 * R * R:
            break
        j0, i0, j1, i1 = best[1]
        out.append((i0, j0, i1, j1))
        m[j0:j1, i0:i1] = False
    return out


def houses(bld, top, col):
    lab, n = ndimage.label(ndimage.binary_opening(bld, iterations=1))
    out = []
    for k, sl in enumerate(ndimage.find_objects(lab), start=1):
        if sl is None:
            continue
        sub = lab[sl] == k
        if sub.sum() < 12 * R * R:
            continue
        hs = top[sl][sub]
        parts = []
        for (i0, j0, i1, j1) in rects_of(sub):
            th = top[sl][j0:j1, i0:i1]
            cc = col[sl][j0:j1, i0:i1].reshape(-1, 3).mean(0)
            x0, z0 = to_xz(sl[1].start + i0, sl[0].start + j0)
            x1, z1 = to_xz(sl[1].start + i1, sl[0].start + j1)
            parts.append({'r': [x0, z0, x1, z1], 'eave': round(float(np.percentile(th, 8)), 2),
                          'ridge': round(float(th.max()), 2), 'col': [int(v) for v in cc]})
        if parts:
            out.append({'h': round(float(hs.max()), 2), 'parts': parts})
    return out


def fences(low, col):
    lab, n = ndimage.label(low)
    out = []
    for k, sl in enumerate(ndimage.find_objects(lab), start=1):
        sub = lab[sl] == k
        if sub.sum() < 3 * R:
            continue
        cc = col[sl][sub].mean(0)
        hedge = cc[1] > cc[0] + 6 and cc[1] > cc[2] + 25
        for (i0, j0, i1, j1) in rects_of(sub):
            w, d = (i1 - i0) / R, (j1 - j0) / R
            if max(w, d) < 1.5:
                continue
            x0, z0 = to_xz(sl[1].start + i0, sl[0].start + j0)
            x1, z1 = to_xz(sl[1].start + i1, sl[0].start + j1)
            out.append({'r': [x0, z0, x1, z1], 'haie': bool(hedge)})
    return out


def axes(road):
    """Axes des rues (le quadrillage) : colonnes et lignes presque toutes en chaussée."""
    res = {}
    for name, ax in (('x', 0), ('z', 1)):
        f = road.mean(axis=ax)
        on = f > 0.55
        runs, i = [], 0
        while i < len(on):
            if on[i]:
                j = i
                while j < len(on) and on[j]:
                    j += 1
                a = (X0 if name == 'x' else Z0) + i / R
                b = (X0 if name == 'x' else Z0) + j / R
                if b - a > 4:
                    runs.append([round(a, 2), round(b, 2)])
                i = j
            else:
                i += 1
        res[name] = runs
    return res


H = 0.12                                         # hauteur des trottoirs et des parcelles au-dessus de la chaussée


def cutouts():
    """Les sols déjà posés à la hauteur de la chaussée : bâtiments de 14 bis, maison et camp de campagne.gd, trémie du métro."""
    rects = []
    src = (ROOT / 'scripts' / 'batiments.gd').read_text()
    for m in re.finditer(r'"rect": \[(-?\d+), (-?\d+), (-?\d+), (-?\d+)\]', src):
        rects.append([float(v) for v in m.groups()])
    src = (ROOT / 'scripts' / 'campagne.gd').read_text()
    for name in ('HOUSE', 'DEPOT'):
        m = re.search(r'const %s := \[(-?\d+), (-?\d+), (-?\d+), (-?\d+)\]' % name, src)
        rects.append([float(v) for v in m.groups()])
    rects.append([37.0, 125.0, 40.0, 128.0])                       # bouche de métro (souterrain.gd, _edicule)
    return rects


def rings(road):
    """Contours de la chaussée en anneaux fermés (coordonnées du monde), le plus grand d'abord."""
    m = ndimage.binary_opening(road, iterations=2)
    m = ndimage.binary_closing(m, iterations=3)
    m = np.pad(m, 1)
    out = []
    for cnt in measure.find_contours(m.astype(float), 0.5):
        if len(cnt) < 40:
            continue
        poly = measure.approximate_polygon(cnt, tolerance=0.2)
        out.append([(X0 + (p[1] - 1 + 0.5) / R, Z0 + (p[0] - 1 + 0.5) / R) for p in poly])
    out.sort(key=lambda r: -abs(Polygon(r).area))
    return out


def ground(road):
    rs = rings(road)
    outer = Polygon(rs[0])
    holes = [Polygon(r) for r in rs[1:] if outer.contains(Polygon(r).representative_point())]
    road_poly = outer.difference(unary_union(holes)) if holes else outer
    B = sbox(X0, Z0, X1, Z1)
    cut = unary_union([sbox(r[0], r[1], r[2], r[3]) for r in cutouts()])
    slab = B.difference(road_poly).difference(cut)
    return road_poly, slab, cut


def tri_top(poly, y):
    V, F = [], []
    polys = list(poly.geoms) if hasattr(poly, 'geoms') else [poly]
    for p in polys:
        if p.area < 0.05:
            continue
        v, f = trimesh.creation.triangulate_polygon(p, engine='earcut')
        o = len(V)
        V += [[x, y, z] for x, z in v]
        F += [[o + a, o + c, o + b] for a, b, c in f]            # face vers le haut (+y)
    return V, F


def walls(poly, y0, y1, V, F):
    """Petits murs verticaux sur tout le bord des dalles (bord de trottoir, trous des bâtiments et du métro)."""
    polys = list(poly.geoms) if hasattr(poly, 'geoms') else [poly]
    for p in polys:
        for ring in [p.exterior] + list(p.interiors):
            c = list(ring.coords)
            ccw = ring.is_ccw
            for (ax, az), (bx, bz) in zip(c[:-1], c[1:]):
                o = len(V)
                V += [[ax, y0, az], [bx, y0, bz], [bx, y1, bz], [ax, y1, az]]
                # la face regarde hors de la dalle
                if (ring is p.exterior) == ccw:
                    F += [[o, o + 1, o + 2], [o, o + 2, o + 3]]
                else:
                    F += [[o, o + 2, o + 1], [o, o + 3, o + 2]]


# profil de la bordure (n = vers le trottoir, depuis le bord de la chaussée ; y = hauteur) : pierre de 15 cm, chanfrein
KERB = [(-0.03, -0.01), (-0.03, H - 0.015), (0.0, H + 0.012), (0.14, H + 0.012), (0.16, H + 0.004)]


def kerbs3d(road_poly, cut):
    V, F, U = [], [], []
    polys = list(road_poly.geoms) if hasattr(road_poly, 'geoms') else [road_poly]
    edge = sbox(X0, Z0, X1, Z1).exterior
    for p in polys:
        for ring in [p.exterior] + list(p.interiors):
            c = list(ring.coords)[:-1]
            n_pts = len(c)
            # sens : la chaussée est à gauche quand on parcourt l'anneau extérieur dans le sens trigo
            sgn = 1.0 if ((ring is p.exterior) == ring.is_ccw) else -1.0
            # normales aux sommets (vers le trottoir)
            nrm = []
            for i in range(n_pts):
                a, b, d = np.array(c[i - 1]), np.array(c[i]), np.array(c[(i + 1) % n_pts])
                t = (d - b) / max(np.linalg.norm(d - b), 1e-6) + (b - a) / max(np.linalg.norm(b - a), 1e-6)
                t /= max(np.linalg.norm(t), 1e-6)
                nrm.append(np.array([t[1], -t[0]]) * sgn)
            u = 0.0
            for i in range(n_pts):
                a, b = np.array(c[i]), np.array(c[(i + 1) % n_pts])
                seg = LineString([tuple(a), tuple(b)])
                L = float(np.linalg.norm(b - a))
                if L < 1e-3 or seg.distance(edge) < 0.3 and seg.length < 50 and (abs(a[1] - Z0) < 0.6 or abs(b[1] - Z0) < 0.6 or abs(a[0] - X0) < 0.6 or abs(a[0] - X1) < 0.6 or abs(a[1] - Z1) < 0.6):
                    u += L
                    continue
                if cut.contains(seg.interpolate(0.5, normalized=True)):
                    u += L
                    continue
                na, nb = nrm[i], nrm[(i + 1) % n_pts]
                o = len(V)
                for k, (n, y) in enumerate(KERB):
                    V += [[a[0] + na[0] * n, y, a[1] + na[1] * n], [b[0] + nb[0] * n, y, b[1] + nb[1] * n]]
                    U += [[u, k / (len(KERB) - 1) * 0.35], [u + L, k / (len(KERB) - 1) * 0.35]]
                for k in range(len(KERB) - 1):
                    q = o + 2 * k
                    F += [[q, q + 1, q + 3], [q, q + 3, q + 2]] if sgn > 0 else [[q, q + 3, q + 1], [q, q + 2, q + 3]]
                u += L
    return V, F, U


def export_glb(road_poly, slab, cut, cat, road):
    out = ROOT / 'assets' / 'rues'
    out.mkdir(parents=True, exist_ok=True)
    V, F = tri_top(slab, H)
    walls(slab, 0.0, H, V, F)
    sc = trimesh.Scene()
    m = trimesh.Trimesh(np.array(V), np.array(F), process=False)
    m.fix_normals() if False else None
    uv = np.array(V)[:, [0, 2]]
    m.visual = trimesh.visual.TextureVisuals(uv=uv)
    sc.add_geometry(m, node_name='trottoirs', geom_name='trottoirs')
    kv, kf, ku = kerbs3d(road_poly, cut)
    k = trimesh.Trimesh(np.array(kv), np.array(kf), process=False)
    k.visual = trimesh.visual.TextureVisuals(uv=np.array(ku))
    sc.add_geometry(k, node_name='bordures', geom_name='bordures')
    sc.export(out / 'sol.glb')
    # carte du sol pour les shaders et pour la hauteur du sol (scripts/rues.gd) :
    # R = pelouse, G = allée / cour (béton), B = distance au bord de la chaussée (décimètres, 0 = chaussée ou trou),
    dist = ndimage.distance_transform_edt(~road) / R
    lawn = np.isin(cat, (3, 4)).astype(np.float32)
    drive = np.isin(cat, (2, 5, 6)).astype(np.float32)
    lawn = ndimage.gaussian_filter(lawn, 1.2)
    drive = ndimage.gaussian_filter(drive, 1.2)
    jj, ii = np.mgrid[0:cat.shape[0], 0:cat.shape[1]]
    xs, zs = X0 + (ii + 0.5) / R, Z0 + (jj + 0.5) / R
    hole = np.zeros(cat.shape, bool)
    for r in cutouts():
        hole |= (xs > r[0]) & (xs < r[2]) & (zs > r[1]) & (zs < r[3])
    b = np.clip(np.round(dist * 10), 0, 255)
    b[road | hole] = 0
    # A = distance au trottoir depuis la chaussée (décimètres) : caniveaux, feuilles amassées le long des bordures
    a = np.clip(np.round(ndimage.distance_transform_edt(road) / R * 10), 0, 255)
    a[~road] = 0
    img = np.stack([np.round(lawn * 255), np.round(drive * 255), b, a], -1).astype(np.uint8)
    Image.fromarray(img, 'RGBA').save(out / 'sol.png')
    print('sol.glb : %d triangles de trottoirs, %d de bordures' % (len(F), len(kf)))


def plan_houses(maisons, axes_):
    """Chaque maison du modèle réduite à un corps principal et une ou deux annexes (murs à 35 cm sous le bord du toit),
    avec le côté de la rue, le nombre d'étages et un style tiré au hasard (graine fixe)."""
    cut = [sbox(r[0] - 1.0, r[1] - 1.0, r[2] + 1.0, r[3] + 1.0) for r in cutouts()]
    xs = [(a + b) / 2 for a, b in axes_['x']]
    zs = [(a + b) / 2 for a, b in axes_['z']]
    rnd = np.random.default_rng(2026)
    out = []
    area = lambda r: (r[2] - r[0]) * (r[3] - r[1])
    for h in maisons:
        parts = sorted(h['parts'], key=lambda p: -area(p['r']))
        main = parts[0]
        if area(main['r']) < 24:
            continue
        mb = sbox(*main['r'])
        if any(mb.intersects(c) for c in cut):
            continue
        keep = [main]
        for p in parts[1:]:
            r = p['r']
            if area(r) < 0.14 * area(main['r']) or min(r[2] - r[0], r[3] - r[1]) < 2.6 or len(keep) >= 3:
                continue
            pb = sbox(*r)
            if any(pb.intersection(sbox(*k['r'])).area > 0.3 * pb.area for k in keep):
                continue
            if any(pb.intersects(c) for c in cut):
                continue
            keep.append(p)
        boxes = []
        for i, p in enumerate(keep):
            x0, z0, x1, z1 = p['r']
            ins = [0.35, 0.35, 0.35, 0.35]
            # l'annexe touche le corps principal : pas de retrait de ce côté (elle s'y colle)
            if i > 0:
                m0, n0, m1, n1 = keep[0]['r']
                if abs(x0 - m1) < 0.8: ins[0] = -0.35
                if abs(x1 - m0) < 0.8: ins[2] = -0.35
                if abs(z0 - n1) < 0.8: ins[1] = -0.35
                if abs(z1 - n0) < 0.8: ins[3] = -0.35
            boxes.append([round(x0 + ins[0], 2), round(z0 + ins[1], 2), round(x1 - ins[2], 2), round(z1 - ins[3], 2)])
        x0, z0, x1, z1 = boxes[0]
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        # le côté de la rue la plus proche : 0 = nord (-z), 1 = est (+x), 2 = sud (+z), 3 = ouest (-x)
        best = (1e9, 2)
        for ax in xs:
            d = abs(cx - ax)
            if d < best[0]: best = (d, 1 if ax > cx else 3)
        for az in zs:
            d = abs(cz - az)
            if d < best[0]: best = (d, 2 if az > cz else 0)
        style = int(rnd.integers(0, 6))
        out.append({'b': boxes, 'et': 2 if main['ridge'] >= 6.0 else 1, 'rue': best[1], 'style': style,
                    'toit': 'ardoise' if rnd.random() < 0.35 else 'tuiles', 'graine': int(rnd.integers(0, 1 << 30))})
    return out


def main():
    V, F, uv, tex = load()
    top, col = raster(V, F, uv, tex)
    road, walk, path, grass, bld, low = classes(top, col)
    data = {'box': [X0, Z0, X1, Z1], 'res': R, 'axes': axes(road), 'bordures': kerbs(road),
            'maisons': houses(bld, top, col), 'clotures': fences(low, col)}
    data['plan'] = plan_houses(data['maisons'], data['axes'])
    (ROOT / 'data' / 'rues.json').write_text(json.dumps(data, separators=(',', ':')))
    # carte du sol (pour le shader) : 0 rien, 1 chaussée, 2 trottoir, 3 allée, 4 pelouse, 5 maison, 6 muret
    cat = np.zeros(top.shape, np.uint8)
    for v, m in ((4, grass), (3, path), (2, walk), (1, road), (6, low), (5, bld)):
        cat[m] = v
    Image.fromarray(cat * 40).save(ROOT / 'tools' / 'rues.png')
    road_poly, slab, cut = ground(road)
    export_glb(road_poly, slab, cut, cat, road)
    print('rues.json : %d bordures, %d maisons (%d rectangles) → %d à bâtir, %d clôtures ; axes %s' % (
        len(data['bordures']), len(data['maisons']), sum(len(h['parts']) for h in data['maisons']), len(data['plan']),
        len(data['clotures']), data['axes']))


if __name__ == '__main__':
    main()
