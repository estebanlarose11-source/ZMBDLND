# -*- coding: utf-8 -*-
"""Import léger du début du chapitre 1 (sas d'accueil), pour un projet DÉJÀ importé, même avec 8 Go de mémoire.

Dans l'éditeur, hors partie : Outils > Exécuter un script Python... > Content/Python/zmb_import_accueil.py

Ajoute seulement ce qui manque, un fichier à la fois, sans effacer ni reposer la carte :
  - les sons nouveaux (badge accepté ou refusé, porte coulissante, ventilation, gouttes, coups dans la conduite) ;
  - les documents d01 et d02 corrigés ;
  - la trousse de soin et les piles ramassées au sol ;
  - le décor du sas, ses 9 matières et ses 3 petites lumières.
Relancer est sans danger : ce qui est déjà là est laissé tel quel. Carte copiée dans Saved/ZMB_Backups avant d'y toucher.
Compte rendu : Saved/ZMB_ACCUEIL.txt
"""
from datetime import datetime
import importlib
import os
from pathlib import Path
import shutil
import sys
import traceback

import unreal

ICI = os.path.join(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()), "Content", "Python")


def charger(nom):
    """Version à jour du module, même si l'éditeur l'avait déjà chargé avant le « git pull »."""
    return importlib.reload(sys.modules[nom]) if nom in sys.modules else importlib.import_module(nom)


def sas(c, data, sauvegardes, note):
    """Décor du sas et lumières, ajoutés à la carte existante. Vrai si la carte a changé."""
    if not c.eal.does_asset_exist(c.CARTE):
        raise RuntimeError("Carte absente : " + c.CARTE + ". Ce script complète un projet déjà importé.")
    monde = unreal.EditorLevelLibrary.get_editor_world()
    niveaux = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if (not monde or monde.get_path_name().split(".")[0] != c.CARTE) and not niveaux.load_level(c.CARTE):
        raise RuntimeError("Ouverture impossible : " + c.CARTE)
    layout = c.lire_json(os.path.join(c.DOSSIER_CARTE, "layout_ue.json"))
    acteurs = list(c.eas.get_all_level_actors())
    avant = len(acteurs)
    attendu = len(layout["morceaux"]) + len(layout["poses"])
    note("Carte ouverte : %d éléments" % avant)
    if avant < attendu // 2:
        # le cas du plantage par manque de mémoire : 89 éléments au lieu de plus de 1 200
        raise RuntimeError("Carte incomplète (%d éléments, %d attendus environ) : non modifiée. Remettre une copie "
                           "complète depuis Saved/ZMB_Backups." % (avant, attendu))
    noms = {a.get_actor_label() for a in acteurs}
    pose = any(c.ETIQUETTE_SAS in c.etiquettes(a) for a in acteurs)
    manque = [n[0] for n in c.LUMIERES_SAS if "Lumiere_" + n[0] not in noms]
    if pose and not manque:
        note("Sas : décor et lumières déjà en place")
        return False
    fichier = Path(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_content_dir())) / (
        c.CARTE.replace("/Game/", "") + ".umap")
    sauvegardes.mkdir(parents=True, exist_ok=True)
    shutil.copy2(fichier, sauvegardes / fichier.name)
    note("Copie de la carte : " + str(sauvegardes))
    if not pose:
        c.calibrer(False)
        c.maitre()
        maille = c.preparer_sas(c.lire_json(str(data / "materiaux.json")), layout.get("matieres", {}))
        c.attendre_zmb(True)
        c.poser_sas(maille)
    c.lumieres_sas(noms)
    apres = len(c.eas.get_all_level_actors())
    if apres < avant:
        raise RuntimeError("La carte a perdu des éléments (%d puis %d) : non enregistrée." % (avant, apres))
    if not niveaux.save_current_level():
        raise RuntimeError("Enregistrement de la carte impossible")
    note("Sas : %d éléments ajoutés, carte enregistrée" % (apres - avant))
    return True


def main():
    root = Path(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()))
    data = root / "Content/Data"
    saved = root / "Saved"
    saved.mkdir(exist_ok=True)
    rapport = saved / "ZMB_ACCUEIL.txt"
    rapport.write_text(str(datetime.now()) + "\n", encoding="utf-8")
    erreurs, alertes = [], []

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

    def etape(nom, action):
        """Une étape ratée n'empêche pas les suivantes : chacune se suffit à elle-même."""
        note(nom)
        try:
            action()
            c.attendre_zmb(True)
        except Exception as exc:   # noqa: BLE001
            erreur(nom + " : " + str(exc))
            note(traceback.format_exc())

    ajoute = ICI not in sys.path
    if ajoute:
        sys.path.insert(0, ICI)
    try:
        if unreal.EditorLevelLibrary.get_pie_worlds(False):
            raise RuntimeError("Arrête la partie avant de lancer l'import.")
        if unreal.EditorLoadingAndSavingUtils.get_dirty_map_packages():
            raise RuntimeError("Enregistre d'abord les niveaux modifiés, puis relance.")
        c, sons, docs, tout = map(charger, ("zmb_import_carte", "zmb_import_sons", "zmb_import_documents",
                                            "ZMB_TOUT_IMPORTER"))
        c.PAUSE_TOUS = 1        # finir les compilations et libérer la mémoire après chaque fichier
        objets = {k: v for k, v in tout.sources_ramassage(root).items() if k in tout.FIXES}
        for source in list(objets.values()) + [Path(c.DOSSIER_CARTE) / "SM_Sas_Accueil_PBR.glb"]:
            tout.glb(source)
        c.attendre_zmb(True)
        etape("Sons", sons.main)
        etape("Documents", docs.main)
        etape("Trousse et piles", lambda: tout.ramassage(c, data / "assets_ue.json", objets, erreur, note))
        etape("Sas", lambda: sas(c, data, saved / "ZMB_Backups" / datetime.now().strftime("accueil_%Y%m%d_%H%M%S"),
                                 note))
        for nom in ("S_Badge_Accorde", "S_Badge_Refuse", "S_Porte_Coulissante", "S_Ventilation", "S_Conduite",
                    "S_Goutte_01", "S_Goutte_02", "S_Goutte_03"):
            if not c.eal.does_asset_exist(sons.DEST + "/" + nom):
                erreur("Son absent : " + nom)
        for msg in c.journal:
            if msg.startswith("ATTENTION"):
                alerte(msg[10:])
    except Exception as exc:   # noqa: BLE001
        erreur(str(exc))
        note(traceback.format_exc())
    finally:
        if ajoute:
            sys.path.remove(ICI)
    bilan = "%s : %d erreur(s), %d alerte(s)" % ("Import léger incomplet" if erreurs else "Import léger terminé",
                                                len(erreurs), len(alertes))
    note(bilan)
    suite = erreurs[0][:300] if erreurs else "Tu peux jouer, ou fermer Unreal et lancer CREER-EXE.bat."
    unreal.EditorDialog.show_message("ZMBLAND", bilan + "\n" + suite + "\nRapport : " + str(rapport),
                                     unreal.AppMsgType.OK)
    return not erreurs


if __name__ == "__main__":
    main()
