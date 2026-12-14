#!/usr/bin/env python3
"""Les armes de ZMBLAND modélisées dans Blender (silhouettes et dimensions des vraies armes de 1940), cuites et exportées.

    python3 art/guns.py [id …]      → assets/models/gun_<id>.glb

Chaque arme : origine sur la queue de détente, +Y = bouche du canon. Repères (vides) : muzzle (bouche),
rh (main droite sur la poignée), lh (main gauche), sight (ligne de visée : hausse et guidon alignés).
"""
import sys, math, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy
from kit import *

M = {}


def mats():
    M['blued'] = metal_mat('blued')
    M['park'] = metal_mat('park', base=(0.05, 0.052, 0.05), wear=(0.32, 0.32, 0.33), rough=0.62, scale=90)
    M['dark'] = metal_mat('dark', base=(0.018, 0.018, 0.02), wear=(0.3, 0.3, 0.31), rough=0.45)
    M['wood'] = wood_mat('wood', tint=(0.62, 0.3, 0.15))
    M['wood2'] = wood_mat('wood2', tint=(0.42, 0.2, 0.1), rough=0.38)
    M['woodL'] = wood_mat('woodL', tint=(0.8, 0.5, 0.28), rough=0.5)
    M['bake'] = plain_mat('bakelite', (0.07, 0.03, 0.017), 0.32)
    M['brass'] = metal_mat('brass', base=(0.55, 0.38, 0.13), wear=(0.85, 0.7, 0.4), rough=0.3, wear_amt=0.6)
    M['copper'] = metal_mat('copper', base=(0.5, 0.2, 0.1), wear=(0.9, 0.5, 0.35), rough=0.28)
    M['olive'] = metal_mat('olive', paint=(0.17, 0.19, 0.11), wear=(0.35, 0.35, 0.36), rough=0.65)
    M['leather'] = tex_mat('leather', 'fabric_leather_02', tint=(0.55, 0.35, 0.22), scale=12)
    M['glass'] = plain_mat('glass', (0.3, 0.7, 0.9), 0.05, 0, emit=(0.4, 0.95, 1.0), emit_str=0)


def trigger(y0=0.0, z0=0.0, big=1.0, mat='blued'):
    """Queue de détente + pontet (tube plié)."""
    s = big
    t = prof('trig', [(y0 - 0.004 * s, z0 + 0.006), (y0 + 0.004 * s, z0 + 0.006), (y0 + 0.001 * s, z0 - 0.012 * s, 0.006), (y0 - 0.006 * s, z0 - 0.022 * s)], 0.005, M['dark'], bev=0.0006)
    g = path_tube('guard', [(0, y0 - 0.03 * s, z0 + 0.004), (0, y0 - 0.032 * s, z0 - 0.022 * s), (0, y0 - 0.005 * s, z0 - 0.034 * s), (0, y0 + 0.028 * s, z0 - 0.028 * s), (0, y0 + 0.034 * s, z0 + 0.004)], 0.0032, M[mat])
    g.scale = (1.9, 1, 1)
    return [t, g]


def sight_post(y, z, mat, h=0.012, w=0.003):
    return prof('fs', [(y - 0.004, z), (y + 0.004, z), (y + 0.0015, z + h), (y - 0.0015, z + h)], w, M[mat], bev=0.0004)


def fins(name, y0, y1, n, r_in, r_out, z, mat):
    pr = []
    step = (y1 - y0) / n
    for i in range(n):
        a = y0 + i * step
        pr += [(a, r_in), (a + step * 0.12, r_out), (a + step * 0.42, r_out), (a + step * 0.54, r_in)]
    pr.append((y1, r_in))
    return lathe(name, pr, M[mat], z, seg=28)


