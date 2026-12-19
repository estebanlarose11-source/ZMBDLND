"""Construit la coque du souterrain (lot U8e) en morceaux glTF, comme le reste de la carte : les égouts et le métro de
souterrain.gd (salles, voûtes en anse de panier, cunette, bassin, voies, quais, escalier de sortie) et leur décor fixe
(tuyaux, caillebotis, garde-corps, vanne, traverses et rails, bancs, néons morts, panneaux, rideau de fer, gravats).

Dans Godot ce maillage était fait au lancement (SurfaceTool) ; ici il est écrit une fois pour toutes dans
Import/Carte/morceaux/sous_*.glb et inscrit dans layout_ue.json : zmb_import_carte.py en fait des maillages statiques
(Nanite, collision fine, champs de distance pour Lumen). Ce qui vit (lumières qui grésillent, néons allumés, eau,
passages, état « Sous », ambiance) est fait en jeu par AZSouterrain (Source/ZMBLAND/Monde/ZSouterrain.cpp).

Repère carte (m, Y en haut), descendu de 40 m (decaler_souterrain.py). UV en mètres divisés par la « taille » de la
matière (materiaux.json), ou multipliés par son « monde » (textures plaquées au monde dans Godot).
Relancer le script refait les mêmes fichiers.
"""
import json
import math
import os
import random
import shutil
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ICI = os.path.dirname(os.path.abspath(__file__))
CARTE = os.path.join(ICI, "..", "Import", "Carte")
TEXTURES = os.path.join(ICI, "..", "Import", "Textures")
SOURCES = os.path.join(ICI, "..", "Import", "Sources", "souterrain")
BIBLIO = os.path.join(ICI, "..", "ZMBLAND", "Content", "Data", "materiaux.json")

SOUS_Y = -40.0
LOW = 0.35
RAIL = -1.19
BALLAST = -1.45
CAR_Z = -52.0
CARS = [-55.05, -39.15]
CAR_LEN = 15.7
DOOR_N = 0.0
DOOR_S = 4.67

ROOMS = [
    {"id": "s0", "zone": "egouts", "r": [-20, 0, -14, 6], "kind": "flat", "h": 3.4, "fy": 0.0, "wall": "s_conc", "floor": "s_floor", "ceil": "s_conc"},
    {"id": "c1", "zone": "egouts", "r": [-58, 1, -20, 5], "kind": "vault", "spring": 1.75, "top": 3.1, "fy": 0.0, "wall": "s_brick", "floor": "s_pave"},
    {"id": "g1", "zone": "egouts", "r": [-44, -30, -42, 1], "kind": "vault", "spring": 1.5, "top": 2.4, "fy": 0.0, "wall": "s_brick", "floor": "s_floor"},
    {"id": "g1b", "zone": "egouts", "r": [-52, -16, -44, -14], "kind": "vault", "spring": 1.45, "top": 2.3, "fy": 0.0, "wall": "s_brick", "floor": "s_floor"},
    {"id": "k", "zone": "egouts", "r": [-50, -42, -34, -30], "kind": "flat", "h": 5.5, "fy": 0.0, "wall": "s_conc", "floor": "s_floor", "ceil": "s_conc"},
    {"id": "g2", "zone": "egouts", "r": [-66, -40, -50, -38], "kind": "vault", "spring": 1.5, "top": 2.4, "fy": 0.0, "wall": "s_brick", "floor": "s_floor"},
    {"id": "g3", "zone": "egouts", "r": [-66, -46, -64, -40], "kind": "vault", "spring": 1.5, "top": 2.4, "fy": 0.0, "wall": "s_brick", "floor": "s_floor"},
    {"id": "quai", "zone": "metro", "r": [-70, -58, -24, -46], "kind": "vault", "spring": 3.2, "top": 6.1, "fy": 0.0, "wall": "s_tile", "floor": "s_quai"},
    {"id": "tw", "zone": "metro", "r": [-76, -54, -70, -50], "kind": "vault", "spring": 0.9, "top": 3.6, "fy": BALLAST, "wall": "s_dirty", "floor": "s_gravel"},
    {"id": "te", "zone": "metro", "r": [-24, -54, -14, -50], "kind": "vault", "spring": 0.9, "top": 3.6, "fy": BALLAST, "wall": "s_dirty", "floor": "s_gravel"},
    {"id": "x1", "zone": "metro", "r": [-60, -46, -57, -44], "kind": "flat", "h": 2.6, "fy": 0.0, "wall": "s_tile_b", "floor": "s_quai", "ceil": "s_dirty"},
    {"id": "x2", "zone": "metro", "r": [-38, -46, -35, -44], "kind": "flat", "h": 2.6, "fy": 0.0, "wall": "s_tile_b", "floor": "s_quai", "ceil": "s_dirty"},
    {"id": "sortie", "zone": "metro", "r": [-48, -61, -45, -58], "kind": "flat", "h": 3.2, "fy": 0.0, "wall": "s_tile", "floor": "s_quai", "ceil": "s_dirty", "open": ["s"]},
]
SUBS = [
    [[-57, 2, -21, 4], -0.6, "s_silt", "s_conc"],
    [[-47, -39, -37, -33], -1.6, "s_silt", "s_conc"],
    [[-70, -54, -24, -50], BALLAST, "s_gravel", "s_dirty"],
]
BENCHES = [(-62.0, -46.5), (-47.0, -46.5), (-31.0, -46.5), (-58.0, -57.5), (-40.0, -57.5), (-28.0, -57.5)]

# images du métro (fichiers d'origine du jeu, faits pour lui) : matières « anonymes » de layout_ue.json
IMAGES = {
    "sous_station": ("station.jpg", 0.35, None),
    "sous_affiche_1": ("affiche_1.jpg", 0.85, None),
    "sous_affiche_2": ("affiche_2.jpg", 0.85, None),
    "sous_affiche_3": ("affiche_3.jpg", 0.85, None),
    "sous_affiche_5": ("affiche_5.jpg", 0.85, None),
    "sous_plan_ligne": ("plan_ligne.jpg", 0.6, None),
    "sous_plaque_1": ("plaque_1.jpg", 0.5, None),
    "sous_plaque_2": ("plaque_2.jpg", 0.5, None),
    "sous_plaque_3": ("plaque_3.jpg", 0.5, None),
    "sous_plaque_4": ("plaque_4.jpg", 0.5, None),
    "sous_sortie": ("sortie.jpg", 0.4, 0.55),
}
UNIES = {
    "sous_jour": {"couleur": [0.78, 0.84, 0.92, 1.0], "emission": [0.78, 0.84, 0.92, 2.2], "metal": 0.0, "rugosite": 0.9},
    "sous_trou": {"couleur": [0.01, 0.01, 0.01, 1.0], "metal": 0.0, "rugosite": 1.0},
    "sous_eveil": {"couleur": [0.62, 0.52, 0.16, 1.0], "metal": 0.0, "rugosite": 0.7},
    "sous_panneau": {"couleur": [0.05, 0.09, 0.2, 1.0], "metal": 0.0, "rugosite": 0.5},
}


