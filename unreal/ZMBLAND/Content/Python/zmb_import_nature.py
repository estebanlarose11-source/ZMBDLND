"""Raccorder les modèles de végétation existants sans réimporter la carte."""
from pathlib import Path
import json
import shutil
import unreal as u
import zmb_import_carte as carte

def run():
    root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
    base = root.parent / 'Import/Sources/nature'
    path = root / 'Content/Data/assets_ue.json'
    data = json.loads(path.read_text(encoding='utf-8-sig'))
    assets = u.EditorAssetLibrary
    for src in sorted(base.glob('*.glb')):
        key = 'nature/' + src.stem
        dest = '/Game/ZMB/Environnement/Vegetation/' + src.stem
        if data['nature'].get(key) and assets.does_asset_exist(data['nature'][key]):
            continue
        if not assets.does_directory_exist(dest):
            task = u.AssetImportTask()
            task.filename = str(src)
            task.destination_path = dest
            task.automated = True
            task.save = True
            u.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
        meshes = []
        for objpath in assets.list_assets(dest, recursive=True, include_folder=False):
            obj = assets.load_asset(objpath)
            if isinstance(obj, u.StaticMesh):
                meshes.append(obj)
            if isinstance(obj, u.Texture2D):
                obj.set_editor_property('max_texture_size',1024)
                if not assets.save_loaded_asset(obj,only_if_is_dirty=False):
                    raise RuntimeError(objpath)
        if len(meshes)!=1 or not meshes[0].get_material(0):
            raise RuntimeError(key+' : vérifier les maillages importés')
        mesh = meshes[0]
        for slot in mesh.get_editor_property('static_materials'):
            carte.reparer_materiau(slot.get_editor_property('material_interface'))
        carte.regler_nanite(mesh,False)
        data['nature'][key] = mesh.get_path_name().split('.')[0]
        u.log('ZMB_NATURE '+key+' '+str(mesh.get_bounding_box().max))
        u.ZEditorOutils.attendre_compilation(True)
    for k in ('arbalete','baton','chalumeau','masse','riveteuse'):
        if not data['bricole'].get('bricole/'+k) and data['armes'].get('armes/'+k):
            data['bricole']['bricole/'+k] = data['armes']['armes/'+k]
    save = root/'Saved/assets_avant_vegetation.json'
    if not save.exists():
        shutil.copy2(path,save)
    temp = path.with_suffix('.vegetation.tmp')
    temp.write_text(json.dumps(data,ensure_ascii=False,indent='\t')+'\n',encoding='utf8')
    temp.replace(path)
    u.log('ZMB_NATURE_OK')

if __name__=='__main__':
    run()
