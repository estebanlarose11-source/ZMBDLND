#!/usr/bin/env python3
"""Le décor de ZMBLAND : sapins, ferme en pierre, grange, remise, puits, cimetière, clôture, sacs de sable.

    python3 art/env.py [trees|buildings|props]   → assets/models/*.glb

Les bâtiments n'emportent pas d'images : leurs matériaux portent un nom (stone, plaster, planks, slate, beam, dark)
et le jeu y met les textures photo (coordonnées UV en mètres).
"""
import sys, math, random, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy, bmesh, mathutils
import numpy as np
from kit import *

V = mathutils.Vector
NAMED = {}


def named(name, col=(0.5, 0.5, 0.5)):
    if name not in NAMED:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*col, 1)
        NAMED[name] = m
    return NAMED[name]


def world_uv(ob, tile=1.0):
    """UV en mètres, projection sur l'axe dominant de chaque face (coordonnées monde)."""
    me = ob.data
    if not me.uv_layers:
        me.uv_layers.new(name='uv')
    uv = me.uv_layers.active.data
    mw = ob.matrix_world
    nm = mw.to_3x3().inverted().transposed()
    for p in me.polygons:
        n = (nm @ p.normal).normalized()
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            co = mw @ me.vertices[me.loops[li].vertex_index].co
            if ax == 2:
                u, v = co.x, co.y
            elif ax == 0:
                u, v = co.y * (1 if n.x > 0 else -1), co.z
            else:
                u, v = co.x * (-1 if n.y > 0 else 1), co.z
            uv[li].uv = (u / tile, v / tile)


def B(name, sx, sy, sz, x, y, z, mat, rot=(0, 0, 0), bev=0.0):
    ob = box(name, sx, sy, sz, x, y, z, named(mat), bev=bev, rot=rot)
    return ob


