#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Fabrique (ou complète) le registre des modèles Unreal à partir du catalogue des modèles (unreal/Import/Sources/catalogue.json :
source, auteur, licence, taille, triangles, squelette, animations de chaque modèle actuel).

  python3 unreal/Outils/registre_assets.py

- Content/Data/assets_ue.json : chaque identifiant du jeu (« armes/ak74 », « camp/lit_camp »…) rangé par groupe,
  avec le chemin de l'asset Unreal qui le remplace. Vide tant que le modèle n'est pas importé : le jeu pose un repli.
  Les chemins déjà remplis ne sont jamais effacés, ni les identifiants ajoutés par les scripts d'import.
- unreal/ASSETS-LISTE.csv : la liste à donner à la direction artistique (identifiant, groupe, taille en mètres,
  triangles du modèle actuel, a-t-il un squelette / des animations, chemin Unreal attendu, état).
"""
import csv
import json
import os

RACINE = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
IMPORT = os.path.join(RACINE, "unreal", "Import")
CATALOGUE = os.path.join(IMPORT, "Sources", "catalogue.json")
REGISTRE = os.path.join(RACINE, "unreal", "ZMBLAND", "Content", "Data", "assets_ue.json")
LISTE = os.path.join(RACINE, "unreal", "ASSETS-LISTE.csv")

# groupe du catalogue -> dossier Unreal (voir ASSETS-UE5.md)
DOSSIER = {
    "armes": "Armes", "zombies": "Personnages/Zombies", "pnj": "Personnages/PNJ", "joueur": "Personnages/Joueur",
    "ville": "Environnement/Ville", "rue": "Environnement/Ville", "maisons": "Environnement/Maisons",
    "hopital": "Environnement/Hopital", "egouts": "Environnement/Souterrain", "metro": "Environnement/Souterrain",
    "nature": "Environnement/Nature", "vegetation": "Environnement/Nature", "kit": "Environnement/Complexe",
    "labo": "Environnement/Complexe", "complexe": "Environnement/Complexe",
    "zombies3d": "Personnages/Zombies", "horde": "Personnages/Zombies", "bricole": "Armes", "web": "Armes",
    "craft": "Objets", "butin": "Objets", "recit": "Objets", "ph": "Objets", "bureau": "Environnement/Complexe",
    "camp": "Environnement/Ville", "magasin": "Environnement/Ville", "ecole": "Environnement/Ville",
    "jardin": "Environnement/Maisons", "souterrain": "Environnement/Souterrain", "rues": "Environnement/Ville",
    "vivant": "Environnement/Nature", "hdri": "Textures",
}

# Identifiants propres à la version Unreal (pas dans le catalogue) : identifiant -> (préfixe, dossier, description)
EXTRA = {
    "vue/arme_provisoire": ("SM_", "Armes", "repère de l'arme en main tant que les armes animées n'existent pas"),
    "zombies3d/repere": ("M_", "Personnages/Zombies", "matériau du repère d'un zombie sans modèle"),
    "zombies3d/anim_idle": ("A_", "Personnages/Zombies/Animations", "zombie : repos (boucle, sur place)"),
    "zombies3d/anim_walk": ("A_", "Personnages/Zombies/Animations", "zombie : marche (boucle, sur place, 0,9 m/s)"),
    "zombies3d/anim_run": ("A_", "Personnages/Zombies/Animations", "zombie : course (boucle, sur place, 1,6 m/s)"),
    "zombies3d/anim_attack": ("A_", "Personnages/Zombies/Animations", "zombie : coup (le bras s'abat vers la moitié)"),
    "zombies3d/anim_death": ("A_", "Personnages/Zombies/Animations", "zombie : chute (si pas de physics asset)"),
    "zombies3d/anim_coup": ("A_", "Personnages/Zombies/Animations", "zombie : coup reçu (gros impact, il recule)"),
    "zombies3d/anim_saisie": ("A_", "Personnages/Zombies/Animations", "zombie : il agrippe (attaque lente)"),
    "zombies3d/anim_chute": ("A_", "Personnages/Zombies/Animations", "zombie : jambes brisées, il s'effondre"),
    "zombies3d/anim_ramper": ("A_", "Personnages/Zombies/Animations", "zombie : il rampe (boucle, sur place)"),
    "zombies3d/anim_devorer": ("A_", "Personnages/Zombies/Animations", "zombie : penché sur un corps (boucle)"),
}

# Icônes du sac et du HUD (unreal/Import/Icones, importées par zmb_import_icones.py) : chemin connu d'avance.
ICONES = os.path.join(IMPORT, "Icones")


def icones():
    if not os.path.isdir(ICONES):
        return {}
    return {"icones/" + os.path.splitext(f)[0]: "/Game/ZMB/UI/icones/T_Ico_" + os.path.splitext(f)[0]
            for f in sorted(os.listdir(ICONES)) if f.lower().endswith(".png")}


def nom_asset(ident, squelette):
    base = ident.split("/")[-1]
    parts = [p for p in base.replace("-", "_").split("_") if p]
    camel = "".join(p[:1].upper() + p[1:] for p in parts)
    return ("SK_" if squelette else "SM_") + camel


def source(ident, e):
    """Où est le fichier du modèle actuel dans le dépôt (pour la direction artistique), ou « » s'il n'y en a pas."""
    carte = os.path.join("unreal", "Import", "Carte", "modeles", ident.replace("/", "__") + ".glb")
    rel = (e.get("fichier") or "").split("assets/", 1)[-1]
    brut = os.path.join("unreal", "Import", "Sources", rel) if rel else ""
    if brut and os.path.isfile(os.path.join(RACINE, brut)):
        return brut.replace(os.sep, "/")
    if os.path.isfile(os.path.join(RACINE, carte)):
        return carte.replace(os.sep, "/")
    return ""


def main():
    with open(CATALOGUE, encoding="utf-8") as f:
        cat = json.load(f)
    ancien = {}
    axes = None
    if os.path.exists(REGISTRE):
        with open(REGISTRE, encoding="utf-8") as f:
            sauvegarde = json.load(f)
            axes = sauvegarde.pop("_axes_glb", None)
            for groupe in sauvegarde.values():
                if isinstance(groupe, dict):
                    ancien.update({k: v for k, v in groupe.items() if isinstance(v, str) and v})
    registre = {}
    lignes = []
    for ident in sorted(cat):
        e = cat[ident]
        groupe = ident.split("/")[0]
        dossier = DOSSIER.get(groupe, "Objets")
        sq = bool(e.get("squelette"))
        attendu = "/Game/ZMB/%s/%s" % (dossier, nom_asset(ident, sq))
        chemin = ancien.get(ident, "")
        registre.setdefault(groupe, {})[ident] = chemin
        t = e.get("taille") or [0, 0, 0]
        lignes.append([ident, groupe, "%.2f x %.2f x %.2f" % tuple(t[:3]) if len(t) >= 3 else "",
                       e.get("triangles", ""), "oui" if sq else "non", e.get("animations", 0) or 0,
                       attendu, "importé" if chemin else "à produire", e.get("titre", ""), source(ident, e),
                       e.get("licence", ""), e.get("auteur", "")])
    for ident, (pre, dossier, titre) in sorted(EXTRA.items()):
        groupe = ident.split("/")[0]
        base = "".join(p[:1].upper() + p[1:] for p in ident.split("/")[-1].split("_") if p)
        chemin = ancien.get(ident, "")
        registre.setdefault(groupe, {})[ident] = chemin
        lignes.append([ident, groupe, "", "", "", "", "/Game/ZMB/%s/%s%s" % (dossier, pre, base),
                       "importé" if chemin else "à produire", titre, "", "", ""])
    for ident, chemin in icones().items():
        registre.setdefault("icones", {})[ident] = ancien.get(ident, chemin)
        lignes.append([ident, "icones", "256 px", "", "", "", chemin, "chemin prêt", "icône du sac / HUD",
                       "unreal/Import/Icones/%s.png" % ident.split("/")[1], "CC0 1.0", "livraison AtelierUE5"])
    # ce que les scripts d'import ont ajouté (animations par modèle « zombies3d/<type>/anim_<clé> »…) est gardé
    connus = {k for g in registre.values() for k in g}
    for ident, chemin in sorted(ancien.items()):
        if ident not in connus:
            registre.setdefault(ident.split("/")[0], {})[ident] = chemin
    if axes:
        registre["_axes_glb"] = axes
    with open(REGISTRE, "w", encoding="utf-8") as f:
        json.dump(registre, f, ensure_ascii=False, indent="\t", sort_keys=True)
        f.write("\n")
    with open(LISTE, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, delimiter=";")
        w.writerow(["identifiant", "groupe", "taille (m) L x H x P", "triangles actuels", "squelette",
                    "animations", "chemin Unreal attendu", "état", "modèle actuel (référence)", "fichier actuel",
                    "licence", "auteur"])
        w.writerows(lignes)
    faits = sum(1 for l in lignes if l[7] == "importé")
    print("registre : %d identifiants (%d groupes), %d déjà importés -> %s" % (len(lignes), len(registre), faits, REGISTRE))


if __name__ == "__main__":
    main()
