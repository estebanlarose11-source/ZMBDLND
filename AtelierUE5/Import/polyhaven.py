"""Récupération des sources CC0 identifiées dans ASSETS-LISTE. Python 3, curl."""
from pathlib import Path
import concurrent.futures as cf,hashlib,subprocess as sp,json
names="caged_hanging_light concrete_road_barrier_02 exterior_aircon_unit garden_hose_wall_mounted_01 grass_medium_01 grass_medium_02 hanging_industrial_lamp industrial_wall_lamp korean_fire_extinguisher_01 ladder_sectioned_01 metal_jerrycan_green metal_toolbox modular_airduct_rectangular_01 modular_chainlink_fence modular_electric_cables modular_electricity_poles modular_industrial_pipes_01 modular_metal_gutter modular_pipes modular_street_seating mounted_fluorescent_lights pipe_wrench plastic_crate_03 portable_searchlight projector_screen retro_multimeter rollershutter_window_01 shrub_01 shrub_02 shrub_03 shrub_04 standing_chalkboard_01 stick_grenade street_lamp_02 vintage_flashlight wooden_crate_02".split()
skies=['debris_basement_corridor','kloppenheim_07_puresky']
out=Path(__file__).resolve().parents[1]/'PolyHaven'
def fetch(url):
 assert url.startswith(('https://api.polyhaven.com/','https://dl.polyhaven.org/'))
 return sp.check_output(['curl','-fsSL','--max-time','120','--retry','2',url])
def asset(k):
 try:
  d=json.loads(fetch('https://api.polyhaven.com/files/'+k))
  sky=k in skies
  r=d['hdri']['2k']['hdr'] if sky else d['gltf']['2k']['gltf']
  folder=out/k;files={r['url'].split('/')[-1]:r,**r.get('include',{})}
  for name,meta in files.items():
   p=folder/name
   assert folder in p.resolve().parents
   p.parent.mkdir(parents=True,exist_ok=True)
   body=p.read_bytes() if p.exists() else fetch(meta['url'])
   assert len(body)==meta['size'] and hashlib.md5(body).hexdigest()==meta['md5'],name
   if not p.exists():p.write_bytes(body)
  if not sky:
   gl=json.loads((folder/next(iter(files))).read_text())
   assert len(gl['meshes'])>0
   assert all((folder/x['uri']).is_file() for x in gl.get('buffers',[])+gl.get('images',[]) if 'uri' in x)
  else:assert body.startswith(b'#?')
  (folder/'CC0.txt').write_text('Poly Haven · CC0 1.0\nhttps://polyhaven.com/a/'+k+'\nhttps://polyhaven.com/license\n',encoding='utf8')
  print('OK',k,len(files),flush=True)
 except Exception as e:print('ECHEC',k,str(e),flush=True)
if __name__=='__main__':
 with cf.ThreadPoolExecutor(6) as pool:list(pool.map(asset,skies+names))
