"""Lancer après l'import de L_LaBreche, dans l'éditeur."""
from pathlib import Path
import unreal
import zmb_import_carte as carte

def poser():
    monde = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
    if not monde or monde.get_path_name().split('.')[0] != carte.CARTE:
        raise RuntimeError("Ouvrir L_LaBreche avant de poser le sas.")
    tag = unreal.Name("zmb_sas_accueil_v1")
    if any(tag in a.tags for a in carte.eas.get_all_level_actors()):
        unreal.log("Le complément du sas est déjà présent.")
        return
    fichier = Path(__file__).resolve().with_name("SM_Sas_Accueil.glb")
    if not fichier.is_file():
        raise FileNotFoundError(str(fichier))
    carte.calibrer(False)
    mesh = carte.importer(str(fichier), carte.DEST + "/Sas/AccueilV1", False, unreal.StaticMesh)
    if not mesh:
        raise RuntimeError("Échec de l'import du complément du sas.")
    with unreal.ScopedEditorTransaction("Ajouter le décor du sas"):
        acteur = carte.poser_maillage(mesh, carte.IDENTITE, "Sas_Accueil_V1", "Carte/Sas")
        acteur.set_actor_enable_collision(False)
        acteur.static_mesh_component.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
        acteur.tags = [tag]
    unreal.log("Sas ajouté sans collision. Vérifier la scène avant sauvegarde.")

if __name__ == "__main__":
    poser()
