# Donne le squelette et les animations du soldat à un personnage sans squelette (Sketchfab, pose en T ou en A).
#  1. le squelette du soldat est recalé sur le corps du personnage (articulations trouvées dans le maillage),
#     dans SA pose (bras à l'horizontale ou en A) ;
#  2. peau calculée par Blender (chaleur des os), trous bouchés par le sommet voisin ;
#  3. le personnage est replié dans la pose de repos du soldat (mêmes orientations d'os) ;
#  4. les animations du soldat lui vont alors telles quelles (seules les positions sont mises à l'échelle).
# usage : python squelette.py -- <scene.gltf> <nom> <hauteur> <dossier de travail> [options json]  (voir faire.sh)
import bpy, sys, math, json, os
import numpy as np
from mathutils import Matrix, Vector, Quaternion
from mathutils.kdtree import KDTree

ARGS = sys.argv[sys.argv.index("--") + 1:]
SRC, NAME, HT, OUT = ARGS[0], ARGS[1], float(ARGS[2]), ARGS[3]
OPT = json.loads(ARGS[4]) if len(ARGS) > 4 else {}
DONOR = os.environ.get("ZB_DONOR") or os.path.join(OUT, "donor.blend")      # fait par donneur.py
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.open_mainfile(filepath=DONOR)
DA = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
DA.name = "donneur"
DB = bpy.data.objects["donor_body"]
def surf(me, n=250000, seed=1):
    """points tirés au hasard sur toute la surface (les tranches d'un maillage léger ont trop peu de sommets)"""
    me.calc_loop_triangles()
    co = np.array([v.co[:] for v in me.vertices])
    tri = np.array([t.vertices[:] for t in me.loop_triangles])
    a, b, c = co[tri[:, 0]], co[tri[:, 1]], co[tri[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    rng = np.random.default_rng(seed)
    idx = rng.choice(len(tri), n, p=area / area.sum())
    u, v = rng.random(n), rng.random(n)
    f = u + v > 1; u[f], v[f] = 1 - u[f], 1 - v[f]
    return a[idx] + (b[idx] - a[idx]) * u[:, None] + (c[idx] - a[idx]) * v[:, None]
DV = surf(DB.data)
HD = DV[:, 2].max() - DV[:, 2].min()
DREST = {b.name: b.matrix_local.copy() for b in DA.data.bones}
DPAR = {b.name: (b.parent.name if b.parent else None) for b in DA.data.bones}
ORDER = [b.name for b in DA.data.bones]              # parents avant enfants
def dh(n): return DREST[n].translation.copy()
def ddir(n): return DREST[n].to_3x3().col[1].normalized()

# ------------------------------------------------------------------ personnage
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=SRC)
bpy.context.view_layer.update()
new = [o for o in bpy.data.objects if o not in before]
meshes = [o for o in new if o.type == "MESH"]
for o in meshes:
    mw = o.matrix_world.copy()
    o.parent = None
    o.data = o.data.copy() if o.data.users > 1 else o.data
    o.data.transform(mw)
    o.matrix_world = Matrix()
for o in new:
    if o.type != "MESH": bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.select_all(action="DESELECT")
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1: bpy.ops.object.join()
M = bpy.context.view_layer.objects.active
M.name = NAME
for m in M.modifiers: M.modifiers.remove(m)
# hauteur voulue, pieds au sol, centré
V = np.array([v.co[:] for v in M.data.vertices])
if OPT.get("rotz"):
    M.data.transform(Matrix.Rotation(math.radians(OPT["rotz"]), 4, "Z")); V = np.array([v.co[:] for v in M.data.vertices])
k = HT / (V[:, 2].max() - V[:, 2].min())
feet = V[V[:, 2] < V[:, 2].min() + 0.06 * (V[:, 2].max() - V[:, 2].min())]
off = Vector((-(V[:, 0].min() + V[:, 0].max()) / 2, -feet[:, 1].mean(), -V[:, 2].min()))
M.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(off))
V = surf(M.data)
S = HT / HD                                           # rapport des tailles
print("PERSO", NAME, "sommets", len(V), "taille", V.max(0) - V.min(0), "S", round(S, 3))

