#!/usr/bin/env python3
"""Les infectés réalistes : avatars Microsoft Rocketbox (MIT) → assets/zombies3d/r_<id>.glb

    python3 (avec bpy) infectes.py <Assets de Rocketbox> <id> <Dossier/Avatar> <h|f> [options json]

 - le corps garde ses poids ; les os prennent les noms du squelette des autres zombies (Hips, LeftArm…) : poupée de
   chute, blessures et miroir marchent sans rien changer ; les os du visage sont fondus dans la tête ;
 - visage figé dans une expression de mort (mâchoire pendante, sourcils froncés), yeux voilés ;
 - peau de cadavre, veines, sang séché autour de la bouche, sur les mains, le torse, crasse en bas : peints selon la
   position réelle de chaque point du corps ;
 - marches d'ivrogne, de blessé, course de blessé : acteurs filmés ; coup et chute : gestes du zombie « soldat ».
"""
import sys, os, glob, json
sys.argv, ARG = sys.argv[:1] + [sys.argv[1], '-'], sys.argv[1:]
import bpy, numpy as np
from mathutils import Matrix, Quaternion, Vector
SRC, ID, AV, G = ARG[:4]; OPT = json.loads(ARG[4]) if len(ARG) > 4 else {}
ICI = os.path.dirname(os.path.abspath(__file__)); RES = os.path.dirname(ICI)
code = open(ICI + '/humains.py').read().split("if MODE == 'perso'")[0]; exec(compile(code.replace("os.path.abspath(__file__)", repr(ICI + '/humains.py')), 'humains', 'exec'))
OUT = RES + '/assets/zombies3d'
NOMS = {'Pelvis': 'Hips', 'Spine': 'Spine', 'Spine1': 'Spine1', 'Spine2': 'Spine3', 'Neck': 'Neck', 'Head': 'Head'}
for c, C in (('L', 'Left'), ('R', 'Right')):
    NOMS.update({f'{c} Clavicle': f'{C}Shoulder', f'{c} UpperArm': f'{C}Arm', f'{c} Forearm': f'{C}ForeArm', f'{c} Hand': f'{C}Hand',
                 f'{c} Thigh': f'{C}UpLeg', f'{c} Calf': f'{C}Leg', f'{c} Foot': f'{C}Foot', f'{c} Toe0': f'{C}ToeBase'})
    for i, d in enumerate(['Thumb', 'Index', 'Middle', 'Ring', 'Pinky']):
        for k, s in enumerate(['', '1', '2']): NOMS[f'{c} Finger{i}{s}'] = f'{C}Hand{d}{k+1}'
rng = np.random.default_rng(sum(map(ord, ID)))

def bruit(p, f, n=3):
    """Bruit doux 3D (valeurs interpolées) dans [0,1]."""
    t = np.zeros(p.shape[:-1], np.float32); a = 1.0; s = 0
    for o in range(n):
        T = rng.random((32, 32, 32)).astype(np.float32); q = p * f * 2 ** o + 100.0
        i = np.floor(q).astype(int); u = q - i; u = u * u * (3 - 2 * u); i %= 32; j = (i + 1) % 32
        def g(x, y, z): return T[x, y, z]
        c = 0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    w = (u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) * (u[..., 2] if dz else 1 - u[..., 2])
                    c = c + w * g(j[..., 0] if dx else i[..., 0], j[..., 1] if dy else i[..., 1], j[..., 2] if dz else i[..., 2])
        t += a * c; s += a; a *= 0.5
    return t / s

