"""UE 5.6 • Outils > Exécuter un script Python. Seul point d'entrée à sélectionner."""
import importlib
import json
from pathlib import Path
import shutil
import sys
import traceback
from datetime import datetime
import unreal


def lire(p):
    return json.loads(p.read_text(encoding="utf-8-sig"))


def glb(p):
    """En-tête, Git LFS, et ce qui fait planter l'importeur glTF d'Unreal : textures WebP (EXT_texture_webp, non lu
    par Unreal 5.6 : textures vides puis « Texture not valid! UE-23902! »), données hors du fichier, morceau vide.
    Réparation : unreal/Outils/glb_sans_webp.py puis unreal/Outils/glb_reparer.py (voir unreal/Outils/IMPORT-UE5.md)."""
    with p.open("rb") as f:
        h = f.read(20)
        if len(h) != 20 or h[:8] != b"glTF\x02\0\0\0" or int.from_bytes(h[8:12], "little") != p.stat().st_size:
            raise ValueError("GLB incomplet, vérifier Git LFS : " + str(p))
        n = int.from_bytes(h[12:16], "little")
        js = json.loads(f.read(n).decode("utf-8"))
        b = f.read(8)
    taille_bin = int.from_bytes(b[:4], "little") if len(b) == 8 else 0
    if "EXT_texture_webp" in js.get("extensionsUsed", []) or any(
            i.get("mimeType") == "image/webp" for i in js.get("images", [])):
        raise ValueError("textures WebP (Unreal ne les lit pas) : lancer unreal/Outils/glb_sans_webp.py : " + str(p))
    for i, v in enumerate(js.get("bufferViews", [])):
        if v.get("buffer", 0) == 0 and (v.get("byteLength", 0) <= 0 or
                                        v.get("byteOffset", 0) + v.get("byteLength", 0) > taille_bin):
            raise ValueError("bloc de données %d vide ou hors du fichier : lancer unreal/Outils/glb_reparer.py : %s"
                             % (i, p))


def zombies(reg, types, erreur, z):
    def asset(k, cls):
        path = reg.get(k)
        if path and unreal.EditorAssetLibrary.does_asset_exist(path):
            obj = unreal.EditorAssetLibrary.load_asset(path)
            if isinstance(obj, cls):
                return obj
        return None

    nb = 0
    for typ in sorted(types):
        key = "zombies3d/" + typ
        mesh = asset(key, unreal.SkeletalMesh)
        sk = mesh and mesh.get_editor_property("skeleton")
        if not sk:
            erreur(key + " : modèle ou squelette absent")
            continue
        nb += 1
        src = Path(z.MODELES) / (typ + ".glb")
        # seulement les animations que le modèle source contient (hazmat : ni course ni mort, signalé par l'étape
        # Zombies ; le jeu s'en passe)
        for action in sorted(z.cles_source(str(src))) if src.exists() else z.CLES:
            k = key + "/anim_" + action
            anim = asset(k, unreal.AnimSequence)
            if not anim or anim.get_editor_property("skeleton") != sk:
                erreur(k + " : animation absente ou incompatible")
    return nb


def sources_ramassage(root):
    dossier = root.parent / "Import/Ramassage"
    armes = set(lire(root / "Content/Data/armes.json")["WEAPONS"])
    armes.add("m134")  # modèle historique encore référencé par le registre
    fichiers = {"armes/" + k: dossier / (k + "_sol.glb") for k in sorted(armes)}
    for nom in ("trousse", "piles"):
        fichiers["butin/" + nom] = dossier / (nom + ".glb")
    return fichiers


# Chemins fixes, déjà inscrits dans assets_ue.json : le registre du PC reste identique à celui de Git.
FIXES = {"butin/trousse": "/Game/ZMB/Butin/SM_Trousse", "butin/piles": "/Game/ZMB/Butin/SM_Piles"}