def room_at(x, z):
    for rm in ROOMS:
        r = rm["r"]
        if r[0] <= x < r[2] and r[1] <= z < r[3]:
            return rm
    return None


def sub_at(x, z):
    for s in SUBS:
        r = s[0]
        if r[0] <= x < r[2] and r[1] <= z < r[3]:
            return s
    return None


def fy_at(x, z):
    s = sub_at(x, z)
    if s is not None:
        return s[1]
    rm = room_at(x, z)
    return rm["fy"] if rm is not None else 0.0


def ceil_y(rm, x, z):
    if rm["kind"] == "flat":
        return rm["h"]
    r = rm["r"]
    w = r[2] - r[0]
    d = r[3] - r[1]
    if w < d:
        t = min(max(min(x - r[0], r[2] - x) / (w / 2.0), 0.0), 1.0)
    else:
        t = min(max(min(z - r[1], r[3] - z) / (d / 2.0), 0.0), 1.0)
    return rm["spring"] + (rm["top"] - rm["spring"]) * math.sqrt(max(0.0, 1.0 - (1.0 - t) * (1.0 - t)))


# ------------------------------------------------------------------------------------------------ maillage
def v3(x, y, z):
    return np.array([x, y, z], dtype=np.float64)


def rot(rx=0.0, ry=0.0, rz=0.0):
    """Godot : Basis.from_euler (ordre YXZ) : R = Ry · Rx · Rz."""
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Ry @ Rx @ Rz


class Mb:
    def __init__(self):
        self.p, self.n, self.uv, self.i = [], [], [], []

    def quad(self, P, N, U):
        P = [np.asarray(q, dtype=np.float64) for q in P]
        N = [np.asarray(q, dtype=np.float64) for q in N]
        fn = np.cross(P[1] - P[0], P[2] - P[0])
        if np.dot(fn, fn) < 1e-14:
            fn = np.cross(P[2] - P[0], P[3] - P[0])
        if np.dot(fn, N[0] + N[2]) < 0.0:          # glTF : face avant dans le sens inverse des aiguilles
            P = [P[0], P[3], P[2], P[1]]
            N = [N[0], N[3], N[2], N[1]]
            U = [U[0], U[3], U[2], U[1]]
        b = len(self.p)
        for k in range(4):
            self.p.append(P[k])
            self.n.append(N[k] / (np.linalg.norm(N[k]) or 1.0))
            self.uv.append(U[k])
        self.i += [b, b + 1, b + 2, b, b + 2, b + 3]

    def tri(self, P, N, U):
        P = [np.asarray(q, dtype=np.float64) for q in P]
        fn = np.cross(P[1] - P[0], P[2] - P[0])
        if np.dot(fn, np.asarray(N[0]) + np.asarray(N[1]) + np.asarray(N[2])) < 0.0:
            P = [P[0], P[2], P[1]]
            N = [N[0], N[2], N[1]]
            U = [U[0], U[2], U[1]]
        b = len(self.p)
        for k in range(3):
            self.p.append(P[k])
            nn = np.asarray(N[k], dtype=np.float64)
            self.n.append(nn / (np.linalg.norm(nn) or 1.0))
            self.uv.append(U[k])
        self.i += [b, b + 1, b + 2]