# ------------------------------------------------------------------ Thompson M1928
def thompson():
    P = []
    Z = 0.045                    # axe du canon
    # carcasse supérieure (corps rond du dessus, parois plates)
    P.append(prof('rec', [(-0.135, 0.012), (0.165, 0.012), (0.165, 0.062, 0.004), (0.15, 0.072, 0.008), (-0.12, 0.072, 0.01), (-0.135, 0.06, 0.004)], 0.036, M['blued'], bev=0.0015))
    # toit arrondi
    P.append(cyl('roof', 0.018, -0.12, 0.15, 0.058, M['blued'], seg=32))
    # carcasse inférieure + pontet
    P.append(prof('frame', [(-0.12, 0.014), (0.1, 0.014), (0.1, -0.006, 0.004), (0.035, -0.008), (0.02, -0.004), (-0.05, -0.004), (-0.06, -0.012), (-0.12, -0.012, 0.004)], 0.03, M['blued'], bev=0.0012))
    P += trigger(0.0, -0.004)
    # poignée pistolet en bois
    P.append(prof('grip', [(-0.03, -0.004), (0.005, -0.004), (-0.012, -0.05, 0.01), (-0.03, -0.108, 0.008), (-0.06, -0.116, 0.01), (-0.075, -0.1, 0.01), (-0.052, -0.004)], 0.032, M['wood'], bev=0.004, seg=6))
    # crosse
    P.append(prof('stock', [(-0.125, 0.052), (-0.15, 0.054), (-0.33, 0.035, 0.03), (-0.465, 0.03, 0.01), (-0.485, 0.035), (-0.49, -0.095, 0.01), (-0.47, -0.1), (-0.34, -0.05, 0.05), (-0.2, -0.012), (-0.125, -0.008)], 0.04, M['wood'], bev=0.005, seg=6))
    P.append(prof('butt', [(-0.484, 0.036), (-0.496, 0.036), (-0.502, -0.098), (-0.49, -0.098)], 0.042, M['blued'], bev=0.001))
    # canon : rainures de refroidissement, puis canon nu, compensateur
    P.append(fins('fins', 0.165, 0.315, 14, 0.0125, 0.019, Z, 'blued'))
    P.append(lathe('barrel', [(0.16, 0.012), (0.315, 0.012), (0.315, 0.011), (0.4, 0.0105), (0.4, 0.0145), (0.408, 0.0155), (0.472, 0.0155), (0.478, 0.0135), (0.478, 0.006), (0.47, 0.006)], M['blued'], Z, seg=32))
    # fentes du compensateur
    for k in range(4):
        c = box('slot', 0.04, 0.0065, 0.008, 0, 0.42 + k * 0.012, Z + 0.012, None, bev=0)
        P[-1] = cut(P[-1], c)
    # poignée avant verticale
    P.append(prof('fgrip', [(0.21, 0.03), (0.262, 0.03), (0.258, -0.02, 0.01), (0.262, -0.04, 0.008), (0.256, -0.058, 0.008), (0.262, -0.075, 0.008), (0.252, -0.098, 0.01), (0.22, -0.1, 0.01), (0.214, -0.07, 0.02), (0.218, -0.02, 0.01)], 0.032, M['wood'], bev=0.005, seg=6))
    P.append(prof('fgcap', [(0.212, 0.044), (0.26, 0.044), (0.262, 0.024), (0.21, 0.024)], 0.026, M['blued'], bev=0.001))
    # chargeur droit de 20
    P.append(prof('mag', [(0.045, 0.014), (0.088, 0.014), (0.094, -0.15, 0.003), (0.05, -0.15, 0.003)], 0.024, M['park'], bev=0.0015))
    P.append(box('magplate', 0.026, 0.05, 0.006, 0, 0.072, -0.152, M['park']))
    # levier d'armement (bouton sur le dessus), hausse Lyman, guidon
    P.append(cyl('knob', 0.007, -0.006, 0.006, 0.083, M['blued'], seg=20))
    P.append(box('knobstem', 0.006, 0.01, 0.012, 0, 0, 0.074, M['blued']))
    P.append(prof('rsight', [(-0.115, 0.07), (-0.085, 0.07), (-0.088, 0.092, 0.002), (-0.112, 0.092, 0.002)], 0.012, M['blued'], bev=0.0008))
    ap = cyl('ap', 0.003, -0.115, -0.08, 0.086, None, seg=12, bev=0)
    P[-1] = cut(P[-1], ap)
    P.append(sight_post(0.395, Z + 0.01, 'blued', 0.016))
    # sélecteurs à gauche
    for y, a in ((-0.05, 0.4), (0.02, -0.3)):
        L = box('lev', 0.004, 0.024, 0.006, -0.02, y, 0.035, M['blued'], rot=(a, 0, 0))
        P.append(L)
    P.append(cyl('pin', 0.0045, 0, 0.0, 0.0, M['blued']))  # placeholder supprimé plus bas
    bpy.data.objects.remove(P.pop(), do_unlink=True)
    return P, dict(muzzle=(0, 0.48, Z), sight=(0, -0.1, 0.086), front=(0, 0.395, Z + 0.026), rh=(0, -0.04, -0.06), lh=(0, 0.236, -0.05))



