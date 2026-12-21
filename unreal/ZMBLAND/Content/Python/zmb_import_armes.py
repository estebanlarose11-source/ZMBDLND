"""Importer les modèles préparés par Outils/preparer_vues.py, hors rendu."""
from pathlib import Path
import json
import shutil
import unreal as u

root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
registry = root / 'Content/Data/assets_ue.json'
sources = sorted((root / 'Saved/ArmesGLB').glob('*.glb'))
if len(sources) != 25:
    raise RuntimeError('Préparer les 25 modèles avant import')
assets = u.EditorAssetLibrary
paths = {}
for src in sources:
    mode, key = src.stem.split('_', 1)
    dest = '/Game/ZMB/Armes/' + src.stem
    if not assets.does_directory_exist(dest):
        task = u.AssetImportTask()
        task.filename = str(src)
        task.destination_path = dest
        task.automated = True
        task.save = True
        u.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    meshes = []
    for path in assets.list_assets(dest, recursive=True, include_folder=False):
        obj = assets.load_asset(path)
        if isinstance(obj, u.StaticMesh):
            meshes.append(obj)
        if isinstance(obj, u.Texture2D) and obj.get_editor_property('max_texture_size') != 1024:
            obj.set_editor_property('max_texture_size', 1024)
            if not assets.save_loaded_asset(obj):
                raise RuntimeError(path)
    if len(meshes) != 1:
        raise RuntimeError(str(src)+' : '+str(meshes))
    mesh = meshes[0]
    bounds = mesh.get_bounding_box()
    u.log('ZMB_ARME '+src.stem+' '+str(bounds.min)+' '+str(bounds.max))
    paths[('vue' if mode=='Vue' else 'armes',key)] = mesh.get_path_name().split('.')[0]
    u.ZEditorOutils.attendre_compilation(True)
data = json.loads(registry.read_text(encoding='utf-8-sig'))
for (group,key),path in paths.items():
    data.setdefault(group,{})[group+'/'+key] = path
    if ('vue',key) not in paths:
        data.setdefault('vue',{})['vue/'+key] = path
shutil.copy2(registry,root/'Saved/assets_avant_armes.json')
tmp = registry.with_suffix('.armes.tmp')
tmp.write_text(json.dumps(data,ensure_ascii=False,indent='\t')+'\n',encoding='utf-8')
tmp.replace(registry)
u.log('ZMB_ARMES_OK')
