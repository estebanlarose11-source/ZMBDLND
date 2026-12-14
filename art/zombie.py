#!/usr/bin/env python3
"""Le zombie de ZMBLAND : corps sculpté en volumes (metaballs), détails cuits en normal map depuis une version très fine,
squelette, peau, vêtements déchirés, animations. → assets/models/zombie.glb

    python3 art/zombie.py [--preview]

Repère : le zombie regarde vers -Y (Blender) = +Z dans le jeu. Pieds à z = 0. Taille ≈ 1,78 m.
Variantes de vêtements (couleurs cuites à part) : zombie_<v>_col.webp, la même géométrie.
"""
import sys, math, pathlib, random
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy, bmesh, mathutils
from kit import *

PREVIEW = '--preview' in sys.argv
V = mathutils.Vector
TMP = ART / 'out' / 'zombie'
TMP.mkdir(parents=True, exist_ok=True)

# ------------------------------------------------------------------ squelette (positions des articulations, côté gauche = +X)
J = {
    'hips': (0, 0.0, 0.97), 'spine': (0, 0.0, 1.1), 'chest': (0, 0.005, 1.28), 'neck': (0, 0.01, 1.48), 'head': (0, 0.0, 1.57), 'headtop': (0, -0.01, 1.79),
    'jaw': (0, -0.02, 1.6),
}
for s, k in (('L', 1), ('R', -1)):
    J.update({
        'clav' + s: (k * 0.03, -0.01, 1.43), 'shoulder' + s: (k * 0.19, 0.01, 1.42), 'elbow' + s: (k * 0.31, 0.03, 1.165),
        'wrist' + s: (k * 0.4, -0.0, 0.94), 'hand' + s: (k * 0.43, -0.01, 0.84),
        'thigh' + s: (k * 0.095, 0.0, 0.93), 'knee' + s: (k * 0.11, -0.015, 0.52), 'ankle' + s: (k * 0.12, 0.02, 0.09), 'toe' + s: (k * 0.125, -0.12, 0.02),
    })
BONES = [  # nom, tête, queue, parent
    ('hips', 'hips', 'spine', None), ('spine', 'spine', 'chest', 'hips'), ('chest', 'chest', 'neck', 'spine'),
    ('neck', 'neck', 'head', 'chest'), ('head', 'head', 'headtop', 'neck'),
]
for s in 'LR':
    BONES += [
        ('clav' + s, 'clav' + s, 'shoulder' + s, 'chest'), ('upperarm' + s, 'shoulder' + s, 'elbow' + s, 'clav' + s),
        ('forearm' + s, 'elbow' + s, 'wrist' + s, 'upperarm' + s), ('hand' + s, 'wrist' + s, 'hand' + s, 'forearm' + s),
        ('thigh' + s, 'thigh' + s, 'knee' + s, 'hips'), ('shin' + s, 'knee' + s, 'ankle' + s, 'thigh' + s),
        ('foot' + s, 'ankle' + s, 'toe' + s, 'shin' + s),
    ]


# ------------------------------------------------------------------ volumes : champ de distance (union adoucie), maillé par marching cubes
import numpy as np
from sdf import SDF


