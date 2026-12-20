"""Après mise à jour de la branche ue5, réparer les textures sans reconstruire le niveau."""
import os
import unreal
import zmb_import_carte as carte


def erreurs_session():
    """Extraits locaux du journal, qui peuvent précéder la réparation."""
    path = os.path.join(unreal.Paths.project_saved_dir(), "Logs", "ZMBLAND.log")
    lignes = []
    try:
        with open(path, "rb") as f:
            f.seek(max(0, os.fstat(f.fileno()).st_size - 4000000))
            for raw in f:
                ligne = raw.decode("utf-8", errors="replace").strip()
                texte = ligne.casefold()
                if any(x in texte for x in ("interchange", "import", "logpython", ".webp")) and (
                        any(x in texte for x in ("error:", "warning:", "failed", "échec", "traceback", ".webp"))):
                    lignes.append(ligne[:500])
    except OSError as exc:
        return [str(exc)]
    return lignes[-60:]


def run():
    rapport = []
    erreurs = []
    total = 0
    try:
        layout = carte.lire_json(os.path.join(carte.DOSSIER_CARTE, "layout_ue.json"))
        carte.verifier_png(layout)
        data = layout["matieres"]
        carte._tex_cache.clear()
        carte._mi_cache.clear()
        for cle in carte.CLES_PNG:
            try:
                chemin = "/Game/ZMB/Materiaux/Instances/Carte/MI_" + cle
                if not carte.eal.does_asset_exist(chemin):
                    if not carte.eal.does_asset_exist(carte.MAITRE):
                        raise RuntimeError("Matériau maître absent : terminer zmb_import_carte.py")
                    mi = carte.instance_matiere(cle, {}, data, False)
                else:
                    mi = carte.eal.load_asset(chemin)
                total += carte.appliquer_png(mi, cle, data[cle])
                rapport.append("OK " + cle + " " + str(data[cle].get("tex")))
            except Exception as exc:
                erreurs.append(cle + " : " + str(exc))
    except Exception as exc:
        erreurs.append(str(exc))
    message = "%d/13 textures PNG affectées. %d problème(s)." % (total, len(erreurs))
    for erreur in erreurs:
        unreal.log_error(erreur)
    unreal.log("ZMBLAND : " + message)
    with open(os.path.join(unreal.Paths.project_saved_dir(), "zmb_reparation.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join([message] + erreurs + rapport) + "\n")
        f.write("\nHistorique de la session (peut inclure des alertes antérieures) :\n")
        f.write("\n".join(erreurs_session()) + "\n")
    unreal.EditorDialog.show_message("ZMBLAND", message + " Rapport : Saved/zmb_reparation.txt", unreal.AppMsgType.OK)


if __name__ == "__main__":
    run()
