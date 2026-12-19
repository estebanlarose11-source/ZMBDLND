"""Préparation audio ZMBLAND. N'utilise jamais les anciens enregistrements."""
import json,sys,subprocess,shutil,tempfile,argparse,wave
from pathlib import Path
base=Path(__file__).resolve().parent
lignes=json.loads((base/'repliques.json').read_text(encoding='utf8'))
assert len(lignes)==len({x['fichier'] for x in lignes})==71
ap=argparse.ArgumentParser()
ap.add_argument('sortie',type=Path)
src=ap.add_mutually_exclusive_group(required=True)
src.add_argument('--prises',type=Path,help='Répertoire des nouveaux WAV')
src.add_argument('--modeles',type=Path,help='Répertoire des modèles Piper')
a=ap.parse_args()
if not shutil.which('ffmpeg'):sys.exit('FFmpeg est requis.')
if a.sortie.exists() and any(a.sortie.iterdir()):sys.exit('Choisir un nouveau répertoire de sortie vide.')
if a.modeles:
 from piper import PiperVoice
 voix={}
 for nom in ['fr_FR-gilles-low','fr_FR-siwis-medium']:
  p=a.modeles/(nom+'.onnx')
  if not p.is_file() or not Path(str(p)+'.json').is_file():sys.exit('Modèle ou configuration absent pour '+nom)
  voix[nom]=PiperVoice.load(str(p))
else:
 manque=[t['fichier'] for t in lignes if not (a.prises/t['fichier']).with_suffix('.wav').is_file()]
 if manque:sys.exit('Prises WAV manquantes pour '+', '.join(manque))
a.sortie.parent.mkdir(exist_ok=True,parents=True)
with tempfile.TemporaryDirectory(dir=a.sortie.parent) as tmp:
 stage=Path(tmp)/'rendu'
 for t in lignes:
  f=t['fichier'];out=stage/f;out.parent.mkdir(parents=True,exist_ok=True)
  if a.modeles:
   wav=Path(tmp)/'essai.wav'
   nom='fr_FR-siwis-medium' if t['role']=='MOREAU' else 'fr_FR-gilles-low'
   txt=t['texte'].replace('4071','quatre, zéro, sept, un').replace('2,50 m','deux mètres et demi').replace('sujet 01','sujet un').replace('sujet 06','sujet six')
   with wave.open(str(wav),'wb') as stream:voix[nom].synthesize_wav(txt,stream)
  else:wav=(a.prises/f).with_suffix('.wav')
  filtre={'radio':'highpass=f=300,lowpass=f=3450,acompressor=threshold=0.11:ratio=4','dicta':'highpass=f=145,lowpass=f=5500','vivant':'highpass=f=320,lowpass=f=3000,aecho=0.8:0.72:150|305:0.36|0.19'}[f.split('/')[0]]
  if a.modeles:
   vitesse={'ROUSSEL':1.025,'VALCOURT':.952,'SURVIVANT':.916,'FERRAND':1.038,'MARCHAL':.98,'ARMÉE':.97,'MOREAU':1}[t['role']]
   filtre='aresample=24000,asetrate='+str(round(24000*vitesse))+',aresample=24000,'+filtre
  subprocess.run(['ffmpeg','-nostdin','-loglevel','error','-i',str(wav),'-af',filtre+',alimiter=limit=0.91','-ac','1','-ar','48000','-c:a','libvorbis','-q:a','5',str(out)],check=True)
  with out.open('rb') as data:
   if data.read(4)!=b'OggS':raise ValueError(f)
 if a.sortie.exists():a.sortie.rmdir()
 stage.rename(a.sortie)
print('71 OGG produits dans',a.sortie)