# ------------------------------------------------------------------ Winchester M97 « trench »
def trench():
    P = []
    Z = 0.04
    P.append(prof('rec', [(-0.1, -0.004), (0.115, -0.004), (0.115, 0.062, 0.004), (0.02, 0.064), (-0.07, 0.062, 0.02), (-0.1, 0.045, 0.01)], 0.034, M['blued'], bev=0.0015))
    P.append(prof('hammer', [(-0.098, 0.044), (-0.085, 0.05), (-0.096, 0.072, 0.003), (-0.112, 0.074, 0.003), (-0.106, 0.062)], 0.008, M['blued'], bev=0.0008))
    P += trigger(-0.005, -0.004)
    P.append(prof('stock', [(-0.095, 0.05), (-0.16, 0.045, 0.02), (-0.44, 0.03, 0.01), (-0.455, 0.032), (-0.465, -0.115, 0.01), (-0.44, -0.118), (-0.3, -0.07, 0.06), (-0.13, -0.035, 0.03), (-0.095, -0.004)], 0.042, M['wood'], bev=0.005, seg=6))
    P.append(prof('bpl', [(-0.452, 0.033), (-0.466, 0.033), (-0.476, -0.118), (-0.462, -0.118)], 0.044, M['dark'], bev=0.0012))
    # canon, tube magasin, collier
    P.append(lathe('barrel', [(0.1, 0.0125), (0.62, 0.0115), (0.62, 0.006), (0.6, 0.006)], M['blued'], Z, seg=32))
    P.append(cyl('magtube', 0.0105, 0.1, 0.55, 0.012, M['blued']))
    P.append(lathe('band', [(0.535, 0.0), (0.535, 0.023), (0.56, 0.023), (0.56, 0.0)], M['blued'], 0.026, seg=28))
    P[-1].scale = (1, 1, 1.45)
    # pompe en bois rainurée
    pr = []
    for i in range(9):
        a = 0.16 + i * 0.016
        pr += [(a, 0.0215), (a + 0.004, 0.0235), (a + 0.012, 0.0235), (a + 0.016, 0.0215)]
    P.append(lathe('pump', [(0.155, 0.012), (0.158, 0.0215)] + pr + [(0.304, 0.0215), (0.307, 0.012)], M['wood'], 0.016, seg=28))
    P[-1].scale = (1, 1, 1.12)
    # garde-main perforé au-dessus du canon (demi-cylindre)
    hs = lathe('shield', [(0.14, 0.0), (0.142, 0.0185), (0.52, 0.0185), (0.522, 0.0)], M['park'], Z, seg=28)
    low = box('c', 0.06, 0.6, 0.05, 0, 0.33, Z - 0.02, None, bev=0)
    hs = cut(hs, low)
    inner = cyl('ci', 0.016, 0.1, 0.56, Z, None, seg=24, bev=0)
    hs = cut(hs, inner)
    for i in range(12):
        for xx in (-0.009, 0.009):
            h = cyl('h', 0.0042, -0.04, 0.04, 0, None, seg=10, bev=0)
            h.rotation_euler = (math.radians(90), 0, 0); h.location = (xx, 0.16 + i * 0.03, Z + 0.016)
            hs = cut(hs, h)
    P.append(hs)
    P.append(box('lug', 0.01, 0.03, 0.012, 0, 0.6, Z - 0.02, M['blued']))
    P.append(sight_post(0.61, Z + 0.011, 'blued', 0.006, 0.004))
    return P, dict(muzzle=(0, 0.625, Z), sight=(0, -0.06, Z + 0.028), front=(0, 0.61, Z + 0.017), rh=(0, -0.11, -0.05), lh=(0, 0.23, 0.0))


