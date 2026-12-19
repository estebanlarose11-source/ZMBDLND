"""Retire de la carte exportée les objets de quête de la ville qui changent pendant la partie (lot U8d, campagne.gd et
quetes.gd) : dans Unreal, ce sont des acteurs C++ (Monde/ZQuetesVille : AZGlaciere, AZObjetQuete, AZMachineSynthese,
AZDepot, AZPorteVille) refaits aux mêmes places, qui disparaissent quand on les prend, s'ouvrent ou changent de couleur.

  - la glacière du vaccin (bureau du fond de la maison Valcourt) : le couvercle s'ouvre, le flacon s'en va ;
  - la mallette du stabilisant (réserve de la pharmacie) et le plan des égouts (commissariat) : on les ramasse ;
  - le voyant de la machine de synthèse (rouge, orange, vert) et celui de la trappe du dépôt (rouge, vert) ;
  - les battants des portes fermées de la réserve (pharmacie) et de l'armurerie (commissariat) : ils s'ouvrent ;
  - layout_ue.json : la pose du jerrican de la station, les lueurs de ces objets, la lumière bleue de la glacière et
    les 3 projecteurs du camp (éteints à l'export, allumés par le groupe électrogène).

Les morceaux réunissent les objets par matière : on enlève les triangles dont les trois sommets sont dans la zone de
l'objet (repère carte, m). Un sous-maillage vidé est enlevé. Sans effet si c'est déjà fait. Relancer ensuite
zmb_import_carte.py.
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from retirer_pieces_carte import CARTE, ecrire_glb, lire_glb, positions  # noqa: E402
from retirer_mobiles_carte import indices  # noqa: E402

def rond(x, z, r, y0, y1):
    return lambda p: (np.hypot(p[:, 0] - x, p[:, 2] - z) < r) & (p[:, 1] > y0) & (p[:, 1] < y1)


def boite(x0, x1, z0, z1, y0, y1):
    return lambda p: (p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 2] > z0) & (p[:, 2] < z1) & (p[:, 1] > y0) & (p[:, 1] < y1)


# fichier, matières (None : toutes), zone (repère carte, m)
ZONES = [
    ("campagne_1_0.glb", None, rond(64.6, 60.55, 0.5, 0.7, 1.4)),                 # la glacière et son flacon
    ("quetes_0_0.glb", None, rond(13.4, 60.1, 0.3, 0.45, 0.75)),                  # le stabilisant
    ("quetes_-1_1.glb", None, rond(-17.45, 64.2, 0.33, 0.78, 0.84)),              # le plan des égouts et la clé de la plaque
    ("quetes_0_1.glb", {"ZM_anon_65aa02c7"}, rond(50.35, 100.35, 0.1, 1.45, 1.65)),    # voyant de la machine
    ("campagne_0_2.glb", {"ZM_anon_3894510d"}, rond(20.0, 140.95, 0.12, 1.6, 1.8)),    # voyant de la trappe du dépôt
    # les deux battants (et leurs béquilles) des portes fermées de la réserve et de l'armurerie : ils tournent (AZPorteVille)
    ("batiments_0_0.glb", {"ZM_kit_peinture", "ZM_kit_inox"}, boite(12.0, 14.0, 63.4, 63.6, 0.15, 2.25)),
    ("batiments_-1_1.glb", {"ZM_kit_porte_acier", "ZM_kit_inox"}, boite(-8.6, -8.4, 67.0, 69.0, 0.15, 2.25)),
]
POSES = [("ph/metal_jerrycan", (-31.2, 98.2), 0.3)]
LUMIERES = [(-31.2, 98.2), (13.4, 60.1), (-17.45, 64.2), (64.64, 60.85), (5.0, 139.5), (31.5, 144.5), (43.5, 132.5)]


def traiter(nom, zones):
    p = os.path.join(CARTE, "morceaux", nom)
    j, autres = lire_glb(p)
    binb = bytearray(autres[0][1])
    retire = 0
    vides = set()
    for node in j.get("nodes", []):
        if "mesh" not in node or node.get("rotation") or node.get("scale") or node.get("matrix"):
            continue
        t = np.array(node.get("translation", [0, 0, 0]))
        mesh = j["meshes"][node["mesh"]]
        garde_pr = []
        for pr in mesh["primitives"]:
            mat = j["materials"][pr["material"]].get("name", "") if "material" in pr else ""
            if pr.get("mode", 4) != 4:
                garde_pr.append(pr)
                continue
            pos = positions(j, bytes(binb), pr["attributes"]["POSITION"]) + t
            dedans = np.zeros(len(pos), bool)
            for _, m, f in zones:
                if m is None or mat in m:
                    dedans |= f(pos)
            if not dedans.any():
                garde_pr.append(pr)
                continue
            idx = indices(j, bytes(binb), pr, len(pos)).reshape(-1, 3)
            garde = ~dedans[idx].all(axis=1)
            n = int((~garde).sum())
            if n == 0:
                garde_pr.append(pr)
                continue
            retire += n
            print("  %s : %s, %d triangles retirés sur %d" % (nom, mat, n, len(idx)))
            if not garde.any():
                continue                      # sous-maillage vidé : enlevé
            nouv = idx[garde].astype(np.uint32).ravel()
            while len(binb) % 4:
                binb.append(0)
            off = len(binb)
            binb += nouv.tobytes()
            j["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": int(nouv.nbytes), "target": 34963})
            j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125, "count": int(len(nouv)),
                                   "type": "SCALAR", "max": [int(nouv.max())], "min": [int(nouv.min())]})
            pr["indices"] = len(j["accessors"]) - 1
            garde_pr.append(pr)
        if not garde_pr:
            vides.add(node["mesh"])
        mesh["primitives"] = garde_pr
    if retire and all(m in vides for m in {n["mesh"] for n in j["nodes"] if "mesh" in n}):
        os.remove(p)                          # le morceau ne portait que cet objet : on l'enlève de la carte
        print("  %s : morceau vidé, fichier supprimé" % nom)
        return retire
    if vides:
        raise RuntimeError("%s : un maillage serait vide, rien n'est écrit" % nom)
    if retire:
        while len(binb) % 4:
            binb.append(0)
        j["buffers"][0]["byteLength"] = len(binb)
        ecrire_glb(p, j, [(autres[0][0], bytes(binb))] + autres[1:])
    return retire


def pres(t, x, z, r):
    return np.hypot(t[9] - x, t[11] - z) < r


def layout():
    p = os.path.join(CARTE, "layout_ue.json")
    with open(p, encoding="utf-8") as f:
        lay = json.load(f)
    av = (len(lay["poses"]), len(lay["lumieres"]), len(lay["morceaux"]))
    lay["morceaux"] = [m for m in lay["morceaux"] if os.path.exists(os.path.join(CARTE, m["fichier"]))]
    lay["poses"] = [q for q in lay["poses"] if not any(q["id"] == i and pres(q["t"], x, z, r) for i, (x, z), r in POSES)]
    lay["lumieres"] = [l for l in lay["lumieres"]
                       if not (l["groupe"] in ("Quetes", "Campagne") and any(pres(l["t"], x, z, 0.05) for x, z in LUMIERES))]
    ap = (len(lay["poses"]), len(lay["lumieres"]), len(lay["morceaux"]))
    if ap != av:
        with open(p, "w", encoding="utf-8") as f:
            json.dump(lay, f, ensure_ascii=False, indent="\t")
            f.write("\n")
    return av[0] - ap[0], av[1] - ap[1], av[2] - ap[2]


def main():
    fichiers = sorted({z[0] for z in ZONES if os.path.exists(os.path.join(CARTE, "morceaux", z[0]))})
    n = sum(traiter(f, [z for z in ZONES if z[0] == f]) for f in fichiers)
    po, lu, mo = layout()
    print("%d triangles, %d pose, %d lumières, %d morceau retirés" % (n, po, lu, mo))
    return 0


if __name__ == "__main__":
    sys.exit(main())
