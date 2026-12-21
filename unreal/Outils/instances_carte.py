"""Remet à leur place les objets posés en série (herbes, papiers, boîtes et conserves des rayons…).

L'export d'origine avait été fait par Godot sans écran (--headless) : le moteur y rend toutes les positions des instances
multiples à zéro. Les 6 700 objets étaient donc empilés à l'origine de la carte, et les rayons, les pelouses et les rues
étaient vides. Export refait avec un vrai contexte graphique (dépôt au commit 3dad0f1) :
    xvfb-run godot --rendering-method gl_compatibility --path godot -- --quality=3 --nohorde --export-ue5=<dossier>
en gardant aussi les données par instance (INSTANCE_CUSTOM et couleur), que les shaders Godot lisaient. Ici chaque dessin
(feuille, touffe, emballage) devient un maillage aux UV recadrées dans l'image : aucun shader spécial dans Unreal.

    python3 unreal/Outils/instances_carte.py <dossier de l'export>
"""
import collections
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from reparer_carte import CARTE, ecrire, lire, texte_layout  # noqa: E402

ATLAS = {"ZM_anon_3074df18": ("papier", 4, 2), "ZM_anon_4320b57d": ("herbe", 1, 4), "ZM_anon_09bcf711": ("emballage", 8, 5)}


def principal(src):
    neuf = json.load(open(os.path.join(src, "layout_ue.json"), encoding="utf-8"))
    ch = os.path.join(CARTE, "layout_ue.json")
    lay = json.load(open(ch, encoding="utf-8"))
    dossier = os.path.join(CARTE, "multiples")
    lots = collections.OrderedDict()
    for m in neuf["multiples"]:
        prims = lire(os.path.join(src, m["fichier"]))
        genre, nx, ny = ATLAS.get(prims[0][0], ("serie", 1, 1))
        for i, t in enumerate(m["poses"]):
            if genre == "papier":
                k = int(m["perso"][i][0] + .5) % 8
            elif genre == "herbe":
                k = int(m["perso"][i][0] * 4 + .5) % 4
            elif genre == "emballage":
                r, g = m["couleurs"][i][:2]
                k = min(int(r * 8), 7) + 8 * min(int(g * 5), 4)
            else:
                k = 0
            base = os.path.splitext(os.path.basename(m["fichier"]))[0]
            nom = "%s_%s" % (genre, base) + ("_%02d" % k if genre != "serie" else "")
            lot = lots.setdefault(nom, {"prims": prims, "k": k, "nx": nx, "ny": ny, "genre": genre, "groupe": m["groupe"], "poses": []})
            lot["poses"].append([round(v, 5) for v in t])
    for f in os.listdir(dossier):
        os.remove(os.path.join(dossier, f))
    lay["multiples"] = []
    for nom, lot in sorted(lots.items()):
        prims = [[m, dict(at), tri] for m, at, tri in lot["prims"]]
        for _, at, _ in prims:
            if "NORMAL" not in at:                      # brins d'herbe et feuilles : éclairés comme le sol qui les porte
                at["NORMAL"] = np.tile(np.float32([0, 1, 0]), (len(at["POSITION"]), 1))
        if lot["genre"] != "serie":
            m, at, tri = prims[0]
            uv = np.clip(at["TEXCOORD_0"], .004, .996)
            if lot["genre"] == "herbe":
                haut = np.clip((1 - uv[:, 1:]) / .55, 0, 1)
                at["COLOR_0"] = np.concatenate([np.repeat(.45 + .55 * haut, 3, 1), np.ones((len(uv), 1))], 1).astype(np.float32)
                at["NORMAL"] = np.tile(np.float32([0, 1, 0]), (len(uv), 1))      # une touffe n'a pas de face : éclairée comme le sol
            if lot["genre"] == "papier":                                         # une feuille n'est pas plate
                p = at["POSITION"].copy()
                p[:, 1] += ((np.abs(uv[:, 0] - .5) + np.abs(uv[:, 1] - .5)) * .02 + np.sin(uv[:, 0] * 9 + lot["k"]) * .004)
                at["POSITION"] = p
            at["TEXCOORD_0"] = ((uv + [lot["k"] % lot["nx"], lot["k"] // lot["nx"]]) / [lot["nx"], lot["ny"]]).astype(np.float32)
        ecrire(os.path.join(dossier, nom + ".glb"), prims)
        lay["multiples"].append({"fichier": "multiples/%s.glb" % nom, "groupe": lot["groupe"], "nom": nom, "poses": lot["poses"]})
    ajout = 0
    for m in {p[0][3:] for lot in lots.values() for p in lot["prims"]}:
        if m in neuf["matieres"] and m not in lay["matieres"]:
            lay["matieres"][m] = neuf["matieres"][m]
            ajout += 1
    lay["stats"]["multi"], lay["stats"]["multi_inst"] = len(lots), sum(len(v["poses"]) for v in lots.values())
    with open(ch, "w", encoding="utf-8") as f:
        f.write(texte_layout(lay))
    print(len(lots), "lots,", lay["stats"]["multi_inst"], "objets,", ajout, "matières ajoutées,", os.path.getsize(ch) // 1024, "Ko")


if __name__ == "__main__":
    principal(sys.argv[1])
