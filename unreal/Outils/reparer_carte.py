"""Répare la carte exportée de Godot (Import/Carte) : ce que des shaders Godot cachaient ou dessinaient et qui sortait blanc
ou plein dans Unreal, et le cordon de l'armée qui enfermait le joueur dans un quart de la carte.

  1. décor fantôme : l'ancienne ville (shader city, effacée au sud du mur par « clip_z »), les rayons de lumière et les
     colonnes de brume verte ne sont pas des surfaces : retirés (ils sortaient en blocs blancs ou verts, avec collision) ;
  2. brèches : deux panneaux de grillage ouverts à l'ouest et à l'est (rues z = 25 et z = 85), un au nord (x = 29). Les quartiers,
     le mini-golf et le centre-ville deviennent accessibles. Le barrage z = 116,5 reste fermé : le nord se gagne par le métro ;
  3. tours de bureaux : UV de façade à l'échelle (42 m par tuile, comme tower.gdshader), une matière par façade, et reculées
     de 62 m : elles traversaient les casernes du secteur militaire.

  6. toits du complexe : les plafonds n'ont qu'une face, tournée vers le bas ; le soleil passait au travers. Une dalle de
     béton est ajoutée 30 cm au-dessus de chaque plafond.

Python 3 + numpy. Refaire : python3 unreal/Outils/reparer_carte.py (sans effet la deuxième fois).
"""
import json
import math
import os
import re
import sys

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from glb_sans_webp import ecrire_glb, lire_glb  # noqa: E402

IMPORT = os.path.join(ICI, "..", "Import")
CARTE = os.path.join(IMPORT, "Carte")
FANTOMES = {"ZM_anon_650a1150": "city", "ZM_anon_424e29a0": "rayon", "ZM_anon_611ae9ce": "brume", "ZM_anon_7761c5e6": "brume"}
GRILLAGE = ("ZM_anon_6660801c", "ZM_anon_3f307f8e")
# (x0, x1, z0, z1) : les triangles de grillage dont le centre est dedans sont retirés
BRECHES = [(-38.2, -36.8, 20.5, 29.5), (-38.2, -36.8, 79.5, 88.6), (92.8, 94.2, 20.5, 29.5), (92.8, 94.2, 79.5, 88.6),
           (24.9, 34.0, 149.8, 151.2)]
# objets des barrages qui bouchent les brèches (les blocs des bords restent)
PASSAGES = [(-43.5, -38.0, 21.0, 27.2), (-43.5, -38.0, 81.0, 87.2), (94.0, 99.0, 21.0, 27.2), (94.0, 99.0, 81.0, 87.2),
            (25.0, 31.5, 146.5, 156.0)]
BOUCHONS = ("ph/concrete_road_barrier", "ville/sacs", "ville/treteau", "ville/carcasses")
TOURS = [(-30.0, 292.0, 26.0, 72.0, "022", 0.1), (6.0, 318.0, 30.0, 112.0, "024", 0.0), (42.0, 288.0, 24.0, 64.0, "021", -0.2),
         (74.0, 312.0, 34.0, 94.0, "025", 0.05), (108.0, 296.0, 22.0, 58.0, "022", 0.3), (142.0, 322.0, 28.0, 82.0, "024", 0.0)]
RECUL = 62.0
TUILE = 42.0
TYPES = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}
COMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def lire(chemin, libre=False):
    """[(nom de matière, {attribut: tableau}, triangles)] d'un morceau (un seul nœud, sans transformation)."""
    d, b = lire_glb(chemin)
    if any(k in n for n in d["nodes"] for k in ("matrix", "translation", "rotation", "scale")):
        raise ValueError("morceau avec transformation : " + chemin)

    def acc(i):
        a = d["accessors"][i]
        v = d["bufferViews"][a["bufferView"]]
        n, t = COMP[a["type"]], np.dtype(TYPES[a["componentType"]])
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        if v.get("byteStride", n * t.itemsize) != n * t.itemsize:
            raise ValueError("pas entrelacé attendu : " + chemin)
        r = np.frombuffer(b, t, a["count"] * n, o).reshape(-1, n)
        if a.get("normalized"):
            r = r.astype(np.float32) / np.iinfo(t).max
        return r.copy()

    out = []
    for me in d["meshes"]:
        for pr in me["primitives"]:
            at = {k: acc(i) for k, i in pr["attributes"].items()}
            tri = acc(pr["indices"]).reshape(-1, 3).astype(np.uint32)
            out.append([d["materials"][pr["material"]]["name"], at, tri])
    return out


