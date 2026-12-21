"""Importer les poses au sol après preparer_vues.py --corps."""
from pathlib import Path
import json
import unreal as ue
import zmb_verifier_materiaux

root = Path(ue.Paths.convert_relative_path_to_full(ue.Paths.project_dir()))
registry = root / 'Content/Data/assets_ue.json'
entries = {}
assets = ue.EditorAssetLibrary
for src in sorted((root / 'Saved/CorpsGLB').glob('Corps_*.glb')):
    key = src.stem.split('_', 1)[1]
    dst = '/Game/ZMB/Personnages/Repos/' + key
    if not assets.does_directory_exist(dst) or not assets.list_assets(dst, True):
        task = ue.AssetImportTask()
        task.filename = str(src)
        task.destination_path = dst
        task.automated = True
        task.save = True
        ue.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
        ue.ZEditorOutils.attendre_compilation(True)
    objs = [assets.load_asset(p) for p in assets.list_assets(dst, True)]
    mesh, = [o for o in objs if isinstance(o, ue.StaticMesh)]
    # Ces maillages légers emploient un matériau glTF sans variante Nanite.
    settings = mesh.get_editor_property('nanite_settings')
    if settings.get_editor_property('enabled'):
        settings.set_editor_property('enabled', False)
        mesh.set_editor_property('nanite_settings', settings)
        ue.ZEditorOutils.attendre_compilation(True)
        if not assets.save_loaded_asset(mesh, False):
            raise RuntimeError(key)
    entries['corps/' + key] = mesh.get_path_name().split('.')[0]
    ue.log('CORPS ' + key + ' ' + str(mesh.get_bounds()))
    del objs
    ue.SystemLibrary.collect_garbage()
if len(entries) != 4:
    raise RuntimeError('Quatre poses attendues')
data = json.loads(registry.read_bytes())
data['corps'] = entries
tmp = registry.with_suffix('.corps.tmp')
tmp.write_text(json.dumps(data, ensure_ascii=False, indent='\t') + '\n', encoding='utf8')
tmp.replace(registry)
ue.log('CORPS_OK')