def core(P, z, band, xlim):
    """tranche horizontale ; garde le morceau qui contient x = 0 (le tronc), sans les bras"""
    t = P[np.abs(P[:, 2] - z) < band]
    t = t[np.abs(t[:, 0]) < xlim]
    if len(t) == 0: return None
    xs = np.sort(t[:, 0])
    cuts = np.where(np.diff(xs) > 0.03)[0]
    starts = np.concatenate(([0], cuts + 1)); ends = np.concatenate((cuts, [len(xs) - 1]))
    best = None
    for a_, b_ in zip(starts, ends):
        lo, hi = xs[a_], xs[b_]
        d = 0.0 if lo <= 0 <= hi else min(abs(lo), abs(hi))
        if best is None or d < best[0]: best = (d, lo, hi)
    return t[(t[:, 0] >= best[1]) & (t[:, 0] <= best[2])]

def side_leg(P, z, band, sgn):
    t = P[np.abs(P[:, 2] - z) < band]
    t = t[t[:, 0] * sgn > 0.01]
    t = t[np.abs(t[:, 0]) < 0.25 * (P[:, 2].max())]
    return t

# ------------------------------------------------------------------ articulations
J = {}            # position voulue de la tête d'os
AIM = {}          # point visé par l'os (sa direction)
def scaled(n): return dh(n) * S
def yoff(z_t, z_d):
    a = core(V, z_t, 0.015 * HT, 0.16 * HT); b = core(DV, z_d, 0.015 * HD, 0.16 * HD)
    if a is None or b is None or len(a) < 5 or len(b) < 5: return 0.0
    return float(np.median(a[:, 1]) - np.median(b[:, 1]) * S)

for n in ["Hips_01", "Spine_011", "Spine1_012", "Spine2_013", "Spine3_014", "Neck_053", "Head_054"]:
    p = scaled(n); p.y += yoff(p.z, dh(n).z); p.x = 0.0
    J[n] = p
# largeur des épaules : tronc à hauteur de poitrine
def halfw(P, z, H):
    t = core(P, z, 0.015 * H, 0.2 * H)
    return (t[:, 0].max() - t[:, 0].min()) / 2 if t is not None and len(t) else None
zc_d = dh("Spine2_013").z
wr = (halfw(V, zc_d * S, HT) or 1) / (halfw(DV, zc_d, HD) * S or 1)
print("demi-largeurs poitrine", halfw(V, zc_d * S, HT), halfw(DV, zc_d, HD) * S, "à", zc_d)
wr = float(np.clip(wr, 0.8, 1.5)) * OPT.get("shoulder_k", 1.0)
print("largeur des épaules ×", round(wr, 3))
for side, sg in (("Left", 1), ("Right", -1)):
    sh, arm = side + "Shoulder_" + {"Left": "034", "Right": "015"}[side], side + "Arm_" + {"Left": "035", "Right": "016"}[side]
    for n in (sh, arm):
        p = scaled(n); p.x *= wr; p.y += yoff(p.z, dh(n).z) * 0.5
        J[n] = p
    if "shoulder_dz" in OPT: J[arm].z += OPT["shoulder_dz"] * HT
    # jambes : centre de chaque cuisse / genou / cheville
    up, leg, foot = [side + s for s in (("UpLeg_02", "Leg_03", "Foot_04") if side == "Left" else ("UpLeg_06", "Leg_07", "Foot_08"))]
    for n in (up, leg, foot):
        p = scaled(n)
        zt, zd = p.z, dh(n).z
        if n == up: zt, zd = zt * 0.88, zd * 0.88      # sous le bassin : les deux cuisses sont séparées
        a, b = side_leg(V, zt, 0.012 * HT, sg), side_leg(DV, zd, 0.012 * HD, sg)
        if len(a) > 5 and len(b) > 5:
            p.x += float(np.median(a[:, 0]) - np.median(b[:, 0]) * S)
            p.y += float(np.median(a[:, 1]) - np.median(b[:, 1]) * S)
        J[n] = p

