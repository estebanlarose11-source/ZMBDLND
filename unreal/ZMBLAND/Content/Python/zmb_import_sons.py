"""Importe les sons du jeu dans /Game/ZMB/Sons (lot U2).

À lancer dans l'éditeur (Outils > Exécuter un script Python, ou dans la console Python :
`import zmb_import_sons; zmb_import_sons.main()`), après `python3 unreal/Outils/preparer_sons.py`.

Un asset par fichier, au même nom (« step_0 », « step_1 »…) : UZAudioSubsystem regroupe « step_0 », « step_1 »… en
« step » comme sfx.gd. Les boucles (ambiances, musique) listées dans boucles.txt sont réglées en boucle.
Relancer le script ne réimporte que les sons nouveaux (main(reimporter=True) pour tout refaire).
"""
import os

import unreal

IMPORT = os.path.normpath(os.path.join(unreal.Paths.project_dir(), "..", "Import"))
SONS = os.path.join(IMPORT, "Sons")
DEST = "/Game/ZMB/Sons"

eal = unreal.EditorAssetLibrary
at = unreal.AssetToolsHelpers.get_asset_tools()


def main(reimporter=False):
    if not os.path.isdir(SONS):
        unreal.log_error("ZMB sons : %s absent (lancer unreal/Outils/preparer_sons.py)" % SONS)
        return
    boucles = set()
    bf = os.path.join(SONS, "boucles.txt")
    if os.path.exists(bf):
        with open(bf, encoding="utf-8") as f:
            boucles = {l.strip() for l in f if l.strip()}
    taches = []
    for f in sorted(os.listdir(SONS)):
        base, ext = os.path.splitext(f)
        if ext.lower() != ".wav":
            continue
        if not reimporter and eal.does_asset_exist("%s/%s" % (DEST, base)):
            continue
        t = unreal.AssetImportTask()
        t.set_editor_property("filename", os.path.join(SONS, f))
        t.set_editor_property("destination_path", DEST)
        t.set_editor_property("destination_name", base)
        t.set_editor_property("automated", True)
        t.set_editor_property("replace_existing", True)
        t.set_editor_property("save", False)
        taches.append(t)
    if taches:
        with unreal.ScopedSlowTask(len(taches), "Import des sons") as tache:
            tache.make_dialog(True)
            # par paquets : la barre avance et on peut annuler
            for i in range(0, len(taches), 20):
                if tache.should_cancel():
                    break
                lot = taches[i:i + 20]
                at.import_asset_tasks(lot)
                tache.enter_progress_frame(len(lot))
    n_boucles = 0
    for base in boucles:
        p = "%s/%s" % (DEST, base)
        if eal.does_asset_exist(p):
            s = eal.load_asset(p)
            if isinstance(s, unreal.SoundWave):
                s.set_editor_property("looping", True)
                n_boucles += 1
    eal.save_directory(DEST, only_if_is_dirty=True, recursive=True)
    total = len([p for p in eal.list_assets(DEST, recursive=False, include_folder=False)])
    msg = "ZMB sons : %d importés cette fois, %d dans %s, %d boucles" % (len(taches), total, DEST, n_boucles)
    unreal.log(msg)
    try:
        with open(os.path.join(unreal.Paths.project_saved_dir(), "zmb_import_sons.txt"), "w", encoding="utf-8") as f:
            f.write(msg + "\n")
    except OSError:
        pass


if __name__ == "__main__":
    main()
