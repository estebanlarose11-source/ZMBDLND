"""Importe les 11 zombies animés et leurs animations dans /Game/ZMB/Personnages/Zombies, et remplit le registre.

Dans l'éditeur : Outils > Exécuter un script Python... > Content/Python/zmb_import_zombies.py
(ou `import zmb_import_zombies; zmb_import_zombies.main()` ; main(reimporter=True) refait tout).

Pour chaque modèle de unreal/Import/Sources/zombies3d (civil, femme, blouse, costume, employee, ouvrier, policier,
soldat, brute, hazmat, colosse) :
  1. le glb -> /Game/ZMB/Personnages/Zombies/<Type>/ : SK_ (squelette, physics asset pour le ragdoll) et ses
     animations (repos, marche, course, attaque, mort) ;
  2. les cinq animations de la direction artistique (unreal/Import/Animations, faites sur l'armature de costume.glb,
     la même que celle des autres modèles sauf hazmat) importées une fois PAR squelette, pour que chaque modèle les
     joue sans retarget : A_CoupRecu (coup reçu), A_Saisie (il agrippe), A_Chute (jambes brisées, il tombe),
     A_Ramper, A_Devorer (penché sur un corps) ;
  3. le registre Content/Data/assets_ue.json : « zombies3d/<type> » (s'il est vide) et « zombies3d/<type>/anim_<clé> »
     (clés idle, walk, run, attack, death, coup, saisie, chute, ramper, devorer) ; « zombies3d/anim_<clé> » prend
     celles de costume s'il est vide (les corps posés et les modèles sans animation à eux).
AZZombie ne prend une animation que si elle est faite pour le squelette de son modèle : une animation mal importée
ne tord jamais un zombie, elle manque (le zombie garde les autres). Journal : Saved/zmb_import_zombies.txt.
"""
import json
import os

import unreal

IMPORT = os.path.normpath(os.path.join(unreal.Paths.project_dir(), "..", "Import"))
MODELES = os.path.join(IMPORT, "Sources", "zombies3d")
ANIMATIONS = os.path.join(IMPORT, "Animations")
DATA = os.path.join(unreal.Paths.project_content_dir(), "Data")
DEST = "/Game/ZMB/Personnages/Zombies"

# fichier de la direction artistique -> clé du jeu
NOUVELLES = {"A_CoupRecu": "coup", "A_Saisie": "saisie", "A_Chute": "chute", "A_Ramper": "ramper",
             "A_Devorer": "devorer"}
BOUCLES = {"idle", "walk", "run", "ramper", "devorer"}

eal = unreal.EditorAssetLibrary
at = unreal.AssetToolsHelpers.get_asset_tools()
journal = []


def log(msg):
    journal.append(msg)
    unreal.log("ZMB zombies : " + msg)


def avert(msg):
    journal.append("ATTENTION " + msg)
    unreal.log_warning("ZMB zombies : " + msg)


def nom_propre(s):
    return "".join(p[:1].upper() + p[1:] for p in s.replace("-", "_").split("_") if p)


def cle_du_modele(nom):
    """Nom d'une animation du glb -> clé du jeu (None : on ne s'en sert pas)."""
    n = nom.lower()
    if "idle2" in n or "spotted" in n:
        return None
    for cle, mots in (("attack", ("attack", "skill")), ("death", ("death",)), ("run", ("run",)),
                      ("walk", ("walk",)), ("idle", ("idle",))):
        if any(m in n for m in mots):
            return cle
    return None


CLES = ("idle", "walk", "run", "attack", "death")


def cles_source(fichier):
    """Les clés (idle, walk, run, attack, death) des animations que le glb contient vraiment. hazmat.glb n'a ni course
    ni mort : on ne les lui réclame pas (sinon il serait réimporté à chaque lancement, et signalé incomplet)."""
    with open(fichier, "rb") as f:
        h = f.read(20)
        js = json.loads(f.read(int.from_bytes(h[12:16], "little")).decode("utf-8"))
    return {cle_du_modele(a.get("name", "")) for a in js.get("animations", [])} - {None}