def cuire(me, slot, n, val):
    """Peint dans l'espace UV les valeurs par sommet (val : N×k). Renvoie (n, n, k) et le masque."""
    out = np.zeros((n, n, val.shape[1]), np.float32); ok = np.zeros((n, n), bool)
    uv = me.data.uv_layers.active.data
    for t in me.data.loop_triangles:
        if t.material_index != slot: continue
        P = np.array([uv[l].uv[:] for l in t.loops]); P = P - np.floor(P.min(0) + 1e-6); P *= n
        x0, y0 = np.floor(P.min(0)).astype(int) - 1; x1, y1 = np.ceil(P.max(0)).astype(int) + 2
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, n), min(y1, n)
        if x1 <= x0 or y1 <= y0: continue
        yy, xx = np.mgrid[y0:y1, x0:x1] + 0.5
        d = (P[1, 0] - P[0, 0]) * (P[2, 1] - P[0, 1]) - (P[2, 0] - P[0, 0]) * (P[1, 1] - P[0, 1])
        if abs(d) < 1e-9: continue
        b = ((xx - P[0, 0]) * (P[2, 1] - P[0, 1]) - (P[2, 0] - P[0, 0]) * (yy - P[0, 1])) / d
        c = ((P[1, 0] - P[0, 0]) * (yy - P[0, 1]) - (xx - P[0, 0]) * (P[1, 1] - P[0, 1])) / d
        a = 1 - b - c; m = (a > -.08) & (b > -.08) & (c > -.08)
        V = val[list(t.vertices)]
        w = a[..., None] * V[0] + b[..., None] * V[1] + c[..., None] * V[2]
        out[y0:y1, x0:x1][m] = w[m]; ok[y0:y1, x0:x1] |= m
    return out, ok

def agrandir(a, n):
    k = n // a.shape[0]
    if k <= 1: return a
    i = (np.arange(n) + .5) / k - .5; i0 = np.clip(np.floor(i).astype(int), 0, a.shape[0] - 1); i1 = np.clip(i0 + 1, 0, a.shape[0] - 1); f = np.clip(i - i0, 0, 1)
    f = f.astype(np.float32)
    b = a[i0] * (1 - f)[:, None, None] + a[i1] * f[:, None, None]
    return b[:, i0] * (1 - f)[None, :, None] + b[:, i1] * f[None, :, None]

vide()
d = f'{SRC}/Avatars/{AV}'
bpy.ops.import_scene.fbx(filepath=glob.glob(d + '/Export/*_facial.fbx')[0])
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); me = next(o for o in bpy.data.objects if o.type == 'MESH')
for o in list(bpy.data.objects):
    if o not in (arm, me): bpy.data.objects.remove(o)
arm.animation_data_clear()
# --- l'expression : fondue dans le maillage
kb = me.data.shape_keys.key_blocks
base = np.empty(len(me.data.vertices) * 3, np.float32); kb[0].data.foreach_get('co', base); V = base.copy()
EXPR = {'AK_25_JawOpen': .42, 'AK_01_BrowDownLeft': .8, 'AK_02_BrowDownRight': .8, 'AK_50_NoseSneerLeft': .5, 'AK_51_NoseSneerRight': .7,
        'AK_30_MouthFrownLeft': .5, 'AK_31_MouthFrownRight': .3, 'AK_19_EyeSquintLeft': .25}
EXPR.update(OPT.get('visage', {}))
for k in kb:
    if k.name in EXPR:
        a = np.empty_like(base); k.data.foreach_get('co', a); V += (a - base) * EXPR[k.name]
me.shape_key_clear(); me.data.vertices.foreach_set('co', V); me.data.update()
# --- les os : visage fondu dans la tête, noms du soldat
groupes = {g.index: g.name for g in me.vertex_groups}; oeil = np.zeros(len(me.data.vertices), np.float32); main = oeil.copy(); tete = oeil.copy()
hd = me.vertex_groups['Bip01 Head']
for v in me.data.vertices:
    plus = 0
    for g in v.groups:
        n = groupes[g.group]
        if n in ('Bip01 LEye', 'Bip01 REye'): oeil[v.index] += g.weight
        if ' Hand' in n or 'Finger' in n: main[v.index] += g.weight
        if any(x in n for x in VISAGE) : plus += g.weight
        if any(x in n for x in VISAGE) or n in ('Bip01 Head',): tete[v.index] += g.weight
    if plus: hd.add([v.index], plus, 'ADD')