def body_sdf(res, name):
    S = SDF(res)
    j = lambda k: np.array(J[k], np.float32)
    # tronc décharné
    S.ell((0, 0.005, 0.955), (0.165, 0.11, 0.115), 0.03)
    S.ell((0, 0.0, 1.1), (0.15, 0.105, 0.13), 0.05)
    S.ell((0, 0.012, 1.29), (0.172, 0.118, 0.17), 0.05)
    for s in (1, -1):
        S.ell((s * 0.062, -0.07, 1.36), (0.06, 0.018, 0.036), 0.03)        # pectoraux
        S.ell((s * 0.078, 0.06, 1.3), (0.068, 0.045, 0.13), 0.03)            # dorsaux
        S.ell((s * 0.072, 0.062, 0.9), (0.072, 0.06, 0.08), 0.03)            # fessiers
        for i in range(5):                                                    # côtes qui saillent (sur la cage)
            z = 1.17 + i * 0.03
            for x in (0.06, 0.09, 0.115):
                q = 1 - (x / 0.158) ** 2 - ((z - 1.29) / 0.165) ** 2
                if q <= 0.05:
                    continue
                y = 0.012 - 0.105 * math.sqrt(q)
                S.ell((s * x, y + 0.002, z), (0.02, 0.008, 0.0065), 0.008, (0, 0, s * 0.5))
    S.cone((0, 0.0, 1.04), (0, 0.04, 1.42), 0.03, 0.03, 0.04)               # colonne
    # épaules, cou
    S.cone((-0.17, 0.012, 1.44), (0.17, 0.012, 1.44), 0.048, 0.048, 0.03)
    S.cone((0, 0.02, 1.41), (0, 0.004, 1.585), 0.045, 0.038, 0.03)
    for s in (-1, 1):
        S.cone((s * 0.03, 0.02, 1.5), (s * 0.15, 0.012, 1.445), 0.035, 0.04, 0.03)  # trapèzes
    for S_, s in (('L', 1), ('R', -1)):
        sh, el, wr, ha = j('shoulder' + S_), j('elbow' + S_), j('wrist' + S_), j('hand' + S_)
        S.ell(sh + (s * 0.012, 0, 0.0), (0.066, 0.068, 0.066), 0.025)
        S.cone(sh, el, 0.056, 0.044, 0.02)
        S.ell(sh * 0.55 + el * 0.45 + (0, -0.012, 0), (0.046, 0.047, 0.085), 0.02, (0, s * 0.4, 0))
        S.cone(el, wr, 0.044, 0.03, 0.02)
        S.ell(el * 0.7 + wr * 0.3 + (0, -0.004, 0), (0.044, 0.042, 0.08), 0.02, (0, s * 0.35, 0))
        # main décharnée : paume, doigts crochus, pouce
        pa = wr * 0.6 + ha * 0.4
        S.ell(pa, (0.014, 0.038, 0.048), 0.012, (0, s * 0.3, 0))
        for f in range(4):
            base = wr * 0.32 + ha * 0.68 + (s * 0.002, -0.026 + f * 0.017, 0)
            mid = base + (s * 0.012, -0.006, -0.036)
            tip = mid + (s * -0.002, -0.014, -0.026)
            S.cone(base, mid, 0.0085, 0.0072, 0.006)
            S.cone(mid, tip, 0.0072, 0.0048, 0.004)
        tb = wr * 0.75 + ha * 0.25 + (0, -0.03, 0)
        S.cone(tb, tb + (s * 0.004, -0.04, -0.03), 0.01, 0.006, 0.008)
        # jambes
        th, kn, an, to = j('thigh' + S_), j('knee' + S_), j('ankle' + S_), j('toe' + S_)
        S.cone(th, kn, 0.085, 0.058, 0.03)
        S.ell(th * 0.55 + kn * 0.45 + (0, -0.018, 0), (0.07, 0.068, 0.16), 0.03)
        S.ell(kn + (0, -0.018, 0.0), (0.042, 0.035, 0.04), 0.015)
        S.cone(kn, an, 0.054, 0.04, 0.02)
        S.ell(kn * 0.68 + an * 0.32 + (0, 0.028, 0), (0.052, 0.054, 0.11), 0.02)
        # chaussures
        S.cone(an + (0, 0.035, -0.045), to + (0, 0.0, 0.0), 0.042, 0.032, 0.02)
        S.ell(an + (0, 0.0, -0.025), (0.045, 0.06, 0.055), 0.02)
        S.ell(to + (0, 0.0, -0.005), (0.042, 0.05, 0.026), 0.015)
    # tête : crâne, face, mâchoire ouverte, pommettes, arcades, nez, oreilles, orbites et bouche creusées
    S.ell((0, 0.014, 1.688), (0.073, 0.093, 0.092), 0.03)
    S.ell((0, -0.03, 1.64), (0.064, 0.064, 0.06), 0.03)
    S.ell((0, -0.04, 1.584), (0.054, 0.058, 0.028), 0.02, (0.4, 0, 0))
    S.ell((0, -0.07, 1.575), (0.03, 0.02, 0.018), 0.015)                  # menton
    for s in (1, -1):
        S.ell((s * 0.05, -0.058, 1.648), (0.022, 0.022, 0.016), 0.012)
        S.ell((s * 0.074, 0.006, 1.664), (0.01, 0.02, 0.03), 0.006)
        S.ell((s * 0.046, -0.04, 1.6), (0.012, 0.03, 0.02), 0.012)       # coins de la mâchoire
    S.cone((-0.042, -0.08, 1.697), (0.042, -0.08, 1.697), 0.011, 0.011, 0.02)
    S.cone((0, -0.09, 1.69), (0, -0.103, 1.648), 0.007, 0.011, 0.012)
    for s in (1, -1):
        S.ell((s * 0.05, -0.062, 1.615), (0.016, 0.01, 0.018), 0.012, sub=True)   # joues creuses
        S.cone((s * 0.012, 0.0, 1.43), (s * 0.03, -0.05, 1.56), 0.008, 0.007, 0.012)  # tendons du cou
    for i in range(6):                                                             # dents
        x = (i - 2.5) * 0.0088
        S.ell((x, -0.086 + abs(x) * 0.5, 1.612), (0.004, 0.004, 0.0055), 0.003)
        S.ell((x, -0.083 + abs(x) * 0.5, 1.592), (0.0038, 0.004, 0.005), 0.003)
    for s in (1, -1):
        S.ell((s * 0.031, -0.092, 1.672), (0.02, 0.02, 0.017), 0.01, sub=True)
    S.ell((0, -0.09, 1.602), (0.031, 0.034, 0.02), 0.008, sub=True)
    S.ell((0, -0.1, 1.648), (0.007, 0.01, 0.008), 0.004, sub=True)       # nez rongé
    return S.mesh(name)


def to_mesh(ob, name):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.ops.object.convert(target='MESH')
    m = bpy.context.view_layer.objects.active
    m.name = name
    return m


