"""Importer les animations en vue subjective produites par preparer_vues.py --gestes."""
from pathlib import Path
import json
import unreal as ue

root = Path(ue.Paths.convert_relative_path_to_full(ue.Paths.project_dir()))
registry = root / 'Content/Data/assets_ue.json'
entries = {}
assets = ue.EditorAssetLibrary
for src in sorted((root / 'Saved/Gestes').glob('Gestes_*.glb'), reverse=True):
    key = src.stem.split('_', 1)[1]
    dst = '/Game/ZMB/Armes/Gestes/' + key
    if not assets.does_directory_exist(dst) or not assets.list_assets(dst, True):
        task = ue.AssetImportTask()
        task.filename = str(src)
        task.destination_path = dst
        task.automated = True
        task.save = True
        ue.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
        ue.ZEditorOutils.attendre_compilation(True)
    objs = [assets.load_asset(p) for p in assets.list_assets(dst, True)]
    mesh, = [o for o in objs if isinstance(o, ue.SkeletalMesh)]
    sk = mesh.get_editor_property('skeleton')
    prefix = 'gestes/' + key
    entries[prefix] = mesh.get_path_name().split('.')[0]
    ue.log('GESTES ' + key + ' ' + str(mesh.get_bounds()) + ' ' +
           str([o.get_name() for o in objs if isinstance(o, ue.AnimSequence)]))
    for clip in ['Recharger', 'Tirer']:
        anim, = [o for o in objs if isinstance(o, ue.AnimSequence)
                 and o.get_name().endswith(clip) and o.get_editor_property('skeleton') == sk]
        if anim.get_play_length() <= 0:
            raise RuntimeError(key + '/' + clip)
        entries[prefix + '/' + clip.lower()] = anim.get_path_name().split('.')[0]
    del objs
    ue.SystemLibrary.collect_garbage()
if not entries:
    raise RuntimeError('Exécuter preparer_vues.py --gestes avant l’import')
data = json.loads(registry.read_bytes())
data['gestes'] = entries
tmp = registry.with_suffix('.gestes.tmp')
tmp.write_text(json.dumps(data, ensure_ascii=False, indent='\t') + '\n', encoding='utf8')
tmp.replace(registry)
ue.log('GESTES_OK')