for g in list(me.vertex_groups):
    if any(x in g.name for x in VISAGE): me.vertex_groups.remove(g)
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
for b in list(arm.data.edit_bones):
    if any(x in b.name for x in VISAGE): arm.data.edit_bones.remove(b)
bpy.ops.object.mode_set(mode='OBJECT')
for b in arm.data.bones:
    n = b.name.replace('Bip01 ', '')
    if n in NOMS: b.name = NOMS[n]
os_ = [b.name for b in arm.data.bones]
print(ID, len(os_), 'os', os_[:6])
# --- la peinture
me.data.calc_loop_triangles()
W = np.array([(me.matrix_world @ v.co)[:] for v in me.data.vertices], np.float32)      # mètres, z en haut, face vers -y
print('hauteur', W[:, 2].max(), 'avant', W[tete > .5][:, 1].min(), W[:, 1].mean())
B = {b.name: np.array((arm.matrix_world @ b.head_local)[:]) for b in arm.data.bones}
haut = W[:, 2].max(); visage = W[tete > .6]; nez = visage[visage[:, 1].argmin()]
bouche = np.array([B['Head'][0], nez[1] + .012, nez[2] - .045])
tx = {os.path.basename(f).split('.')[0].split('_', 1)[1].replace('_acu', '').replace('_color_blue', '_color'): f for f in glob.glob(d + '/Textures/*.tga')}
teint = np.array(OPT.get('teint', [.92, .90, .80]), np.float32)
for i, sl in enumerate(me.material_slots):
    n = sl.material.name.split('_', 1)[1].split('.')[0]
    b = n if n + '_color' in tx else ('opacity' if n != 'body' and 'opacity_color' in tx else 'body')
    alpha = b == 'opacity'
    a = image(tx[b + '_color'], 1024 if alpha else 2048); a = retouche(a, b, OPT)
    N = a.shape[0]
    if a.shape[1] != N: raise SystemExit('texture pas carrée')
    val = np.concatenate([W, oeil[:, None], main[:, None], tete[:, None]], 1)
    q, ok = cuire(me, i, 512, val); q = agrandir(q, N) if N > 512 else q[::512 // N, ::512 // N]
    p = q[..., :3]; o, mn, tt = q[..., 3], q[..., 4], q[..., 5]
    c = a[..., :3]; mx, mi = c.max(-1), c.min(-1); sat = (mx - mi) / np.maximum(mx, 1e-3)
    gris = (c @ np.array([.3, .59, .11], np.float32))[..., None]
    rougeur = np.clip((c[..., 0] - c[..., 2]) * 7, 0, 1) * np.clip((c[..., 0] - c[..., 1]) * 14, 0, 1)
    peau = np.clip(rougeur * np.maximum(np.clip(tt * 1.4, 0, 1), np.clip(mn * 1.6, 0, 1)), 0, 1)
    if alpha: peau *= 0
    if b == 'body' and OPT.get('peau_corps', True):                          # bras, cou, jambes nus : teinte de peau, sans toucher aux habits
        t_ = (c[..., 0] - c[..., 1]) / np.maximum(c[..., 0] - c[..., 2], 1e-3)
        ton = np.clip((c[..., 0] - c[..., 2] - .10) * 9, 0, 1) * np.clip((t_ - .22) * 8, 0, 1) * np.clip((.74 - t_) * 8, 0, 1)
        peau = np.maximum(peau, ton)
    g1 = bruit(p, 9.0); g2 = bruit(p, 38.0, 4); g3 = bruit(p, 3.2)
    # peau de cadavre : décolorée, verdâtre, marbrée, orbites sombres
    moy = float(gris[peau > .5].mean()) if (peau > .5).any() else .5
    gp = np.clip(gris * (.5 * min(1.0, .30 + moy) + .20) / max(moy, .05), 0, 1) ** .95
    pc = (gp * .84 + c * .16) * teint * (0.86 + .3 * g1[..., None])
    livide = np.clip(g3 * 3 - 1.35, 0, 1)[..., None]; pc = pc * (1 - livide * np.array([.10, .24, .12]))      # taches violacées
    veine = np.clip(1 - np.abs(bruit(p, 34.0, 3) - .5) * 22, 0, 1) * np.clip(g3 * 2.2 - .7, 0, 1)
    pc = pc * (1 - veine[..., None] * .22 * np.array([1, .8, .62]))
    c = c * (1 - peau[..., None]) + pc * peau[..., None]
    if b == 'head':
        for s in ('L', 'R'):
            Y = W[oeil > .5]; Y = Y[Y[:, 0] > B['Head'][0]] if s == 'L' else Y[Y[:, 0] < B['Head'][0]]
            if len(Y):
                e = Y.mean(0); e[1] = Y[:, 1].min(); r = np.linalg.norm((p - e) * np.array([1, .6, 1.25]), axis=-1)
                c = c * (1 - (np.clip(1.25 - r / .033, 0, 1) * .55 * (o < .3))[..., None] * np.array([.75, 1, .95]))
        mo = np.clip(o * 3 - 1, 0, 1)[..., None]                              # l'œil voilé
        lum = gris; c = c * (1 - mo) + (np.clip(lum * .55 + .33, 0, .8) * np.array([.86, .85, .74])) * mo
    # sang : bouche et menton, mains, coulures sur le torse, éclaboussures ; crasse vers le bas
    r = np.linalg.norm((p - bouche) * np.array([1, .8, .75]), axis=-1)
    s = np.clip(1.5 - r / .055, 0, 1) * (g2 > .36)
    tr = np.exp(-((p[..., 0] - B['Head'][0] - .03 * np.sin(p[..., 2] * 9)) / .1) ** 2) * (p[..., 1] < B['Neck'][1] - .02) * np.clip((p[..., 2] - haut * .52) / .3, 0, 1) * (p[..., 2] < bouche[2])
    coul = np.clip((bruit(p * np.array([1, 1, .16]), 30.0, 3) - .46) * 9, 0, 1)
    s = np.maximum(s, tr * coul * .95)
    s = np.maximum(s, np.clip(mn, 0, 1) * np.clip((g1 - .4) * 5, 0, 1) * .85)
    s = np.maximum(s, np.clip((g3 * .75 + g1 * .35 - OPT.get('propre', .64)) * 9, 0, 1) * np.clip((g2 - .38) * 7, 0, 1) * .9)
    s = np.where(o > .3, 0, s) if b == 'head' else s
    g4 = bruit(p, 150.0, 2); s = np.clip((s - .28 - .5 * (1 - g4) * (1 - g2)) * 2.4, 0, 1)[..., None]
    sang = np.array([.19, .012, .01], np.float32) * (.25 + 1.1 * g4[..., None] * (.5 + g2[..., None])) + gris * np.array([.12, .015, .01])
    c = c * (1 - s) + sang * s
    crasse = np.clip((g1 - .38) * 2.4, 0, 1) * (.3 + .5 * np.clip(1 - p[..., 2] / .8, 0, 1)); crasse *= (0.35 if b == 'head' else 1)
    c = c * (1 - crasse[..., None] * .62) + np.array([.075, .06, .045]) * crasse[..., None] * .5
    a[..., :3] = np.clip(c * OPT.get('sombre', .88), 0, 1)
    col = ecrire(a, f'r_{ID}_{b}', True, alpha); nor = orm = None
    if b + '_normal' in tx:
        nn = image(tx[b + '_normal'], 1024); nn[..., 3] = 1; nor = ecrire(nn, f'r_{ID}_{b}_n', False)
    if not alpha:
        M = 1024; k = N // M; sp = s[::k, ::k, 0] if k > 1 else s[..., 0]
        rg = (.82 if b == 'body' else .66) - .28 * sp * (g2[::k, ::k] if k > 1 else g2)
        im = np.ones(rg.shape + (4,), np.float32); im[..., 1] = np.clip(rg, .35, .95); im[..., 2] = 0; orm = ecrire(im, f'r_{ID}_{b}_orm', False)
    sl.material = matiere(f'r_{ID}_{b}', col, nor, orm, alpha)
me.name = 'Corps_' + ID; arm.name = 'Infecte'
# --- les gestes
Aw = arm.matrix_world.copy(); Ar = Aw.to_quaternion(); sc = bpy.context.scene; VITS = {}
RAP = {v: 'Bip01 ' + k for k, v in NOMS.items()}
def poser(nom, s, f0, f1, conv, pas=1, marche=False, ech=1.0, boucle=True):
    """Rejoue sur le corps les rotations (monde) du squelette s, image par image."""
    act = bpy.data.actions.new(nom); arm.animation_data_create(); arm.animation_data.action = act; prec = {}
    hip = conv['Hips'][0]
    def pel(f): sc.frame_set(f); bpy.context.view_layer.update(); return (s.matrix_world @ s.pose.bones[hip].matrix).translation.copy()
    p0, p1 = pel(f0), pel(f1); av = Vector((p1.x - p0.x, p1.y - p0.y, 0)) if marche else Vector()
    if marche: VITS[nom] = round(av.length * ech / ((f1 - f0) / IPS), 3)
    ref = (Aw @ arm.data.bones['Hips'].matrix_local).translation
    for f in range(f0, f1 + 1, pas):
        sc.frame_set(f); bpy.context.view_layer.update(); mats = {}
        W_ = {n: (s.matrix_world @ s.pose.bones[e[0]].matrix).to_quaternion() @ e[1] for n, e in conv.items()}
        P = (s.matrix_world @ s.pose.bones[hip].matrix).translation - av * ((f - f0) / max(1, f1 - f0))
        P = Vector(((P.x - p0.x) * ech, (P.y - p0.y) * ech, P.z * ech))
        for b in arm.data.bones:
            n = b.name; pa = b.parent
            M = mats[pa.name] @ (pa.matrix_local.inverted() @ b.matrix_local) if pa else b.matrix_local.copy()
            qn = Ar.inverted() @ W_[n] if n in W_ else M.to_quaternion()
            pos = M.translation if pa else Aw.inverted() @ P
            R = Matrix.Translation(pos) @ qn.to_matrix().to_4x4(); mats[n] = R
            if n not in W_: continue
            L = M.inverted() @ R; pb = arm.pose.bones[n]; pb.rotation_mode = 'QUATERNION'; qq = L.to_quaternion()
            if n in prec and prec[n].dot(qq) < 0: qq.negate()
            prec[n] = qq.copy(); pb.rotation_quaternion = qq; t = (f - f0) * 30 / IPS
            pb.keyframe_insert('rotation_quaternion', frame=t)
            if not pa: pb.location = L.translation; pb.keyframe_insert('location', frame=t)
    act.use_fake_user = True
    print(' ', nom, f1 - f0 + 1, 'images', VITS.get(nom, ''), flush=True)
MOCAP = {'repos': '*_idle_drunk_01', 'marche': '*_walk_drunk', 'marche_b': '*_walk_bruised', 'marche_c': '*_walk_injured', 'course': '*_run_injured'}
IPS = 30
for nom, fic in MOCAP.items():
    L = glob.glob(f"{SRC}/Animations/*/{fic.replace('*', 'm' if G == 'h' else 'f')}.max.fbx") or [x for g_ in 'mf' for x in glob.glob(f"{SRC}/Animations/*/{fic.replace('*', g_)}.max.fbx")]
    if not L: print('ABSENT', fic); continue
    av, ac = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=L[0]); nv = [o for o in bpy.data.objects if o not in av]; s = next(o for o in nv if o.type == 'ARMATURE')
    f1 = max(int(x.frame_range[1]) for x in bpy.data.actions if x not in ac); f1 = min(f1, 240)
    poser(nom, s, 1, f1, {n: (RAP[n], Quaternion()) for n in os_ if n in RAP and RAP[n] in s.pose.bones}, marche=nom != 'repos')
    for o in nv: bpy.data.objects.remove(o)