def remesh(ob, voxel):
    mod = ob.modifiers.new('rm', 'REMESH'); mod.mode = 'VOXEL'; mod.voxel_size = voxel; mod.use_smooth_shade = True
    apply_mods(ob)


def smooth_mod(ob, factor=0.5, it=4):
    mod = ob.modifiers.new('sm', 'SMOOTH'); mod.factor = factor; mod.iterations = it
    apply_mods(ob)


def detail(ob):
    """Plis de peau, os sous la peau, chairs rongées : déplacements par bruits (version fine seulement)."""
    tx = bpy.data.textures.new('skin_n', 'CLOUDS'); tx.noise_scale = 0.012; tx.noise_depth = 3
    d = ob.modifiers.new('d1', 'DISPLACE'); d.texture = tx; d.strength = 0.0025; d.texture_coords = 'GLOBAL'
    tx2 = bpy.data.textures.new('rot', 'VORONOI'); tx2.noise_scale = 0.06; tx2.distance_metric = 'DISTANCE'
    d2 = ob.modifiers.new('d2', 'DISPLACE'); d2.texture = tx2; d2.strength = -0.006; d2.texture_coords = 'GLOBAL'; d2.mid_level = 0.75
    apply_mods(ob)


# ------------------------------------------------------------------ peau et vêtements (nœuds, cuits)
def zombie_material(variant):
    m, nt, b = new_mat('zmat_' + variant)
    geo = nt.nodes.new('ShaderNodeNewGeometry')
    sep = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(geo.outputs['Position'], sep.inputs[0])
    X, Y, Zc = sep.outputs[0], sep.outputs[1], sep.outputs[2]

    def band(val, lo, hi, soft=0.01):
        a = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(val, a.inputs[0])
        a.inputs[1].default_value = lo - soft; a.inputs[2].default_value = lo + soft
        b_ = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(val, b_.inputs[0])
        b_.inputs[1].default_value = hi + soft; b_.inputs[2].default_value = hi - soft
        return mul(nt, a.outputs[0], b_.outputs[0])

    absx = nt.nodes.new('ShaderNodeMath'); absx.operation = 'ABSOLUTE'; nt.links.new(X, absx.inputs[0])
    tear = noise(nt, 9, 4, 0.7, 'Object')        # bords déchirés
    tearv = mul(nt, tear.outputs['Fac'], 0.12)
    zt = nt.nodes.new('ShaderNodeMath'); zt.operation = 'ADD'; nt.links.new(Zc, zt.inputs[0]); nt.links.new(tearv, zt.inputs[1])
    Zn = zt.outputs[0]
    # vêtements selon la variante
    V_ = {
        'civil':   dict(shirt=(0.2, 0.24, 0.3), pants=(0.13, 0.1, 0.07), shirt_tex='denim_fabric', pants_tex='denim_fabric', sleeves=1.2),
        'soldier': dict(shirt=(0.22, 0.24, 0.13), pants=(0.19, 0.2, 0.12), shirt_tex='denim_fabric', pants_tex='denim_fabric', sleeves=0.85),
        'worker':  dict(shirt=(0.28, 0.07, 0.05), pants=(0.09, 0.11, 0.16), shirt_tex='denim_fabric', pants_tex='denim_fabric', sleeves=1.02),
    }[variant]
    shirt = band(Zn, 1.0, 1.52, 0.004)
    arms_cut = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(absx.outputs[0], arms_cut.inputs[0])
    arms_cut.inputs[1].default_value = 0.17
    arms_cut.inputs[2].default_value = 0.17 + 0.25 * (2 - V_['sleeves'])   # manches plus ou moins longues
    # manche : on garde le haut du bras ; la limite suit la hauteur sur le bras
    sleeve_z = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(Zn, sleeve_z.inputs[0])
    sleeve_z.inputs[1].default_value = 1.45 - 0.42 * V_['sleeves']; sleeve_z.inputs[2].default_value = 1.46 - 0.42 * V_['sleeves'] + 0.01
    on_arm = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(absx.outputs[0], on_arm.inputs[0]); on_arm.inputs[1].default_value = 0.17; on_arm.inputs[2].default_value = 0.2
    shirt_arm = mul(nt, on_arm.outputs[0], sleeve_z.outputs[0])
    torso_part = nt.nodes.new('ShaderNodeMath'); torso_part.operation = 'SUBTRACT'; torso_part.inputs[0].default_value = 1; nt.links.new(on_arm.outputs[0], torso_part.inputs[1])
    shirt_m = nt.nodes.new('ShaderNodeMath'); shirt_m.operation = 'ADD'
    nt.links.new(mul(nt, shirt, torso_part.outputs[0]), shirt_m.inputs[0]); nt.links.new(shirt_arm, shirt_m.inputs[1])
    # trou dans la chemise (ventre rongé)
    holes = noise(nt, 4.5, 2, 0.5, 'Object')
    hm = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(holes.outputs['Fac'], hm.inputs[0]); hm.inputs[1].default_value = 0.62; hm.inputs[2].default_value = 0.6
    shirt_f = mul(nt, shirt_m.outputs[0], hm.outputs[0])
    pants = band(Zn, 0.14, 1.03, 0.004)
    pants_f = pants
    boots = band(Zc, -0.1, 0.17, 0.005)
    # peau : gris-vert, marbrures violettes, veines, pourriture
    tc = nt.nodes.new('ShaderNodeTexCoord')
    nb = noise(nt, 6, 6, 0.6); nb2 = noise(nt, 22, 8, 0.7)
    vor = nt.nodes.new('ShaderNodeTexVoronoi'); vor.feature = 'DISTANCE_TO_EDGE'; vor.inputs['Scale'].default_value = 35
    nt.links.new(tc.outputs['Object'], vor.inputs['Vector'])
    veins = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(vor.outputs['Distance'], veins.inputs[0]); veins.inputs[1].default_value = 0.0; veins.inputs[2].default_value = 0.03
    skin = mix(nt, (0.19, 0.205, 0.16), (0.14, 0.13, 0.15), nb.outputs['Fac'])
    skin = mix(nt, skin, (0.26, 0.25, 0.2), mul(nt, nb2.outputs['Fac'], 0.5))
    skin = mix(nt, skin, (0.07, 0.06, 0.1), mul(nt, mixf(nt, 1, 0, veins.outputs[0]), 0.45))
    rot = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(nb2.outputs['Fac'], rot.inputs[0]); rot.inputs[1].default_value = 0.6; rot.inputs[2].default_value = 0.68
    skin = mix(nt, skin, (0.12, 0.03, 0.025), mul(nt, rot.outputs[0], 0.85))
    # sang autour de la bouche, sur la poitrine, mains
    mouth = nt.nodes.new('ShaderNodeVectorMath'); mouth.operation = 'DISTANCE'
    nt.links.new(geo.outputs['Position'], mouth.inputs[0]); mouth.inputs[1].default_value = (0, -0.1, 1.58)
    mb_ = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(mouth.outputs['Value'], mb_.inputs[0]); mb_.inputs[1].default_value = 0.08; mb_.inputs[2].default_value = 0.02
    blood_n = noise(nt, 14, 5, 0.7)
    bl = mul(nt, mb_.outputs[0], mixf(nt, 0.4, 1.4, blood_n.outputs['Fac']))
    chest = nt.nodes.new('ShaderNodeVectorMath'); chest.operation = 'DISTANCE'
    nt.links.new(geo.outputs['Position'], chest.inputs[0]); chest.inputs[1].default_value = (0.02, -0.15, 1.36)
    cb = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(chest.outputs['Value'], cb.inputs[0]); cb.inputs[1].default_value = 0.22; cb.inputs[2].default_value = 0.05
    bl2 = mul(nt, cb.outputs[0], mixf(nt, 0.0, 1.6, blood_n.outputs['Fac']))
    # tissus
    def fabric(col, tex, scale=26):
        mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (scale, scale, scale)
        nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
        im = nt.nodes.new('ShaderNodeTexImage'); im.image = bpy.data.images.load(tex_path(tex), check_existing=True); im.projection = 'BOX'; im.projection_blend = 0.3
        nt.links.new(mp.outputs[0], im.inputs['Vector'])
        sat = nt.nodes.new('ShaderNodeHueSaturation'); sat.inputs['Saturation'].default_value = 0.0
        nt.links.new(im.outputs['Color'], sat.inputs['Color'])
        c = mix(nt, sat.outputs['Color'], (*[min(1, k * 2.2) for k in col], 1), 1.0, 'MULTIPLY')
        dirt = noise(nt, 5, 5, 0.6)
        c = mix(nt, c, (0.06, 0.045, 0.03), mul(nt, dirt.outputs['Fac'], 0.55))
        return c
    shirt_c = fabric(V_['shirt'], V_['shirt_tex'])
    pants_c = fabric(V_['pants'], V_['pants_tex'], 20)
    boot_c = mix(nt, (0.035, 0.025, 0.02), (0.08, 0.06, 0.045), nb.outputs['Fac'])
    # boue sur le bas
    mud = nt.nodes.new('ShaderNodeMapRange'); nt.links.new(Zc, mud.inputs[0]); mud.inputs[1].default_value = 0.45; mud.inputs[2].default_value = 0.05
    col = skin
    col = mix(nt, col, shirt_c, shirt_f)
    col = mix(nt, col, pants_c, pants_f)
    col = mix(nt, col, boot_c, boots)
    col = mix(nt, col, (0.09, 0.065, 0.04), mul(nt, mud.outputs[0], mixf(nt, 0.2, 0.9, nb.outputs['Fac'])))
    col = mix(nt, col, (0.16, 0.012, 0.01), bl)
    col = mix(nt, col, (0.13, 0.01, 0.008), mul(nt, bl2, 0.8))
    nt.links.new(col, b.inputs['Base Color'])
    # rugosité : peau grasse et sang luisants, tissus mats
    r = mixf(nt, 0.5, 0.88, mixf(nt, 0, 1, shirt_f))
    r = mixf(nt, r, 0.3, bl)
    nt.links.new(r, b.inputs['Roughness'])
    b.inputs['Metallic'].default_value = 0
    return m