# bras : du point d'épaule, on suit le bras par coquilles (sphères) jusqu'au bout des doigts
def arm_chain(side, sg):
    arm = side + "Arm_" + {"Left": "035", "Right": "016"}[side]
    fa = side + "ForeArm_" + {"Left": "036", "Right": "017"}[side]
    hd = side + "Hand_" + {"Left": "037", "Right": "018"}[side]
    mid = side + "HandMiddle3_" + {"Left": "046", "Right": "027"}[side]
    S0 = J[arm]
    # sommets du bras : du bon côté, en dehors du tronc et des jambes
    P = V[V[:, 0] * sg > 0]
    P = P[(P[:, 2] <= S0.z + 0.08 * HT) & (P[:, 2] >= 0.25 * HT)]
    # tronc / jambes à chaque hauteur : largeur du morceau central
    zs = np.linspace(0.25 * HT, S0.z + 0.08 * HT, 40); lim = []
    for z in zs:
        t = core(V, z, 0.012 * HT, 0.3 * HT)
        w = (np.abs(t[:, 0]).max() if t is not None and len(t) else 0.0)
        lim.append(w)
    lim = np.array(lim)
    li = np.interp(P[:, 2], zs, lim)
    P = P[np.abs(P[:, 0]) > np.minimum(li + 0.015 * HT, np.abs(S0.x) + 0.25 * HT)]
    P = P[np.abs(P[:, 0]) > abs(S0.x) * 0.9]
    d = np.linalg.norm(P - np.array(S0[:]), axis=1)
    tip = Vector(P[d.argmax()])
    Ld = (dh(fa) - dh(arm)).length, (dh(hd) - dh(fa)).length, (dh(mid) - dh(hd)).length + 0.025
    tot = sum(Ld); real = (tip - S0).length
    r = real / tot
    def shell(c, rad, away):
        dd = np.linalg.norm(P - np.array(c[:]), axis=1)
        sel = P[(np.abs(dd - rad) < 0.025 * HT) & (np.linalg.norm(P - np.array(S0[:]), axis=1) > away)]
        return Vector(sel.mean(0)) if len(sel) > 3 else None
    E = shell(S0, Ld[0] * r, 0.0) or S0.lerp(tip, Ld[0] / tot)
    W = shell(E, Ld[1] * r, (E - S0).length) or S0.lerp(tip, (Ld[0] + Ld[1]) / tot)
    print(side, "épaule", tuple(round(v, 3) for v in S0), "coude", tuple(round(v, 3) for v in E), "poignet", tuple(round(v, 3) for v in W), "doigts", tuple(round(v, 3) for v in tip), "bras ×", round(r / S, 3))
    J[fa] = E; J[hd] = W; AIM[hd] = tip
    return r

RARM = {}
for side, sg in (("Left", 1), ("Right", -1)):
    RARM[side] = arm_chain(side, sg)

# articulations données à la main (coordonnées du fichier source glTF : y en haut, face vers +z), pour un corps loin
# des proportions du soldat (le Colosse : tête basse et en avant)
for n, g in OPT.get("Jg", {}).items():
    J[n] = Vector(((g[0] + off.x) * k, (-g[2] + off.y) * k, (g[1] + off.z) * k))
for n in ("Spine3_014", "Neck_053", "Head_054"): print("ARTIC", n, tuple(round(v, 3) for v in J[n]))
# os qui visent la tête de leur enfant
CHILD = {"Hips_01": None, "Spine_011": "Spine1_012", "Spine1_012": "Spine2_013", "Spine2_013": "Spine3_014", "Spine3_014": "Neck_053",
         "Neck_053": "Head_054"}