def ecrire(chemin, prims):
    nom = os.path.splitext(os.path.basename(chemin))[0]
    binaire, vues, accs, mats, pr = bytearray(), [], [], [], []

    def ajouter(a, typ, cible, bornes=False):
        while len(binaire) % 4:
            binaire.append(0)
        a = np.ascontiguousarray(a)
        vues.append({"buffer": 0, "byteOffset": len(binaire), "byteLength": a.nbytes, "target": cible})
        binaire.extend(a.tobytes())
        e = {"bufferView": len(vues) - 1, "componentType": {np.float32: 5126, np.uint32: 5125}[a.dtype.type],
             "count": len(a) if typ != "SCALAR" else a.size, "type": typ}
        if bornes:
            e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
        accs.append(e)
        return len(accs) - 1

    for m, at, tri in prims:
        if m not in mats:
            mats.append(m)
        ref, inv = np.unique(tri, return_inverse=True)          # sommets encore utilisés
        ats = {k: ajouter(v[ref].astype(np.float32), "VEC%d" % v.shape[1], 34962, k == "POSITION") for k, v in at.items()}
        pr.append({"attributes": ats, "indices": ajouter(inv.astype(np.uint32).ravel(), "SCALAR", 34963), "material": mats.index(m)})
    js = {"asset": {"version": "2.0", "generator": "ZMBLAND"}, "scene": 0, "scenes": [{"nodes": [0]}],
          "nodes": [{"name": nom, "mesh": 0}], "meshes": [{"name": nom, "primitives": pr}],
          "materials": [{"name": m, "pbrMetallicRoughness": {}} for m in mats], "accessors": accs, "bufferViews": vues,
          "buffers": [{"byteLength": len(binaire)}]}
    ecrire_glb(chemin, js, bytes(binaire))


