"""Refait le volume de navigation des zombies autour de la carte ouverte (lot U4).

À lancer après zmb_setup_projet.py (maquette grise) ou zmb_import_carte.py s'il n'a pas pu le faire
(le projet n'était pas encore recompilé). Ensuite, touche P dans la vue : le sol où les zombies peuvent marcher
s'affiche en vert.
"""
import unreal


def run():
    monde = unreal.EditorLevelLibrary.get_editor_world()
    taille = unreal.ZEditorOutils.creer_navigation(monde, 300.0)
    if taille.x <= 0.0:
        unreal.log_error("ZMB navigation : aucun décor marqué zmb_carte ou zmb_gris dans la carte")
        return
    unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
    unreal.log("ZMB navigation : volume de %.0f x %.0f x %.0f m" % (taille.x / 100.0, taille.y / 100.0, taille.z / 100.0))


if __name__ == "__main__":
    run()