class Glb:
    def __init__(self):
        self.mb = {}

    def b(self, mat):
        if mat not in self.mb:
            self.mb[mat] = Mb()
        return self.mb[mat]

    def quad(self, mat, P, N, U):
        self.b(mat).quad(P, N, U)

    def wall(self, mat, a, b, y0a, y0b, ya, yb, nrm):
        u0 = a[0] + a[1]
        u1 = u0 + math.hypot(b[0] - a[0], b[1] - a[1])
        self.quad(mat, [v3(a[0], y0a, a[1]), v3(b[0], y0b, b[1]), v3(b[0], yb, b[1]), v3(a[0], ya, a[1])], [nrm] * 4,
                  [(u0, -y0a), (u1, -y0b), (u1, -yb), (u0, -ya)])

    def flat(self, mat, x0, z0, x1, z1, y, up):
        nr = v3(0, 1, 0) if up else v3(0, -1, 0)
        P = [v3(x0, y, z1), v3(x1, y, z1), v3(x1, y, z0), v3(x0, y, z0)]
        self.quad(mat, P, [nr] * 4, [(q[0], q[2]) for q in P])

    def box(self, mat, c, s, rx=0.0, ry=0.0, rz=0.0, faces="all"):
        """Pavé de taille s centré en c (repère carte), tourné (Godot, YXZ) ; UV en mètres sur chaque face."""
        R = rot(rx, ry, rz)
        c = np.asarray(c, dtype=np.float64)
        h = np.asarray(s, dtype=np.float64) / 2.0
        for ax in range(3):
            for sg in (-1.0, 1.0):
                if faces != "all" and (ax, sg) not in faces:
                    continue
                a1, a2 = [k for k in range(3) if k != ax]
                nl = np.zeros(3)
                nl[ax] = sg
                P, U = [], []
                for (e1, e2) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = np.zeros(3)
                    q[ax] = sg * h[ax]
                    q[a1] = e1 * h[a1]
                    q[a2] = e2 * h[a2]
                    P.append(c + R @ q)
                    if ax == 1:
                        U.append((q[0], q[2]))
                    else:
                        U.append((q[2 if ax == 0 else 0], -q[1]))
                self.quad(mat, P, [R @ nl] * 4, U)

    def cyl(self, mat, a, b, r, seg=12, caps=True):
        a = np.asarray(a, dtype=np.float64)
        b = np.asarray(b, dtype=np.float64)
        d = b - a
        L = np.linalg.norm(d)
        if L < 1e-6:
            return
        d /= L
        t = np.cross(d, [0, 1, 0]) if abs(d[1]) < 0.9 else np.cross(d, [1, 0, 0])
        t /= np.linalg.norm(t)
        w = np.cross(d, t)
        circ = 2 * math.pi * r
        for k in range(seg):
            t0, t1 = 2 * math.pi * k / seg, 2 * math.pi * (k + 1) / seg
            n0 = t * math.cos(t0) + w * math.sin(t0)
            n1 = t * math.cos(t1) + w * math.sin(t1)
            u0, u1 = circ * k / seg, circ * (k + 1) / seg
            self.quad(mat, [a + n0 * r, a + n1 * r, b + n1 * r, b + n0 * r], [n0, n1, n1, n0],
                      [(u0, 0), (u1, 0), (u1, L), (u0, L)])
            if caps:
                for (o, nn) in ((a, -d), (b, d)):
                    self.b(mat).tri([o, o + n0 * r, o + n1 * r], [nn] * 3,
                                    [(0, 0), (math.cos(t0) * r, math.sin(t0) * r), (math.cos(t1) * r, math.sin(t1) * r)])

    def plaque(self, mat, w, h, at, ry, frame=None, depth=0.012):
        """Image plaquée au mur (souterrain.gd _panel) : face tournée vers +z local, puis lacet ry ; cadre facultatif."""
        R = rot(0, ry, 0)
        at = np.asarray(at, dtype=np.float64)
        P = [at + R @ v3(-w / 2, -h / 2, depth), at + R @ v3(w / 2, -h / 2, depth), at + R @ v3(w / 2, h / 2, depth),
             at + R @ v3(-w / 2, h / 2, depth)]
        nrm = R @ v3(0, 0, 1)
        # l'image couvre la plaque (UV 0..1, v vers le bas)
        self.quad(mat, P, [nrm] * 4, [(0, 1), (1, 1), (1, 0), (0, 0)])
        if frame:
            for (c, s) in (((0, h / 2 + 0.02, 0.01), (w + 0.08, 0.04, 0.025)), ((0, -h / 2 - 0.02, 0.01), (w + 0.08, 0.04, 0.025)),
                           ((-w / 2 - 0.02, 0, 0.01), (0.04, h, 0.025)), ((w / 2 + 0.02, 0, 0.01), (0.04, h, 0.025))):
                self.box(frame, at + R @ np.asarray(c, dtype=np.float64), s, 0, ry, 0)

    def ecrire(self, chemin, echelle_uv):
        """Un seul nœud, un maillage, une primitive par matière « ZM_<clé> ». Renvoie (matières, sommets)."""
        mats = sorted(k for k in self.mb if self.mb[k].p)
        blob = bytearray()
        views, accs, prims, materials = [], [], [], []

        def push(arr, target, comp, typ, mn=None, mx=None):
            while len(blob) % 4:
                blob.append(0)
            o = len(blob)
            data = arr.tobytes()
            blob.extend(data)
            views.append({"buffer": 0, "byteOffset": o, "byteLength": len(data), "target": target})
            a = {"bufferView": len(views) - 1, "componentType": comp, "count": int(arr.shape[0]), "type": typ}
            if mn is not None:
                a["min"] = mn
                a["max"] = mx
            accs.append(a)
            return len(accs) - 1

        total = 0
        for mi, m in enumerate(mats):
            mb = self.mb[m]
            P = np.array(mb.p, dtype=np.float64)
            P[:, 1] += SOUS_Y
            N = np.array(mb.n, dtype=np.float64)
            k = echelle_uv(m)
            U = np.array(mb.uv, dtype=np.float64)
            if not m.startswith("sous_"):
                U = U * k
            I = np.array(mb.i, dtype=np.uint32)
            # tangentes par triangle (sens de u), moyennées par sommet
            T = np.zeros((len(P), 3))
            Bv = np.zeros((len(P), 3))
            tri = I.reshape(-1, 3)
            p0, p1, p2 = P[tri[:, 0]], P[tri[:, 1]], P[tri[:, 2]]
            u0, u1, u2 = U[tri[:, 0]], U[tri[:, 1]], U[tri[:, 2]]
            e1, e2 = p1 - p0, p2 - p0
            d1, d2 = u1 - u0, u2 - u0
            det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
            det[np.abs(det) < 1e-12] = 1e-12
            ft = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / det[:, None]
            fb = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / det[:, None]
            for c in range(3):
                np.add.at(T, tri[:, c], ft)
                np.add.at(Bv, tri[:, c], fb)
            T = T - N * np.sum(T * N, axis=1, keepdims=True)
            ln = np.linalg.norm(T, axis=1)
            bad = ln < 1e-9
            alt = np.cross(N, [0, 1, 0])
            alt[np.linalg.norm(alt, axis=1) < 1e-6] = [1, 0, 0]
            T[bad] = alt[bad]
            T /= np.linalg.norm(T, axis=1, keepdims=True)
            wsg = np.where(np.sum(np.cross(N, T) * Bv, axis=1) < 0.0, -1.0, 1.0)
            T4 = np.concatenate([T, wsg[:, None]], axis=1)
            ip = push(P.astype(np.float32), 34962, 5126, "VEC3", P.min(axis=0).tolist(), P.max(axis=0).tolist())
            inn = push(N.astype(np.float32), 34962, 5126, "VEC3")
            it = push(T4.astype(np.float32), 34962, 5126, "VEC4")
            iu = push(U.astype(np.float32), 34962, 5126, "VEC2")
            ii = push(I, 34963, 5125, "SCALAR")
            prims.append({"attributes": {"POSITION": ip, "NORMAL": inn, "TANGENT": it, "TEXCOORD_0": iu}, "indices": ii, "material": mi})
            materials.append({"name": "ZM_" + m, "pbrMetallicRoughness": {"baseColorFactor": [0.6, 0.6, 0.6, 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.9}})
            total += len(P)
        while len(blob) % 4:
            blob.append(0)
        j = {"asset": {"generator": "ZMBLAND construire_souterrain.py", "version": "2.0"}, "scene": 0,
             "scenes": [{"nodes": [0]}], "nodes": [{"name": os.path.splitext(os.path.basename(chemin))[0], "mesh": 0}],
             "meshes": [{"primitives": prims}], "materials": materials, "accessors": accs, "bufferViews": views,
             "buffers": [{"byteLength": len(blob)}]}
        js = json.dumps(j, separators=(",", ":")).encode("utf-8")
        js += b" " * ((4 - len(js) % 4) % 4)
        corps = struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
        with open(chemin, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 12 + len(corps)) + corps)
        return mats, total


# ------------------------------------------------------------------------------------------------ la coque
RIGHT, LEFT, BACK, FORWARD = v3(1, 0, 0), v3(-1, 0, 0), v3(0, 0, 1), v3(0, 0, -1)


def coque(G, rm):
    r = rm["r"]
    cm = rm.get("ceil", rm["wall"])
    if rm["kind"] == "flat":
        for z in range(r[1], r[3]):
            for x in range(r[0], r[2]):
                if (x, z) == (-17, 5):          # le puits du regard d'arrivée
                    continue
                G.flat(cm, x, z, x + 1, z + 1, rm["h"], False)
    else:
        voute(G, rm)
    for z in range(r[1], r[3]):
        for x in range(r[0], r[2]):
            s = sub_at(x + 0.5, z + 0.5)
            fy = fy_at(x + 0.5, z + 0.5)
            G.flat(s[2] if s is not None else rm["floor"], x, z, x + 1, z + 1, fy, True)
            murs_case(G, rm, x, z, fy)


