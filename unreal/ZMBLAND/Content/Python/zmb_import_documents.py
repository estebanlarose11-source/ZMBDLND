"""Importe les images des documents du jeu dans /Game/ZMB/Documents (lot U7).

Lancé par zmb_import_carte.run(), ou seul dans l'éditeur : `import zmb_import_documents; zmb_import_documents.main()`.
Une texture par image de unreal/Import/Documents : d07.png -> T_Doc_d07 (la feuille posée dans le décor),
d07_photo.png -> T_Doc_d07_photo (la photo en grand à l'écran de lecture). AZDocument et UZDocWidget les chargent par
leur nom. Relancer ne réimporte que les images nouvelles (main(reimporter=True) pour tout refaire).
"""
import os

import unreal

IMPORT = os.path.normpath(os.path.join(unreal.Paths.project_dir(), "..", "Import"))
DOCS = os.path.join(IMPORT, "Documents")
DEST = "/Game/ZMB/Documents"

eal = unreal.EditorAssetLibrary
at = unreal.AssetToolsHelpers.get_asset_tools()


def main(reimporter=False):
    if not os.path.isdir(DOCS):
        unreal.log_error("ZMB documents : %s absent" % DOCS)
        return 0
    taches = []
    for f in sorted(os.listdir(DOCS)):
        base, ext = os.path.splitext(f)
        if ext.lower() not in (".png", ".jpg", ".jpeg"):
            continue
        nom = "T_Doc_" + base
        if not reimporter and base not in ("d01", "d02") and eal.does_asset_exist("%s/%s" % (DEST, nom)):
            continue
        t = unreal.AssetImportTask()
        t.set_editor_property("filename", os.path.join(DOCS, f))
        t.set_editor_property("destination_path", DEST)
        t.set_editor_property("destination_name", nom)
        t.set_editor_property("automated", True)
        t.set_editor_property("replace_existing", True)
        t.set_editor_property("save", False)
        taches.append(t)
    if taches:
        at.import_asset_tasks(taches)
    for p in eal.list_assets(DEST, recursive=False, include_folder=False):
        tx = eal.load_asset(p)
        if isinstance(tx, unreal.Texture2D):
            # du texte : net de près, sans compression qui bave, couleur (sRGB)
            # (seulement si le réglage change : sinon chaque passage recompresse et réenregistre toutes les images)
            for cle, valeur in (("lod_group", unreal.TextureGroup.TEXTUREGROUP_UI),
                                ("compression_settings", unreal.TextureCompressionSettings.TC_DEFAULT), ("srgb", True)):
                if tx.get_editor_property(cle) != valeur:
                    tx.set_editor_property(cle, valeur)
    eal.save_directory(DEST, only_if_is_dirty=True, recursive=True)
    unreal.log("ZMB documents : %d images importées cette fois -> %s" % (len(taches), DEST))
    return len(taches)


if __name__ == "__main__":
    main()