# ------------------------------------------------------------------ squelette et poids
def armature():
    ad = bpy.data.armatures.new('rig')
    ob = link(bpy.data.objects.new('rig', ad))
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    eb = {}
    for name, h, t, par in BONES:
        b = ad.edit_bones.new(name)
        b.head = J[h]; b.tail = J[t]
        if par:
            b.parent = eb[par]
            b.use_connect = (V(J[h]) - eb[par].tail).length < 1e-4
        eb[name] = b
    # mâchoire
    b = ad.edit_bones.new('jaw'); b.head = (0, 0.0, 1.62); b.tail = (0, -0.09, 1.585); b.parent = eb['head']
    # rouleau des orteils / racine
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob


def skin_to(body, rig):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    body.select_set(True); rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    # la mâchoire : sommets bas du visage
    vg = body.vertex_groups.get('jaw') or body.vertex_groups.new(name='jaw')
    hg = body.vertex_groups.get('head')
    for v in body.data.vertices:
        p = v.co
        if p.z < 1.615 and p.z > 1.545 and p.y < -0.02 and abs(p.x) < 0.075:
            w = min(1, (1.615 - p.z) / 0.03)
            vg.add([v.index], w, 'REPLACE')
            if hg:
                hg.add([v.index], 1 - w, 'REPLACE')