# ------------------------------------------------------------------ StG 44
def stg44():
    P = []
    Z = 0.04
    P.append(prof('rec', [(-0.13, 0.008), (0.17, 0.008), (0.17, 0.058, 0.004), (0.16, 0.066, 0.006), (-0.11, 0.066, 0.01), (-0.13, 0.056, 0.004)], 0.036, M['park'], bev=0.0016))
    P.append(cyl('rtop', 0.016, -0.11, 0.16, 0.054, M['park'], seg=28))
    P.append(prof('lower', [(-0.1, 0.01), (0.04, 0.01), (0.04, -0.012, 0.004), (0.02, -0.012), (-0.06, -0.012, 0.006), (-0.1, 0.0)], 0.032, M['park'], bev=0.0012))
    P += trigger(-0.004, -0.012, 1.0, 'park')
    P.append(prof('grip', [(-0.035, -0.012), (0.0, -0.012), (-0.016, -0.06, 0.01), (-0.038, -0.11, 0.008), (-0.066, -0.11, 0.008), (-0.07, -0.096, 0.006), (-0.052, -0.012)], 0.03, M['bake'], bev=0.004))
    P.append(prof('stock', [(-0.125, 0.056), (-0.16, 0.056), (-0.4, 0.044, 0.01), (-0.415, 0.046), (-0.425, -0.1, 0.01), (-0.405, -0.104), (-0.28, -0.06, 0.04), (-0.15, -0.02, 0.02), (-0.125, 0.0)], 0.04, M['wood'], bev=0.005, seg=6))
    P.append(prof('bpl', [(-0.412, 0.047), (-0.428, 0.047), (-0.436, -0.105), (-0.42, -0.105)], 0.042, M['park'], bev=0.0012))
    # garde-main embouti sur le tube d'emprunt
    P.append(prof('hguard', [(0.17, 0.018), (0.33, 0.022), (0.34, 0.06, 0.006), (0.33, 0.07, 0.006), (0.17, 0.068)], 0.034, M['park'], bev=0.0025))
    for i in range(5):
        c = box('slot', 0.06, 0.01, 0.007, 0, 0.19 + i * 0.03, 0.03, None, bev=0)
        P[-1] = cut(P[-1], c)
    P.append(cyl('gastube', 0.011, 0.33, 0.395, Z + 0.016, M['park']))
    P.append(lathe('barrel', [(0.17, 0.0105), (0.46, 0.0095), (0.46, 0.0115), (0.485, 0.0115), (0.485, 0.005)], M['blued'], Z - 0.002, seg=28))
    P.append(prof('fsb', [(0.38, Z - 0.01), (0.41, Z - 0.01), (0.41, Z + 0.035, 0.004), (0.385, Z + 0.035, 0.004)], 0.02, M['park'], bev=0.0012))
    hood = cyl('hood', 0.012, 0.388, 0.41, Z + 0.03, M['park'], seg=24)
    P.append(cut(hood, cyl('hi', 0.0095, 0.37, 0.43, Z + 0.03, None, seg=20, bev=0)))
    P.append(sight_post(0.398, Z + 0.024, 'park', 0.01))
    P.append(prof('rsight', [(0.13, 0.064), (0.17, 0.064), (0.17, 0.074), (0.135, 0.08)], 0.02, M['park'], bev=0.0008))
    # chargeur courbe de 30
    pts = []
    for i in range(11):
        t = i / 10
        a = 0.0 + t * 0.55
        cy, cz = 0.09 + math.sin(a) * 0.28 - 0.0, 0.01 - (1 - math.cos(a)) * 0.0 - t * 0.235
        pts.append((cy, cz))
    front = [(y + 0.022, z) for y, z in pts]
    back = [(y - 0.022, z) for y, z in reversed(pts)]
    mag = prof('mag', front + back, 0.026, M['park'], bev=0.0015)
    mag.location = (0, -0.0, 0); P.append(mag)
    P.append(box('magwell', 0.03, 0.05, 0.03, 0, 0.09, 0.0, M['park']))
    # levier d'armement à gauche
    P.append(prof('ch', [(0.05, 0.052), (0.075, 0.052), (0.075, 0.064), (0.05, 0.064)], 0.018, M['park'], x=-0.026, bev=0.001))
    return P, dict(muzzle=(0, 0.49, Z - 0.002), sight=(0, 0.15, 0.082), front=(0, 0.398, Z + 0.034), rh=(0, -0.045, -0.06), lh=(0, 0.25, 0.01))


