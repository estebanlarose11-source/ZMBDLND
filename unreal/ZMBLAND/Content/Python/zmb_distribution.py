"""Importer les personnages du chapitre sans rouvrir ni remplacer le niveau."""
import json
from pathlib import Path
import unreal as ue
from zmb_echelle import normaliser

root = Path(ue.Paths.convert_relative_path_to_full(ue.Paths.project_dir()))
registry = root / 'Content/Data/assets_ue.json'
cast = {
    'camille': ('Portraits', 'SK_Camille_Moreau'),
    'marc': ('Portraits', 'SK_Marc_Delacroix'),
    'roussel': ('Portraits', 'SK_Roussel'),
    'valcourt': ('Portraits', 'SK_Henri_Valcourt'),
    'soins': ('Equipe', 'SK_Camille_Moreau'),
    'veille': ('Equipe', 'SK_Vance_Eclaireur')
}
entries = {}
assets = ue.EditorAssetLibrary
for key, (folder, model) in cast.items():
    src = root.parent.parent / folder / (model + '.glb')
    dst = '/Game/ZMB/Personnages/PNJ/' + key
    if not assets.does_directory_exist(dst) or not assets.list_assets(dst, True):
        cible = root / 'Saved/Distribution' / key / src.name
        normaliser(src, cible)
        task = ue.AssetImportTask()
        task.filename = str(cible)
        task.destination_path = dst
        task.automated = True
        task.save = True
        ue.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
        ue.ZEditorOutils.attendre_compilation(True)
    objs = [assets.load_asset(p) for p in assets.list_assets(dst, True)]
    mesh, = [o for o in objs if isinstance(o, ue.SkeletalMesh)]
    sk = mesh.get_editor_property('skeleton')
    if mesh.get_bounds().box_extent.z < 65:
        raise RuntimeError('Personnage incomplet : ' + key)
    prefix = 'pnj/' + key
    entries[prefix] = mesh.get_path_name().split('.')[0]
    ue.log('DISTRIBUTION ' + key + ' ' + str(mesh.get_bounds()) + ' ' +
           str([o.get_name() for o in objs if isinstance(o, ue.AnimSequence)]))
    for clip in ['Repos', 'Marche', 'Parler']:
        anim, = [o for o in objs if isinstance(o, ue.AnimSequence)
                 and o.get_name().endswith('A_' + clip) and o.get_editor_property('skeleton') == sk]
        entries[prefix + '/' + clip.lower()] = anim.get_path_name().split('.')[0]
    del objs
    ue.SystemLibrary.collect_garbage()
data = json.loads(registry.read_bytes())
data['pnj'] = entries
tmp = registry.with_suffix('.pnj.tmp')
tmp.write_text(json.dumps(data, ensure_ascii=False, indent='\t') + '\n', encoding='utf8')
tmp.replace(registry)
ue.log('DISTRIBUTION_OK')