# ------------------------------------------------------------------ animations (images clés sur les os)
def pose_action(rig, name, frames, keys, loop=True):
    """keys : {image: {os: (rx, ry, rz) en degrés ou ('loc', (x, y, z))}} ; racine = os 'hips' (rotation + 'hipsloc')."""
    act = bpy.data.actions.new(name)
    rig.animation_data_create()
    rig.animation_data.action = act
    pb = rig.pose.bones
    for b in pb:
        b.rotation_mode = 'XYZ'
    allb = set()
    for f, d in keys.items():
        allb |= set(d)
    for f in sorted(keys):
        d = keys[f]
        for bn in allb:
            if bn == 'hipsloc':
                continue
            b = pb[bn]
            r = d.get(bn)
            if r is None:
                continue
            b.rotation_euler = [math.radians(a) for a in r]
            b.keyframe_insert('rotation_euler', frame=f)
        if 'hipsloc' in d:
            pb['hips'].location = d['hipsloc']
            pb['hips'].keyframe_insert('location', frame=f)
    # boucle : la dernière image = la première
    for fc in act.fcurves if hasattr(act, 'fcurves') else []:
        for kp in fc.keyframe_points:
            kp.interpolation = 'BEZIER'
    act.use_fake_user = True
    trk = rig.animation_data.nla_tracks.new(); trk.name = name
    st = trk.strips.new(name, 1, act)
    rig.animation_data.action = None
    return act