for side, ids in (("Left", ("02", "03", "04", "034", "035", "036", "037")), ("Right", ("06", "07", "08", "015", "016", "017", "018"))):
    CHILD[side + "UpLeg_" + ids[0]] = side + "Leg_" + ids[1]
    CHILD[side + "Leg_" + ids[1]] = side + "Foot_" + ids[2]
    CHILD[side + "Shoulder_" + ids[3]] = side + "Arm_" + ids[4]
    CHILD[side + "Arm_" + ids[4]] = side + "ForeArm_" + ids[5]
    CHILD[side + "ForeArm_" + ids[5]] = side + "Hand_" + ids[6]
for n, c in CHILD.items():
    if c: AIM[n] = J[c]
HANDTIP = {"LeftHand_037": "LeftHandMiddle3_046", "RightHand_018": "RightHandMiddle3_027"}

# ------------------------------------------------------------------ squelette recalé, dans la pose du personnage
T = DA.copy(); T.data = DA.data.copy(); T.name = NAME + "_rig"; T.data.name = NAME + "_rig"
bpy.context.scene.collection.objects.link(T)
T.animation_data_clear()
for pb in T.pose.bones:      # la dernière image d'animation du soldat est restée dans la pose
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
ROT = {}; HEAD = {}; LEN = {}
for n in ORDER:
    p = DPAR[n]
    Rp = ROT[p] if p else Quaternion()
    if n in J: h = J[n]
    elif p:
        sc = S * (RARM["Left" if n.startswith("Left") else "Right"] / S if ("Hand" in n and "Hand_" not in n) else 1.0)
        h = HEAD[p] + Rp @ ((dh(n) - dh(p)) * sc)
    else: h = dh(n) * S
    R = Rp.copy()
    if n in AIM:
        # ce qui doit tourner : le segment tête → enfant du soldat (ses os ne pointent pas forcément vers l'enfant)
        dv = (dh(CHILD[n]) - dh(n)) if CHILD.get(n) else (dh(HANDTIP[n]) - dh(n))
        cur = (Rp @ dv).normalized()
        want = (AIM[n] - h).normalized()
        R = cur.rotation_difference(want) @ Rp
    ROT[n] = R; HEAD[n] = h
    LEN[n] = DA.data.bones[n].length * S
bpy.ops.object.select_all(action="DESELECT")
T.select_set(True); bpy.context.view_layer.objects.active = T
bpy.ops.object.mode_set(mode="EDIT")
eb = T.data.edit_bones
for b in eb: b.use_connect = False
for n in ORDER:
    m = (ROT[n].to_matrix() @ DREST[n].to_3x3()).to_4x4(); m.translation = HEAD[n]
    eb[n].matrix = m
    eb[n].length = max(LEN[n], 0.01)
bpy.ops.object.mode_set(mode="OBJECT")
for b in T.data.bones:
    b.use_deform = b.name not in ("_rootJoint", "LeftFootHeel_00", "RightFootHeel_010")