# ------------------------------------------------------------------ BAR M1918
def bar():
    P = []
    Z = 0.045
    P.append(prof('rec', [(-0.135, -0.002), (0.16, -0.002), (0.16, 0.07, 0.004), (-0.135, 0.07, 0.004)], 0.04, M['park'], bev=0.002))
    for i in range(3):
        c = box('g', 0.05, 0.004, 0.05, 0, -0.08 + i * 0.02, 0.035, None, bev=0)
        c.location.x = 0.024
        P[-1] = cut(P[-1], c)
    P.append(prof('tg', [(-0.07, 0.0), (0.06, 0.0), (0.06, -0.016, 0.004), (-0.07, -0.016, 0.004)], 0.032, M['park'], bev=0.0012))
    P += trigger(0.0, -0.014, 1.0, 'park')
    P.append(prof('stock', [(-0.13, 0.062), (-0.17, 0.058), (-0.5, 0.042, 0.012), (-0.515, 0.045), (-0.525, -0.115, 0.01), (-0.5, -0.12), (-0.33, -0.07, 0.04), (-0.14, -0.06, 0.03), (-0.085, -0.05, 0.03), (-0.07, -0.016), (-0.13, -0.002)], 0.043, M['wood'], bev=0.005, seg=6))
    P.append(prof('bpl', [(-0.512, 0.046), (-0.528, 0.046), (-0.538, -0.122), (-0.52, -0.122)], 0.045, M['park'], bev=0.0015))
    P.append(prof('fore', [(0.16, 0.002), (0.43, 0.004), (0.44, 0.03, 0.01), (0.43, 0.046), (0.16, 0.046)], 0.042, M['wood'], bev=0.005, seg=6))
    for i in range(7):
        c = box('gr', 0.05, 0.004, 0.02, 0, 0.21 + i * 0.03, 0.01, None, bev=0)
        P[-1] = cut(P[-1], c)
    P.append(cyl('gas', 0.009, 0.43, 0.5, 0.022, M['park']))
    P.append(lathe('barrel', [(0.16, 0.0115), (0.68, 0.0095), (0.68, 0.012), (0.75, 0.017), (0.75, 0.011), (0.74, 0.011)], M['blued'], Z, seg=28))
    P.append(box('band', 0.026, 0.02, 0.05, 0, 0.5, 0.034, M['park']))
    P.append(sight_post(0.735, Z + 0.016, 'blued', 0.01))
    P.append(prof('rs', [(-0.12, 0.07), (-0.085, 0.07), (-0.09, 0.09, 0.003), (-0.115, 0.09, 0.003)], 0.014, M['park'], bev=0.0008))
    # chargeur de 20
    P.append(prof('mag', [(-0.012, 0.0), (0.072, 0.0), (0.074, -0.1, 0.003), (-0.01, -0.1, 0.003)], 0.032, M['park'], bev=0.0015))
    # bipied replié le long du canon
    for xx in (-0.012, 0.012):
        P.append(path_tube('leg', [(xx, 0.66, 0.03), (xx * 1.4, 0.55, 0.02), (xx * 1.6, 0.42, 0.012)], 0.0045, M['park']))
    P.append(box('bpc', 0.034, 0.03, 0.02, 0, 0.66, 0.035, M['park']))
    return P, dict(muzzle=(0, 0.755, Z), sight=(0, -0.1, 0.085), front=(0, 0.735, Z + 0.026), rh=(0, -0.09, -0.06), lh=(0, 0.3, -0.005))


# ------------------------------------------------------------------ MG 42
def mg42():
    P = []
    Z = 0.045
    P.append(prof('rec', [(-0.16, 0.0), (0.12, 0.0), (0.12, 0.07, 0.004), (-0.16, 0.07, 0.004)], 0.05, M['dark'], bev=0.002))
    P.append(prof('cover', [(-0.12, 0.068), (0.08, 0.068), (0.07, 0.092, 0.01), (-0.1, 0.096, 0.01), (-0.12, 0.085)], 0.046, M['dark'], bev=0.002))
    P.append(prof('tg', [(-0.06, 0.002), (0.05, 0.002), (0.05, -0.014), (-0.06, -0.014)], 0.034, M['dark'], bev=0.0012))
    P += trigger(-0.004, -0.014, 1.15, 'dark')
    P.append(prof('grip', [(-0.04, -0.014), (0.0, -0.014), (-0.018, -0.07, 0.01), (-0.044, -0.12, 0.008), (-0.074, -0.118, 0.008), (-0.076, -0.1, 0.006), (-0.058, -0.014)], 0.03, M['bake'], bev=0.004))
    P.append(prof('stock', [(-0.155, 0.06), (-0.2, 0.058), (-0.42, 0.045, 0.012), (-0.435, 0.048), (-0.44, -0.075, 0.008), (-0.42, -0.08), (-0.3, -0.045), (-0.25, -0.02, 0.02), (-0.2, -0.002), (-0.155, 0.0)], 0.042, M['bake'], bev=0.004, seg=6))
    # manchon perforé + fenêtre de changement de canon à droite
    j = lathe('jacket', [(0.11, 0.0), (0.11, 0.025), (0.48, 0.025), (0.48, 0.0)], M['dark'], Z, seg=32)
    j = cut(j, cyl('ji', 0.021, 0.08, 0.5, Z, None, seg=24, bev=0))
    for i in range(6):
        for a in (0, 60, 120, 180, 240, 300):
            r = math.radians(a)
            h = cyl('h', 0.0055, -0.05, 0.05, 0, None, seg=10, bev=0)
            h.rotation_euler = (math.radians(90), 0, r); h.location = (0, 0.15 + i * 0.05 + (0.025 if a % 120 else 0), Z)
            h.scale = (1, 1.6, 1)
            j = cut(j, h)
    win = box('w', 0.03, 0.2, 0.022, 0.024, 0.3, Z, None, bev=0)
    j = cut(j, win)
    P.append(j)
    P.append(cyl('bar_in', 0.009, 0.1, 0.5, Z, M['blued']))
    P.append(lathe('boost', [(0.48, 0.026), (0.5, 0.026), (0.56, 0.017), (0.58, 0.016), (0.58, 0.007)], M['dark'], Z, seg=28))
    P.append(prof('fs', [(0.44, Z + 0.022), (0.452, Z + 0.022), (0.448, Z + 0.05), (0.444, Z + 0.05)], 0.004, M['dark'], bev=0.0005))
    P.append(prof('rs', [(0.06, 0.09), (0.11, 0.07), (0.115, 0.08), (0.07, 0.1)], 0.014, M['dark'], bev=0.0008))
    # tambour de bande (50) à gauche
    d = cyl('drum', 0.062, -0.032, 0.032, 0, M['olive'], seg=40)
    d.rotation_euler = (0, 0, math.radians(90)); d.location = (-0.06, 0.03, -0.035)
    P.append(d)
    P.append(box('dh', 0.02, 0.09, 0.008, -0.06, 0.03, 0.03, M['olive']))
    # bout de bande et cartouches
    for k in range(5):
        c = cyl('cart', 0.0046, -0.035, 0.035, 0, M['brass'], seg=12)
        c.rotation_euler = (0, 0, math.radians(90)); c.location = (-0.06 + k * 0.0, 0.01 + k * 0.0115, 0.06 - k * 0.006)
        P.append(c)
    # bipied replié
    for xx in (-0.014, 0.014):
        P.append(path_tube('leg', [(xx, 0.45, Z - 0.026), (xx * 1.3, 0.33, Z - 0.03), (xx * 1.4, 0.2, Z - 0.032)], 0.0045, M['dark']))
    return P, dict(muzzle=(0, 0.585, Z), sight=(0, 0.09, 0.1), front=(0, 0.448, Z + 0.05), rh=(0, -0.05, -0.065), lh=(0, 0.2, -0.04))