def voute(G, rm):
    r = rm["r"]
    w = r[2] - r[0]
    d = r[3] - r[1]
    across_x = w < d
    a0 = r[0] if across_x else r[1]
    span = w if across_x else d
    l0 = r[1] if across_x else r[0]
    l1 = r[3] if across_x else r[2]
    n = 16 if span > 6.0 else 12
    pts, arc = [], [0.0]
    for i in range(n + 1):
        a = a0 + span * i / n
        if across_x:
            y = ceil_y(rm, a + 0.0001, (r[1] + r[3]) / 2.0)
        else:
            y = ceil_y(rm, (r[0] + r[2]) / 2.0, a + 0.0001)
        pts.append((a, y))
        if i > 0:
            arc.append(arc[-1] + math.hypot(a - pts[i - 1][0], y - pts[i - 1][1]))

    def vn(i):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        tx, ty = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(tx, ty) or 1.0
        tx, ty = tx / ln, ty / ln
        nx, ny = ty, -tx
        mid = (pts[0][0] + pts[-1][0]) / 2.0
        if ny > 0.0 or (abs(ny) < 1e-3 and nx * (pts[i][0] - mid) > 0.0):
            nx, ny = -nx, -ny
        return nx, ny

    for i in range(n):
        (a0_, y0), (a1_, y1) = pts[i], pts[i + 1]
        n0, n1 = vn(i), vn(i + 1)
        if across_x:
            P = [v3(a0_, y0, l0), v3(a1_, y1, l0), v3(a1_, y1, l1), v3(a0_, y0, l1)]
            N = [v3(n0[0], n0[1], 0), v3(n1[0], n1[1], 0), v3(n1[0], n1[1], 0), v3(n0[0], n0[1], 0)]
        else:
            P = [v3(l0, y0, a0_), v3(l0, y1, a1_), v3(l1, y1, a1_), v3(l1, y0, a0_)]
            N = [v3(0, n0[1], n0[0]), v3(0, n1[1], n1[0]), v3(0, n1[1], n1[0]), v3(0, n0[1], n0[0])]
        U = [(arc[i], l0), (arc[i + 1], l0), (arc[i + 1], l1), (arc[i], l1)]
        G.quad(rm["wall"], P, N, U)


def cy_edge(rm, p, nrm):
    return ceil_y(rm, p[0] + nrm[0] * 0.01, p[1] + nrm[2] * 0.01)


