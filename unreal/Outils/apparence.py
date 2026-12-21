"""Calcule l'apparence finale de chaque matière de la carte : ZMBLAND/Content/Data/apparence_ue.json

Une seule table, lue par zmb_import_carte.py (import complet), zmb_reparer_visuel.py (réparation d'une carte déjà importée) et
les aperçus Blender. Pourquoi : Godot convertit les couleurs (#rrggbb, albedo_color, light) du sRGB vers le linéaire ; l'importeur
Unreal les posait telles quelles, d'où une carte trop claire, délavée. Et 10 shaders Godot n'avaient pas d'équivalent (blanc).

Par matière : maitre (surface | masque | sol) · bc, n, orm (chemin sous Import/Textures, ou « v4:<surface> » du pack GraphicsV3) ·
teinte (linéaire) · rug · metal · ech (EchelleUV) · sommets · emission (linéaire, nits) · double · params (maître « sol »).
Teinte d'une matière passée en V4 : couleur moyenne de l'ancienne surface / couleur moyenne de la nouvelle.

    python3 unreal/Outils/apparence.py          # Python 3 + numpy + Pillow
"""
import ast
import csv
import json
import os
import re

import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
UE = os.path.join(ICI, "..")
TEX = os.path.join(UE, "Import", "Textures")
PACK = os.path.join(UE, "..", "GraphicsV3", "ZMBLAND")
DATA = os.path.join(UE, "ZMBLAND", "Content", "Data")
NITS = 60.0                 # une émission Godot de 1 = 60 cd/m², comme les lampes (énergie 1 = 60 cd)
CARTES_SOL = {"boite": [-110.0, 17.0, 170.0, 222.0]}


# couleur moyenne visée (sRGB) pour les surfaces dont la photo d'origine est trop ocre : ciel couvert, ville grise et passée
CIBLES = {
    "batiments_super_ext": (182, 180, 172), "batiments_police_ext": (168, 160, 142), "batiments_hosp_ext": (178, 180, 174),
    "batiments_pharma_ext": (184, 178, 162), "batiments_kiosk_ext": (160, 154, 142), "maison_enduit": (166, 159, 146),
    "maison_enduit_jaune": (176, 160, 126), "maison_enduit_use": (170, 160, 143), "maison_ardoise": (74, 78, 84),
    "maison_tuiles": (122, 80, 62), "maison_brique": (124, 84, 70), "batiments_ecole_ext": (122, 80, 66),
}
CIBLES_SOL = {"withered_grass": (104, 104, 70), "grooved_concrete_driveway": (122, 117, 108), "concrete_pavement": (124, 121, 115),
              "dry_decay_leaves": (92, 72, 52), "road_damaged": (74, 72, 68), "forrest_ground_01": (74, 64, 50), "grass_path_2": (112, 100, 78)}


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def couleur(c):
    if isinstance(c, str):
        return [int(c[i:i + 2], 16) / 255.0 for i in (1, 3, 5)]
    return list(c[:3])


_moy = {}


def fichier(ref):
    if ref.startswith("v4:"):
        return os.path.join(PACK, "textures", ref[3:], "Diffuse.jpg")
    return os.path.join(TEX, ref)


def moyenne(ref):
    """Couleur moyenne linéaire d'une texture (pondérée par l'opacité)."""
    if ref not in _moy:
        im = Image.open(fichier(ref))
        im.draft("RGB", (256, 256))
        a = np.asarray(im.convert("RGBA").resize((128, 128), Image.BOX), float) / 255
        w = a[..., 3:] + 1e-6
        _moy[ref] = (lin(a[..., :3]) * w).sum((0, 1)) / w.sum()
    return _moy[ref]


def trouver(tex, suf):
    for x in (".jpg", ".png"):
        r = "ph/tex/%s_%s%s" % (tex, suf, x)
        if os.path.isfile(os.path.join(TEX, r)):
            return r
    return None


def revue_v4():
    """La table REVUE de zmb_textures_v4.py (sans importer le module : il dépend d'unreal)."""
    src = open(os.path.join(UE, "ZMBLAND", "Content", "Python", "zmb_textures_v4.py"), encoding="utf-8").read()
    for n in ast.parse(src).body:
        if isinstance(n, ast.Assign) and n.targets[0].id == "REVUE":
            return ast.literal_eval(n.value)
    raise ValueError("REVUE introuvable")


