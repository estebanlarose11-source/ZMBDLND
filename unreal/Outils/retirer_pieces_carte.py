"""Retire de la carte exportée les 3 pièces de l'armoire électrique (lot U8b) : l'export les a figées à l'endroit
tiré ce jour-là (fusible, carte de commande, batterie, chacune avec sa lueur). Dans Unreal, ce sont des acteurs
C++ (AZPiece) posés à chaque partie à une des places de game.json (ITEMS) ; il ne faut donc pas de copie dans le décor.

  - morceaux/*.glb : enlève les sous-maillages dont tous les sommets sont à moins de 0,4 m d'une des 3 places ;
  - layout_ue.json : enlève la pose « butin/fusible » et les 3 lueurs (lumières de 1,6 m de portée) de ces places.

Sans effet si c'est déjà fait. Relancer ensuite zmb_import_carte.py.
"""
import json
import os
import struct
import sys

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
CARTE = os.path.join(ICI, "..", "Import", "Carte")
PLACES = [(0.6, 13.4), (-5.4, -11.6), (57.4, -21.5)]   # là où l'export a laissé le fusible, la carte, la batterie
R = 0.4


def pres(x, z):
    return any(np.hypot(x - px, z - pz) < R for px, pz in PLACES)


def lire_glb(p):
    b = open(p, "rb").read()
    if b[:4] != b"glTF":
        raise ValueError(p)
    off, chunks = 12, []
    while off < len(b):
        ln, ty = struct.unpack_from("<II", b, off)
        chunks.append((ty, b[off + 8:off + 8 + ln]))
        off += 8 + ln
    return json.loads(chunks[0][1]), [c for c in chunks[1:]]


def ecrire_glb(p, j, autres):
    js = json.dumps(j, separators=(",", ":")).encode("utf-8")
    js += b" " * ((4 - len(js) % 4) % 4)
    corps = struct.pack("<II", len(js), 0x4E4F534A) + js
    for ty, data in autres:
        corps += struct.pack("<II", len(data), ty) + data
    with open(p, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + len(corps)) + corps)


def positions(j, binb, i):
    a = j["accessors"][i]
    bv = j["bufferViews"][a["bufferView"]]
    o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    st = bv.get("byteStride", 0) or 12
    raw = np.frombuffer(binb, dtype=np.uint8, count=st * a["count"], offset=o).reshape(a["count"], st)[:, :12]
    return np.frombuffer(raw.tobytes(), dtype=np.float32).reshape(-1, 3)


def morceaux():
    n = 0
    dossier = os.path.join(CARTE, "morceaux")
    for nom in sorted(os.listdir(dossier)):
        if not nom.endswith(".glb"):
            continue
        p = os.path.join(dossier, nom)
        j, autres = lire_glb(p)
        binb = autres[0][1] if autres else b""
        change = False
        for node in j.get("nodes", []):
            if "mesh" not in node:
                continue
            if node.get("rotation") or node.get("scale") or node.get("matrix"):
                continue
            tx, _, tz = node.get("translation", [0, 0, 0])
            mesh = j["meshes"][node["mesh"]]
            garde = []
            for pr in mesh["primitives"]:
                pos = positions(j, binb, pr["attributes"]["POSITION"])
                x, z = pos[:, 0] + tx, pos[:, 2] + tz
                d = np.min([np.hypot(x - px, z - pz) for px, pz in PLACES], axis=0)
                if len(pos) and (d < R).all():
                    n += 1
                    change = True
                    print("  %s : sous-maillage retiré (%d sommets, matière %s)" % (nom, len(pos), pr.get("material")))
                else:
                    garde.append(pr)
            if not garde:
                raise RuntimeError("%s : le maillage serait vide, rien n'est écrit" % nom)
            mesh["primitives"] = garde
        if change:
            ecrire_glb(p, j, autres)
    return n


def layout():
    p = os.path.join(CARTE, "layout_ue.json")
    with open(p, encoding="utf-8") as f:
        lay = json.load(f)
    av = (len(lay["poses"]), len(lay["lumieres"]))
    lay["poses"] = [q for q in lay["poses"] if not (q["id"] == "butin/fusible" and pres(q["t"][9], q["t"][11]))]
    lay["lumieres"] = [l for l in lay["lumieres"]
                       if not (abs(l.get("portee", 0) - 1.6) < 0.01 and pres(l["t"][9], l["t"][11]))]
    ap = (len(lay["poses"]), len(lay["lumieres"]))
    if ap != av:
        with open(p, "w", encoding="utf-8") as f:
            json.dump(lay, f, ensure_ascii=False, indent="\t")
            f.write("\n")
    return av[0] - ap[0], av[1] - ap[1]


def main():
    n = morceaux()
    po, lu = layout()
    print("%d sous-maillages, %d pose, %d lueurs retirés" % (n, po, lu))
    return 0


if __name__ == "__main__":
    sys.exit(main())
