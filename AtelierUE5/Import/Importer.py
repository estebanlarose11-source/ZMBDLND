"""UE 5.6, Python Editor Script Plugin. Simulation si exécuté hors de l'éditeur."""
from pathlib import Path
import csv,re
try:
 import unreal as u
except ImportError:
 u=None
A=Path(__file__).resolve().parents[1]
ROOT=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir())).resolve().parents[1] if u else A.parent
LANCER=False
# Inscrire ici les identifiants examinés visuellement et juridiquement avant import.
VALIDES=set()
tools=u.AssetToolsHelpers.get_asset_tools() if u else None
def traiter(r):
 base,relative,key,cible,lic,auteur,etat=r
 if etat not in ('prêt','revue') or lic not in ('CC0','CC BY 4.0'):return etat
 if etat=='revue' and key not in VALIDES:return 'attente de revue'
 if relative.endswith('nor_gl.jpg'):return 'variante OpenGL ignorée'
 root=A if base=='atelier' else ROOT
 src=(root/relative).resolve()
 if root not in src.parents or not src.is_file():return 'source absente'
 dossier='/Game/ZMB_Atelier/'+re.sub('[^A-Za-z0-9_]','_',key)
 if not u or not LANCER:return 'simulation '+dossier
 lib=u.EditorAssetLibrary
 if lib.does_directory_exist(dossier):return 'dossier déjà présent'
 t=u.AssetImportTask()
 for k,v in dict(filename=str(src),destination_path=dossier,automated=True,replace_existing=False,save=False).items():t.set_editor_property(k,v)
 tools.import_asset_tasks([t])
 assets=list(t.get_objects())
 if not assets:return 'aucun objet retourné'
 notes=[]
 for ob in assets:
  if not ob.get_path_name().startswith(dossier+'/'):continue
  if isinstance(ob,u.Texture2D):
   if src.stem in ('arm','nor_dx'):
    ob.set_editor_property('srgb',False)
    ob.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_MASKS if src.stem=='arm' else u.TextureCompressionSettings.TC_NORMALMAP)
   if relative.startswith('Icones/'):
    ob.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_EDITOR_ICON)
    ob.set_editor_property('lod_group',u.TextureGroup.TEXTUREGROUP_UI)
  if isinstance(ob,u.StaticMesh) and key.startswith(('ph/','ville/','rue/','souterrain/','jardin/','nature/')):
   mats=[s.get_editor_property('material_interface') for s in ob.get_editor_property('static_materials')]
   if mats and all(m and m.get_base_material().get_editor_property('blend_mode') in (u.BlendMode.BLEND_OPAQUE,u.BlendMode.BLEND_MASKED) for m in mats):
    cfg=ob.get_editor_property('nanite_settings')
    cfg.set_editor_property('enabled',True)
    ob.set_editor_property('nanite_settings',cfg)
   else:notes.append('vérifier matériaux avant Nanite')
  if isinstance(ob,u.SkeletalMesh):
   notes.append('physique à contrôler' if ob.get_editor_property('physics_asset') else 'PHYS à créer')
  notes.append(ob.get_class().get_name()+' '+ob.get_path_name())
 if not lib.save_directory(dossier,only_if_is_dirty=False,recursive=True):notes.append('échec sauvegarde')
 return ' | '.join(notes)
dest=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_saved_dir())) if u else A/'Controles'
with (A/'Controles/Sources.csv').open(encoding='utf8') as f,(dest/'Rapport_ZMB.csv').open('w',encoding='utf-8-sig',newline='') as g:
 rows=csv.reader(f,delimiter=';');next(rows)
 w=csv.writer(g,delimiter=';');w.writerow(['source','cible indicative','résultat'])
 for r in rows:
  try:result=traiter(r)
  except Exception as e:result='ERREUR '+str(e)
  w.writerow([r[1],r[3],result]);g.flush()
print(dest/'Rapport_ZMB.csv')