def anims(rig):
    def cyc(n, fn):
        """n images : fn(phase 0..1) → dict ; boucle fermée."""
        return {1 + i * (n // 8): fn(i / 8) for i in range(9)}
    S = math.sin; C = math.cos; T = 2 * math.pi

    # marche traînante : bras tendus en avant, jambe droite qui traîne, buste penché et qui oscille
    def walk(p):
        a = T * p
        return {
            'hips': (8, 0, 6 * S(a)), 'hipsloc': (0.03 * S(a), 0, 0.015 * abs(C(a)) - 0.02),
            'spine': (10 + 3 * S(2 * a), 4 * S(a), -5 * S(a)), 'chest': (8, 0, -4 * S(a)),
            'neck': (-14, 0, 8 + 4 * S(a)), 'head': (-10 + 4 * S(2 * a), 0, 14),
            'upperarmL': (-75 + 6 * S(a), 0, 22 - 4 * S(a)), 'forearmL': (-14 + 5 * S(a + 1), 0, 0), 'handL': (10, 0, 0),
            'upperarmR': (-62 - 6 * S(a), 0, -24 + 4 * S(a)), 'forearmR': (-26 + 5 * S(a), 0, 0), 'handR': (16, 0, 0),
            'clavL': (0, 0, 6), 'clavR': (0, 0, -4),
            'thighL': (-28 * S(a) - 6, 0, 2), 'shinL': (max(0, 40 * S(a + 1.3)) + 6, 0, 0), 'footL': (6 * S(a), 0, 0),
            'thighR': (18 * S(a) - 4, 0, -4), 'shinR': (max(0, 18 * S(a - 1.9)) + 3, 0, 0), 'footR': (-10, 0, 8),
        }

    def run(p):
        a = T * p
        return {
            'hips': (22, 0, 8 * S(a)), 'hipsloc': (0, 0, 0.04 * abs(C(a)) - 0.06),
            'spine': (14, 8 * S(a), -8 * S(a)), 'chest': (10, 0, -6 * S(a)),
            'neck': (-22, 0, 6 * S(a)), 'head': (-18, 0, 8),
            'upperarmL': (-40 + 55 * S(a), 0, 14), 'forearmL': (-50, 0, 0), 'handL': (14, 0, 0),
            'upperarmR': (-40 - 55 * S(a), 0, -14), 'forearmR': (-50, 0, 0), 'handR': (14, 0, 0),
            'thighL': (-50 * S(a) - 18, 0, 0), 'shinL': (max(0, 75 * S(a + 1.2)) + 12, 0, 0), 'footL': (12 * S(a), 0, 0),
            'thighR': (50 * S(a) - 18, 0, 0), 'shinR': (max(0, 75 * S(a + 1.2 + math.pi)) + 12, 0, 0), 'footR': (-12 * S(a), 0, 0),
        }

    def attack(p):
        # bras qui montent puis frappent vers le bas, le buste suit
        k = p
        up = math.sin(min(1, k / 0.45) * math.pi / 2) if k < 0.45 else 1 - (k - 0.45) / 0.55
        strike = 0 if k < 0.45 else math.sin(min(1, (k - 0.45) / 0.25) * math.pi / 2) * (1 - max(0, (k - 0.7) / 0.3))
        return {
            'hips': (10 + 8 * strike, 0, 0), 'hipsloc': (0, 0, -0.02),
            'spine': (8 - 10 * up + 22 * strike, 0, 0), 'chest': (6 - 6 * up + 14 * strike, 0, 0),
            'neck': (-10, 0, 0), 'head': (-14 + 10 * strike, 0, 0),
            'upperarmL': (-80 - 70 * up + 60 * strike, 0, 26 - 10 * strike), 'forearmL': (-30 - 20 * up, 0, 0), 'handL': (10, 0, 0),
            'upperarmR': (-70 - 80 * up + 70 * strike, 0, -26 + 10 * strike), 'forearmR': (-36 - 20 * up, 0, 0), 'handR': (10, 0, 0),
            'thighL': (-14 - 8 * strike, 0, 2), 'shinL': (14, 0, 0), 'footL': (0, 0, 0),
            'thighR': (10, 0, -4), 'shinR': (6, 0, 0), 'footR': (-8, 0, 0),
        }

    def die(p):
        # tombe en arrière : genoux qui lâchent, buste qui part, bras qui battent
        k = min(1, p * 1.25)
        e = k * k * (3 - 2 * k)
        return {
            'hips': (-80 * e, 0, 12 * e), 'hipsloc': (0.0, 0.25 * e, -0.82 * e),
            'spine': (-10 * e, 0, 6 * e), 'chest': (-6 * e, 0, 0), 'neck': (14 * e, 0, 0), 'head': (24 * e, 0, 20 * e),
            'upperarmL': (-60 + 30 * e, 0, 30 + 50 * e), 'forearmL': (-20 - 30 * e, 0, 0), 'handL': (0, 0, 0),
            'upperarmR': (-60 + 40 * e, 0, -30 - 40 * e), 'forearmR': (-30 - 10 * e, 0, 0), 'handR': (0, 0, 0),
            'thighL': (-10 + 70 * e, 0, 10 * e), 'shinL': (10 + 20 * e, 0, 0), 'footL': (0, 0, 0),
            'thighR': (60 * e, 0, -14 * e), 'shinR': (40 * e, 0, 0), 'footR': (0, 0, 0),
        }

    def die2(p):
        # s'effondre en avant sur les genoux puis à plat
        k = min(1, p * 1.2)
        e = k * k * (3 - 2 * k)
        e1 = min(1, k * 2); e2 = max(0, k * 2 - 1)
        return {
            'hips': (40 * e1 + 45 * e2, 0, 0), 'hipsloc': (0, -0.25 * e2, -0.45 * e1 - 0.38 * e2),
            'spine': (20 * e, 0, 0), 'chest': (10 * e, 0, 0), 'neck': (-20 * e, 0, 0), 'head': (-20 * e, 0, 30 * e2),
            'upperarmL': (-70 - 60 * e2, 0, 20), 'forearmL': (-20, 0, 0), 'handL': (0, 0, 0),
            'upperarmR': (-60 - 70 * e2, 0, -20), 'forearmR': (-20, 0, 0), 'handR': (0, 0, 0),
            'thighL': (-80 * e1 + 70 * e2, 0, 0), 'shinL': (110 * e1 - 100 * e2, 0, 0), 'footL': (20 * e1, 0, 0),
            'thighR': (-80 * e1 + 70 * e2, 0, 0), 'shinR': (110 * e1 - 100 * e2, 0, 0), 'footR': (20 * e1, 0, 0),
        }

    def rise(p):
        # sort de terre : bras qui griffent vers le haut et qui tirent le corps
        a = T * p * 1.5
        return {
            'hips': (30 * (1 - p), 0, 0), 'hipsloc': (0, 0, 0),
            'spine': (30 * (1 - p) + 10, 0, 6 * S(a)), 'chest': (10, 0, 0), 'neck': (-10, 0, 0), 'head': (20 * (1 - p) - 10, 0, 0),
            'upperarmL': (-150 + 90 * p + 20 * S(a), 0, 20), 'forearmL': (-30 - 30 * abs(S(a)), 0, 0), 'handL': (20, 0, 0),
            'upperarmR': (-140 + 80 * p - 20 * S(a), 0, -20), 'forearmR': (-30 - 30 * abs(C(a)), 0, 0), 'handR': (20, 0, 0),
            'thighL': (-50 * (1 - p), 0, 0), 'shinL': (60 * (1 - p), 0, 0), 'footL': (0, 0, 0),
            'thighR': (-30 * (1 - p), 0, 0), 'shinR': (40 * (1 - p), 0, 0), 'footR': (0, 0, 0),
        }

    def hit(p):
        e = math.sin(p * math.pi)
        return {'hips': (8 - 6 * e, 0, 0), 'hipsloc': (0, 0.06 * e, -0.02), 'spine': (10 - 22 * e, 0, 8 * e), 'chest': (8 - 14 * e, 0, 0), 'neck': (-14 + 20 * e, 0, 0), 'head': (-10 + 18 * e, 0, 10)}

    def idle(p):
        a = T * p
        return {
            'hips': (8, 0, 3 * S(a)), 'hipsloc': (0, 0, -0.02), 'spine': (10 + 2 * S(a), 0, 0), 'chest': (8, 0, 0),
            'neck': (-14, 0, 6 * S(a)), 'head': (-8, 0, 16 + 6 * S(a)),
            'upperarmL': (-20 + 4 * S(a), 0, 14), 'forearmL': (-16, 0, 0), 'upperarmR': (-14, 0, -12), 'forearmR': (-24, 0, 0),
            'thighL': (-4, 0, 2), 'shinL': (6, 0, 0), 'thighR': (2, 0, -3), 'shinR': (4, 0, 0),
        }

    def seq(n, fn, steps=12):
        return {1 + round(i * (n - 1) / steps): fn(i / steps) for i in range(steps + 1)}

    pose_action(rig, 'walk', 36, cyc(36, walk))
    pose_action(rig, 'run', 18, {1 + round(i * 17 / 8): run(i / 8) for i in range(9)})
    pose_action(rig, 'attack', 28, seq(28, attack))
    pose_action(rig, 'die', 30, seq(30, die), loop=False)
    pose_action(rig, 'die2', 34, seq(34, die2), loop=False)
    pose_action(rig, 'rise', 38, seq(38, rise), loop=False)
    pose_action(rig, 'hit', 9, seq(9, hit, 6), loop=False)
    pose_action(rig, 'idle', 48, {1 + i * 6: idle(i / 8) for i in range(9)})


def main():
    reset()
    random.seed(4)
    # version fine (détails) et version jeu
    hi = body_sdf(0.0035, 'hi')
    smooth_mod(hi, 0.4, 2); detail(hi)
    lo = body_sdf(0.008, 'zombie')
    smooth_mod(lo, 0.5, 3)
    dec = lo.modifiers.new('dec', 'DECIMATE'); dec.ratio = 0.22; apply_mods(lo)
    for p in lo.data.polygons:
        p.use_smooth = True
    print('tris', sum(len(p.vertices) - 2 for p in lo.data.polygons))
    # yeux : deux petites sphères lumineuses au fond des orbites
    eyes = []
    for s in (1, -1):
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=0.011)
        for v in bm.verts:
            v.co += V((s * 0.033, -0.093, 1.668))
        eyes.append(mesh_from_bm('eye', bm))
    uv_unwrap(lo, 0.004)
    # cuisson : couleur de chaque variante + normales depuis la version fine + occlusion
    sc = bpy.context.scene
    sc.cycles.samples = 8
    size = 1024 if PREVIEW else 2048
    nor = bpy.data.images.new('z_nor', size, size); nor.colorspace_settings.name = 'Non-Color'
    m0 = zombie_material('civil')
    lo.data.materials.append(m0)
    nt = m0.node_tree; n = nt.nodes.new('ShaderNodeTexImage'); n.image = nor; nt.nodes.active = n
    for o in sc.objects:
        o.select_set(False)
    hi.select_set(True); lo.select_set(True); sc.view_layers[0].objects.active = lo
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = 0.02
    sc.render.bake.max_ray_distance = 0.05
    sc.render.bake.margin = 8
    bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT', use_clear=True)
    sc.render.bake.use_selected_to_active = False
    ao = bpy.data.images.new('z_ao', size // 2, size // 2); ao.colorspace_settings.name = 'Non-Color'
    hi.hide_render = True
    for o in sc.objects:
        o.select_set(False)
    lo.select_set(True)
    n.image = ao
    sc.cycles.samples = 32
    bpy.ops.object.bake(type='AO', use_clear=True)
    import numpy as np
    from PIL import Image

    def save(img, path, srgb=False, chan=None):
        a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)[..., :3]
        a = np.clip(a, 0, 1)
        if srgb:
            a = np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)
        Image.fromarray((np.flipud(a) * 255 + 0.5).astype(np.uint8)).save(path)
        return a
    save(nor, TMP / 'nor.png')
    aoa = save(ao, TMP / 'ao.png')
    sc.cycles.samples = 4
    for var in ('civil', 'soldier', 'worker'):
        mv = zombie_material(var)
        lo.data.materials[0] = mv
        nt = mv.node_tree; nn = nt.nodes.new('ShaderNodeTexImage'); nt.nodes.active = nn
        col = bpy.data.images.new('z_col_' + var, size, size, float_buffer=True); nn.image = col
        bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'}, use_clear=True)
        save(col, TMP / f'col_{var}.png', srgb=True)
        rough = bpy.data.images.new('z_r_' + var, size // 2, size // 2); rough.colorspace_settings.name = 'Non-Color'; nn.image = rough
        bpy.ops.object.bake(type='ROUGHNESS', use_clear=True)
        ra = save(rough, TMP / f'rough_{var}.png')
        a = np.stack([0.3 + 0.7 * aoa[..., 0], ra[..., 0], np.zeros_like(ra[..., 0])], -1)
        Image.fromarray((np.flipud(np.flipud(a)) * 255 + 0.5).astype(np.uint8)).save(TMP / f'arm_{var}.png')
    bpy.data.objects.remove(hi, do_unlink=True)
    # matériau final (variante civile ; les autres couleurs sont des images à part)
    fm, nt, b = new_mat('zombie')
    ic = nt.nodes.new('ShaderNodeTexImage'); ic.image = bpy.data.images.load(str(TMP / 'col_civil.png')); nt.links.new(ic.outputs[0], b.inputs['Base Color'])
    ia = nt.nodes.new('ShaderNodeTexImage'); ia.image = bpy.data.images.load(str(TMP / 'arm_civil.png')); ia.image.colorspace_settings.name = 'Non-Color'
    sp = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(ia.outputs[0], sp.inputs[0]); nt.links.new(sp.outputs[1], b.inputs['Roughness'])
    inr = nt.nodes.new('ShaderNodeTexImage'); inr.image = bpy.data.images.load(str(TMP / 'nor.png')); inr.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(inr.outputs[0], nm.inputs['Color']); nt.links.new(nm.outputs[0], b.inputs['Normal'])
    lo.data.materials.clear(); lo.data.materials.append(fm)
    em = plain_mat('eyes', (1.0, 0.75, 0.3), 0.3, emit=(1.0, 0.62, 0.18), emit_str=6)
    for e in eyes:
        e.data.materials.append(em)
    # squelette
    rig = armature()
    for e in eyes:
        e.parent = rig; e.parent_type = 'BONE'; e.parent_bone = 'head'
        e.matrix_parent_inverse = (rig.matrix_world @ mathutils.Matrix.Translation(rig.data.bones['head'].tail_local)).inverted()
    skin_to(lo, rig)
    anims(rig)
    for e in eyes:
        e.name = 'eye'
    path = OUT / 'zombie.glb'
    for o in sc.objects:
        o.select_set(False)
    rig.select_set(True); lo.select_set(True)
    for e in eyes:
        e.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', use_selection=True, export_animations=True,
                              export_animation_mode='NLA_TRACKS', export_image_format='WEBP', export_image_quality=86,
                              export_skins=True, export_yup=True, export_def_bones=False, export_optimize_animation_size=True)
    print('→', path, f'{path.stat().st_size / 1024:.0f} Ko')
    # couleurs des autres variantes, en webp à côté
    for var in ('civil', 'soldier', 'worker'):
        Image.open(TMP / f'col_{var}.png').save(OUT / f'zombie_{var}_col.webp', quality=86)
        Image.open(TMP / f'arm_{var}.png').save(OUT / f'zombie_{var}_arm.webp', quality=86)


