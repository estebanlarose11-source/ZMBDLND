"""UE 5.6. Crée des matériaux V4 et prévisualise sur la sélection sans sauvegarder le niveau."""
from pathlib import Path
import json
import unreal as u
HERE=Path(__file__).resolve().parent
SURFACES=HERE.parents[1]/'textures'
SPEC=json.loads((HERE/'Correspondances.json').read_text(encoding='utf-8'))
BASE='/Game/ZMB/Materiaux/Maitres/M_ZMB_Surface'
DEST='/Game/ZMB/Materiaux/Instances/V4'
TEX='/Game/ZMB/Textures/V4'
lib=u.EditorAssetLibrary
mel=u.MaterialEditingLibrary
tools=u.AssetToolsHelpers.get_asset_tools()
master=lib.load_asset(BASE)
if not master:
    raise RuntimeError('Générer le matériau maître de la carte UE5 avant la prévisualisation.')
def texture(name,tag,file):
    key='T_'+name+'_'+tag
    path=TEX+'/'+key
    if lib.does_asset_exist(path):return lib.load_asset(path)
    task=u.AssetImportTask()
    for k,v in dict(filename=str(file),destination_path=TEX,destination_name=key,automated=True,save=False,replace_existing=False).items():
        task.set_editor_property(k,v)
    tools.import_asset_tasks([task])
    paths=task.get_editor_property('imported_object_paths')
    if not paths:raise RuntimeError('Import impossible '+str(file))
    obj=lib.load_asset(paths[0])
    obj.set_editor_property('srgb',tag=='BC')
    if tag=='N':
        obj.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_NORMALMAP)
        obj.set_editor_property('flip_green_channel',False)
    if tag=='ORM':obj.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_MASKS)
    lib.save_loaded_asset(obj,False)
    return obj
sets={}
for name in sorted({s['surface'] for s in SPEC.values()}):
    paths={k:SURFACES/name/f for k,f in [('BC','Diffuse.jpg'),('N','nor_dx.jpg'),('ORM','arm.jpg')]}
    if not all(p.is_file() for p in paths.values()):
        u.log_warning('Lot absent ou incomplet '+name)
        continue
    sets[name]={k:texture(name,k,p) for k,p in paths.items()}
materials={}
for key,s in SPEC.items():
    if s['surface'] not in sets:continue
    short='MI_V4_'+key
    path=DEST+'/'+short
    if lib.does_asset_exist(path):
        materials[key]=lib.load_asset(path)
        continue
    mi=tools.create_asset(short,DEST,u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew())
    if not mi: raise RuntimeError(path)
    previous='/Game/ZMB/Materiaux/Instances/Carte/MI_'+key
    parent=lib.load_asset(previous) if lib.does_asset_exist(previous) else master
    mel.set_material_instance_parent(mi,parent)
    for param,tex in sets[s['surface']].items():
        mel.set_material_instance_texture_parameter_value(mi,param,tex)
    for param,value in [('Rugosite',s['rough']),('Metal',s['metal'])]:
        mel.set_material_instance_scalar_parameter_value(mi,param,value)
    mel.set_material_instance_vector_parameter_value(mi,'Teinte',u.LinearColor(*s['tint'],1.0))
    mel.update_material_instance(mi)
    lib.save_loaded_asset(mi,False)
    materials[key]=mi
actors=u.get_editor_subsystem(u.EditorActorSubsystem).get_selected_level_actors()
count=0
ignored=set()
with u.ScopedEditorTransaction('ZMBLAND V4 - prévisualiser matières sur la sélection'):
    for a in actors:
        for c in a.get_components_by_class(u.StaticMeshComponent):
            for i,slot in enumerate(c.get_material_slot_names()):
                n=str(slot)
                key=n.split('ZM_',1)[-1] if 'ZM_' in n else ''
                if key not in materials:
                    ignored.add(n)
                    continue
                c.modify()
                c.set_material(i,materials[key])
                count+=1
u.log('ZMBLAND V4 | instances disponibles %d | emplacements changés %d'%(len(materials),count))
u.log_warning('Hors correspondance ou absents '+str(sorted(ignored)))