# coup et chute : du soldat (autre squelette) ; on tourne chaque os du même écart depuis la pose de repos
av, ac = set(bpy.data.objects), set(bpy.data.actions)
bpy.ops.import_scene.gltf(filepath=OUT + '/soldat.glb'); nv = [o for o in bpy.data.objects if o not in av]; s = next(o for o in nv if o.type == 'ARMATURE')
import re
sb = {re.sub(r'_\d+$', '', b.name): b.name for b in s.data.bones}
IPS = sc.render.fps; Sw = s.matrix_world; conv = {}
SUIV = {'LeftArm': 'LeftForeArm', 'LeftForeArm': 'LeftHand', 'RightArm': 'RightForeArm', 'RightForeArm': 'RightHand', 'LeftHand': 'LeftHandMiddle1', 'RightHand': 'RightHandMiddle1',
        'LeftUpLeg': 'LeftLeg', 'LeftLeg': 'LeftFoot', 'RightUpLeg': 'RightLeg', 'RightLeg': 'RightFoot', 'LeftFoot': 'LeftToeBase', 'RightFoot': 'RightToeBase', 'Spine': 'Spine1', 'Spine1': 'Spine3', 'Spine3': 'Neck', 'Neck': 'Head'}
for x in ('Left', 'Right'):
    for f_ in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'):
        SUIV[f'{x}Hand{f_}1'] = f'{x}Hand{f_}2'; SUIV[f'{x}Hand{f_}2'] = f'{x}Hand{f_}3'
