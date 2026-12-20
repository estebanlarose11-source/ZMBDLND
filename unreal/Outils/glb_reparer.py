# -*- coding: utf-8 -*-
"""Répare les erreurs du validateur glTF de Khronos qui font buter ou planter l'importeur d'Unreal.

  - morceau vide : une primitive sans triangle (accessor de 0 indice, bufferView de 0 octet, posé hors du tampon).
    Unreal en fait une section de maillage vide (« LogStaticMesh: Invalid material ») et lit hors du fichier.
    La primitive est retirée (elle ne dessinait rien), puis les accessors et bufferViews qui ne servent plus.
  - poids d'os (JOINTS_n, WEIGHTS_n) sur un maillage sans squelette (arbalète) : retirés.
  - animations : « byteStride » interdit sur les bufferViews des animations (soldat, hazmat). Les données sont déjà
    serrées (pas = taille d'un élément) : le champ est simplement retiré.

Utilisation : python3 unreal/Outils/glb_reparer.py unreal/Import   (--verifier : ne change rien)
Contrôle ensuite : npx gltf-validator (voir unreal/Outils/IMPORT-UE5.md).
"""
import os
import sys

from glb_sans_webp import ecrire_glb, lire_glb

TAILLE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}
OCTETS = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}


def accessors_utilises(js):
    """Toutes les références à un accessor : (conteneur, clé)."""
    refs = []
    for m in js.get("meshes", []):
        for p in m["primitives"]:
            for k in p.get("attributes", {}):
                refs.append((p["attributes"], k))
            if "indices" in p:
                refs.append((p, "indices"))
            for t in p.get("targets", []):
                for k in t:
                    refs.append((t, k))
    for s in js.get("skins", []):
        if "inverseBindMatrices" in s:
            refs.append((s, "inverseBindMatrices"))
    for a in js.get("animations", []):
        for s in a["samplers"]:
            refs.append((s, "input"))
            refs.append((s, "output"))
    return refs


def vues_utilisees(js):
    refs = []
    for a in js.get("accessors", []):
        if "bufferView" in a:
            refs.append((a, "bufferView"))
        sp = a.get("sparse")
        if sp:
            refs.append((sp["indices"], "bufferView"))
            refs.append((sp["values"], "bufferView"))
    for im in js.get("images", []):
        if "bufferView" in im:
            refs.append((im, "bufferView"))
    return refs


def compacter(js, cle, refs):
    """Retire les éléments de js[cle] que personne n'utilise et renumérote les références."""
    vus = sorted({c[k] for c, k in refs})
    if len(vus) == len(js.get(cle, [])):
        return 0
    neuf = {ancien: i for i, ancien in enumerate(vus)}
    retires = len(js[cle]) - len(vus)
    js[cle] = [js[cle][i] for i in vus]
    for c, k in refs:
        c[k] = neuf[c[k]]
    return retires


def reparer(js):
    notes = []
    acc = js.get("accessors", [])
    # 1. primitives vides
    for mi, m in enumerate(js.get("meshes", [])):
        garde = []
        for p in m["primitives"]:
            pos = p.get("attributes", {}).get("POSITION")
            vide = (pos is None or acc[pos].get("count", 0) == 0 or
                    ("indices" in p and acc[p["indices"]].get("count", 0) == 0))
            if vide:
                notes.append("maillage %d : primitive vide retirée (matériau %s)" % (mi, p.get("material")))
            else:
                garde.append(p)
        if not garde:
            raise ValueError("maillage %d : toutes ses primitives sont vides" % mi)
        m["primitives"] = garde
    # 3. poids d'os sans squelette : un maillage qu'aucun nœud à squelette (« skin ») n'utilise ne doit pas porter
    #    JOINTS_n / WEIGHTS_n (arbalète : NODE_SKINNED_MESH_WITHOUT_SKIN). L'importeur ne sait pas s'il doit en faire
    #    un maillage statique ou à squelette : les attributs, qui ne servent à rien, sont retirés.
    avec_skin = {n["mesh"] for n in js.get("nodes", []) if "mesh" in n and "skin" in n}
    for mi, m in enumerate(js.get("meshes", [])):
        if mi in avec_skin:
            continue
        for p in m["primitives"]:
            os_ = [k for k in p.get("attributes", {}) if k.startswith(("JOINTS_", "WEIGHTS_"))]
            for k in os_:
                del p["attributes"][k]
            if os_:
                notes.append("maillage %d : %s retirés (aucun squelette)" % (mi, ", ".join(sorted(os_))))
    n = compacter(js, "accessors", accessors_utilises(js))
    if n:
        notes.append("%d accessor(s) inutilisé(s) retiré(s)" % n)
    n = compacter(js, "bufferViews", vues_utilisees(js))
    if n:
        notes.append("%d bufferView(s) inutilisée(s) retirée(s)" % n)
    # 2. byteStride des animations
    acc = js.get("accessors", [])
    anim, autres = set(), set()
    for a in js.get("animations", []):
        for s in a["samplers"]:
            for k in ("input", "output"):
                anim.add(s[k])
    for i, a in enumerate(acc):
        if i not in anim and "bufferView" in a:
            autres.add(a["bufferView"])
    n = 0
    for i in anim:
        a = acc[i]
        v = js["bufferViews"][a["bufferView"]]
        if "byteStride" not in v:
            continue
        if a["bufferView"] in autres or v["byteStride"] != TAILLE[a["type"]] * OCTETS[a["componentType"]]:
            raise ValueError("animation : bufferView entrelacée, non gérée (%d)" % a["bufferView"])
        del v["byteStride"]
        n += 1
    if n:
        notes.append("byteStride retiré sur %d bufferView(s) d'animation" % n)
    return notes


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    verifier = "--verifier" in sys.argv
    total = erreurs = 0
    for racine in args or ["."]:
        for dossier, _, fichiers in os.walk(racine):
            for nom in sorted(fichiers):
                if not nom.lower().endswith(".glb"):
                    continue
                p = os.path.join(dossier, nom)
                try:
                    js, binaire = lire_glb(p)
                    notes = reparer(js)
                    if notes:
                        total += 1
                        print(("à réparer : " if verifier else "réparé : ") + p + "\n   " + "\n   ".join(notes))
                        if not verifier:
                            ecrire_glb(p, js, binaire)
                except Exception as ex:   # noqa: BLE001
                    erreurs += 1
                    print("ERREUR", p, ":", ex)
    print("%d fichier(s) %s, %d erreur(s)" % (total, "à réparer" if verifier else "réparés", erreurs))
    sys.exit(1 if erreurs or (verifier and total) else 0)


if __name__ == "__main__":
    main()
