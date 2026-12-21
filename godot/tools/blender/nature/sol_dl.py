#!/usr/bin/env python3
"""Télécharge les modèles Poly Haven (CC0) de ce qui pousse au sol, pour tools/blender/nature/sol.py :
glTF 2K + le masque de transparence (« alpha », absent du glTF) + la couleur « herbe sèche » (dry_diff) quand elle existe.
   python3 tools/blender/nature/sol_dl.py <dossier des téléchargements>"""
import json, sys, urllib.request, pathlib

UA = {'User-Agent': 'zmbland-fetch'}
NAMES = ['grass_medium_01', 'grass_medium_02', 'fern_02', 'dry_branches_medium_01', 'tree_stump_01', 'shrub_03']

def get(url, out):
    out.parent.mkdir(parents=True, exist_ok=True)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA)) as r:
        out.write_bytes(r.read())

base = pathlib.Path(sys.argv[1])
for name in NAMES:
    f = json.load(urllib.request.urlopen(urllib.request.Request(f'https://api.polyhaven.com/files/{name}', headers=UA)))
    g = f['gltf']['2k']['gltf']
    d = base / name
    get(g['url'], d / pathlib.Path(g['url']).name)
    for rel, inc in g.get('include', {}).items():
        get(inc['url'], d / rel)
    for k in ('Alpha', 'dry_diff'):
        if k in f:
            u = f[k]['2k']['jpg']['url']
            get(u, d / 'textures' / pathlib.Path(u).name)
    print(name, 'ok')
