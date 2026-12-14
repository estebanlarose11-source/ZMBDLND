#!/usr/bin/env python3
"""Les mains et avant-bras du joueur (vue à la 1re personne) : mains nues un peu sales, manches de vareuse en laine.

    python3 art/hands.py   → assets/models/arms.glb  (objets arm_grip, arm_gripL, arm_support)

arm_grip : main droite serrée sur une poignée verticale (axe Z), origine au centre de la poignée, l'index sur la détente.
arm_gripL : la même pour la main gauche (poignée avant de la Thompson).
arm_support : main gauche sous un garde-main horizontal (axe Y), origine au centre du garde-main.
"""
import sys, math, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy, mathutils
import numpy as np
from kit import *
from sdf import SDF

V = np.array


def arc(cx, cz, R, a0, a1, z):
    return [(R * math.cos(a), R * math.sin(a)) for a in np.linspace(a0, a1, 4)]


def grip_hand(S):
    """Main droite autour d'une poignée verticale de ~16 mm de demi-épaisseur."""
    # paume sur le côté droit / arrière de la poignée
    S.ell((0.027, -0.016, -0.03), (0.017, 0.03, 0.046), 0.02, (0, 0, 0.5))
    S.ell((0.012, -0.03, -0.05), (0.02, 0.022, 0.03), 0.02)
    R = 0.026
    for i, z in enumerate((-0.012, -0.034, -0.056, -0.076)):
        r = 0.0095 - i * 0.0006
        a0, a1 = math.radians(-35), math.radians(205 - i * 6)
        pts = [(R * math.cos(a), R * math.sin(a), z) for a in np.linspace(a0, a1, 5)]
        pts[0] = (0.03, -0.012, z)
        for k in range(4):
            S.cone(pts[k], pts[k + 1], r * (1 - 0.08 * k), r * (1 - 0.08 * (k + 1)), 0.006)
    # index tendu vers la détente
    S.cone((0.03, -0.005, 0.008), (0.024, 0.02, 0.006), 0.009, 0.0085, 0.008)
    S.cone((0.024, 0.02, 0.006), (0.008, 0.034, -0.002), 0.0085, 0.0078, 0.006)
    S.cone((0.008, 0.034, -0.002), (-0.002, 0.034, -0.014), 0.0078, 0.007, 0.005)
    # pouce sur le côté gauche, vers le haut
    S.cone((0.02, -0.04, -0.02), (-0.006, -0.03, 0.006), 0.012, 0.01, 0.012)
    S.cone((-0.006, -0.03, 0.006), (-0.022, -0.008, 0.012), 0.01, 0.0085, 0.006)
    # poignet et avant-bras (peau jusqu'à la manche)
    S.cone((0.024, -0.045, -0.06), (0.06, -0.13, -0.12), 0.026, 0.03, 0.03)


def support_hand(S):
    """Main gauche sous un garde-main horizontal (axe Y) d'environ 22 mm de rayon."""
    S.ell((0.004, -0.004, -0.032), (0.038, 0.046, 0.016), 0.02, (0, 0.25, 0))
    R = 0.03
    for i, y in enumerate((-0.03, -0.011, 0.008, 0.026)):
        r = 0.0092 - i * 0.0005
        pts = [(R * math.cos(a), y + 0.004 * k, R * math.sin(a)) for k, a in enumerate(np.linspace(math.radians(-80), math.radians(25 - i * 5), 5))]
        for k in range(4):
            S.cone(pts[k], pts[k + 1], r * (1 - 0.08 * k), r * (1 - 0.08 * (k + 1)), 0.006)
    # pouce sur le côté gauche, vers l'avant
    S.cone((-0.03, -0.035, -0.022), (-0.034, 0.0, -0.002), 0.012, 0.01, 0.012)
    S.cone((-0.034, 0.0, -0.002), (-0.03, 0.026, 0.008), 0.01, 0.0085, 0.006)
    S.cone((-0.006, -0.05, -0.036), (-0.04, -0.14, -0.08), 0.026, 0.03, 0.03)


def sleeve(S, a, b):
    a, b = np.array(a), np.array(b)
    d = (b - a) / np.linalg.norm(b - a)
    S.cone(a, b, 0.045, 0.058, 0.01)
    S.cone(a - d * 0.005, a + d * 0.03, 0.05, 0.05, 0.008)     # revers de la manche
    for k in range(5):                                         # plis
        p = a + (b - a) * (0.2 + k * 0.15)
        S.ell(p, (0.06, 0.06, 0.012), 0.02)


def build_arm(kind, name):
    S = SDF(0.0022, lo=(-0.08, -0.5, -0.38), hi=(0.2, 0.06, 0.05)) if kind == 'grip' else SDF(0.0022, lo=(-0.24, -0.5, -0.33), hi=(0.06, 0.06, 0.05))
    (grip_hand if kind == 'grip' else support_hand)(S)
    hand = S.mesh(name + '_hand')
    if kind == 'grip':
        a, b = (0.055, -0.12, -0.11), (0.14, -0.42, -0.32)
    else:
        a, b = (-0.036, -0.13, -0.075), (-0.16, -0.43, -0.26)
    S2 = SDF(0.004, lo=(-0.26, -0.52, -0.4), hi=(0.24, 0.0, 0.0))
    sleeve(S2, a, b)
    sl = S2.mesh(name + '_sleeve')
    for o in (hand, sl):
        m = o.modifiers.new('sm', 'SMOOTH'); m.factor = 0.5; m.iterations = 3
        d = o.modifiers.new('dec', 'DECIMATE'); d.ratio = 0.18 if o is hand else 0.12
    hand.data.materials.append(M['skin']); sl.data.materials.append(M['wool'])
    ob = join([hand, sl], name)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


M = {}


def main():
    reset()
    m, nt, b = new_mat('skin')
    n = noise(nt, 30, 6, 0.6); n2 = noise(nt, 8, 4, 0.5)
    col = mix(nt, (0.42, 0.27, 0.19), (0.3, 0.18, 0.12), n2.outputs['Fac'])
    col = mix(nt, col, (0.13, 0.09, 0.06), mul(nt, n.outputs['Fac'], 0.45))
    e, bev = edge_mask(nt, 0.002)
    nt.links.new(col, b.inputs['Base Color']); b.inputs['Roughness'].default_value = 0.55
    b.inputs['Subsurface Weight'].default_value = 0.0
    M['skin'] = m
    M['wool'] = tex_mat('wool', 'denim_fabric', tint=(0.42, 0.42, 0.28), scale=30, rough=0.95)
    objs = []
    for kind, name in (('grip', 'arm_grip'), ('support', 'arm_support')):
        ob = build_arm(kind, name)
        bake_object(ob, name, 1024, 1024, samples=10)
        objs.append(ob)
    # main gauche sur poignée verticale = miroir de la droite
    gl = objs[0].copy(); gl.data = objs[0].data.copy(); link(gl); gl.name = 'arm_gripL'
    gl.scale = (-1, 1, 1)
    bpy.context.view_layer.objects.active = gl
    for o in bpy.context.scene.objects:
        o.select_set(False)
    gl.select_set(True)
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.flip_normals(); bpy.ops.object.mode_set(mode='OBJECT')
    objs.append(gl)
    export(objs, OUT / 'arms.glb')


main()