def lerp2(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def murs_case(G, rm, x, z, fy):
    r = rm["r"]
    sides = [(-1, 0, RIGHT, (x, z + 1), (x, z), "w"), (1, 0, LEFT, (x + 1, z), (x + 1, z + 1), "e"),
             (0, -1, BACK, (x, z), (x + 1, z), "s"), (0, 1, FORWARD, (x + 1, z + 1), (x, z + 1), "n")]
    for (dx, dz, nrm, a, b, nom) in sides:
        nx, nz = x + 0.5 + dx, z + 0.5 + dz
        voisin = room_at(nx, nz)
        bord = (nom == "w" and x == r[0]) or (nom == "e" and x == r[2] - 1) or (nom == "s" and z == r[1]) or (nom == "n" and z == r[3] - 1)
        if bord and nom in rm.get("open", []):
            continue
        steps = 4 if rm["kind"] == "vault" else 1
        if voisin is None:
            for k in range(steps):
                pa, pb = lerp2(a, b, k / steps), lerp2(a, b, (k + 1) / steps)
                G.wall(rm["wall"], pa, pb, fy, fy, cy_edge(rm, pa, nrm), cy_edge(rm, pb, nrm), nrm)
            continue
        nfy = fy_at(nx, nz)
        if nfy > fy + 0.01:
            s = sub_at(x + 0.5, z + 0.5)
            G.wall(s[3] if s is not None else rm["wall"], a, b, fy, fy, nfy, nfy, nrm)
        if voisin is not rm:
            for k in range(steps):
                pa, pb = lerp2(a, b, k / steps), lerp2(a, b, (k + 1) / steps)
                ma, mb_ = cy_edge(rm, pa, nrm), cy_edge(rm, pb, nrm)
                oa = ceil_y(voisin, pa[0] - nrm[0] * 0.01, pa[1] - nrm[2] * 0.01)
                ob = ceil_y(voisin, pb[0] - nrm[0] * 0.01, pb[1] - nrm[2] * 0.01)
                if ma > oa + 0.01 or mb_ > ob + 0.01:
                    G.wall(rm["wall"], pa, pb, min(oa, ma), min(ob, mb_), ma, mb_, nrm)


# ------------------------------------------------------------------------------------------------ le décor fixe
def gravats(G, at, rayon, n, rng, mat="souterrain_rubble"):
    for _ in range(n):
        a = rng.uniform(0, 2 * math.pi)
        d = rayon * math.sqrt(rng.random())
        s = (rng.uniform(0.15, 0.6), rng.uniform(0.1, 0.35), rng.uniform(0.15, 0.5))
        G.box(mat, (at[0] + math.cos(a) * d, at[1] + s[1] * 0.3, at[2] + math.sin(a) * d), s,
              rng.uniform(-0.4, 0.4), rng.uniform(0, math.pi), rng.uniform(-0.4, 0.4))


def echelle(G, bas, haut, z, x, larg=0.5, mat="souterrain_steel"):
    """Échelle de service le long d'un mur nord ou sud (barreaux tous les 28 cm)."""
    for dx in (-larg / 2, larg / 2):
        G.box(mat, (x + dx, (bas + haut) / 2, z), (0.05, haut - bas, 0.07))
    y = bas + 0.25
    while y < haut - 0.1:
        G.cyl(mat, (x - larg / 2, y, z), (x + larg / 2, y, z), 0.016, 8, caps=False)
        y += 0.28


def garde_corps(G, x, z0, z1, h=1.0, mat="souterrain_rust"):
    for zz in (z0, (z0 + z1) / 2, z1):
        G.cyl(mat, (x, 0.0, zz), (x, h, zz), 0.025, 8)
    G.cyl(mat, (x, h, z0), (x, h, z1), 0.025, 8)
    G.cyl(mat, (x, h * 0.5, z0), (x, h * 0.5, z1), 0.02, 8)


def egouts(G):
    rng = random.Random(1402)
    # regard d'arrivée : puits carré au-dessus de s0, échelle, plaque poussée (le jour : AZSouterrain)
    for (a, b, nrm) in (((-17, 6), (-16, 6), FORWARD), ((-16, 5), (-17, 5), BACK), ((-17, 5), (-17, 6), RIGHT), ((-16, 6), (-16, 5), LEFT)):
        G.wall("s_conc", a, b, 3.4, 3.4, 4.8, 4.8, nrm)
    G.box("sous_jour", (-16.5, 4.82, 5.5), (0.9, 0.04, 0.9))
    echelle(G, 0.0, 4.75, 5.86, -16.5, 0.45)
    G.plaque("sous_plaque_2", 0.8, 0.2, (-20.6, 1.45, 4.97), math.pi, "souterrain_steel")
    # collecteur : cornières sur les bords de la cunette, tuyaux, colliers, câbles
    for zb, out in ((2.0, 1.0), (4.0, -1.0)):
        G.box("souterrain_rust_dark", (-39.0, -0.025, zb + out * 0.025), (36.0, 0.05, 0.05))
    for (y, r, m) in ((0.4, 0.16, "souterrain_rust"), (0.78, 0.1, "souterrain_rust_dark")):
        G.cyl(m, (-57.9, y, 4.72), (-20.1, y, 4.72), r, 14)
    for x in range(-57, -20, 3):
        G.box("souterrain_rust_dark", (x + 0.5, 0.58, 4.92), (0.06, 0.6, 0.12))
    for k in range(4):
        zz = 1.08 + (k % 2) * 0.03
        G.cyl("kit_caoutchouc", (-57.9, 0.62 + k * 0.045, zz), (-20.1, 0.62 + k * 0.045, zz), 0.022, 6, caps=False)
    for x in range(-56, -20, 4):
        G.box("souterrain_steel", (x, 0.68, 1.05), (0.05, 0.25, 0.1))
    G.plaque("sous_plaque_1", 0.8, 0.2, (-42.9, 1.4, 1.03), 0.0, "souterrain_steel")
    G.plaque("sous_plaque_4", 0.8, 0.2, (-56.0, 1.4, 4.97), math.pi, "souterrain_steel")
    # grilles de la rue au-dessus (le jour qui tombe) : un regard dans la voûte
    for gx in (-27.0, -49.5):
        G.box("sous_jour", (gx, 3.14, 3.0), (0.7, 0.05, 0.35))
        for k in range(6):
            G.box("souterrain_rust_dark", (gx - 0.32 + k * 0.128, 3.08, 3.0), (0.03, 0.06, 0.36))
    # passerelle sur la cunette
    G.box("souterrain_grate", (-30.0, -0.03, 3.0), (2.0, 0.06, 2.0))
    for xs in (-30.96, -29.04):
        garde_corps(G, xs, 2.05, 3.95)
    # bout ouest : déversoir derrière une grille tordue
    G.quad("sous_trou", [v3(-57.97, -0.6, 2.0), v3(-57.97, -0.6, 4.0), v3(-57.97, 1.0, 4.0), v3(-57.97, 1.0, 2.0)], [RIGHT] * 4,
           [(0, 0), (1, 0), (1, 1), (0, 1)])
    for k in range(9):
        z0 = 2.1 + k * 0.22
        G.cyl("souterrain_rust_dark", (-57.85, -0.6, z0), (-57.85 + (0.25 if k in (3, 4) else 0.0), 1.0, z0 + (0.15 if k == 4 else 0.0)), 0.02, 6)
    # galerie G1 : un tuyau, la plaque de rue
    G.cyl("souterrain_rust", (-43.75, 1.25, 0.9), (-43.75, 1.25, -29.9), 0.08, 12)
    G.plaque("sous_plaque_3", 0.8, 0.2, (-42.03, 1.4, -27.0), -math.pi / 2, "souterrain_steel")
    # alcôve G1b : l'éboulement
    gravats(G, (-51.5, 0.0, -15.0), 1.0, 14, rng)
    # chambre des vannes : margelles, caillebotis, garde-corps, vanne, échelle vers la plaque soudée
    for zz in (-33.0, -39.0):
        G.box("souterrain_conc", (-42.0, -0.02, zz + (0.1 if zz < -35 else -0.1)), (10.0, 0.1, 0.2))
    G.box("souterrain_grate", (-42.0, -0.03, -36.0), (2.0, 0.06, 6.0))
    for xs in (-42.96, -41.04):
        for zz in range(-39, -32, 2):
            G.cyl("souterrain_rust", (xs, 0.0, zz), (xs, 1.05, zz), 0.025, 8)
        G.cyl("souterrain_rust", (xs, 1.05, -39.0), (xs, 1.05, -33.0), 0.028, 8)
    G.box("souterrain_rust_dark", (-36.94, -0.1, -36.0), (0.12, 2.2, 2.2))
    for zz in (-37.15, -34.85):
        G.box("souterrain_rust", (-36.9, 0.6, zz), (0.22, 3.6, 0.16))
    G.box("souterrain_rust", (-36.9, 2.4, -36.0), (0.24, 0.2, 2.5))
    G.cyl("souterrain_steel", (-36.9, 1.0, -36.0), (-36.9, 3.4, -36.0), 0.04, 10)
    for k in range(16):                                   # le volant (anneau de 16 segments) et ses rayons
        a0, a1 = 2 * math.pi * k / 16, 2 * math.pi * (k + 1) / 16
        G.cyl("souterrain_rust", (-36.9 + math.cos(a0) * 0.39, 3.05, -36.0 + math.sin(a0) * 0.39),
              (-36.9 + math.cos(a1) * 0.39, 3.05, -36.0 + math.sin(a1) * 0.39), 0.03, 6, caps=False)
    for k in range(3):
        G.box("souterrain_rust", (-36.9, 3.05, -36.0), (0.78, 0.04, 0.04), 0, k * math.pi / 3, 0)
    echelle(G, 0.0, 5.45, -41.86, -35.6, 0.5)
    G.cyl("souterrain_rust_dark", (-35.6, 5.465, -41.4), (-35.6, 5.515, -41.4), 0.42, 20)
    G.cyl("souterrain_rust_dark", (-49.9, 4.2, -30.2), (-34.1, 4.2, -30.2), 0.2, 16)
    G.cyl("souterrain_rust", (-49.9, 3.6, -30.25), (-34.1, 3.6, -30.25), 0.12, 14)
    # la lampe pendue (le modèle manque) : abat-jour de tôle au bout d'un câble
    G.cyl("kit_caoutchouc", (-44.5, 5.5, -36.0), (-44.5, 4.75, -36.0), 0.008, 6)
    G.cyl("souterrain_steel", (-44.5, 4.75, -36.0), (-44.5, 4.55, -36.0), 0.18, 16)
    # G2, G3 : tuyau, le mur cassé qui donne sur le quai (gravats, carreaux tombés)
    G.cyl("souterrain_rust", (-50.1, 1.3, -38.25), (-65.9, 1.3, -38.25), 0.09, 12)
    gravats(G, (-65.0, 0.0, -46.3), 1.1, 12, rng)
    for _ in range(10):
        G.box("souterrain_tile", (-65.0 + rng.uniform(-1.2, 1.2), 0.006, -46.8 + rng.uniform(-0.6, 0.5)), (0.15, 0.012, 0.075), 0, rng.uniform(0, 6.28), 0)


def banc(G, at):
    face = 1.0 if at[1] < -52.0 else -1.0      # dos au mur, tourné vers les voies
    ry = 0.0 if face > 0 else math.pi
    R = rot(0, ry, 0)
    o = v3(at[0], 0.0, at[1])

    def p(x, y, z):
        return o + R @ v3(x, y, z)
    for x in (-0.75, 0.75):
        G.box("souterrain_steel", p(x, 0.21, 0.0), (0.06, 0.42, 0.4), 0, ry, 0)
        G.box("souterrain_steel", p(x, 0.67, -0.2), (0.06, 0.5, 0.06), -0.15, ry, 0)
    for k in range(4):
        G.box("souterrain_wood", p(0, 0.44, -0.15 + k * 0.1), (1.8, 0.035, 0.085), 0, ry, 0)
    for k in range(2):
        G.box("souterrain_wood", p(0, 0.66 + k * 0.13, -0.22 - k * 0.02), (1.8, 0.085, 0.03), -0.15, ry, 0)


def metro(G):
    rng = random.Random(404)
    # nez de quai (béton clair) et bande d'éveil
    for (e, sg) in ((-50.0, 1.0), (-54.0, -1.0)):
        G.box("souterrain_edge", (-47.0, -0.04, e + sg * 0.17), (46.0, 0.09, 0.4))
        G.box("sous_eveil", (-47.0, 0.003, e + sg * 0.55), (46.0, 0.012, 0.4))
    # les voies : traverses, rails, rail de traction sous son capot
    for x in range(-75, -14):
        for k in range(2):
            G.box("souterrain_sleeper", (x + 0.25 + k * 0.5, BALLAST + 0.06, CAR_Z), (0.24, 0.16, 2.5))
    for zz in (CAR_Z - 0.7175, CAR_Z + 0.7175):
        G.box("souterrain_rust", (-45.0, RAIL - 0.08, zz), (62.0, 0.16, 0.07))
        G.box("souterrain_steel", (-45.0, RAIL - 0.005, zz), (62.0, 0.02, 0.075))
    G.box("souterrain_rust_dark", (-45.0, RAIL - 0.1, CAR_Z - 1.55), (62.0, 0.1, 0.09))
    G.box("souterrain_wood", (-45.0, RAIL + 0.03, CAR_Z - 1.55), (62.0, 0.03, 0.3))
    # tunnel ouest éboulé, poteau du feu rouge (la lampe : AZSouterrain)
    gravats(G, (-73.5, BALLAST, -52.0), 2.2, 30, rng)
    G.box("souterrain_steel", (-17.0, 0.4 + BALLAST + 1.45 - 1.45, -53.8), (0.18, 0.4, 0.18))
    # rampes de néons sous la voûte : les cadres, et les tubes morts (ceux qui marchent : AZSouterrain)
    allumes = {(-62, 1), (-44, 1), (-30, 1), (-56, 0), (-40, 0)}
    for side in (-46.45, -57.55):
        for x in range(-68, -24, 4):
            G.box("souterrain_steel", (x + 0.5, 3.05, side), (1.3, 0.09, 0.16))
            if (x, 1 if side > -50.0 else 0) not in allumes:
                G.cyl("batiments_tube_eteint", (x + 0.5 - 0.61, 2.99, side), (x + 0.5 + 0.61, 2.99, side), 0.025, 8)
    # noms de la station, affiches, plans
    for (x, z, ry) in ((-51.0, -46.02, math.pi), (-30.0, -46.02, math.pi), (-62.0, -57.98, 0.0), (-38.0, -57.98, 0.0)):
        G.plaque("sous_station", 2.6, 0.49, (x, 2.3, z), ry, "souterrain_steel")
    for (n, x, z, ry) in ((1, -55.0, -46.02, math.pi), (2, -43.0, -46.02, math.pi), (5, -26.5, -46.02, math.pi),
                          (3, -66.0, -57.98, 0.0), (1, -54.5, -57.98, 0.0), (2, -42.0, -57.98, 0.0)):
        G.plaque("sous_affiche_%d" % n, 1.2, 1.6, (x, 1.55, z), ry, "souterrain_steel")
    G.plaque("sous_plan_ligne", 1.6, 0.8, (-68.0, 1.6, -46.02), math.pi, "souterrain_steel")
    G.plaque("sous_plan_ligne", 1.6, 0.8, (-26.0, 1.6, -57.98), 0.0, "souterrain_steel")
    # (les bancs : le vrai modèle, posé par l'import, voir POSES)
    # plaques d'acier jetées entre le quai et les portes arrachées de la rame (on passe d'un quai à l'autre par là)
    for cx in CARS:
        G.box("souterrain_steel", (cx + DOOR_N, -0.012, -50.33), (1.24, 0.025, 0.72), 0.0, 0.0, 0.02)
        G.box("souterrain_steel", (cx + DOOR_S, -0.012, -53.67), (1.24, 0.025, 0.72), 0.0, 0.0, -0.02)
    # les portes arrachées de la première voiture, sur le quai
    G.box("souterrain_steel", (CARS[0] + 1.6, 0.02, -48.6), (0.62, 0.04, 1.9), 0, 0.5, 0)
    G.box("souterrain_steel", (CARS[0] + 0.7, 0.07, -48.9), (0.62, 0.04, 1.9), 0.06, -0.2, 0)
    # sortie place du Marché : rideau de fer baissé ; rue des Tanneurs : éboulement
    for k in range(13):
        G.box("souterrain_shutter", (-58.5, 0.1 + k * 0.2, -44.1), (3.0, 0.19, 0.04), 0.08, 0, 0)
    gravats(G, (-36.5, 0.0, -44.6), 1.4, 20, rng)
    # panneaux « SORTIE » pendus
    for (z, ry) in ((-55.2, 0.0), (-48.8, math.pi)):
        R = rot(0, ry, 0)
        c = v3(-46.5, 2.75, z)
        G.box("souterrain_steel", c, (1.0, 0.32, 0.08), 0, ry, 0)
        G.plaque("sous_sortie", 0.94, 0.3, c, ry, None, 0.045)
        G.plaque("sous_sortie", 0.94, 0.3, c, ry + math.pi, None, 0.045)
        for x in (-0.4, 0.4):
            q = c + R @ v3(x, 0.16, 0)
            G.cyl("souterrain_steel", q, q + v3(0, 1.2, 0), 0.008, 6)


def escalier(G):
    x0, x1 = -48.0, -45.0
    for k in range(20):
        z = -61.0 - k * 0.3
        y = k * 0.17
        G.flat("s_quai", x0, z - 0.3, x1, z, y + 0.17, True)
        G.wall("s_quai", (x0, z), (x1, z), y, y, y + 0.17, y + 0.17, BACK)
    top = 20 * 0.17
    G.flat("s_quai", x0, -70.0, x1, -67.0, top, True)
    for k in range(9):
        za, zb = -61.0 - k, -62.0 - k
        fa = min(max((-61.0 - za) / 6.0, 0.0), 1.0) * top
        fb = min(max((-61.0 - zb) / 6.0, 0.0), 1.0) * top
        G.wall("s_tile", (x0, za), (x0, zb), fa, fb, fa + 3.2, fb + 3.2, RIGHT)
        G.wall("s_tile", (x1, zb), (x1, za), fb, fa, fb + 3.2, fa + 3.2, LEFT)
        G.quad("s_dirty", [v3(x0, fa + 3.2, za), v3(x1, fa + 3.2, za), v3(x1, fb + 3.2, zb), v3(x0, fb + 3.2, zb)], [v3(0, -1, 0)] * 4,
               [(x0, za), (x1, za), (x1, zb), (x0, zb)])
    G.wall("s_tile", (x1, -70.0), (x0, -70.0), top, top, top + 3.2, top + 3.2, BACK)
    for xs in (x0 + 0.06, x1 - 0.06):
        G.cyl("souterrain_steel", (xs, 0.9, -61.0), (xs, 0.9 + top, -67.0), 0.025, 8)
    G.box("souterrain_shutter", (-46.5, top + 2.4, -68.6), (3.0, 1.6, 0.06))
    G.box("sous_jour", (-46.5, top + 0.8, -69.9), (2.9, 1.6, 0.02))


# ------------------------------------------------------------------------------------------------ objets posés
# souterrain.gd _prop(nom, taille, place, lacet) : un modèle de la carte mis à la taille voulue (level.gd fit : sans le
# déformer, centré, posé par le bas). Les modèles qui manquent (échelle, caisse à outils, clé à molette, lampe
# torche, lampe pendue, caisse plastique, caisse en bois) sont remplacés par le décor taillé ou attendent leur livraison.
PROPS = [
    # les égouts
    ("ph/cardboard_box_01", (0.5, 0.4, 0.4), (-14.7, 0.0, 0.7), 1.2),
    ("ph/industrial_caged_sconce", (0.25, 0.35, 0.25), (-14.18, 2.45, 3.0), -math.pi / 2),
    ("ph/industrial_caged_sconce", (0.25, 0.35, 0.25), (-24.0, 1.35, 4.85), math.pi),
    ("ph/industrial_caged_sconce", (0.25, 0.35, 0.25), (-35.0, 1.35, 4.85), math.pi),
    ("ph/industrial_caged_sconce", (0.25, 0.35, 0.25), (-46.0, 1.35, 4.85), math.pi),
    ("ph/industrial_caged_sconce", (0.25, 0.35, 0.25), (-55.0, 1.35, 4.85), math.pi),
    ("ph/old_tyre", (0.7, 0.25, 0.7), (-41.0, -0.45, 3.0), 0.4, 0.25),
    ("ph/trashbag", (0.6, 0.55, 0.6), (-25.5, 0.0, 1.4), 2.1),
    ("ph/trashbag", (0.6, 0.55, 0.6), (-38.0, 0.0, 4.5), 4.4),
    ("ph/trashbag", (0.6, 0.55, 0.6), (-52.0, 0.0, 1.4), 0.9),
    ("ph/trashbag", (0.6, 0.55, 0.6), (-47.0, 0.0, 4.6), 5.6),
    ("ph/security_light", (0.35, 0.2, 0.2), (-42.12, 1.75, -12.0), -math.pi / 2),
    ("ph/sledgehammer_01", (0.9, 0.12, 0.25), (-47.2, 0.0, -14.5), 2.0),
    ("ph/old_gas_mask", (0.25, 0.2, 0.25), (-45.6, 0.0, -14.4), 1.0),
    ("ph/industrial_caged_sconce", (0.25, 0.35, 0.25), (-36.0, 2.5, -30.15), math.pi),
    ("ph/wooden_military_crate", (1.0, 0.55, 0.6), (-48.6, 0.0, -31.0), 0.1),
    ("ph/old_military_crate", (0.8, 0.45, 0.5), (-48.4, 0.55, -31.0), -0.1),
    ("ph/flood_lights", (0.6, 1.6, 0.6), (-35.3, 0.0, -31.0), 2.4),
    ("ph/trashbag", (0.6, 0.5, 0.6), (-58.0, 0.0, -39.4), 0.7),
    # le métro
    ("ph/wall_clock", (0.45, 0.45, 0.08), (-47.0, 2.9, -46.06), math.pi),
    ("ph/metal_trash_can", (0.45, 0.7, 0.45), (-65.0, 0.0, -46.4), 1.3),
    ("ph/metal_trash_can", (0.45, 0.7, 0.45), (-40.5, 0.0, -46.4), 3.9),
    ("ph/metal_trash_can", (0.45, 0.7, 0.45), (-27.0, 0.0, -46.4), 0.4),
    ("ph/metal_trash_can", (0.45, 0.7, 0.45), (-51.5, 0.0, -57.6), 5.2),
    ("ph/metal_trash_can", (0.45, 0.7, 0.45), (-34.0, 0.0, -57.6), 2.6),
    ("ph/security_camera_01", (0.3, 0.25, 0.4), (-69.6, 3.0, -46.4), math.pi * 0.75),
    ("ph/security_camera_01", (0.3, 0.25, 0.4), (-24.4, 3.0, -57.6), -math.pi * 0.25),
    ("ph/wooden_military_crate", (1.0, 0.55, 0.6), (-67.5, 0.0, -47.0), 0.05),
    ("ph/wooden_military_crate", (1.0, 0.55, 0.6), (-67.4, 0.55, -47.05), -0.08),
    ("ph/old_military_crate", (0.8, 0.45, 0.5), (-66.2, 0.0, -47.1), 0.3),
    ("ph/flood_lights", (0.6, 1.6, 0.6), (-66.5, 0.3, -56.0), 0.6, 0.0, math.pi / 2),
    ("ph/medical_box", (0.45, 0.3, 0.3), (-36.0, 0.0, -48.0), 0.8),
    ("ph/cardboard_box_01", (0.55, 0.45, 0.45), (-58.0, 0.0, -48.5), 1.9),
    ("ph/trashbag", (0.55, 0.45, 0.45), (-33.0, 0.0, -49.0), 4.1),
    ("ph/cardboard_box_01", (0.55, 0.45, 0.45), (-45.0, 0.0, -56.2), 0.3),
    ("ph/trashbag", (0.55, 0.45, 0.45), (-29.0, 0.0, -55.5), 2.8),
    ("ph/cardboard_box_01", (0.55, 0.45, 0.45), (-61.0, 0.0, -56.8), 5.0),
    ("ph/trashbag", (0.55, 0.45, 0.45), (-49.5, 0.0, -47.3), 1.1),
]
SOUTERRAIN_MODELES = ["rame", "banc", "portillon"]


def bornes_modele(fichier):
    from preparer_modeles_souterrain import aplatir, bornes, lire
    j, binb = lire(os.path.join(CARTE, fichier))
    return bornes(aplatir(j, binb))


def transfo(R, origine):
    return [float(v) for v in list(R[:, 0]) + list(R[:, 1]) + list(R[:, 2]) + list(origine)]


def poses(lay):
    out = []
    cache = {}
    for e in PROPS:
        ident, size, at, ry = e[0], e[1], e[2], e[3]
        rx = e[4] if len(e) > 4 else 0.0
        rz = e[5] if len(e) > 5 else 0.0
        m = lay["modeles"].get(ident)
        if not m:
            print("modèle absent : " + ident)
            continue
        if ident not in cache:
            cache[ident] = bornes_modele(m["fichier"])
        lo, hi = cache[ident]
        s = np.maximum(hi - lo, 1e-4)
        k = float(min(size[0] / s[0], size[1] / s[1], size[2] / s[2]))
        c = (lo + hi) / 2.0 * k
        o = v3(-c[0], -lo[1] * k, -c[2])
        R = rot(rx, ry, rz)
        out.append({"groupe": "Souterrain", "id": ident, "t": transfo(R * k, v3(at[0], at[1] + SOUS_Y, at[2]) + R @ o)})
    # la rame (deux voitures), les sièges de quai, le tourniquet au pied de l'escalier
    for cx in CARS:
        out.append({"groupe": "Souterrain", "id": "souterrain/rame", "t": transfo(np.eye(3), v3(cx, SOUS_Y, CAR_Z))})
    for (bx, bz) in BENCHES:
        ry = 0.0 if bz < -52.0 else math.pi
        Rg = rot(0, ry, 0)
        out.append({"groupe": "Souterrain", "id": "souterrain/banc",
                    "t": transfo(rot(0, ry + math.pi, 0), v3(bx, SOUS_Y, bz) + Rg @ v3(0, 0, -0.05))})
    out.append({"groupe": "Souterrain", "id": "souterrain/portillon", "t": transfo(np.eye(3), v3(-47.56, SOUS_Y, -59.6))})
    return out


# ------------------------------------------------------------------------------------------------ écriture
def main():
    biblio = json.load(open(BIBLIO, encoding="utf-8"))

    def echelle_uv(m):
        e = biblio.get("coque_" + m if m.startswith("s_") else m, {})
        if "taille" in e:
            return 1.0 / float(e["taille"])
        if "monde" in e:
            return float(e["monde"])
        if "uv" in e:
            return 1.0 / float(e["uv"])
        return 0.5

    def cle(m):
        return "coque_" + m if m.startswith("s_") else m

    fichiers = {}
    for zone in ("egouts", "metro"):
        G = Glb()
        for rm in ROOMS:
            if rm["zone"] == zone:
                coque(G, rm)
        if zone == "egouts":
            egouts(G)
        else:
            metro(G)
            escalier(G)
        # « s_conc » -> « coque_s_conc » : le nom des matières de la carte
        G2 = Glb()
        for k, mb in G.mb.items():
            G2.mb[cle(k)] = mb
        chemin = os.path.join(CARTE, "morceaux", "sous_%s.glb" % zone)
        mats, n = G2.ecrire(chemin, lambda m: echelle_uv(m))
        fichiers[zone] = (chemin, mats, n)
        print("%s : %d sommets, %d matières" % (os.path.basename(chemin), n, len(mats)))

    # les images du métro : copiées sous Import/Textures/souterrain (matières anonymes de layout_ue.json)
    os.makedirs(os.path.join(TEXTURES, "souterrain"), exist_ok=True)
    lay_p = os.path.join(CARTE, "layout_ue.json")
    lay = json.load(open(lay_p, encoding="utf-8"))
    for k, (img, rug, em) in IMAGES.items():
        shutil.copyfile(os.path.join(SOURCES, img), os.path.join(TEXTURES, "souterrain", img))
        d = {"couleur": [1.0, 1.0, 1.0, 1.0], "metal": 0.0, "rugosite": rug, "tex": "res://assets/souterrain/" + img,
             "type": "StandardMaterial3D"}
        if em:
            d["emission"] = [1.0, 1.0, 1.0, em]
        lay["matieres"][k] = d
    for k, d in UNIES.items():
        lay["matieres"][k] = dict(d, type="StandardMaterial3D")
    lay["morceaux"] = [m for m in lay["morceaux"] if not os.path.basename(m["fichier"]).startswith("sous_")]
    for zone, (chemin, mats, n) in fichiers.items():
        lay["morceaux"].append({"fichier": "morceaux/" + os.path.basename(chemin), "groupe": "sous", "matieres": mats, "ok": True, "sommets": n})
    for nom in SOUTERRAIN_MODELES:
        f = "modeles/souterrain__%s.glb" % nom
        if os.path.exists(os.path.join(CARTE, f)):
            lay["modeles"]["souterrain/" + nom] = {"fichier": f, "ok": True, "poses": 0}
        else:
            print("à préparer d'abord (preparer_modeles_souterrain.py) : " + f)
    lay["poses"] = [p for p in lay["poses"] if p.get("groupe") != "Souterrain"]
    nouvelles = poses(lay)
    for p in nouvelles:
        if p["id"].startswith("souterrain/"):
            lay["modeles"][p["id"]]["poses"] += 1
    lay["poses"] += nouvelles
    print("poses du souterrain : %d" % len(nouvelles))
    with open(lay_p, "w", encoding="utf-8") as f:
        json.dump(lay, f, ensure_ascii=False, indent="\t")
        f.write("\n")
    print("layout_ue.json : %d morceaux" % len(lay["morceaux"]))


if __name__ == "__main__":
    main()