def fenetres(at):
    """vitre.gdshader : COLOR r = numéro de la fenêtre, g = cassée, b = rideau ; UV 0..1 par fenêtre, v = 1 en haut."""
    c, uv = at["COLOR_0"], np.clip(at["TEXCOORD_0"], .01, .99)
    h = (np.round(c[:, 0] * 255).astype(int) * 7919) % 97
    k = np.where(c[:, 1] > .5, 12 + h % 4, np.where(c[:, 2] > .5, h % 6, 6 + h % 6))
    at["TEXCOORD_0"] = (np.stack([k % 4 + uv[:, 0], k // 4 + 1 - uv[:, 1]], 1) / 4).astype(np.float32)
    at.pop("COLOR_0")


def trottoirs(layout):
    src = os.path.join(CARTE, "modeles", "rues__sol.glb")
    if "rues/sol" not in layout["modeles"] or not os.path.isfile(src):
        return False
    prims = []
    for _, at, tri in lire(src, libre=True):
        p, uv = at["POSITION"], at["TEXCOORD_0"]
        plan = np.abs(uv[:, 0] - p[:, 0]) + np.abs(1 - uv[:, 1] - p[:, 2]) < .02     # UV du dessus = (x, 1 - z)
        sol = plan[tri].all(1)
        q = p[tri]
        n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        for nom, k in (("ZM_rues_trottoir", sol), ("ZM_rue_bordure", ~sol)):
            t = q[k].reshape(-1, 3)
            prims.append([nom, {"POSITION": t.astype(np.float32), "NORMAL": np.repeat(n[k], 3, 0).astype(np.float32),
                                "TEXCOORD_0": (uv[tri][k].reshape(-1, 2) * (1.0 if k is sol else .5)).astype(np.float32)},
                          np.arange(len(t), dtype=np.uint32).reshape(-1, 3)])
    prims = [p for p in prims if len(p[2])]
    ecrire(os.path.join(CARTE, "morceaux", "rues_sol.glb"), prims)
    layout["morceaux"].append({"fichier": "morceaux/rues_sol.glb", "groupe": "rues", "matieres": [p[0][3:] for p in prims], "ok": True,
                               "sommets": sum(len(p[1]["POSITION"]) for p in prims)})
    del layout["modeles"]["rues/sol"]
    layout["poses"] = [p for p in layout["poses"] if p["id"] != "rues/sol"]
    os.remove(src)
    return True


def texte_layout(layout):
    """Une pose (12 nombres) par ligne : lisible, et des comparaisons git courtes."""
    s = json.dumps(layout, ensure_ascii=False, indent="\t")
    return re.sub(r"\[\s+((?:-?[\d.e+-]+,\s+){11}-?[\d.e+-]+)\s+\]", lambda k: "[" + re.sub(r"\s+", " ", k[1]) + "]", s)


def tour_de(p):
    return min(range(len(TOURS)), key=lambda i: math.hypot(p[0] - TOURS[i][0], p[2] - TOURS[i][1]))


def tours(prims):
    """Façades : un sommet par coin de triangle, UV du shader d'origine ; toit à part ; le tout reculé."""
    out = []
    for m, at, tri in prims:
        at["POSITION"] = at["POSITION"].copy()
        if m == "ZM_anon_56a03128":
            P = at["POSITION"][tri]                      # (n, 3, 3)
            nrm = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
            N = at["NORMAL"][tri]
            groupes = {}
            for i, (p, n) in enumerate(zip(P, N)):
                k = tour_de(p.mean(0))
                x, z, larg, h, fac, rot = TOURS[k]
                if n[0][1] > 0.5:
                    g = "ZM_tour_toit"
                    uv = p[:, [0, 2]] / 4.0
                else:
                    g = "ZM_tour_" + fac
                    c, s = math.cos(-rot), math.sin(-rot)
                    l = np.stack([(p[:, 0] - x) * c + (p[:, 2] - z) * s, p[:, 1], -(p[:, 0] - x) * s + (p[:, 2] - z) * c], 1)
                    ln = np.array([n[0][0] * c + n[0][2] * s, -n[0][0] * s + n[0][2] * c])
                    le = l[:, 2] * np.sign(ln[0]) if abs(ln[0]) > 0.5 else -l[:, 0] * np.sign(ln[1])
                    uv = np.stack([le, h - l[:, 1]], 1) / TUILE
                groupes.setdefault(g, []).append((p, n, uv))
            assert len(nrm) == sum(map(len, groupes.values()))
            for g, l in groupes.items():
                pos = np.concatenate([q[0] for q in l]).astype(np.float32)
                pos[:, 2] += RECUL
                out.append([g, {"POSITION": pos, "NORMAL": np.concatenate([q[1] for q in l]).astype(np.float32),
                                "TEXCOORD_0": np.concatenate([q[2] for q in l]).astype(np.float32)},
                            np.arange(len(pos), dtype=np.uint32).reshape(-1, 3)])
        else:
            loin = at["POSITION"][:, 2] > 262.0
            at["POSITION"][loin, 2] += RECUL
            out.append([m, at, tri])
    return out


def principal():
    ch = os.path.join(CARTE, "layout_ue.json")
    with open(ch, encoding="utf-8") as f:
        layout = json.load(f)
    refaits, enleves = [], []
    for m in list(layout["morceaux"]):
        f = os.path.join(CARTE, m["fichier"])
        prims = lire(f)
        change = False
        reste = []
        for nom, at, tri in prims:
            if nom in FANTOMES:
                change = True
                continue
            if nom == "ZM_anon_0de8b621" and "COLOR_0" in at:
                change = True
                fenetres(at)
            if nom in GRILLAGE and m["groupe"] == "acte2":
                c = at["POSITION"][tri].mean(1)
                k = np.ones(len(tri), bool)
                for x0, x1, z0, z1 in BRECHES:
                    k &= ~((c[:, 0] > x0) & (c[:, 0] < x1) & (c[:, 2] > z0) & (c[:, 2] < z1))
                if not k.all():
                    change = True
                    tri = tri[k]
                    if not len(tri):
                        continue
            reste.append([nom, at, tri])
        if m["groupe"] == "complexe" and not any(p[0] == "ZM_batiments_roof" for p in reste):
            toit = []
            for nom, at, tri in reste:
                if nom.startswith("ZM_coque_ceil"):
                    q = at["POSITION"][tri]
                    n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
                    toit.append(q[np.abs(n[:, 1]) > .9 * np.linalg.norm(n, axis=1)][:, ::-1])
            toit = np.concatenate(toit) if toit else np.zeros((0, 3, 3))
            if len(toit):
                n = np.cross(toit[:, 1] - toit[:, 0], toit[:, 2] - toit[:, 0])
                toit[n[:, 1] < 0] = toit[n[:, 1] < 0][:, ::-1]
                v = toit.reshape(-1, 3).astype(np.float32) + np.float32([0, .3, 0])
                reste.append(["ZM_batiments_roof", {"POSITION": v, "NORMAL": np.tile(np.float32([0, 1, 0]), (len(v), 1)),
                                                    "TEXCOORD_0": v[:, [0, 2]] * np.float32(.3)}, np.arange(len(v), dtype=np.uint32).reshape(-1, 3)])
                change = True
        if any(p[0] == "ZM_anon_56a03128" for p in reste):
            reste = tours(reste)
            change = True
        if not change:
            continue
        if reste:
            ecrire(f, reste)
            refaits.append("Carte/" + m["fichier"])
        else:
            os.remove(f)
            layout["morceaux"].remove(m)
            enleves.append(m["fichier"])
    sol = trottoirs(layout)
    avant = len(layout["poses"])
    layout["poses"] = [p for p in layout["poses"] if not (p["id"] in BOUCHONS and any(
        x0 <= p["t"][9] <= x1 and z0 <= p["t"][11] <= z1 for x0, x1, z0, z1 in PASSAGES))]
    # objets posés avec les tours (feux rouges, édicules) : déjà dans les morceaux
    if refaits or enleves or sol or avant != len(layout["poses"]):
        layout["poses_retirees_breches"] = avant - len(layout["poses"]) or layout.get("poses_retirees_breches", 0)
        with open(ch, "w", encoding="utf-8") as f:
            f.write(texte_layout(layout))
        cr = os.path.join(IMPORT, "REIMPORTER.json")
        with open(cr, encoding="utf-8") as f:
            r = json.load(f)
        r["fichiers"] = sorted((set(r["fichiers"]) | set(refaits)) - {"Carte/" + e for e in enleves})
        with open(cr, "w", encoding="utf-8") as f:
            json.dump(r, f, ensure_ascii=False, indent=1)
            f.write("\n")
    print("refaits (%d) : %s\nenlevés (%d) : %s\nposes retirées des brèches : %d"
          % (len(refaits), ", ".join(refaits), len(enleves), ", ".join(enleves), avant - len(layout["poses"])))


if __name__ == "__main__":
    principal()