def prism(name, w, d, h, x, y, z, mat):
    """pignon triangulaire : base w (x) × épaisseur d (y), hauteur h, posé en z."""
    bm = bmesh.new()
    pts = [(-w / 2, 0), (w / 2, 0), (0, h)]
    vs = [bm.verts.new((x + px, y - d / 2, z + pz)) for px, pz in pts] + [bm.verts.new((x + px, y + d / 2, z + pz)) for px, pz in pts]
    for f in ((0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_from_bm(name, bm, named(mat))


def roof(name, length, span, rise, thick, x, y, z, mat, axis='y', over=0.4):
    """toit à deux pans : faîtage selon axis (centre x, y), bas des pans au niveau z (au droit des murs), débord over."""
    parts = []
    hs = span / 2
    drop = rise * over / hs
    hl = length / 2 + over
    for s in (1, -1):
        bm = bmesh.new()
        top = []
        for u, h in ((0.0, z + rise), (s * (hs + over), z - drop)):
            for v in (-hl, hl):
                top.append((x + u, y + v, h) if axis == 'y' else (x + v, y + u, h))
        bot = [(px, py, pz - thick) for px, py, pz in top]
        vs = [bm.verts.new(c) for c in top + bot]
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 2, 6, 4), (1, 5, 7, 3), (0, 4, 5, 1), (2, 3, 7, 6)):
            bm.faces.new([vs[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        parts.append(mesh_from_bm(name, bm, named(mat)))
    return parts


def finish(objs, name, tiles):
    """applique, met les UV en mètres, joint par matériau → un objet."""
    for o in objs:
        apply_mods(o)
        bpy.context.view_layer.objects.active = o
        for oo in bpy.context.scene.objects:
            oo.select_set(False)
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        mat = o.data.materials[0].name if o.data.materials else 'stone'
        world_uv(o, tiles.get(mat, 1.0))
    ob = join(objs, name)
    return ob


TILES = {'stone': 2.0, 'plaster': 2.5, 'planks': 2.0, 'slate': 2.0, 'beam': 1.5, 'dark': 1.0, 'grave': 1.2, 'burlap': 0.8}


# ------------------------------------------------------------------ ferme en pierre (en partie écroulée)
def farmhouse():
    P = []
    W, D, H = 12.0, 8.0, 4.2
    t = 0.5
    # murs (coin nord-est écroulé : plus bas)
    P.append(B('w', W, t, H, 0, -D / 2 + t / 2, H / 2, 'plaster'))
    P.append(B('w', W, t, H, 0, D / 2 - t / 2, H / 2, 'plaster'))
    P.append(B('w', t, D - 2 * t, H, -W / 2 + t / 2, 0, H / 2, 'plaster'))
    P.append(B('w', t, D - 2 * t, H, W / 2 - t / 2, 0, H / 2, 'plaster'))
    # soubassement et chaînages d'angle en pierre
    for s in (1, -1):
        P.append(B('base', W + 0.08, t + 0.08, 0.7, 0, s * (D / 2 - t / 2), 0.35, 'stone'))
        P.append(B('base', t + 0.08, D, 0.7, s * (W / 2 - t / 2), 0, 0.35, 'stone'))
        for sy in (1, -1):
            P.append(B('q', 0.62, 0.62, H, s * (W / 2 - 0.3), sy * (D / 2 - 0.3), H / 2, 'stone'))
    # pignons
    P.append(prism('g', D, t, 3.0, 0, 0, H, 'plaster'))
    P[-1].rotation_euler = (0, 0, math.radians(90)); P[-1].location = (-W / 2 + t / 2, 0, 0)
    P.append(prism('g', D, t, 3.0, 0, 0, H, 'plaster'))
    P[-1].rotation_euler = (0, 0, math.radians(90)); P[-1].location = (W / 2 - t / 2, 0, 0)
    # fenêtres et porte : encadrement en pierre, volets, fond sombre
    def opening(x, y, z, w, h, face, door=False):
        nx = 0 if face in 'ns' else (1 if face == 'e' else -1)
        ny = 0 if face in 'ew' else (1 if face == 'n' else -1)
        if nx == 0:
            P.append(B('void', w, 0.06, h, x, y + ny * 0.02, z, 'dark'))
            P.append(B('fr', w + 0.3, 0.12, 0.18, x, y + ny * 0.08, z + h / 2 + 0.09, 'stone'))
            P.append(B('fr', w + 0.3, 0.16, 0.12, x, y + ny * 0.1, z - h / 2 - 0.06, 'stone'))
            for s in (1, -1):
                P.append(B('fr', 0.16, 0.12, h, x + s * (w / 2 + 0.08), y + ny * 0.08, z, 'stone'))
                if not door:
                    sh = B('sh', w / 2, 0.05, h, 0, 0, 0, 'planks')
                    sh.location = (x + s * (w / 2 + w / 4 + 0.18), y + ny * 0.14, z)
                    sh.rotation_euler = (0, 0, s * ny * math.radians(random.choice([10, 25, 70])))
                    P.append(sh)
            if door:
                for k in range(3):
                    P.append(B('board', w + 0.4, 0.06, 0.22, x, y + ny * 0.13, z - h / 2 + 0.5 + k * 0.8, 'planks', rot=(0, math.radians(random.uniform(-12, 12)), 0)))
        else:
            P.append(B('void', 0.06, w, h, x + nx * 0.02, y, z, 'dark'))
            P.append(B('fr', 0.12, w + 0.3, 0.18, x + nx * 0.08, y, z + h / 2 + 0.09, 'stone'))
            P.append(B('fr', 0.16, w + 0.3, 0.12, x + nx * 0.1, y, z - h / 2 - 0.06, 'stone'))
            for s in (1, -1):
                P.append(B('fr', 0.12, 0.16, h, x + nx * 0.08, y + s * (w / 2 + 0.08), z, 'stone'))
    for x in (-3.5, 3.5):
        opening(x, -D / 2, 2.0, 1.0, 1.4, 's')
        opening(x, D / 2, 2.0, 1.0, 1.4, 'n')
    opening(0, -D / 2, 1.2, 1.2, 2.2, 's', door=True)
    opening(-W / 2, 1.5, 2.0, 1.0, 1.4, 'w')
    # toit d'ardoises, troué
    rp = roof('roof', W, D, 3.0, 0.16, 0, 0, H - 0.05, 'slate', axis='x', over=0.45)
    hole = box('hole', 3.0, 2.2, 3.0, 3.2, -1.6, H + 1.6, None, bev=0)
    rp[1] = cut(rp[1], hole)
    P += rp
    # chevrons visibles dans le trou
    for k in range(4):
        b = B('raf', 0.12, 4.6, 0.14, 2.0 + k * 0.8, -2.05, H + 1.5, 'beam', rot=(math.atan2(3.0, 4.0), 0, 0))
        P.append(b)
    P.append(B('ch', 0.8, 0.8, 2.4, -4.0, 1.4, H + 2.6, 'stone'))
    return finish(P, 'farmhouse', TILES)


# ------------------------------------------------------------------ grange (on peut y entrer par le grand portail ouest)
def barn():
    P = []
    W, D, H = 10.0, 14.0, 5.0
    t = 0.22
    # soubassement en pierre
    for s in (1, -1):
        P.append(B('sb', W, 0.5, 0.8, 0, s * (D / 2 - 0.25), 0.4, 'stone'))
    P.append(B('sb', 0.5, D, 0.8, W / 2 - 0.25, 0, 0.4, 'stone'))
    P.append(B('sb', 0.5, 4.0, 0.8, -W / 2 + 0.25, -(D / 2 - 2.0), 0.4, 'stone'))
    P.append(B('sb', 0.5, 4.0, 0.8, -W / 2 + 0.25, (D / 2 - 2.0), 0.4, 'stone'))
    # murs en planches (portail de 6 m à l'ouest)
    for s in (1, -1):
        P.append(B('pw', W, t, H - 0.8, 0, s * (D / 2 - t / 2), 0.8 + (H - 0.8) / 2, 'planks'))
    P.append(B('pw', t, D, H - 0.8, W / 2 - t / 2, 0, 0.8 + (H - 0.8) / 2, 'planks'))
    for s in (1, -1):
        P.append(B('pw', t, 4.0, H - 0.8, -W / 2 + t / 2, s * (D / 2 - 2.0), 0.8 + (H - 0.8) / 2, 'planks'))
    P.append(B('lin', t + 0.1, 6.4, 0.5, -W / 2 + t / 2, 0, H - 0.25, 'beam'))
    # un battant du portail ouvert, l'autre tombé
    P.append(B('door', 0.14, 3.0, 4.0, -W / 2 - 1.4, -3.0 - 1.3, 2.0, 'planks', rot=(0, 0, math.radians(-62))))
    P.append(B('door', 3.0, 4.0, 0.14, -W / 2 - 2.4, 2.6, 0.3, 'planks', rot=(math.radians(8), math.radians(4), math.radians(20))))
    # pignons en planches
    for s in (1, -1):
        g = prism('g', W, t, 3.6, 0, 0, H, 'planks'); g.location = (0, s * (D / 2 - t / 2), 0)
        P.append(g)
    # poteaux, poutres, fermes de charpente
    for y in (-4.5, -1.5, 1.5, 4.5):
        for x in (-2.8, 2.8):
            P.append(B('post', 0.3, 0.3, H, x, y, H / 2, 'beam'))
        P.append(B('tie', W - 0.4, 0.26, 0.3, 0, y, H - 0.2, 'beam'))
        for s in (1, -1):
            P.append(B('raf', 5.7, 0.2, 0.24, s * 2.4, y, H + 1.8, 'beam', rot=(0, s * math.atan2(3.6, 5.0), 0)))
    # toit de tôle/planches avec des trous
    rp = roof('roof', D, W, 3.6, 0.12, 0, 0, H, 'planks', axis='y', over=0.5)
    rp[0] = cut(rp[0], box('h', 3.0, 3.5, 3, 2.6, -2.5, H + 2.0, None, bev=0))
    rp[1] = cut(rp[1], box('h', 2.0, 2.0, 3, -2.5, 3.8, H + 2.0, None, bev=0))
    P += rp
    # grenier à foin (plancher à mi-hauteur au fond)
    P.append(B('loft', W - 0.5, 3.5, 0.2, 0, D / 2 - 2.0, 3.0, 'planks'))
    return finish(P, 'barn', TILES)


def shed():
    P = []
    W, D = 5.0, 4.0
    P.append(B('w', W, 0.16, 2.8, 0, -D / 2, 1.4, 'planks'))
    P.append(B('w', W, 0.16, 2.2, 0, D / 2, 1.1, 'planks'))
    for s in (1, -1):
        w = B('w', 0.16, D, 2.8, s * W / 2, 0, 1.4, 'planks')
        P.append(w)
    P.append(B('r', W + 0.7, D + 0.8, 0.1, 0, 0, 2.6, 'slate', rot=(math.radians(-9), 0, 0)))
    P.append(B('door', 1.0, 0.1, 2.0, 1.2, -D / 2 - 0.06, 1.0, 'dark'))
    return finish(P, 'shed', TILES)


def well():
    P = []
    ring = lathe('ring', [(0, 0.95), (0.85, 0.95), (0.85, 0.72), (0.0, 0.72)], named('stone'), 0, seg=20, cap=False)
    ring.rotation_euler = (math.radians(-90), 0, 0)
    P.append(ring)
    P.append(B('void', 1.3, 1.3, 0.04, 0, 0, 0.5, 'dark'))
    for s in (1, -1):
        P.append(B('post', 0.16, 0.16, 2.2, s * 0.85, 0, 1.1, 'beam'))
    P.append(B('axle', 1.9, 0.12, 0.12, 0, 0, 1.75, 'beam'))
    P += roof('wr', 2.2, 1.6, 0.6, 0.08, 0, 0, 2.15, 'planks', axis='x', over=0.2)
    return finish(P, 'well', TILES)


def grave_props():
    """pierres tombales, croix, muret du cimetière, clôture, sacs de sable"""
    out = []
    # pierre tombale arrondie
    P = [B('slab', 0.6, 0.14, 0.75, 0, 0, 0.375, 'grave')]
    c = cyl('top', 0.3, -0.07, 0.07, 0.75, named('grave'), seg=20, bev=0); c.rotation_euler = (0, 0, 0)
    P.append(c)
    P[-1].rotation_euler = (math.radians(0), 0, 0)
    out.append(finish(P, 'gravestone', TILES))
    P = [B('v', 0.14, 0.12, 1.3, 0, 0, 0.65, 'grave'), B('h', 0.6, 0.12, 0.14, 0, 0, 0.95, 'grave'), B('b', 0.4, 0.3, 0.15, 0, 0, 0.075, 'grave')]
    out.append(finish(P, 'cross', TILES))
    P = [B('v', 0.08, 0.06, 1.1, 0, 0, 0.55, 'beam'), B('h', 0.45, 0.06, 0.08, 0, 0, 0.8, 'beam')]
    out.append(finish(P, 'woodcross', TILES))
    P = [B('m', 2.0, 0.45, 0.9, 0, 0, 0.45, 'stone'), B('cap', 2.04, 0.55, 0.1, 0, 0, 0.92, 'grave')]
    out.append(finish(P, 'wall2m', TILES))
    # clôture de 2,5 m
    P = [B('p', 0.12, 0.12, 1.3, -1.25, 0, 0.6, 'beam'), B('r', 2.6, 0.06, 0.12, 0, 0.0, 1.0, 'beam'), B('r', 2.6, 0.06, 0.12, 0, 0.0, 0.5, 'beam', rot=(0, math.radians(2), 0))]
    out.append(finish(P, 'fence', TILES))
    return out


def sandbags():
    """mur de sacs de sable (2 m, 3 rangs) : sacs arrondis, toile de jute cuite."""
    from sdf import SDF
    reset_mats = None
    S = SDF(0.02, lo=(-1.15, -0.4, -0.02), hi=(1.15, 0.4, 0.9))
    random.seed(3)
    for row in range(3):
        off = 0.25 if row % 2 else 0
        for i in range(5 if not row % 2 else 4):
            x = -0.8 + off + i * 0.42 + random.uniform(-0.02, 0.02)
            S.ell((x, random.uniform(-0.03, 0.03), 0.13 + row * 0.24), (0.24, 0.17, 0.13), 0.03)
    ob = S.mesh('sandbags')
    m = ob.modifiers.new('sm', 'SMOOTH'); m.factor = 0.6; m.iterations = 4
    d = ob.modifiers.new('dec', 'DECIMATE'); d.ratio = 0.25
    mt, nt, b = new_mat('burlap')
    n = noise(nt, 60, 4, 0.8); n2 = noise(nt, 6, 4, 0.5)
    w = nt.nodes.new('ShaderNodeTexWave'); w.inputs['Scale'].default_value = 120
    tc = nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(tc.outputs['Object'], w.inputs['Vector'])
    col = mix(nt, (0.36, 0.29, 0.18), (0.24, 0.19, 0.12), n2.outputs['Fac'])
    col = mix(nt, col, (0.18, 0.14, 0.09), mul(nt, w.outputs['Fac'], 0.35))
    col = mix(nt, col, (0.12, 0.1, 0.07), mul(nt, n.outputs['Fac'], 0.3))
    nt.links.new(col, b.inputs['Base Color']); b.inputs['Roughness'].default_value = 0.95
    bump = nt.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.4
    nt.links.new(w.outputs['Fac'], bump.inputs['Height']); nt.links.new(bump.outputs[0], b.inputs['Normal'])
    ob.data.materials.append(mt)
    apply_mods(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    bake_object(ob, 'sandbags', 512, 512, samples=6)
    return ob


# ------------------------------------------------------------------ sapins
def needles_texture(path, seed=1):
    from PIL import Image, ImageDraw, ImageFilter
    random.seed(seed)
    W, H = 1024, 512
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    g = ImageDraw.Draw(im)
    def twig(x0, y0, ang, L, w, depth):
        x1, y1 = x0 + math.cos(ang) * L, y0 + math.sin(ang) * L
        g.line([(x0, y0), (x1, y1)], fill=(52, 38, 26, 255), width=max(1, int(w)))
        n = int(L / 5)
        for i in range(n):
            t = i / n
            px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            for s in (1, -1):
                a = ang + s * random.uniform(0.6, 1.2)
                l = random.uniform(16, 30) * (1 - t * 0.4) * (0.6 + depth * 0.2)
                c = random.choice([(26, 44, 22), (32, 56, 26), (40, 64, 30), (22, 36, 20), (48, 70, 34)])
                g.line([(px, py), (px + math.cos(a) * l, py + math.sin(a) * l)], fill=(*c, 255), width=2)
        if depth > 0:
            for i in range(int(L / 60)):
                t = random.uniform(0.15, 0.85)
                px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                twig(px, py, ang + random.choice([-1, 1]) * random.uniform(0.5, 0.9), L * random.uniform(0.3, 0.5) * (1 - t * 0.5), w * 0.6, depth - 1)
    twig(10, H / 2, 0.0, W - 40, 6, 2)
    im = im.filter(ImageFilter.SMOOTH)
    im.save(path)


def pine(name, H, seed, dead=False, lean=0.0):
    random.seed(seed)
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_l = bm.loops.layers.uv.new('uv')
    mats = [named('bark'), named('needles')]
    # tronc
    seg, rings = 9, 10
    rows = []
    for i in range(rings + 1):
        t = i / rings
        z = H * t
        r = (0.28 * (1 - t) ** 1.2 + 0.02) * (H / 15)
        off = V((math.sin(t * 3 + seed) * 0.12 * t + lean * t * t * H * 0.1, math.cos(t * 2 + seed) * 0.1 * t, 0))
        rows.append([bm.verts.new((off.x + r * math.cos(2 * math.pi * k / seg), off.y + r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)])
    for i in range(rings):
        for k in range(seg):
            f = bm.faces.new((rows[i][k], rows[i][(k + 1) % seg], rows[i + 1][(k + 1) % seg], rows[i + 1][k]))
            f.material_index = 0; f.smooth = True
            for l, (u, v) in zip(f.loops, ((k / seg, i / rings), ((k + 1) / seg, i / rings), ((k + 1) / seg, (i + 1) / rings), (k / seg, (i + 1) / rings))):
                l[uv_l].uv = (u * 2, v * H / 1.6)
    # branches : cartes d'aiguilles en étages
    z0 = H * (0.42 if not dead else 0.3)
    z = z0
    centers = []
    while z < H * 0.97:
        t = (z - z0) / (H - z0)
        L = (2.6 * (1 - t) ** 0.9 + 0.35) * (H / 15) * rng.uniform(0.85, 1.1)
        n = rng.randint(5, 7)
        a0 = rng.uniform(0, 6.28)
        for k in range(n):
            a = a0 + k * 2 * math.pi / n + rng.uniform(-0.25, 0.25)
            droop = math.radians(rng.uniform(8, 22) + 18 * (1 - t))
            if dead:
                if rng.random() < 0.5:
                    continue
                L2 = L * rng.uniform(0.3, 0.7)
                d = V((math.cos(a), math.sin(a), -math.tan(droop)))
                p0 = V((0, 0, z)); p1 = p0 + d * L2
                w = 0.035
                perp = V((-math.sin(a), math.cos(a), 0)) * w
                vs = [bm.verts.new(p) for p in (p0 - perp, p0 + perp, p1 + perp * 0.3, p1 - perp * 0.3)]
                f = bm.faces.new(vs); f.material_index = 0
                for l, uv in zip(f.loops, ((0, 0), (0.2, 0), (0.2, 1), (0, 1))):
                    l[uv_l].uv = uv
                continue
            dirv = V((math.cos(a), math.sin(a), 0))
            side = V((-math.sin(a), math.cos(a), 0))
            for tilt in (0.0, 1.0):
                # deux cartes croisées : une à plat, une penchée
                up = V((0, 0, 1)) if tilt == 0 else (V((0, 0, 1)) * 0.5 + side * 0.85).normalized()
                wv = side if tilt == 0 else (side * 0.5 - V((0, 0, 1)) * 0.85).normalized()
                wv = wv * L * 0.32
                p0 = V((0, 0, z)) + dirv * 0.05
                mid = p0 + dirv * L * 0.55 - V((0, 0, math.tan(droop) * L * 0.4))
                p1 = p0 + dirv * L - V((0, 0, math.tan(droop) * L * 1.1))
                quad = [p0 - wv * 0.5, p0 + wv * 0.5, mid + wv, mid - wv, p1 + wv * 0.6, p1 - wv * 0.6]
                vs = [bm.verts.new(p) for p in quad]
                for (a_, b_, c_, d_), uvs in (((0, 1, 2, 3), ((0, 0.25), (0, 0.75), (0.55, 1), (0.55, 0))), ((3, 2, 4, 5), ((0.55, 0), (0.55, 1), (1, 0.8), (1, 0.2)))):
                    f = bm.faces.new((vs[a_], vs[b_], vs[c_], vs[d_]))
                    f.material_index = 1; f.smooth = True
                    for l, uv in zip(f.loops, uvs):
                        l[uv_l].uv = uv
        centers.append(z)
        z += rng.uniform(0.42, 0.6) * (H / 15)
    if not dead:
        # pointe
        tip = [bm.verts.new(p) for p in ((-0.4, 0, H * 0.9), (0.4, 0, H * 0.9), (0.05, 0, H + 0.6), (0, -0.4, H * 0.9), (0, 0.4, H * 0.9), (0, 0.05, H + 0.6))]
        for q in ((0, 1, 2), (3, 4, 5)):
            f = bm.faces.new([tip[i] for i in q]); f.material_index = 1
            for l, uv in zip(f.loops, ((0.3, 0), (0.3, 1), (1, 0.5))):
                l[uv_l].uv = uv
    ob = mesh_from_bm(name, bm)
    for m in mats:
        ob.data.materials.append(m)
    # normales des aiguilles : vers l'extérieur de la couronne (éclairage doux, comme un vrai feuillage)
    me = ob.data
    nrm = []
    for v in me.vertices:
        c = V((0, 0, min(max(v.co.z, H * 0.35), H)))
        d = (v.co - c); d.z = d.z * 0.5 + 0.6
        nrm.append(d.normalized())
    trunk = set()
    for p in me.polygons:
        if p.material_index == 0:
            trunk.update(p.vertices)
    for p in me.polygons:
        if p.material_index == 0:
            for i in p.vertices:
                nrm[i] = None
    if hasattr(me, 'use_auto_smooth'):
        me.use_auto_smooth = True
    loops = []
    for l in me.loops:
        n = nrm[l.vertex_index]
        loops.append(n if n is not None else V((0, 0, 0)))
    try:
        me.normals_split_custom_set(loops)
    except Exception as e:
        print('normals', e)
    return ob


def trees():
    reset()
    tex = ART.parent / 'assets' / 'tex'
    tex.mkdir(parents=True, exist_ok=True)
    needles_texture(str(tex / 'needles.png'))
    objs = [pine('pine_a', 16, 1), pine('pine_b', 12, 2), pine('pine_c', 8, 3), pine('pine_dead', 11, 4, dead=True, lean=0.4)]
    for o in objs:
        print(o.name, len(o.data.polygons), 'faces')
    export(objs, OUT / 'trees.glb')


def buildings():
    reset()
    random.seed(7)
    objs = [farmhouse(), barn(), shed(), well()]
    objs += grave_props()
    export(objs, OUT / 'buildings.glb')
    reset()
    sb = sandbags()
    export([sb], OUT / 'sandbags.glb')


if __name__ == '__main__':
    what = sys.argv[1:] or ['trees', 'buildings']
    if 'trees' in what:
        trees()
    if 'buildings' in what:
        buildings()