# ------------------------------------------------------------------ peau
# la chaleur des os échoue sur les maillages en morceaux (yeux, cheveux, vêtements) : on la calcule sur une
# enveloppe d'un seul tenant (remaillage en voxels), puis on reporte les poids sur le vrai maillage
for vox in [OPT.get("voxel", 0.013), 0.016, 0.02, 0.025]:
    PX = M.copy(); PX.data = M.data.copy(); PX.name = NAME + "_enveloppe"
    bpy.context.scene.collection.objects.link(PX)
    for m in list(PX.modifiers): PX.modifiers.remove(m)
    PX.vertex_groups.clear()
    rm = PX.modifiers.new("vox", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = vox * HT / 1.78
    bpy.ops.object.select_all(action="DESELECT"); PX.select_set(True); bpy.context.view_layer.objects.active = PX
    bpy.ops.object.modifier_apply(modifier=rm.name)
    bpy.ops.object.select_all(action="DESELECT")
    PX.select_set(True); T.select_set(True); bpy.context.view_layer.objects.active = T
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    pw = np.array([sum(g.weight for g in v.groups) for v in PX.data.vertices])
    bad = int((pw < 1e-4).sum())
    print("enveloppe", vox, len(PX.data.vertices), "sommets, sans os :", bad)
    if bad < 0.02 * len(pw) or OPT.get("poids") == "distance": break
    if vox == 0.025 and bad > 0.5 * len(pw): break       # la chaleur des os échoue partout : poids à la distance
    bpy.data.objects.remove(PX, do_unlink=True)
if bad > 0.5 * len(pw) or OPT.get("poids") == "distance":
    # repli (le Colosse : corps massif, voûté, couvert de chaînes) : poids selon la distance à chaque os, côté gauche et
    # droit séparés, doigts et bouts exclus, puis lissés sur l'enveloppe (d'un seul tenant) comme le ferait la chaleur
    PX.vertex_groups.clear()
    bones = [b for b in T.data.bones if b.use_deform and not any(k in b.name for k in ("HandThumb", "HandIndex", "HandMiddle",
             "HandRing", "HandPinky", "HeadTop", "End", "Toe", "Eye", "Heel"))]
    co = np.array([v.co[:] for v in PX.data.vertices])
    Wt = np.zeros((len(co), len(bones)))
    for k, b in enumerate(bones):
        a = np.array(b.head_local[:]); t = np.array(b.tail_local[:]); ab = t - a
        u = np.clip(((co - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
        d = np.linalg.norm(co - (a + u[:, None] * ab), axis=1)
        w = 1.0 / (d + 0.02 * HT) ** 5
        if b.name.startswith("Left"): w[co[:, 0] < -0.04 * HT] = 0.0
        if b.name.startswith("Right"): w[co[:, 0] > 0.04 * HT] = 0.0
        Wt[:, k] = w
    Wt /= Wt.sum(1, keepdims=True) + 1e-12
    ed = np.array([e.vertices[:] for e in PX.data.edges])
    deg = np.bincount(ed.ravel(), minlength=len(co)).astype(float)[:, None] + 1e-9
    for it in range(int(OPT.get("lisse", 12))):
        acc = np.zeros_like(Wt)
        np.add.at(acc, ed[:, 0], Wt[ed[:, 1]]); np.add.at(acc, ed[:, 1], Wt[ed[:, 0]])
        Wt = 0.5 * Wt + 0.5 * acc / deg
    for k, b in enumerate(bones):
        g = PX.vertex_groups.new(name=b.name)
        idx = np.where(Wt[:, k] > 0.01)[0]
        for i in idx: g.add([int(i)], float(Wt[i, k]), "REPLACE")
    print("POIDS à la distance :", len(bones), "os,", len(co), "sommets")
M.vertex_groups.clear()
for g in PX.vertex_groups: M.vertex_groups.new(name=g.name)
dt = M.modifiers.new("poids", "DATA_TRANSFER"); dt.object = PX
dt.use_vert_data = True; dt.data_types_verts = {"VGROUP_WEIGHTS"}; dt.vert_mapping = "POLYINTERP_NEAREST"
dt.layers_vgroup_select_src = "ALL"; dt.layers_vgroup_select_dst = "NAME"
bpy.ops.object.select_all(action="DESELECT"); M.select_set(True); bpy.context.view_layer.objects.active = M
bpy.ops.object.modifier_apply(modifier=dt.name)
bpy.data.objects.remove(PX, do_unlink=True)
M.parent = T
mod = M.modifiers.new("Armature", "ARMATURE"); mod.object = T
groups = {g.index: g.name for g in M.vertex_groups}
nw = np.array([sum(g.weight for g in v.groups) for v in M.data.vertices])
holes = np.where(nw < 1e-4)[0]
print("PEAU sommets sans os :", len(holes), "/", len(nw))
if len(holes) and len(holes) < len(nw):
    ok = np.where(nw >= 1e-4)[0]
    kd = KDTree(len(ok))
    for i, vi in enumerate(ok): kd.insert(M.data.vertices[int(vi)].co, i)
    kd.balance()
    for vi in holes:
        _, i, _ = kd.find(M.data.vertices[int(vi)].co)
        src = M.data.vertices[int(ok[i])]
        for g in src.groups:
            M.vertex_groups[g.group].add([int(vi)], g.weight, "REPLACE")
# au plus 4 os par sommet, poids normalisés
bpy.ops.object.select_all(action="DESELECT"); M.select_set(True); bpy.context.view_layer.objects.active = M
bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

# ------------------------------------------------------------------ repli dans la pose de repos du soldat
bpy.ops.object.select_all(action="DESELECT"); T.select_set(True); bpy.context.view_layer.objects.active = T
bpy.ops.object.mode_set(mode="POSE")
depth = {}
for n in ORDER: depth[n] = depth[DPAR[n]] + 1 if DPAR[n] else 0
for lvl in range(max(depth.values()) + 1):
    for n in ORDER:
        if depth[n] != lvl: continue
        pb = T.pose.bones[n]
        m = DREST[n].to_3x3().to_4x4(); m.translation = pb.matrix.translation
        pb.matrix = m
    bpy.context.view_layer.update()
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.object.select_all(action="DESELECT"); M.select_set(True); bpy.context.view_layer.objects.active = M
mod = [m for m in M.modifiers if m.type == "ARMATURE"][0]
bpy.ops.object.modifier_apply(modifier=mod.name)
_c = np.array([v.co[:] for v in M.data.vertices]); print("MAILLAGE replié", _c.min(0).round(2), _c.max(0).round(2))
bpy.ops.object.select_all(action="DESELECT"); T.select_set(True); bpy.context.view_layer.objects.active = T
bpy.ops.object.mode_set(mode="POSE")
bpy.ops.pose.armature_apply(selected=False)
for pb in T.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
bpy.ops.object.mode_set(mode="OBJECT")
mod = M.modifiers.new("Armature", "ARMATURE"); mod.object = T
bpy.context.view_layer.update()
# contrôle : orientations identiques au soldat
err = max((T.data.bones[n].matrix_local.to_3x3() @ DREST[n].to_3x3().inverted() - Matrix.Identity(3)).to_quaternion().angle if False else
          T.data.bones[n].matrix_local.to_quaternion().rotation_difference(DREST[n].to_quaternion()).angle for n in ORDER)
print("REPOS écart max d'orientation (rad)", round(err, 5))

# ------------------------------------------------------------------ animations du soldat
hips_k = T.data.bones["Hips_01"].head_local.z / DA.data.bones["Hips_01"].head_local.z
print("bassin ×", round(hips_k, 3))
names = []
for act in [a for a in bpy.data.actions]:
    orig = act.name
    act.name = orig + "_donneur"
    na = act.copy(); na.name = orig
    for fc in (na.fcurves if hasattr(na, "fcurves") else [f for l in na.layers for s in l.strips for cb in s.channelbags for f in cb.fcurves]):
        if fc.data_path.endswith(".location"):
            kk = hips_k if '"Hips_01"' in fc.data_path else S
            for kp in fc.keyframe_points:
                kp.co[1] *= kk; kp.handle_left[1] *= kk; kp.handle_right[1] *= kk
    names.append(na)
T.animation_data_create()
for na in names:
    tr = T.animation_data.nla_tracks.new(); tr.name = na.name
    st = tr.strips.new(na.name, int(na.frame_range[0]), na)
    if hasattr(st, "action_slot") and len(na.slots): st.action_slot = na.slots[0]
    tr.mute = False
bpy.data.objects.remove(DA, do_unlink=True)
bpy.data.objects.remove(DB, do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, NAME + ".blend"))
print("FINI", NAME, [n.name for n in names])