def importer_glb(fichier, dossier, reimporter):
    """Le glb animé -> (SkeletalMesh, {clé: AnimSequence})."""
    import zmb_import_carte as carte
    if not reimporter and carte.a_refaire(fichier) and eal.does_directory_exist(dossier):
        # importé avant la correction des textures WebP : textures vides, on refait tout le dossier (le modèle
        # n'est posé dans aucun niveau, les zombies sont créés en jeu)
        log("refait (fichier source corrigé) : %s" % fichier)
        eal.delete_directory(dossier)
    existant = not reimporter and eal.does_directory_exist(dossier) and any(
        isinstance(eal.load_asset(p), unreal.SkeletalMesh)
        for p in eal.list_assets(dossier, recursive=True, include_folder=False))
    if not existant:
        t = unreal.AssetImportTask()
        t.set_editor_property("filename", fichier)
        t.set_editor_property("destination_path", dossier)
        t.set_editor_property("automated", True)
        t.set_editor_property("replace_existing", True)
        t.set_editor_property("save", True)
        r = carte.reprise()
        if r["plantages"].get(fichier, 0) >= 2:
            avert("sauté (Unreal a planté 2 fois sur ce fichier ; effacer Saved/ZMB_reprise.json pour réessayer) : "
                  + fichier)
            return None, {}
        carte.trace_import(fichier)
        r["en_cours"] = {"fichier": fichier, "dossier": dossier}
        carte.ecrire_reprise()
        at.import_asset_tasks([t])
        r.pop("en_cours", None)
        r["plantages"].pop(fichier, None)
        carte.importe_ok(fichier)
    if not eal.does_directory_exist(dossier):
        return None, {}
    sk = None
    anims = {}
    for p in eal.list_assets(dossier, recursive=True, include_folder=False):
        a = eal.load_asset(p)
        if isinstance(a, unreal.SkeletalMesh) and sk is None:
            sk = a
        elif isinstance(a, unreal.AnimSequence):
            nom = a.get_name()
            if nom in NOUVELLES:
                continue                   # une des nôtres, déjà importée (étape 2)
            cle = cle_du_modele(nom)
            if cle and cle not in anims:
                anims[cle] = a
    attendues = cles_source(fichier) if os.path.isfile(fichier) else set(CLES)
    if existant and (not sk.get_editor_property("skeleton") or not attendues.issubset(anims)):
        # Une seule reprise pour un import partiel dans notre dossier généré.
        if os.path.isfile(fichier):
            return importer_glb(fichier, dossier, True)
    return sk, anims


def importer_fbx(fichier, dossier, nom, squelette, reimporter):
    """Une animation FBX sans maillage, sur le squelette donné."""
    chemin = "%s/%s" % (dossier, nom)
    if not reimporter and eal.does_asset_exist(chemin):
        a = eal.load_asset(chemin)
        return a if isinstance(a, unreal.AnimSequence) else None
    opt = unreal.FbxImportUI()
    for k, v in (("import_mesh", False), ("import_textures", False), ("import_materials", False),
                 ("import_as_skeletal", True), ("import_animations", True), ("skeleton", squelette),
                 ("mesh_type_to_import", unreal.FBXImportType.FBXIT_ANIMATION),
                 ("automated_import_should_detect_type", False)):
        opt.set_editor_property(k, v)
    ad = opt.get_editor_property("anim_sequence_import_data")
    ad.set_editor_property("animation_length", unreal.FBXAnimationLengthImportType.FBXALIT_EXPORTED_TIME)
    ad.set_editor_property("import_bone_tracks", True)
    t = unreal.AssetImportTask()
    t.set_editor_property("filename", fichier)
    t.set_editor_property("destination_path", dossier)
    t.set_editor_property("destination_name", nom)
    t.set_editor_property("automated", True)
    t.set_editor_property("replace_existing", True)
    t.set_editor_property("save", True)
    t.set_editor_property("options", opt)
    at.import_asset_tasks([t])
    trouve = None
    for p in t.get_editor_property("imported_object_paths") or []:
        a = eal.load_asset(p)
        if isinstance(a, unreal.AnimSequence):
            if a.get_editor_property("skeleton") != squelette:
                avert("%s : importée sur un autre squelette (%s), écartée" % (nom, p))
                continue
            trouve = a
            break
    if trouve is None:
        avert("%s : pas d'animation importée sur %s (hiérarchie d'os différente ? voir le journal de sortie)"
              % (nom, squelette.get_path_name()))
    return trouve


def regler(anim, cle):
    """Les boucles restent sur place (le déplacement vient du jeu, pas de l'animation)."""
    try:
        anim.set_editor_property("force_root_lock", cle in BOUCLES)
        anim.set_editor_property("enable_root_motion", False)
    except Exception as ex:   # noqa: BLE001
        avert("%s : réglage racine impossible (%s)" % (anim.get_name(), ex))
    eal.save_loaded_asset(anim)


