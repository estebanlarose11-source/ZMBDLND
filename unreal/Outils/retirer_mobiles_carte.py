"""Retire du décor exporté les pièces de la salle des machines qui bougent dans le jeu (lot U8c, act2.gd) : les volants
des 3 vannes de purge (ils tournent de deux tours quand on les ouvre), le volant d'inertie de la turbine (il tourne de
plus en plus vite pendant la purge) et les aiguilles des 3 manomètres. Dans Unreal, ce sont des pièces de AZSalleMachines,
refaites en C++ aux mêmes places.

Les morceaux de la carte réunissent les objets par matière : on enlève seulement les triangles de la bonne matière dont
les trois sommets sont dans la zone de la pièce (repère carte, m). Sans effet si c'est déjà fait. Relancer ensuite
zmb_import_carte.py.
"""
import glob
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from retirer_pieces_carte import CARTE, ecrire_glb, lire_glb, positions  # noqa: E402

VANNES = [(19.3, 2.5, 1.0, 0.0), (28.0, -2.7, 0.0, 1.0), (36.7, 11.0, -1.0, 0.0)]   # act2.gd VALVES : place, normale
VOLANT = (33.3, 2.6, 6.5)          # volant d'inertie : bout de l'arbre de la turbine (axe est-ouest)
AIGUILLES = [(26.4 + gx, 1.46, 10.31) for gx in (-1.0, 0.0, 1.0)]


def dans_vanne(p):
    ok = np.zeros(len(p), bool)
    for x, z, nx, nz in VANNES:
        c = np.array([x + nx * 0.5, 1.3, z + nz * 0.5])
        ok |= np.linalg.norm(p - c, axis=1) < 0.36
    return ok


def dans_volant(rayon, epaisseur):
    def f(p):
        dx = np.abs(p[:, 0] - VOLANT[0])
        r = np.hypot(p[:, 1] - VOLANT[1], p[:, 2] - VOLANT[2])
        return (dx < epaisseur) & (r < rayon)
    return f


def dans_aiguille(p):
    ok = np.zeros(len(p), bool)
    for c in AIGUILLES:
        ok |= np.linalg.norm(p - np.array(c), axis=1) < 0.17
    return ok


REGLES = [
    ("ZM_ville_rouge", dans_vanne),
    ("ZM_ville_rouge", dans_volant(2.45, 0.3)),
    ("ZM_ville_tuyau", dans_volant(2.0, 0.26)),
    ("ZM_anon_6460d353", dans_aiguille),
]


def indices(j, binb, pr, n):
    if "indices" not in pr:
        return np.arange(n, dtype=np.uint32)
    a = j["accessors"][pr["indices"]]
    bv = j["bufferViews"][a["bufferView"]]
    dt = {5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a["componentType"]]
    o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(binb, dtype=dt, count=a["count"], offset=o).astype(np.uint32)


def traiter(p):
    j, autres = lire_glb(p)
    binb = bytearray(autres[0][1])
    retire = 0
    for node in j.get("nodes", []):
        if "mesh" not in node or node.get("rotation") or node.get("scale") or node.get("matrix"):
            continue
        t = np.array(node.get("translation", [0, 0, 0]))
        for pr in j["meshes"][node["mesh"]]["primitives"]:
            nom = j["materials"][pr["material"]].get("name", "") if "material" in pr else ""
            regles = [f for m, f in REGLES if m == nom]
            if not regles or pr.get("mode", 4) != 4:
                continue
            pos = positions(j, bytes(binb), pr["attributes"]["POSITION"]) + t
            dedans = np.zeros(len(pos), bool)
            for f in regles:
                dedans |= f(pos)
            if not dedans.any():
                continue
            idx = indices(j, bytes(binb), pr, len(pos)).reshape(-1, 3)
            garde = ~dedans[idx].all(axis=1)
            n = int((~garde).sum())
            if n == 0:
                continue
            retire += n
            nouv = idx[garde].astype(np.uint32).ravel()
            while len(binb) % 4:
                binb.append(0)
            off = len(binb)
            binb += nouv.tobytes()
            j["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": int(nouv.nbytes), "target": 34963})
            j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125, "count": int(len(nouv)),
                                   "type": "SCALAR", "max": [int(nouv.max()) if len(nouv) else 0], "min": [int(nouv.min()) if len(nouv) else 0]})
            pr["indices"] = len(j["accessors"]) - 1
            print("  %s : %s, %d triangles retirés" % (os.path.basename(p), nom, n))
    if retire:
        while len(binb) % 4:
            binb.append(0)
        j["buffers"][0]["byteLength"] = len(binb)
        ecrire_glb(p, j, [(autres[0][0], bytes(binb))] + autres[1:])
    return retire


def main():
    n = sum(traiter(p) for p in sorted(glob.glob(os.path.join(CARTE, "morceaux", "acte2_*.glb"))))
    print("%d triangles retirés" % n)
    return 0


if __name__ == "__main__":
    sys.exit(main())
