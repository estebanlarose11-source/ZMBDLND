"""Importe les icônes du sac et du HUD dans /Game/ZMB/UI/icones.

Lancé par zmb_import_carte.run(), ou seul dans l'éditeur : `import zmb_import_icones; zmb_import_icones.main()`.
Une texture par image de unreal/Import/Icones (traits blancs sur fond transparent, 256 px, CC0) :
trousse.png -> /Game/ZMB/UI/icones/T_Ico_trousse. Le registre (assets_ue.json, groupe « icones ») donne ce chemin à
l'identifiant « icones/trousse », que l'écran du sac charge ; sans la texture, il écrit l'initiale. Le blanc est teinté
par le jeu. Relancer n'importe que les images nouvelles (main(reimporter=True) pour tout refaire).
"""
import os

import unreal

IMPORT = os.path.normpath(os.path.join(unreal.Paths.project_dir(), "..", "Import"))
ICONES = os.path.join(IMPORT, "Icones")
DEST = "/Game/ZMB/UI/icones"

eal = unreal.EditorAssetLibrary
at = unreal.AssetToolsHelpers.get_asset_tools()


def main(reimporter=False):
    if not os.path.isdir(ICONES):
        unreal.log_error("ZMB icônes : %s absent" % ICONES)
        return 0
    taches = []
    for f in sorted(os.listdir(ICONES)):
        base, ext = os.path.splitext(f)
        if ext.lower() != ".png":
            continue                     # les .svg sont les sources, pour les retoucher
        nom = "T_Ico_" + base
        if not reimporter and eal.does_asset_exist("%s/%s" % (DEST, nom)):
            continue
        t = unreal.AssetImportTask()
        t.set_editor_property("filename", os.path.join(ICONES, f))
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
            # des traits fins : pas de compression (les bords bavent en DXT), pas de mips, groupe UI
            tx.set_editor_property("lod_group", unreal.TextureGroup.TEXTUREGROUP_UI)
            tx.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_EDITOR_ICON)
            tx.set_editor_property("mip_gen_settings", unreal.TextureMipGenSettings.TMGS_NO_MIPMAPS)
            tx.set_editor_property("srgb", True)
    eal.save_directory(DEST, only_if_is_dirty=True, recursive=True)
    unreal.log("ZMB icônes : %d images importées cette fois -> %s" % (len(taches), DEST))
    return len(taches)


if __name__ == "__main__":
    main()
