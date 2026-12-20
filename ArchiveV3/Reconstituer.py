from pathlib import Path
import hashlib, zipfile, shutil
folder=Path(__file__).resolve().parent
dest=folder/'ZMBLAND_GRAPHICS_COMPLETE(1).zip'
expected='4c662923eff81cb89633c184432f6f7157d0c818c7446a126b74f7b3fd1a1f16'
if dest.exists():raise SystemExit('Le ZIP existe déjà. Aucun écrasement.')
tmp=dest.with_suffix('.zip.en_cours')
h=hashlib.sha256()
with tmp.open('xb') as f:
    for i in range(48):
        part=folder/('ZMBLAND_GRAPHICS_COMPLETE.zip.part%03d'%i)
        with part.open('rb') as src:
            for bloc in iter(lambda:src.read(1024*1024),b''):
                f.write(bloc); h.update(bloc)
if h.hexdigest()!=expected:raise SystemExit('Empreinte invalide, vérifier les parties.')
with zipfile.ZipFile(tmp) as z:
    if z.testzip() is not None or len(z.infolist())!=432:raise SystemExit('Archive incorrecte.')
tmp.rename(dest)
print('ZIP vérifié',dest)
