"""Descend le souterrain de 40 m (lot U8e). Dans Godot, les égouts et le métro étaient au niveau 0, dans la « roche
libre » à l'ouest du complexe (x -76 à -12, z -70 à 10) : on y passait par un fondu au noir et la ville était cachée
pendant qu'on était dessous. Dans Unreal tout est affiché à la fois et le relief de la ville passe au-dessus de cette
zone : le souterrain (refait en C++ par AZSouterrain, Monde/ZSouterrain.cpp) est donc posé à y = -40 m.

Ce que l'export avait déjà mis dans cette zone descend avec lui :
  - morceaux/*.glb : les sommets dans les salles du souterrain (grilles d'évacuation, sang du dernier carré, bornes
    d'interphone, cache du métro), sauf le sol de la ville (matière ZM_anon_650a1150, city.gdshader) ;
  - layout_ue.json : les poses, les groupes d'instances et les lumières dans ces salles ;
  - Content/Data/jeu.json (fouille, corps, armes, documents, interphones) et population.json (zombies).

Seul ce qui est encore au-dessus de y = -10 bouge : sans effet si c'est déjà fait. Relancer ensuite
zmb_import_carte.py.
"""
import glob
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from retirer_pieces_carte import CARTE, ecrire_glb, lire_glb  # noqa: E402

SOUS_Y = -40.0
# souterrain.gd : ROOMS (x0, z0, x1, z1) et la cage de l'escalier de sortie
SALLES = [[-20, 0, -14, 6], [-58, 1, -20, 5], [-44, -30, -42, 1], [-52, -16, -44, -14], [-50, -42, -34, -30],
          [-66, -40, -50, -38], [-66, -46, -64, -40], [-70, -58, -24, -46], [-76, -54, -70, -50], [-24, -54, -14, -50],
          [-60, -46, -57, -44], [-38, -46, -35, -44], [-48, -61, -45, -58], [-48, -70, -45, -61]]
VILLE = {"ZM_anon_650a1150"}
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ZMBLAND", "Content", "Data")


def dedans(x, z, m=0.05):
    x = np.asarray(x)
    z = np.asarray(z)
    ok = np.zeros(x.shape, bool)
    for r in SALLES:
        ok |= (x >= r[0] - m) & (x <= r[2] + m) & (z >= r[1] - m) & (z <= r[3] + m)
    return ok


def morceau(p):
    j, autres = lire_glb(p)
    binb = bytearray(autres[0][1])
    n = 0
    for node in j.get("nodes", []):
        if "mesh" not in node or node.get("rotation") or node.get("scale") or node.get("matrix"):
            continue
        t = np.array(node.get("translation", [0, 0, 0]), dtype=np.float64)
        for pr in j["meshes"][node["mesh"]]["primitives"]:
            mat = j["materials"][pr["material"]].get("name", "") if "material" in pr else ""
            if mat in VILLE:
                continue
            ia = pr["attributes"]["POSITION"]
            a = j["accessors"][ia]
            bv = j["bufferViews"][a["bufferView"]]
            o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
            st = bv.get("byteStride", 0) or 12
            cnt = a["count"]
            raw = np.frombuffer(bytes(binb), dtype=np.uint8, count=st * cnt, offset=o).reshape(cnt, st)
            pos = np.frombuffer(raw[:, :12].tobytes(), dtype=np.float32).reshape(-1, 3).copy()
            w = pos.astype(np.float64) + t
            sel = dedans(w[:, 0], w[:, 2]) & (w[:, 1] > -10.0) & (w[:, 1] < 7.5)
            if not sel.any():
                continue
            pos[sel, 1] += np.float32(SOUS_Y)
            for i in np.nonzero(sel)[0]:
                binb[o + i * st + 4:o + i * st + 8] = np.float32(pos[i, 1]).tobytes()
            a["min"] = [float(v) for v in pos.min(axis=0)]
            a["max"] = [float(v) for v in pos.max(axis=0)]
            n += int(sel.sum())
            print("  %s : %s, %d sommets descendus" % (os.path.basename(p), mat, int(sel.sum())))
    if n:
        ecrire_glb(p, j, [(autres[0][0], bytes(binb))] + autres[1:])
    return n


def layout():
    p = os.path.join(CARTE, "layout_ue.json")
    with open(p, encoding="utf-8") as f:
        lay = json.load(f)
    n = 0

    def bouge(t):
        nonlocal n
        if dedans(t[9], t[11]) and -10.0 < t[10] < 7.5:
            t[10] += SOUS_Y
            n += 1

    for q in lay["poses"]:
        bouge(q["t"])
    for m in lay["multiples"]:
        for t in m["poses"]:
            bouge(t)
    for li in lay["lumieres"]:
        bouge(li["t"])
    if n:
        with open(p, "w", encoding="utf-8") as f:
            json.dump(lay, f, ensure_ascii=False, indent="\t")
            f.write("\n")
    return n


def donnees(nom):
    p = os.path.join(DATA, nom)
    with open(p, encoding="utf-8") as f:
        d = json.load(f)
    n = 0

    def walk(o):
        nonlocal n
        if isinstance(o, dict):
            x, z = o.get("x"), o.get("z")
            if isinstance(x, (int, float)) and isinstance(z, (int, float)) and dedans(x, z, 0.3):
                y = float(o.get("y", 0.0))
                if y > -10.0:
                    o["y"] = round(y + SOUS_Y, 4)
                    n += 1
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    walk(d)
    if n:
        with open(p, "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, indent=1 if nom == "jeu.json" else "\t")
            f.write("\n")
    return n


def main():
    nm = sum(morceau(p) for p in sorted(glob.glob(os.path.join(CARTE, "morceaux", "*.glb"))))
    nl = layout()
    nj = donnees("jeu.json")
    npop = donnees("population.json")
    print("%d sommets, %d poses et lumières, %d entrées de jeu.json, %d zombies descendus" % (nm, nl, nj, npop))
    return 0


if __name__ == "__main__":
    sys.exit(main())