def tailles_v4():
    t = {}
    with open(os.path.join(PACK, "Sources.csv"), encoding="utf-8-sig", newline="") as f:
        for r in csv.DictReader(f):
            if r.get("Dossier") == "textures":
                try:
                    t[r["Asset"]] = json.loads(r["Dimensions source (mm)"])[0] / 1000.0
                except (ValueError, KeyError, IndexError, TypeError):
                    pass
    return t


def taille_ancienne(e):
    if e.get("coque") and e.get("taille"):
        return float(e["taille"])
    for k in ("monde", "uv", "echelle"):
        if isinstance(e.get(k), (int, float)) and e[k] > 0:
            return 1.0 / float(e[k])
    return None


def vers(ref, srgb):
    """Teinte qui amène la moyenne de la texture à cette couleur."""
    return arrondi(lin(np.array(srgb) / 255.0) / moyenne(ref))


def teinte_sol(t):
    return vers("sol/%s_diff.jpg" % t, CIBLES_SOL[t]) if t in CIBLES_SOL else [1, 1, 1]


def arrondi(v):
    return [round(float(x), 4) for x in v]


def principal():
    biblio = json.load(open(os.path.join(DATA, "materiaux.json"), encoding="utf-8-sig"))
    lay = json.load(open(os.path.join(UE, "Import", "Carte", "layout_ue.json"), encoding="utf-8"))
    corr = json.load(open(os.path.join(PACK, "V4", "UE5", "Correspondances.json"), encoding="utf-8-sig"))
    revue, tailles = revue_v4(), tailles_v4()
    out = {}
    for cle, e in biblio.items():
        s = {"maitre": "surface"}
        tex = next((t for t in (e.get("tex"), e.get("tex_repli"), e.get("repli")) if t and trouver(t, "diff")), None)
        base = lin(couleur(e.get("couleur") or e.get("teinte") or [1, 1, 1]))
        if tex:
            s.update({c: trouver(tex, x) for c, x in (("bc", "diff"), ("n", "nor"), ("orm", "arm")) if trouver(tex, x)})
        else:
            base = lin(couleur(e.get("couleur") or e.get("teinte") or [.42, .42, .41]))
        s["rug"], s["metal"] = float(e.get("rugosite", 1.0 if s.get("orm") else .9)), float(e.get("metal", 0.0))
        v = revue.get(cle)
        if v and cle in corr and os.path.isfile(fichier("v4:" + v)):
            cible = base * (moyenne(s["bc"]) if s.get("bc") else .5)
            s.update(bc="v4:" + v, n="v4:" + v, orm="v4:" + v)
            m = moyenne("v4:" + v)
            # la nouvelle surface garde un peu de sa propre teinte : 70 % ancienne couleur, 30 % sa couleur à clarté égale
            clair = cible.mean() / m.mean()
            base = .7 * cible / m + .3 * clair
            base = np.minimum(base, 1.0)                    # un métal clair remplacé par une tôle peinte : jamais éclairci
            s["rug"] = float(corr[cle].get("rough", 1.0))
            s["metal"] = float(corr[cle].get("metal", 0.0))
            if taille_ancienne(e) and tailles.get(v):
                s["ech"] = round(max(.05, min(20.0, taille_ancienne(e) / tailles[v])), 4)
        s["teinte"] = arrondi(np.minimum(base, 2.0))
        if e.get("teinte_sommets"):
            s["sommets"] = 1
        if e.get("double_face"):
            s["double"] = 1
        if e.get("emission"):
            s["emission"] = arrondi(lin(couleur(e["emission"][0])) * float(e["emission"][1]) * NITS)
        out[cle] = s

    for cle, d in lay["matieres"].items():
        if "shader" in d:
            continue
        s = {"maitre": "surface"}
        for c, k in (("bc", "tex"), ("n", "tex_n")):
            r = d.get(k) or ""
            r = r[len("res://assets/"):] if r.startswith("res://assets/") else ""
            r = re.sub(r"\.webp$", ".png", r)
            if r and os.path.isfile(os.path.join(TEX, r)):
                s[c] = r
        rgba = list(d.get("couleur") or [.6, .6, .6, 1])
        s["teinte"] = arrondi(lin(rgba[:3]))
        s["rug"], s["metal"] = float(d.get("rugosite", .9)), float(d.get("metal", 0))
        if d.get("double_face"):
            s["double"] = 1
        if d.get("teinte_sommets"):
            s["sommets"] = 1
        if d.get("emission"):
            em = d["emission"]
            s["emission"] = arrondi(lin(em[:3]) * em[3] * NITS)
        if d.get("transparent"):
            s["maitre"] = "masque"
            s["double"] = 1
            s["normale_fixe"] = 1 if "jardin/" in s.get("bc", "") else 0
            s["tramage"] = 0 if re.search("herbe|shrub|docs/", s.get("bc", "")) else 1
            s["opacite"] = round(float(rgba[3]) if len(rgba) > 3 else 1.0, 3)
            if "opacity" in s.get("bc", ""):
                s["bc"] = s["bc"].replace("_opacity_", "_diff_") if os.path.isfile(os.path.join(TEX, s["bc"].replace("_opacity_", "_diff_"))) else s["bc"]
                s["maitre"] = "surface"
        if s["maitre"] == "surface" and re.match("jardin/(touffe|mauvaise)|vivant/feuilles", s.get("bc", "")):
            s.update(maitre="masque", opacite=1.0, tramage=0, normale_fixe=1)      # brins d'herbe : éclairés comme le sol
        out[cle] = s
    for cle, c in CIBLES.items():
        out[cle]["teinte"] = vers(out[cle]["bc"], c)

    # --- les 10 shaders Godot, et les matières ajoutées par nos outils --------------------------------------------
    def sol(carte, a, b, c, d, td, metres):
        return {"maitre": "sol", "rug": 1.0, "metal": 0, "teinte": [1, 1, 1], "params": {
            "carte": carte, "boite": CARTES_SOL["boite"], "a": a, "b": b, "c": c, "d": d, "teinte_d": td, "metres": metres,
            "teinte_b": teinte_sol(b), "teinte_c": teinte_sol(c)}}

    out["anon_17717cc6"] = sol("sol/chaussee.png", "asphalt_02", "road_damaged", "dry_decay_leaves", None, [.56, .56, .52], [3, 2.2, 2, 1])
    out["rues_trottoir"] = sol("sol/trottoir.png", "concrete_pavement", "withered_grass", "dry_decay_leaves",
                               "grooved_concrete_driveway", teinte_sol("grooved_concrete_driveway"), [1.8, 2, 2, 1.8])
    out["rues_trottoir"]["teinte"] = teinte_sol("concrete_pavement")
    out["anon_0de8b621"] = {"maitre": "surface", "bc": "ville/fenetres_bc.png", "orm": "ville/fenetres_orm.png", "teinte": [1, 1, 1], "rug": 1, "metal": 0}
    for f, r in (("021", 1), ("022", 1), ("024", 1), ("025", 1)):
        out["tour_" + f] = {"maitre": "surface", "bc": "facades/Facade%sA_diff.jpg" % f, "n": "facades/Facade%sA_nor.jpg" % f,
                            "orm": "facades/Facade%sA_arm.jpg" % f, "teinte": [.62, .62, .62], "rug": r, "metal": 1}
    out["tour_toit"] = {"maitre": "surface", "bc": trouver("concrete_floor_worn_001", "diff"), "n": trouver("concrete_floor_worn_001", "nor"),
                        "orm": trouver("concrete_floor_worn_001", "arm"), "teinte": [.35, .35, .35], "rug": 1, "metal": 0}
    masque = {"maitre": "masque", "double": 1, "opacite": 1.0, "metal": 0}
    out["anon_4320b57d"] = dict(masque, bc="ville/herbes.png", teinte=[.66, .68, .48], rug=.95, sommets=1, normale_fixe=1)
    out["anon_7de19f3f"] = dict(masque, bc="rues/panneaux.png", teinte=[.85, .85, .85], rug=.5)
    out["anon_3074df18"] = dict(masque, bc="rues/papiers.png", teinte=[.7, .7, .68], rug=.85)
    out["anon_09bcf711"] = {"maitre": "surface", "bc": "ville/emballages.png", "teinte": [.8, .8, .8], "rug": .62, "metal": 0}
    out["anon_6660801c"] = dict(masque, bc="ville/grillage.png", teinte=[.8, .8, .8], rug=.5, metal=.6, ech=2.0)
    out["anon_3c6b6f07"] = dict(out["anon_6660801c"])
    out["anon_616d12fd"] = dict(masque, bc="ville/feu.png", teinte=[0, 0, 0], rug=1, emission=[150, 38, 5], anime=1)
    for cle in ("anon_650a1150", "anon_424e29a0", "anon_611ae9ce", "anon_7761c5e6"):
        out.pop(cle, None)                                  # décor fantôme retiré (reparer_carte.py)
    # ajouts des quartiers (construire_quartiers.py)
    for cle, tex, metres in (("quartier_herbe", "withered_grass", 2.0), ("quartier_sousbois", "forrest_ground_01", 3.0),
                             ("quartier_asphalte", "asphalt_02", 3.0), ("quartier_paves", "concrete_pavement", 1.8),
                             ("quartier_terre", "grass_path_2", 2.5)):
        out[cle] = {"maitre": "surface", "bc": "sol/%s_diff.jpg" % tex, "n": "sol/%s_nor.jpg" % tex, "orm": "sol/%s_arm.jpg" % tex,
                    "teinte": teinte_sol(tex), "rug": 1.0, "metal": 0, "sommets": 1, "metres": metres}
    out["quartier_enseignes"] = {"maitre": "surface", "bc": "ville/enseignes.png", "teinte": [.85, .85, .85], "rug": .55, "metal": 0}
    out["quartier_gazon"] = {"maitre": "surface", "bc": "sol/withered_grass_diff.jpg", "n": "sol/withered_grass_nor.jpg", "teinte": [.17, .36, .17], "rug": 1, "metal": 0}
    out["quartier_or"] = {"maitre": "surface", "teinte": [1.0, .62, .18], "rug": .22, "metal": 1}
    out["quartier_velours"] = {"maitre": "surface", "teinte": [.05, .012, .03], "rug": .95, "metal": 0}
    out["quartier_vitre"] = dict(out.get("anon_72e635b9", masque))
    tole = {k: out["maison_rouleau"][k] for k in ("maitre", "bc", "n", "orm") if k in out["maison_rouleau"]}
    for cle, c in (("kaki", (92, 96, 68)), ("rouge", (126, 44, 34)), ("bleu", (46, 78, 104)), ("creme", (188, 180, 156)), ("grise", (122, 126, 126)),
                   ("vert", (44, 78, 60))):
        out["quartier_tole_" + cle] = dict(tole, teinte=vers(tole["bc"], c), rug=1, metal=0)
    bois = {k: out["maison_bois"][k] for k in ("maitre", "bc", "n", "orm", "ech") if k in out["maison_bois"]}
    for cle, c in (("vert", (38, 62, 50)), ("bleu", (40, 62, 86)), ("rouge", (104, 34, 30)), ("noir", (26, 25, 27)), ("brun", (92, 62, 40)), ("blanc", (196, 192, 180))):
        out["quartier_bois_" + cle] = dict(bois, teinte=vers(bois["bc"], c), rug=1, metal=0)
    out["quartier_lumiere"] = {"maitre": "surface", "teinte": [.9, .85, .75], "rug": .6, "metal": 0, "emission": [220, 190, 140]}
    out["quartier_noir"] = {"maitre": "surface", "teinte": [.004, .004, .004], "rug": 1, "metal": 0}
    absents = sorted({s[c] for s in out.values() for c in ("bc", "n", "orm") if s.get(c) and not s[c].startswith("v4:")
                      and not os.path.isfile(os.path.join(TEX, s[c]))})
    json.dump(out, open(os.path.join(DATA, "apparence_ue.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1, sort_keys=True)
    print(len(out), "matières ; textures absentes :", absents)
    return out


if __name__ == "__main__":
    principal()