def shape_preview(out):
    reset()
    lo = body_sdf(0.006, 'zombie'); smooth_mod(lo, 0.5, 3)
    for p in lo.data.polygons:
        p.use_smooth = True
    print('tris', sum(len(p.vertices) - 2 for p in lo.data.polygons))
    m = plain_mat('clay', (0.5, 0.48, 0.45), 0.6); lo.data.materials.append(m)
    sc = bpy.context.scene; sc.cycles.samples = 16; sc.render.resolution_x = 1200; sc.render.resolution_y = 900
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[1].default_value = 0.5
    L = bpy.data.lights.new('k', 'SUN'); L.energy = 4; lo_ = link(bpy.data.objects.new('k', L)); lo_.rotation_euler = (math.radians(40), math.radians(-20), math.radians(-30))
    for i, (loc, rot) in enumerate([((0, -4, 1.0), (90, 0, 0)), ((4, 0, 1.0), (90, 0, 90))]):
        pass
    d = lo.copy(); d.data = lo.data; link(d); d.rotation_euler = (0, 0, math.radians(90)); d.location = (0.7, 0, 0)
    h = lo.copy(); h.data = lo.data; link(h); h.location = (-1.05, 0, 0.95 - 1.64 * 3.2); h.scale = (3.2, 3.2, 3.2)
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 2.6
    co = link(bpy.data.objects.new('c', cam)); sc.camera = co; co.location = (-0.1, -5, 0.95); co.rotation_euler = (math.radians(90), 0, 0)
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)


if '--shape' in sys.argv:
    shape_preview(sys.argv[-1])
else:
    main()