def ramassage(c, registre, fichiers, erreur, note):
    """Modèles posés au sol. Un modèle déjà présent (armes de Codex, substitution manuelle) n'est ni changé ni réimporté :
    le registre suivi par Git n'est réécrit que si un chemin change vraiment."""
    reg = lire(registre)
    eal = unreal.EditorAssetLibrary
    total = change = 0
    for ident, source in fichiers.items():
        groupe = reg.setdefault(ident.split("/")[0], {})
        ancien = groupe.get(ident, "").split(".")[0]
        # Conserver les substitutions manuelles, remplacer les modèles temporaires de la carte.
        genere = ancien.startswith((c.DEST + "/Ramassage/", c.DEST + "/Modeles/"))
        perso = ancien and not genere and eal.does_asset_exist(ancien)
        if perso:
            mesh = eal.load_asset(ancien)
        else:
            mesh = c.importer(str(source), c.DEST + "/Ramassage/" + c.nom_propre(ident), False, unreal.StaticMesh)
        if not isinstance(mesh, unreal.StaticMesh):
            erreur("Modèle de ramassage absent ou incompatible : " + ident)
            continue
        slots = mesh.get_editor_property("static_materials")
        if not slots or any(not slot.get_editor_property("material_interface") for slot in slots):
            erreur("Matériau manquant : " + ident)
            continue
        if not perso:
            stable = FIXES.get(ident)
            if stable and not eal.does_asset_exist(stable):
                c.proteger_mesh(mesh)
                mesh = eal.duplicate_asset(mesh.get_path_name().split(".")[0], stable)
                if not mesh or not eal.save_loaded_asset(mesh, False):
                    erreur("Copie impossible : " + stable)
                    continue
            chemin = stable or mesh.get_path_name().split(".")[0]
            if groupe.get(ident) != chemin:
                groupe[ident] = chemin
                change += 1
        total += 1
    if change:
        tmp = registre.with_suffix(".json.tmp")
        tmp.write_text(json.dumps(reg, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
        tmp.replace(registre)
    note("%d/%d modèles de ramassage" % (total, len(fichiers)))
    return total


def verifier_rendu(c, data, objets, note, erreur, alerte):
    """Contrôles sur ce qu'Unreal a réellement créé, avant d'annoncer le succès."""
    eal = unreal.EditorAssetLibrary
    reg = lire(data / "assets_ue.json")
    actifs = 0
    for ident in sorted(set(objets) | {"ph/ammo_box"}):
        chemin = reg.get(ident.split("/")[0], {}).get(ident, "")
        mesh = eal.load_asset(chemin) if chemin and eal.does_asset_exist(chemin) else None
        if not isinstance(mesh, unreal.StaticMesh):
            erreur("Objet inutilisable : " + ident)
            continue
        actifs += 1
    note("Armes et butin avec boîte de munitions : %d/%d" % (actifs, len(objets) + 1))

    gris = sas = 0
    for acteur in c.eas.get_all_level_actors():
        tags = {str(t) for t in acteur.tags}
        if "zmb_gris" in tags and str(acteur.get_folder_path()).startswith("ZMB/Gris"):
            gris += 1
        if "zmb_sas_accueil_v1" in tags:
            sas += 1
    note("Décors accueil : %d, éléments de maquette restants : %d" % (sas, gris))
    if sas != 1 or gris:
        erreur("Contrôler la maquette et les doublons dans Carte/Sas et ZMB/Gris.")

    materiaux = lire(data / "materiaux.json")
    controles = valides = 0
    for cle, spec in materiaux.items():
        if not spec.get("tex"):
            continue
        path = "/Game/ZMB/Materiaux/Instances/Carte/MI_" + c.nom_propre(cle)
        if not eal.does_asset_exist(path):
            if cle in ("coque_f_sas", "complexe_door", "coque_f_gal") or cle.startswith("sas01_"):
                erreur("Matériau du départ absent : " + cle)
            continue
        controles += 1
        mi = eal.load_asset(path)
        problemes = []
        for canal in ("BC", "N", "ORM"):
            tx = c.mel.get_material_instance_texture_parameter_value(mi, canal)
            if not tx or tx.get_name() in ("WhiteSquareTexture", "DefaultNormal"):
                problemes.append(canal)
        if problemes:
            alerte("Textures à vérifier pour " + cle + " : " + ", ".join(problemes))
        else:
            valides += 1
    note("Matériaux de bibliothèque avec couleur, normale et ORM : %d/%d importés" % (valides, controles))


TEMOINS = ("/Game/ZMB/Cartes/L_LaBreche", "/Game/ZMB/Armes/Vue_xd/Vue_xd/StaticMeshes/Vue_xd")


def confirmer_complet(eal):
    """Sur un projet déjà complet, l'import intégral efface et repose toute la carte. Sur 8 Go de mémoire, il a déjà
    planté en route en laissant une carte à 89 éléments : demander avant."""
    if not all(eal.does_asset_exist(p) for p in TEMOINS):
        return True
    texte = ("La carte et les modèles sont déjà importés sur ce PC.\n\nL'import intégral refait tout. Avec 8 Go de "
             "mémoire, il peut planter et laisser une carte incomplète.\n\nPour ajouter seulement les nouveautés, "
             "réponds Non et lance zmb_import_accueil.py.\n\nRefaire tout l'import quand même ?")
    rep = unreal.EditorDialog.show_message("ZMBLAND", texte, unreal.AppMsgType.YES_NO, unreal.AppReturnType.NO)
    return rep == unreal.AppReturnType.YES


def main():
    root = Path(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()))
    data = root / "Content/Data"
    saved = root / "Saved"
    saved.mkdir(exist_ok=True)
    rapport = saved / "ZMB_IMPORT.txt"
    rapport.write_text(str(datetime.now()) + "\n", encoding="utf-8")
    erreurs, alertes = [], []
    log = saved / "Logs/ZMBLAND.log"
    debut = log.stat().st_size if log.exists() else 0
    eal = unreal.EditorAssetLibrary

    def note(s):
        with rapport.open("a", encoding="utf-8") as f:
            f.write(s + "\n")
        unreal.log("ZMB | " + s)

    def erreur(s):
        erreurs.append(s)
        note("ERREUR " + s)

    def alerte(s):
        alertes.append(s)
        note("ATTENTION " + s)

    def module(nom):
        nom = "zmb_" + nom
        return importlib.reload(sys.modules[nom]) if nom in sys.modules else importlib.import_module(nom)

    def etape(nom, mod, action, facultatif=False):
        note(nom)
        try:
            return action()
        except InterruptedError:
            raise
        except Exception as exc:
            (alerte if facultatif else erreur)(nom + " : " + str(exc))
            note(traceback.format_exc())
        finally:
            for msg in getattr(mod, "journal", []):
                if msg.startswith("ATTENTION"):
                    alerte(nom + " " + msg)

    dossier = str(root / "Content/Python")
    sys.path.insert(0, dossier)
    try:
        if unreal.EditorLevelLibrary.get_pie_worlds(False):
            raise RuntimeError("Arrête la partie avant de lancer l'import.")
        if unreal.EditorLoadingAndSavingUtils.get_dirty_map_packages():
            raise RuntimeError("Enregistre d'abord les niveaux modifiés, puis relance.")
        if not confirmer_complet(eal):
            note("Import intégral refusé : le contenu est déjà présent. Lancer Content/Python/zmb_import_accueil.py.")
            return
        note("Diagnostic chapitre 1 — sas PBR et armes — " + str(root))
        for nom in ("ZEditorOutils", "ZInstances"):
            if not hasattr(unreal, nom):
                unreal.load_class(None, "/Script/ZMBLAND." + nom)
            if not hasattr(unreal, nom):
                raise RuntimeError("Module v2 : classe unreal." + nom + " absente dans " + str(root))
        c, z, p, v, setup = map(module, ("import_carte", "import_zombies", "import_polyhaven", "textures_v4", "setup_projet"))
        note("Fonctions éditeur : " + str([k for k in dir(unreal.ZEditorOutils) if "compil" in k.lower()]))
        c.attendre_zmb(False)
        note("Pause de compilation C++ vérifiée")
        lots = [(module("import_" + n), attr, prefix, extensions) for n, attr, prefix, extensions in (
            ("documents", "DOCS", "T_Doc_", (".png", ".jpg", ".jpeg")),
            ("icones", "ICONES", "T_Ico_", (".png",)), ("sons", "SONS", "", (".wav",)))]
        note("Contrôle des sources")
        base = Path(c.DOSSIER_CARTE)
        layout = lire(base / "layout_ue.json")
        registre = data / "assets_ue.json"
        lire(registre)
        lire(data / "materiaux.json")
        lire(data / "game.json")
        types = {x["type"] for x in lire(data / "population.json")["zombies"]}
        types.update("blouse brute civil colosse costume employee femme hazmat ouvrier policier soldat".split())
        c.verifier_png(layout)
        c.verifier_carte(layout)
        glb(base / "calibrage.glb")
        groupes = [m for m in layout["multiples"] if m["poses"]]
        for m in groupes:
            glb(base / m["fichier"])
        objets = sources_ramassage(root)
        for source in objets.values():
            glb(source)
        mauvais = []
        for dossier_glb in (base, Path(z.MODELES).parent):
            for f in sorted(dossier_glb.rglob("*.glb")):
                try:
                    glb(f)
                except ValueError as exc:
                    mauvais.append(str(exc))
        if mauvais:
            raise RuntimeError("%d fichier(s) .glb refusé(s), rien n'a été modifié :\n%s"
                               % (len(mauvais), "\n".join(mauvais[:10])))
        note("Contrôle des .glb : aucune texture WebP, aucun bloc abîmé")
        for typ in sorted(types):
            src = Path(z.MODELES) / (typ + ".glb")
            if src.exists():
                glb(src)
            else:
                alerte("Source absente, contrôle du modèle local prévu : " + str(src))
        backup = saved / "ZMB_Backups" / datetime.now().strftime("%Y%m%d_%H%M%S_%f")
        backup.mkdir(parents=True)
        for src in (registre, root / "Content/ZMB/Cartes/L_LaBreche.umap"):
            if src.exists():
                shutil.copy2(src, backup / src.name)
        note("Copies de sécurité : " + str(backup))
        note("Contrôle des matériaux présents dans La Brèche")
        c.journal.clear()
        c.proteger_niveau()
        for msg in c.journal:
            if msg.startswith("ATTENTION"):
                alerte(msg)
        if not eal.does_asset_exist(c.CARTE):
            setup.run()
        etape("Zombies", z, z.main)
        nb = zombies(lire(registre).get("zombies3d", {}), types, erreur, z)
        note("%d/%d modèles de zombies avec squelette" % (nb, len(types)))
        for mod, attr, prefix, extensions in lots:
            etape(attr, mod, mod.main)
            sources = [f for f in Path(getattr(mod, attr)).iterdir() if f.suffix.lower() in extensions]
            if not sources:
                erreur(attr + " : aucune source")
            for f in sources:
                path = mod.DEST + "/" + prefix + f.stem
                if not eal.does_asset_exist(path):
                    erreur("Ressource absente : " + path)
            note("%d sources vérifiées" % len(sources))
        etape("Poly Haven", p, p.main, True)
        c.journal.clear()
        etape("Armes et butin", c, lambda: ramassage(c, registre, objets, erreur, note))
        result = etape("Carte et navigation", c, lambda: c.run(annexes=False))
        if result is None:
            raise RuntimeError("Carte incomplète. Ne sauvegarde pas le niveau modifié, rouvre la version sur disque.")
        morceaux, modeles, instances, oiseaux = result
        note("%d morceaux, %d modèles, %d groupes, %d corbeaux" % result)
        if morceaux != len(layout["morceaux"]) or instances != len(groupes) or modeles != len(layout["modeles"]):
            erreur("Géométrie incomplète, voir Saved/zmb_import_carte.txt")
        if unreal.EditorLevelLibrary.get_editor_world().get_path_name().split(".")[0] != c.CARTE:
            raise RuntimeError("L_LaBreche non ouverte")
        total = 0
        for cle in c.CLES_PNG:
            path = "/Game/ZMB/Materiaux/Instances/Carte/MI_" + cle
            try:
                mi = eal.load_asset(path) if eal.does_asset_exist(path) else c.instance_matiere(cle, {}, layout["matieres"], False)
                total += c.appliquer_png(mi, cle, layout["matieres"][cle])
            except Exception as exc:
                erreur(cle + " : " + str(exc))
        note("%d/13 textures PNG affectées" % total)
        if total != 13:
            erreur("Réparation PNG incomplète")
        if Path(v.CORRESP).exists():
            etape("Textures V4", v, v.appliquer, True)
        else:
            alerte("Pack V4 absent, textures de base conservées")
        if not eal.save_directory("/Game/ZMB", only_if_is_dirty=True, recursive=True):
            erreur("Sauvegarde des ressources impossible")
        verifier_rendu(c, data, objets, note, erreur, alerte)
    except InterruptedError:
        erreur("Annulé. Ne sauvegarde pas une carte partielle. Rouvre le niveau sur disque avant de relancer.")
    except Exception as exc:
        erreur(str(exc))
        note(traceback.format_exc())
    finally:
        sys.path.remove(dossier)
    if log.exists():
        with log.open("rb") as f:
            f.seek(debut)
            for raw in f:
                line = raw.decode("utf8", "replace").strip()
                if "ZMB |" not in line and any(k in line.lower() for k in ("interchange", "import", "texture", "material", "checkout")):
                    if ": Error:" in line or ": Fatal:" in line:
                        erreur(line)
                    elif ": Warning:" in line:
                        alerte(line)
    titre = "Import incomplet" if erreurs else ("Import terminé avec réserves" if alertes else "Import terminé")
    bilan = "%s — %d erreur(s), %d alerte(s)" % (titre, len(erreurs), len(alertes))
    note(bilan)
    suite = erreurs[0][:300] if erreurs else "Teste L_LaBreche avec Jouer."
    unreal.EditorDialog.show_message("ZMBLAND", bilan + "\n" + suite + "\nRapport : " + str(rapport), unreal.AppMsgType.OK)


if __name__ == "__main__":
    main()
