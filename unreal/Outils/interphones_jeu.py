"""Relève les 18 bornes d'interphone de la carte exportée (Import/Carte/layout_ue.json : la lueur de chaque borne,
groupe « Interphones ») et les écrit dans Content/Data/jeu.json (« interphones » : x, z, y du pied, yaw de la façade,
repère carte). La borne elle-même est déjà dans le décor (morceaux « interphones ») ; le C++ (AZInterphone) y ajoute
l'utilisation, le voyant qui clignote et la voix.

Placement d'origine (interphones.gd) : la lueur est à (0 ; 1,32 ; 0,25) dans le repère de la borne.
Les 12 nombres « t » : base en colonnes x, y, z puis origine.
"""
import json
import math
import os

ICI = os.path.dirname(os.path.abspath(__file__))
LAYOUT = os.path.join(ICI, "..", "Import", "Carte", "layout_ue.json")
JEU = os.path.join(ICI, "..", "ZMBLAND", "Content", "Data", "jeu.json")


def main():
    with open(LAYOUT, encoding="utf-8") as f:
        lay = json.load(f)
    out = []
    for l in lay["lumieres"]:
        if l.get("groupe") != "Interphones":
            continue
        t = l["t"]
        zc = (t[6], t[7], t[8])
        x = t[9] - zc[0] * 0.25
        z = t[11] - zc[2] * 0.25
        y = t[10] - 1.32
        yaw = math.atan2(zc[0], zc[2])
        out.append({"x": round(x, 3), "z": round(z, 3), "y": round(max(0.0, y), 3), "yaw": round(yaw, 4)})
    with open(JEU, encoding="utf-8") as f:
        jeu = json.load(f)
    jeu["interphones"] = out
    with open(JEU, "w", encoding="utf-8") as f:
        json.dump(jeu, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"{len(out)} bornes écrites dans jeu.json")


if __name__ == "__main__":
    main()