# ------------------------------------------------------------------ fusil à deux canons (crosse et devant en bois clair)
def dbl():
    P = []
    Z = 0.032
    for xx in (-0.0108, 0.0108):
        P.append(lathe('b', [(0.055, 0.0118), (0.56, 0.0108), (0.56, 0.0082), (0.55, 0.0082)], M['blued'], Z, xx, seg=28))
    P.append(box('rib', 0.008, 0.5, 0.006, 0, 0.31, Z + 0.011, M['blued']))
    P.append(box('rib2', 0.006, 0.5, 0.006, 0, 0.31, Z - 0.011, M['blued']))
    P.append(prof('action', [(-0.06, -0.006), (0.06, -0.006), (0.06, 0.048, 0.004), (-0.03, 0.048), (-0.06, 0.035, 0.012)], 0.046, M['blued'], bev=0.002))
    for xx in (-0.012, 0.012):
        P.append(prof('ham', [(-0.06, 0.03), (-0.045, 0.036), (-0.06, 0.062, 0.004), (-0.075, 0.066, 0.004), (-0.07, 0.054)], 0.006, M['blued'], x=xx, bev=0.0008))
    P += trigger(-0.01, -0.006, 1.1)
    P.append(prof('t2', [(0.008, 0.0), (0.014, 0.0), (0.012, -0.02, 0.004), (0.006, -0.024)], 0.005, M['dark'], bev=0.0006))
    P.append(prof('fore', [(0.06, 0.03), (0.25, 0.026), (0.26, 0.012, 0.01), (0.24, -0.004), (0.06, -0.006)], 0.05, M['woodL'], bev=0.005, seg=6))
    P.append(prof('stock', [(-0.055, 0.04), (-0.1, 0.038, 0.02), (-0.4, 0.024, 0.01), (-0.415, 0.026), (-0.425, -0.11, 0.01), (-0.4, -0.114), (-0.26, -0.065, 0.06), (-0.12, -0.05, 0.03), (-0.08, -0.03, 0.02), (-0.055, -0.006)], 0.044, M['woodL'], bev=0.005, seg=6))
    P.append(prof('bpl', [(-0.413, 0.027), (-0.427, 0.027), (-0.437, -0.115), (-0.423, -0.115)], 0.046, M['dark'], bev=0.0012))
    P.append(cyl('bead', 0.002, 0.545, 0.55, Z + 0.016, M['brass'], seg=10))
    return P, dict(muzzle=(0, 0.565, Z), sight=(0, -0.04, Z + 0.016), front=(0, 0.548, Z + 0.016), rh=(0, -0.1, -0.05), lh=(0, 0.17, -0.01))


