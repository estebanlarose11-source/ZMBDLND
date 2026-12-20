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
    with p.open("rb") as f:
        h = f.read(12)
    if len(h) != 12 or h[:8] != b"glTF\x02\0\0\0" or int.from_bytes(h[8:], "little") != p.stat().st_size:
        raise ValueError("GLB incomplet, vérifier Git LFS : " + str(p))


def zombies(reg, types, erreur):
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
        for action in ("idle", "walk", "run", "attack", "death"):
            k = key + "/anim_" + action
            anim = asset(k, unreal.AnimSequence)
            if not anim or anim.get_editor_property("skeleton") != sk:
                erreur(k + " : animation absente ou incompatible")
    return nb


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
        if not all(hasattr(unreal, k) for k in ("ZEditorOutils", "ZInstances")):
            raise RuntimeError("Recompile ZMBLANDEditor puis redémarre Unreal.")
        c, z, p, v, setup = map(module, ("import_carte", "import_zombies", "import_polyhaven", "textures_v4", "setup_projet"))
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
        nb = zombies(lire(registre).get("zombies3d", {}), types, erreur)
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