def repere(M, o, nom):                                # axes du corps au repos (le soldat est couché dans son fichier)
    h = lambda n: M @ o.data.bones[nom(n)].head_local
    z = (h('Neck') - h('Hips')).normalized(); x = h('LeftArm') - h('RightArm'); x = (x - z * x.dot(z)).normalized()
    return Matrix((x, z.cross(x), z)).transposed().to_quaternion()
REP = repere(Sw, s, lambda n: sb[n]) @ repere(Aw, arm, lambda n: n).inverted()
for n in os_:
    if n not in sb: continue
    rs = (Sw @ s.data.bones[sb[n]].matrix_local).to_quaternion(); rt = (Aw @ arm.data.bones[n].matrix_local).to_quaternion(); al = REP
    m = SUIV.get(n)
    if m in sb and m in arm.data.bones:
        ds = (Sw @ s.data.bones[sb[m]].head_local - Sw @ s.data.bones[sb[n]].head_local).normalized(); dt = (Aw @ arm.data.bones[m].head_local - Aw @ arm.data.bones[n].head_local).normalized()
        al = (REP @ dt).rotation_difference(ds) @ REP
    conv[n] = (sb[n], rs.inverted() @ al @ rt)
jambe = lambda M, o, nom: sum((M @ o.data.bones[nom(a)].head_local - M @ o.data.bones[nom(b)].head_local).length for a, b in (('LeftUpLeg', 'LeftLeg'), ('LeftLeg', 'LeftFoot')))
ech = jambe(Aw, arm, lambda n: n) / jambe(Sw, s, lambda n: sb[n]); print('échelle', ech)
for nom, src, pas in (('attaque', 'zombie_02_Attack', 1), ('mort', 'zombie_02_Death', 2)):
    x = next(k for k in bpy.data.actions if k.name.startswith(src) and k not in ac)
    s.animation_data_create()
    for tr in list(s.animation_data.nla_tracks): s.animation_data.nla_tracks.remove(tr)
    s.animation_data.action = x
    if hasattr(s.animation_data, 'action_slot') and x.slots: s.animation_data.action_slot = x.slots[0]
    poser(nom, s, int(x.frame_range[0]), int(x.frame_range[1]), conv, pas=pas, ech=ech)
for o in nv: bpy.data.objects.remove(o)
for x in list(bpy.data.actions):
    if not x.use_fake_user or x.name.split('.')[0] not in list(MOCAP) + ['attaque', 'mort']: bpy.data.actions.remove(x)
sc.render.fps = 30; sc.frame_set(0)
exporter(f'{OUT}/r_{ID}.glb', anim=True)
json.dump(VITS, open(f'{OUT}/r_{ID}_vitesses.json', 'w')); print(VITS)