# ------------------------------------------------------------------ PPSh-41
def ppsh():
    P = []
    Z = 0.036
    P.append(prof('rec', [(-0.12, 0.012), (0.09, 0.012), (0.09, 0.05, 0.004), (0.07, 0.062, 0.01), (-0.1, 0.062, 0.01), (-0.12, 0.05, 0.004)], 0.034, M['blued'], bev=0.0016))
    jk = lathe('jacket', [(0.09, 0.0), (0.09, 0.0195), (0.33, 0.0195), (0.33, 0.0)], M['blued'], Z, seg=30)
    jk = cut(jk, cyl('ji', 0.016, 0.07, 0.36, Z, None, seg=24, bev=0))
    for i in range(5):
        for a in (0, 90, 180, 270):
            h = box('s', 0.05, 0.03, 0.008, 0, 0.12 + i * 0.042, Z, None, bev=0, rot=(0, math.radians(a), 0))
            jk = cut(jk, h)
    P.append(jk)
    # frein de bouche biseauté
    br = prof('brake', [(0.33, Z - 0.0195), (0.35, Z - 0.0195), (0.372, Z + 0.0195), (0.33, Z + 0.0195)], 0.039, M['blued'], bev=0.0015)
    br = cut(br, cyl('bi', 0.012, 0.3, 0.4, Z, None, seg=20, bev=0))
    P.append(br)
    P.append(cyl('barrel', 0.009, 0.08, 0.335, Z, M['blued']))
    P.append(prof('fs', [(0.35, Z + 0.018), (0.362, Z + 0.018), (0.36, Z + 0.032), (0.352, Z + 0.032)], 0.004, M['blued'], bev=0.0005))
    P.append(prof('rs', [(-0.02, 0.06), (0.02, 0.06), (0.02, 0.072), (-0.012, 0.076)], 0.016, M['blued'], bev=0.0008))
    # crosse en bois d'une pièce
    P.append(prof('stock', [(0.09, 0.018), (0.09, -0.01, 0.006), (0.05, -0.016), (-0.07, -0.018), (-0.1, -0.03, 0.03), (-0.36, -0.1, 0.04), (-0.39, -0.115, 0.01), (-0.4, 0.034, 0.01), (-0.38, 0.034), (-0.2, 0.026, 0.04), (-0.12, 0.03), (-0.12, 0.018)], 0.044, M['wood'], bev=0.005, seg=6))
    P.append(prof('bpl', [(-0.398, 0.035), (-0.41, 0.035), (-0.402, -0.118), (-0.39, -0.118)], 0.046, M['blued'], bev=0.0012))
    P += trigger(-0.02, -0.016)
    # chargeur tambour de 71
    d = lathe('drum', [(-0.02, 0.0), (-0.02, 0.07), (-0.012, 0.075), (0.012, 0.075), (0.02, 0.07), (0.02, 0.0)], M['blued'], 0, seg=48)
    d.rotation_euler = (0, 0, math.radians(90)); d.location = (0, 0.075, -0.075)
    P.append(d)
    P.append(box('dneck', 0.026, 0.04, 0.04, 0, 0.075, 0.0, M['blued']))
    P.append(cyl('dkey', 0.012, -0.03, -0.02, 0, M['blued'], seg=16))
    P[-1].rotation_euler = (0, 0, math.radians(90)); P[-1].location = (0.0, 0.075, -0.075)
    return P, dict(muzzle=(0, 0.372, Z), sight=(0, 0.0, 0.072), front=(0, 0.356, Z + 0.032), rh=(0, -0.08, -0.05), lh=(0, 0.075, -0.13))


