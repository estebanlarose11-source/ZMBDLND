"""UE 5.6 : actualiser uniquement les textures converties, sans reconstruire la carte."""
import os
import unreal
import zmb_import_carte as carte

CLES = (
    "anon_2dbbd227", "anon_301f7d90", "anon_330da288", "anon_35714df1",
    "anon_3ac31e52", "anon_3cb0cfc5", "anon_4202a026", "anon_42892e0b",
    "anon_472a458c", "anon_565f9497", "anon_61278fb4",
)


def run():
    data = carte.lire_json(os.path.join(carte.DOSSIER_CARTE, "layout_ue.json"))["matieres"]
    carte._tex_cache.clear()
    erreurs = []
    total = 0
    for cle in CLES:
        chemin = "/Game/ZMB/Materiaux/Instances/Carte/MI_" + cle
        if not carte.eal.does_asset_exist(chemin):
            erreurs.append(chemin + " absent (terminer zmb_import_carte.py)")
            continue
        mi = carte.eal.load_asset(chemin)
        for champ, genre, param in (("tex", "bc", "BC"), ("tex_n", "n", "N")):
            source = data[cle].get(champ)
            if not source:
                continue
            rel = carte.res_vers_rel(source)
            if not rel or not rel.endswith(".png"):
                raise RuntimeError("Mettre à jour layout_ue.json : " + source)
            tx = carte.texture(rel, genre, False)
            if not tx or not carte.mel.set_material_instance_texture_parameter_value(mi, param, tx):
                erreurs.append(source)
                continue
            total += 1
        carte.mel.update_material_instance(mi)
        if not carte.eal.save_loaded_asset(mi, only_if_is_dirty=False):
            erreurs.append("Enregistrement impossible : " + chemin)
    message = "%d textures PNG affectées. %d problème(s)." % (total, len(erreurs))
    for erreur in erreurs:
        unreal.log_error(erreur)
    unreal.log("ZMBLAND : " + message)
    unreal.EditorDialog.show_message("ZMBLAND", message + (" Voir le journal de sortie." if erreurs else ""), unreal.AppMsgType.OK)


if __name__ == "__main__":
    run()
