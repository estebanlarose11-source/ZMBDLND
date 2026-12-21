# Télécharge l'archive glTF d'un modèle Sketchfab (licence CC BY) : python3 telecharger.py <uid> <dossier>
# Clé : variable SKETCHFAB_TOKEN (compte Sketchfab → Password & API), sauf si un proxy l'ajoute déjà.
import json, sys, urllib.request, os, zipfile
uid, out = sys.argv[1], sys.argv[2]
h = {"Authorization": "Token " + os.environ["SKETCHFAB_TOKEN"]} if os.environ.get("SKETCHFAB_TOKEN") else {}
d = json.load(urllib.request.urlopen(urllib.request.Request("https://api.sketchfab.com/v3/models/%s/download" % uid, headers=h)))
g = d.get("gltf") or d.get("source")
os.makedirs(out, exist_ok=True)
z = os.path.join(out, "a.zip")
urllib.request.urlretrieve(g["url"], z)
zipfile.ZipFile(z).extractall(out)
os.remove(z)
print(out, g.get("size"))