# ------------------------------------------------------------------ Le Fulgurant (arme à nous)
def fulg():
    P = []
    Z = 0.05
    P.append(prof('rec', [(-0.12, 0.0), (0.14, 0.0), (0.15, 0.04, 0.01), (0.13, 0.09, 0.01), (-0.1, 0.09, 0.02), (-0.12, 0.06)], 0.05, M['brass'], bev=0.003))
    P += trigger(-0.004, 0.0, 1.0, 'brass')
    P.append(prof('grip', [(-0.035, 0.0), (0.0, 0.0), (-0.016, -0.05, 0.01), (-0.035, -0.105, 0.008), (-0.066, -0.106, 0.008), (-0.07, -0.09, 0.006), (-0.052, 0.0)], 0.032, M['wood2'], bev=0.004))
    P.append(prof('stock', [(-0.115, 0.07), (-0.16, 0.068), (-0.37, 0.05, 0.012), (-0.385, 0.052), (-0.39, -0.08, 0.01), (-0.37, -0.084), (-0.24, -0.04, 0.04), (-0.12, 0.002)], 0.042, M['wood2'], bev=0.005, seg=6))
    P.append(cyl('core', 0.008, 0.14, 0.42, Z, M['copper']))
    for i in range(3):
        y = 0.2 + i * 0.075
        pr = [(y - 0.03, 0.0)]
        for k in range(10):
            a = y - 0.028 + k * 0.0056
            pr += [(a, 0.026), (a + 0.0028, 0.03)]
        pr += [(y + 0.03, 0.026), (y + 0.03, 0.0)]
        P.append(lathe('coil', pr, M['copper'], Z, seg=28))
        P.append(lathe('ring', [(y - 0.035, 0.0), (y - 0.035, 0.036), (y - 0.03, 0.038), (y - 0.03, 0.0)], M['brass'], Z, seg=28))
    P.append(lathe('dish', [(0.42, 0.0), (0.42, 0.012), (0.45, 0.04), (0.46, 0.046), (0.465, 0.044), (0.45, 0.02), (0.445, 0.0)], M['brass'], Z, seg=36))
    P.append(cyl('tank', 0.018, -0.07, 0.07, 0.11, M['brass'], seg=24))
    P.append(prof('ins', [(0.13, 0.088), (0.15, 0.088), (0.148, 0.11), (0.132, 0.11)], 0.012, M['bake'], bev=0.001))
    glow = [cyl('tube', 0.013, -0.065, 0.065, 0.11, M['glass'], seg=24, bev=0), cyl('spark', 0.009, 0.425, 0.45, Z, M['glass'], seg=20, bev=0)]
    return P, dict(muzzle=(0, 0.46, Z), sight=(0, -0.06, 0.135), front=(0, 0.14, 0.11), rh=(0, -0.045, -0.055), lh=(0, 0.21, -0.01)), glow


# ------------------------------------------------------------------ couteau de tranchée
def knife():
    P = []
    P.append(prof('blade', [(0.025, -0.0), (0.06, 0.014), (0.17, 0.006, 0.002), (0.205, 0.0), (0.17, -0.007), (0.06, -0.012), (0.025, -0.008)], 0.005, M['blued'], bev=0.0012))
    P.append(box('guard', 0.02, 0.008, 0.05, 0, 0.022, -0.004, M['brass']))
    P.append(lathe('handle', [(-0.09, 0.0), (-0.09, 0.012), (-0.07, 0.0135), (-0.03, 0.0145), (0.0, 0.013), (0.018, 0.012), (0.018, 0.0)], M['leather'], -0.004, seg=20))
    P.append(lathe('pommel', [(-0.105, 0.0), (-0.105, 0.008), (-0.095, 0.014), (-0.088, 0.012), (-0.088, 0.0)], M['brass'], -0.004, seg=20))
    P.append(path_tube('kn', [(0, 0.015, -0.02), (0, -0.01, -0.035), (0, -0.045, -0.036), (0, -0.08, -0.03), (0, -0.095, -0.016)], 0.0042, M['brass']))
    return P, dict(muzzle=(0, 0.2, 0), sight=(0, 0, 0), front=(0, 0.2, 0), rh=(0, -0.04, 0), lh=(0, 0, 0))


GUNS = {'thompson': thompson, 'trench': trench, 'stg44': stg44, 'bar': bar, 'mg42': mg42, 'dbl': dbl, 'ppsh': ppsh, 'fulg': fulg, 'knife': knife}


def build(gid, size=2048):
    reset()
    mats()
    res = GUNS[gid]()
    parts, anchors = res[0], res[1]
    glow = res[2] if len(res) > 2 else []
    ob = join(parts, 'gun_' + gid)
    smooth(ob, 40)
    bake_object(ob, 'gun_' + gid, size, size // 2 if size > 1024 else size)
    root = link(bpy.data.objects.new('gun_' + gid + '_root', None))
    ob.parent = root
    for g in glow:
        g.name = 'glow'; g.parent = root
    for k, v in anchors.items():
        e = empty(k, v); e.parent = root
    export([root], OUT / f'gun_{gid}.glb')


if __name__ == '__main__':
    ids = sys.argv[1:] or list(GUNS)
    for gid in ids:
        build(gid)