def chemin(a):
    return a.get_path_name().split(".")[0]


def main(reimporter=False):
    journal.clear()
    if not os.path.isdir(MODELES):
        avert("%s absent" % MODELES)
        return 0
    fichiers = sorted(f for f in os.listdir(MODELES) if f.lower().endswith(".glb"))
    nouvelles = sorted(f for f in os.listdir(ANIMATIONS) if f.lower().endswith(".fbx")) if os.path.isdir(ANIMATIONS) else []
    registre_chemin = os.path.join(DATA, "assets_ue.json")
    with open(registre_chemin, encoding="utf-8") as f:
        reg = json.load(f)
    groupe = reg.setdefault("zombies3d", {})
    faits = 0
    with unreal.ScopedSlowTask(len(fichiers) * (1 + len(nouvelles)), "ZMBLAND : zombies animés") as tache:
        tache.make_dialog(True)
        for f in fichiers:
            if tache.should_cancel():
                raise InterruptedError("Import zombies annulé")
            typ = os.path.splitext(f)[0]
            dossier = "%s/%s" % (DEST, nom_propre(typ))
            tache.enter_progress_frame(1, typ)
            try:
                sk, anims = importer_glb(os.path.join(MODELES, f), dossier, reimporter)
            except Exception as exc:
                avert("%s : import GLB impossible (%s)" % (f, exc))
                continue
            if sk is None:
                avert("%s : pas de maillage à squelette importé" % f)
                continue
            absentes = [k for k in CLES if k not in cles_source(os.path.join(MODELES, f))]
            if absentes:
                avert("%s : le modèle source n'a pas d'animation %s (en jeu : il marche au lieu de courir, ragdoll "
                      "à la mort)" % (typ, ", ".join(absentes)))
            import zmb_import_carte as carte
            for m in sk.get_editor_property("materials"):
                try:
                    carte.reparer_materiau(m.get_editor_property("material_interface"))
                except Exception as exc:   # noqa: BLE001
                    avert("%s : matériau non vérifié (%s)" % (typ, exc))
            carte.pause_import(True)
            squelette = sk.get_editor_property("skeleton")
            if not sk.get_editor_property("physics_asset"):
                avert("%s : pas de physics asset (le zombie tombera par son animation de mort, sans ragdoll)" % typ)
            for nom in nouvelles:
                tache.enter_progress_frame(1, "%s : %s" % (typ, nom))
                base = os.path.splitext(nom)[0]
                cle = NOUVELLES.get(base)
                if cle is None:
                    continue
                try:
                    a = importer_fbx(os.path.join(ANIMATIONS, nom), dossier + "/Animations", base, squelette, reimporter)
                except Exception as exc:
                    avert("%s / %s : animation non importée (%s)" % (typ, nom, exc))
                    continue
                if a is not None:
                    anims[cle] = a
            actuel = groupe.get("zombies3d/" + typ)
            if actuel and eal.does_asset_exist(actuel) and isinstance(eal.load_asset(actuel), unreal.SkeletalMesh):
                if eal.load_asset(actuel) != sk:
                    avert("%s : modèle personnalisé conservé, animations non remplacées" % typ)
                    continue
            else:
                groupe["zombies3d/" + typ] = chemin(sk)
            for cle, a in sorted(anims.items()):
                if a.get_editor_property("skeleton") != squelette:
                    avert("%s / %s : squelette incompatible" % (typ, cle))
                    continue
                try:
                    regler(a, cle)
                except Exception as exc:
                    avert("%s / %s : réglage impossible (%s)" % (typ, cle, exc))
                groupe["zombies3d/%s/anim_%s" % (typ, cle)] = chemin(a)
                if typ == "costume" and not groupe.get("zombies3d/anim_" + cle):
                    groupe["zombies3d/anim_" + cle] = chemin(a)
            log("%s : %s, animations %s" % (typ, chemin(sk), ", ".join(sorted(anims))))
            faits += 1
    with open(registre_chemin, "w", encoding="utf-8") as f:
        json.dump(reg, f, ensure_ascii=False, indent="\t", sort_keys=True)
        f.write("\n")
    log("%d zombies sur %d ; registre écrit (console : zmb.assets.relire, ou relancer la partie)" % (faits, len(fichiers)))
    with open(os.path.join(unreal.Paths.project_saved_dir(), "zmb_import_zombies.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(journal) + "\n")
    return faits


if __name__ == "__main__":
    main()
