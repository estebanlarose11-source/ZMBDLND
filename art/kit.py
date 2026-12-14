"""Petit atelier de modélisation pour Blender (bpy) : pièces d'armes et d'objets, matériaux, cuisson des textures, export GLB.

Repère des armes : +Y = vers la bouche du canon, +Z = haut, X = côté. Unités : mètres.
(À l'export glTF, +Y Blender devient -Z three.js : l'arme pointe devant la caméra.)
"""
import bpy, bmesh, math, mathutils, os, pathlib

ART = pathlib.Path(__file__).resolve().parent
SRC = ART / 'src'
OUT = ART.parent / 'assets' / 'models'
V = mathutils.Vector


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 16
    return sc


def link(ob):
    bpy.context.scene.collection.objects.link(ob)
    return ob


def mesh_from_bm(name, bm, mat=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(bpy.data.objects.new(name, me))
    if mat:
        ob.data.materials.append(mat)
    return ob


def smooth(ob, angle=35):
    for p in ob.data.polygons:
        p.use_smooth = True
    try:
        mod = ob.modifiers.new('as', 'NODES')
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.shade_auto_smooth(angle=math.radians(angle))
    except Exception:
        pass
    for m in list(ob.modifiers):
        if m.type == 'NODES' and m.node_group is None:
            ob.modifiers.remove(m)
    return ob


def bevel(ob, w=0.0012, seg=2, angle=40):
    m = ob.modifiers.new('bev', 'BEVEL')
    m.width = w
    m.segments = seg
    m.limit_method = 'ANGLE'
    m.angle_limit = math.radians(angle)
    m.harden_normals = False
    return ob


def apply_mods(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    for m in list(ob.modifiers):
        try:
            bpy.ops.object.modifier_apply(modifier=m.name)
        except Exception as e:
            print('modifier', ob.name, m.name, e)
            ob.modifiers.remove(m)


def fillet(pts, seg=4):
    """pts : [(y, z) ou (y, z, rayon)] → polygone aux coins arrondis."""
    out = []
    n = len(pts)
    for i, p in enumerate(pts):
        r = p[2] if len(p) > 2 else 0
        if r <= 0:
            out.append((p[0], p[1]))
            continue
        a, b, c = V(pts[i - 1][:2]), V(p[:2]), V(pts[(i + 1) % n][:2])
        u, w = (a - b), (c - b)
        lu, lw = u.length, w.length
        if lu < 1e-9 or lw < 1e-9:
            out.append((p[0], p[1]))
            continue
        u.normalize(); w.normalize()
        ang = math.acos(max(-1, min(1, u.dot(w))))
        if ang < 1e-3 or ang > math.pi - 1e-3:
            out.append((p[0], p[1]))
            continue
        t = min(r / math.tan(ang / 2), lu * 0.48, lw * 0.48)
        p0, p1 = b + u * t, b + w * t
        # point de contrôle : coin ; courbe de Bézier quadratique (assez proche d'un arc)
        for k in range(seg + 1):
            s = k / seg
            q = p0 * (1 - s) ** 2 + b * 2 * s * (1 - s) + p1 * s * s
            out.append((q.x, q.y))
    return out


def prof(name, pts, w, mat, x=0.0, bev=0.0012, seg=4, bseg=2):
    """Pièce découpée dans une silhouette de profil (plan Y-Z), épaisseur w selon X."""
    poly = fillet(pts, seg)
    bm = bmesh.new()
    vs = [bm.verts.new((x - w / 2, y, z)) for y, z in poly]
    f = bm.faces.new(vs)
    bm.normal_update()
    if f.normal.x > 0:
        f.normal_flip()
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    vv = [e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(w, 0, 0), verts=vv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = mesh_from_bm(name, bm, mat)
    if bev:
        bevel(ob, bev, bseg)
    return ob


def lathe(name, pr, mat, z=0.0, x=0.0, seg=32, cap=True, smooth_all=True):
    """Pièce tournée autour d'un axe parallèle à Y : pr = [(y, rayon)] de l'arrière vers l'avant."""
    bm = bmesh.new()
    rings = []
    for y, r in pr:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            ring.append(bm.verts.new((x + r * math.cos(a), y, z + r * math.sin(a))))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            a, b = rings[i][k], rings[i][(k + 1) % seg]
            c, d = rings[i + 1][(k + 1) % seg], rings[i + 1][k]
            try:
                bm.faces.new((a, b, c, d))
            except ValueError:
                pass
    if cap:
        for ring, flip in ((rings[0], True), (rings[-1], False)):
            try:
                f = bm.faces.new(ring if not flip else list(reversed(ring)))
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = mesh_from_bm(name, bm, mat)
    if smooth_all:
        for p in ob.data.polygons:
            p.use_smooth = True
    return ob


def cyl(name, r, y0, y1, z, mat, x=0.0, seg=28, r1=None, bev=0.0006):
    r1 = r if r1 is None else r1
    ob = lathe(name, [(y0, r), (y1, r1)], mat, z, x, seg)
    if bev:
        bevel(ob, bev, 2, 50)
    return ob


def box(name, sx, sy, sz, cx, cy, cz, mat, bev=0.001, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = V((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    ob = mesh_from_bm(name, bm, mat)
    ob.location = (cx, cy, cz)
    ob.rotation_euler = rot
    if bev:
        bevel(ob, bev, 2)
    return ob


def path_tube(name, pts, r, mat, seg=12, closed=False):
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = r
    cu.bevel_resolution = max(2, seg // 4)
    cu.use_fill_caps = True
    sp = cu.splines.new('BEZIER')
    sp.bezier_points.add(len(pts) - 1)
    for bp, p in zip(sp.bezier_points, pts):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = 'AUTO'
    sp.use_cyclic_u = closed
    ob = link(bpy.data.objects.new(name, cu))
    if mat:
        ob.data.materials.append(mat)
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.ops.object.convert(target='MESH')
    ob = bpy.context.view_layer.objects.active
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def cut(ob, cutter, apply=True):
    m = ob.modifiers.new('cut', 'BOOLEAN')
    m.operation = 'DIFFERENCE'
    m.solver = 'EXACT'
    m.object = cutter
    cutter.hide_render = True
    cutter.display_type = 'WIRE'
    if apply:
        # garder le biseau en dernier
        bpy.context.view_layer.objects.active = ob
        for o in bpy.context.scene.objects:
            o.select_set(False)
        ob.select_set(True)
        bpy.ops.object.modifier_move_to_index(modifier='cut', index=0)
        bpy.ops.object.modifier_apply(modifier='cut')
        bpy.data.objects.remove(cutter, do_unlink=True)
    return ob


def empty(name, loc):
    e = link(bpy.data.objects.new(name, None))
    e.location = loc
    return e


# ------------------------------------------------------------------ matériaux (nœuds Cycles, cuits ensuite)
def tex_path(name, kind='diff'):
    d = SRC / 'tex' / name
    for ext in ('jpg', 'png'):
        p = d / f'{kind}.{ext}'
        if p.exists():
            return str(p)
    return None


def _img(nt, path, non_color=False):
    n = nt.nodes.new('ShaderNodeTexImage')
    n.image = bpy.data.images.load(path, check_existing=True)
    if non_color:
        n.image.colorspace_settings.name = 'Non-Color'
    n.projection = 'BOX'
    n.projection_blend = 0.25
    return n


def edge_mask(nt, radius=0.0015, lo=0.04, hi=0.25):
    """Masque des arêtes : écart entre la normale arrondie (Bevel) et la vraie normale."""
    bev = nt.nodes.new('ShaderNodeBevel'); bev.samples = 8; bev.inputs['Radius'].default_value = radius
    geo = nt.nodes.new('ShaderNodeNewGeometry')
    dot = nt.nodes.new('ShaderNodeVectorMath'); dot.operation = 'DOT_PRODUCT'
    nt.links.new(bev.outputs[0], dot.inputs[0]); nt.links.new(geo.outputs['Normal'], dot.inputs[1])
    mr = nt.nodes.new('ShaderNodeMapRange')
    nt.links.new(dot.outputs['Value'], mr.inputs['Value'])
    mr.inputs['From Min'].default_value = 1 - lo
    mr.inputs['From Max'].default_value = 1 - hi
    return mr.outputs[0], bev


def noise(nt, scale=40, detail=6, rough=0.6, coord='Object'):
    tc = nt.nodes.new('ShaderNodeTexCoord')
    n = nt.nodes.new('ShaderNodeTexNoise')
    n.inputs['Scale'].default_value = scale
    n.inputs['Detail'].default_value = detail
    n.inputs['Roughness'].default_value = rough
    nt.links.new(tc.outputs[coord], n.inputs['Vector'])
    return n


def mix(nt, a, b, fac, mode='MIX'):
    m = nt.nodes.new('ShaderNodeMix'); m.data_type = 'RGBA'; m.blend_type = mode
    for k, v in ((6, a), (7, b)):
        if isinstance(v, (tuple, list)):
            m.inputs[k].default_value = (*v[:3], 1) if len(v) == 3 else v
        else:
            nt.links.new(v, m.inputs[k])
    if isinstance(fac, (int, float)):
        m.inputs[0].default_value = fac
    else:
        nt.links.new(fac, m.inputs[0])
    return m.outputs[2]


def mixf(nt, a, b, fac):
    m = nt.nodes.new('ShaderNodeMix'); m.data_type = 'FLOAT'
    for k, v in ((2, a), (3, b)):
        if isinstance(v, (int, float)):
            m.inputs[k].default_value = v
        else:
            nt.links.new(v, m.inputs[k])
    if isinstance(fac, (int, float)):
        m.inputs[0].default_value = fac
    else:
        nt.links.new(fac, m.inputs[0])
    return m.outputs[0]


def mul(nt, a, b):
    m = nt.nodes.new('ShaderNodeMath'); m.operation = 'MULTIPLY'
    for k, v in ((0, a), (1, b)):
        if isinstance(v, (int, float)):
            m.inputs[k].default_value = v
        else:
            nt.links.new(v, m.inputs[k])
    return m.outputs[0]


def new_mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes['Principled BSDF']
    return m, nt, bsdf


def metal_mat(name, base=(0.028, 0.03, 0.036), wear=(0.42, 0.42, 0.44), rough=0.33, metal=1.0, wear_amt=1.0, scale=60, paint=None):
    m, nt, b = new_mat(name)
    e, bev = edge_mask(nt, 0.0018, 0.02, 0.2)
    n = noise(nt, scale, 8, 0.65)
    n2 = noise(nt, scale * 0.15, 4, 0.5)
    # usure : arêtes × bruit
    w = mul(nt, e, mixf(nt, 0.4, 1.6, n.outputs['Fac']))
    cr = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(w, cr.inputs[0]); cr.inputs[1].default_value = 0.35 * (2 - wear_amt); cr.inputs[2].default_value = 0.6 * (2 - wear_amt)
    wearf = cr.outputs[0]
    col0 = mix(nt, base, tuple(c * 1.6 for c in base), n2.outputs['Fac'])
    if paint:
        # peinture écaillée sur métal
        col0 = mix(nt, paint, tuple(c * 0.75 for c in paint), n2.outputs['Fac'])
    col = mix(nt, col0, wear, wearf)
    nt.links.new(col, b.inputs['Base Color'])
    r0 = mixf(nt, rough * 0.8, rough * 1.25, n.outputs['Fac'])
    nt.links.new(mixf(nt, r0, 0.22, wearf), b.inputs['Roughness'])
    if paint:
        nt.links.new(mixf(nt, 0.0, 1.0, wearf), b.inputs['Metallic'])
    else:
        b.inputs['Metallic'].default_value = metal
    nt.links.new(bev.outputs[0], b.inputs['Normal'])
    return m


def wood_mat(name, tint=(0.62, 0.36, 0.2), tex='fine_grained_wood', rough=0.42, scale=3.0, dark=1.0):
    m, nt, b = new_mat(name)
    tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (scale, scale * 0.35, scale)
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
    im = _img(nt, tex_path(tex))
    nt.links.new(mp.outputs[0], im.inputs['Vector'])
    e, bev = edge_mask(nt, 0.002, 0.03, 0.3)
    col = mix(nt, im.outputs['Color'], (*tint, 1), 1.0, 'MULTIPLY')
    col = mix(nt, col, (*tint, 1), 0.0)
    col = mix(nt, col, tuple(min(1, c * 0.75) for c in tint), mul(nt, e, 0.3))
    n = noise(nt, 18, 5, 0.6)
    col = mix(nt, col, (0.08, 0.05, 0.035), mul(nt, n.outputs['Fac'], 0.35), 'MULTIPLY')
    nt.links.new(col, b.inputs['Base Color'])
    nt.links.new(mixf(nt, rough, 0.75, e), b.inputs['Roughness'])
    nor = tex_path(tex, 'nor')
    if nor:
        ni = _img(nt, nor, True); nt.links.new(mp.outputs[0], ni.inputs['Vector'])
        nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = 0.6
        nt.links.new(ni.outputs['Color'], nm.inputs['Color'])
        nt.links.new(nm.outputs[0], bev.inputs['Normal'])
    nt.links.new(bev.outputs[0], b.inputs['Normal'])
    return m


def plain_mat(name, col, rough=0.5, metal=0.0, emit=None, emit_str=0.0, alpha=1.0):
    m, nt, b = new_mat(name)
    b.inputs['Base Color'].default_value = (*col, 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if emit:
        b.inputs['Emission Color'].default_value = (*emit, 1)
        b.inputs['Emission Strength'].default_value = emit_str
    if alpha < 1:
        b.inputs['Alpha'].default_value = alpha
    e, bev = edge_mask(nt, 0.0012)
    nt.links.new(bev.outputs[0], b.inputs['Normal'])
    return m


def tex_mat(name, tex, tint=(1, 1, 1), scale=4.0, rough=None, metal=0.0, nstr=1.0):
    """Matériau à texture photo (projection boîte, coordonnées objet)."""
    m, nt, b = new_mat(name)
    tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (scale, scale, scale)
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
    im = _img(nt, tex_path(tex)); nt.links.new(mp.outputs[0], im.inputs['Vector'])
    nt.links.new(mix(nt, im.outputs['Color'], (*tint, 1), 1.0, 'MULTIPLY'), b.inputs['Base Color'])
    arm = tex_path(tex, 'arm')
    if arm and rough is None:
        ai = _img(nt, arm, True); nt.links.new(mp.outputs[0], ai.inputs['Vector'])
        sep = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(ai.outputs['Color'], sep.inputs[0])
        nt.links.new(sep.outputs[1], b.inputs['Roughness'])
    else:
        b.inputs['Roughness'].default_value = rough if rough is not None else 0.7
    b.inputs['Metallic'].default_value = metal
    nor = tex_path(tex, 'nor')
    bev = nt.nodes.new('ShaderNodeBevel'); bev.samples = 8; bev.inputs['Radius'].default_value = 0.0015
    if nor:
        ni = _img(nt, nor, True); nt.links.new(mp.outputs[0], ni.inputs['Vector'])
        nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = nstr
        nt.links.new(ni.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs[0], bev.inputs['Normal'])
    nt.links.new(bev.outputs[0], b.inputs['Normal'])
    return m


# ------------------------------------------------------------------ cuisson et export
def join(objs, name):
    objs = [o for o in objs if o and o.type == 'MESH']
    for o in objs:
        apply_mods(o)
    bpy.context.view_layer.objects.active = objs[0]
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    return ob


def uv_unwrap(ob, margin=0.003):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=margin, area_weight=0.0, scale_to_bounds=False)
    try:
        bpy.ops.uv.pack_islands(margin=margin, rotate=True)
    except Exception as e:
        print('pack', e)
    bpy.ops.object.mode_set(mode='OBJECT')
    uvl = ob.data.uv_layers
    if 'bake' not in uvl:
        uvl.active.name = 'bake'


def bake(ob, name, size=1024, nsize=None, samples=12, ao=True):
    """Cuit couleur, rugosité/métal, normales (arêtes arrondies) et occlusion dans des images ; remplace les matériaux."""
    nsize = nsize or size
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.render.bake.margin = 6
    imgs = {
        'col': bpy.data.images.new(name + '_col', size, size, float_buffer=True),
        'nor': bpy.data.images.new(name + '_nor', nsize, nsize),
        'rough': bpy.data.images.new(name + '_rough', nsize, nsize),
        'metal': bpy.data.images.new(name + '_metal', nsize, nsize),
        'ao': bpy.data.images.new(name + '_ao', nsize, nsize),
    }
    for k in ('nor', 'rough', 'metal', 'ao'):
        imgs[k].colorspace_settings.name = 'Non-Color'
    mats = [s.material for s in ob.material_slots if s.material]
    nodes = {}
    for m in mats:
        nt = m.node_tree
        n = nt.nodes.new('ShaderNodeTexImage'); nodes[m] = n
        for nn in nt.nodes:
            nn.select = False
        n.select = True; nt.nodes.active = n
    bpy.context.view_layer.objects.active = ob
    for o in sc.objects:
        o.select_set(False)
    ob.select_set(True)

    def run(kind, img, **kw):
        for m in mats:
            nodes[m].image = img
        bpy.ops.object.bake(type=kind, **kw)

    run('ROUGHNESS', imgs['rough'], use_clear=True)
    run('NORMAL', imgs['nor'], normal_space='TANGENT', use_clear=True)
    if ao:
        sc.cycles.samples = max(16, samples)
        run('AO', imgs['ao'], use_clear=True)
    sc.cycles.samples = 1

    def emit_pass(sock, img):
        # couleur de base et métal : branchés sur l'émission (un bake DIFFUSE rend le métal noir)
        saved = {}
        for m in mats:
            nt = m.node_tree; b = nt.nodes.get('Principled BSDF')
            out = [n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'][0]
            em = nt.nodes.new('ShaderNodeEmission')
            mi = b.inputs[sock]
            if mi.is_linked:
                nt.links.new(mi.links[0].from_socket, em.inputs['Color'])
            else:
                v = mi.default_value
                em.inputs['Color'].default_value = tuple(v) if hasattr(v, '__len__') else (v, v, v, 1)
            saved[m] = (out.inputs['Surface'].links[0].from_socket, em)
            nt.links.new(em.outputs[0], out.inputs['Surface'])
        run('EMIT', img, use_clear=True)
        for m in mats:
            nt = m.node_tree; out = [n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'][0]
            nt.links.new(saved[m][0], out.inputs['Surface']); nt.nodes.remove(saved[m][1])

    emit_pass('Base Color', imgs['col'])
    emit_pass('Metallic', imgs['metal'])
    return imgs


def save_images(imgs, name, outdir):
    """col.png (sRGB), nor.png, arm.png (R = occlusion, G = rugosité, B = métal) → webp par le script de paquet."""
    import numpy as np
    outdir.mkdir(parents=True, exist_ok=True)
    def arr(img):
        a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
        return a
    from PIL import Image
    col = arr(imgs['col'])
    # couleur cuite en linéaire → sRGB
    c = np.clip(col[..., :3], 0, 1)
    c = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)
    Image.fromarray((np.flipud(c) * 255 + 0.5).astype(np.uint8)).save(outdir / f'{name}_col.png')
    n = arr(imgs['nor'])[..., :3]
    Image.fromarray((np.flipud(np.clip(n, 0, 1)) * 255 + 0.5).astype(np.uint8)).save(outdir / f'{name}_nor.png')
    r = arr(imgs['rough'])[..., 0]; mtl = arr(imgs['metal'])[..., 0]
    ao = arr(imgs['ao'])[..., 0] if 'ao' in imgs else np.ones_like(r)
    ao = 0.35 + 0.65 * ao
    a = np.stack([ao, r, mtl], -1)
    Image.fromarray((np.flipud(np.clip(a, 0, 1)) * 255 + 0.5).astype(np.uint8)).save(outdir / f'{name}_arm.png')


def baked_material(name, outdir):
    m, nt, b = new_mat(name)
    ic = nt.nodes.new('ShaderNodeTexImage'); ic.image = bpy.data.images.load(str(outdir / f'{name}_col.png'))
    nt.links.new(ic.outputs['Color'], b.inputs['Base Color'])
    ia = nt.nodes.new('ShaderNodeTexImage'); ia.image = bpy.data.images.load(str(outdir / f'{name}_arm.png')); ia.image.colorspace_settings.name = 'Non-Color'
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(ia.outputs['Color'], sep.inputs[0])
    nt.links.new(sep.outputs[1], b.inputs['Roughness']); nt.links.new(sep.outputs[2], b.inputs['Metallic'])
    # occlusion : le glTF la lit depuis un nœud « glTF Material Output » ; three.js lit aoMap du même fichier
    try:
        g = bpy.data.node_groups.get('glTF Material Output') or bpy.data.node_groups.new('glTF Material Output', 'ShaderNodeTree')
        if 'Occlusion' not in [s.name for s in g.interface.items_tree]:
            g.interface.new_socket('Occlusion', in_out='INPUT', socket_type='NodeSocketFloat')
        gn = nt.nodes.new('ShaderNodeGroup'); gn.node_tree = g
        nt.links.new(sep.outputs[0], gn.inputs['Occlusion'])
    except Exception as e:
        print('occlusion', e)
    inr = nt.nodes.new('ShaderNodeTexImage'); inr.image = bpy.data.images.load(str(outdir / f'{name}_nor.png')); inr.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(inr.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs[0], b.inputs['Normal'])
    return m


def bake_object(ob, name, size=1024, nsize=None, samples=12):
    tmp = ART / 'out' / 'bake'
    uv_unwrap(ob)
    imgs = bake(ob, name, size, nsize, samples)
    save_images(imgs, name, tmp)
    m = baked_material(name, tmp)
    ob.data.materials.clear()
    ob.data.materials.append(m)
    return ob


def export(objs, path, anim=False):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
        for c in o.children_recursive:
            c.select_set(True)
    path = pathlib.Path(path); path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', use_selection=True, export_apply=True,
                              export_animations=anim, export_image_format='WEBP', export_image_quality=88,
                              export_extras=True, export_yup=True)
    print('→', path, f'{path.stat().st_size / 1024:.0f} Ko')
