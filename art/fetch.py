#!/usr/bin/env python3
"""Télécharge les ressources CC0 de Poly Haven (polyhaven.com, domaine public) dans art/src/.

    python3 art/fetch.py

Textures en 1k (couleur, relief, AO/rugosité/métal), ciel de nuit (HDRI), modèles 3D en glTF 1k.
"""
import json, pathlib, urllib.request, sys

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / 'src'
API = 'https://api.polyhaven.com/files/'

TEXTURES = {
    # sol
    'leafy_grass': '1k', 'forest_ground_04': '1k', 'brown_mud_leaves_01': '1k', 'muddy_tracks': '1k', 'rock_face': '1k',
    # bâtiments
    'rustic_stone_wall': '1k', 'plastered_stone_wall': '1k', 'weathered_brown_planks': '1k', 'roof_slates_02': '1k',
    'rough_wood': '1k', 'medieval_wood': '1k',
    # arbres
    'pine_bark': '1k', 'bark_brown_02': '1k',
    # armes et zombies
    # complexe scientifique (ZMBLAND : la brèche)
    'concrete_floor_worn_001': '1k', 'concrete_wall_006': '1k', 'metal_plate': '1k', 'concrete_slab_wall': '1k',
    'painted_metal_shutter': '1k', 'rusty_metal_grid': '1k', 'hangar_concrete_floor': '1k',
    'fine_grained_wood': '1k', 'rusty_metal_02': '1k', 'denim_fabric': '1k', 'fabric_leather_02': '1k',
}
HDRI = 'kloppenheim_02'
MODELS = [
    'bolt_action_rifle_7_62', 'service_pistol', 'stick_grenade',
    'old_military_crate', 'wooden_military_crate', 'wooden_crate_01', 'ammo_box', 'Barrel_01', 'barrel_03',
    'wooden_barrels_01', 'stone_fire_pit', 'old_tyre', 'wooden_lantern_01', 'metal_jerrycan_green', 'rusted_spade_01',
    'tree_stump_01', 'dead_tree_trunk', 'rock_moss_set_01', 'rock_moss_set_02', 'boulder_01', 'rock_07', 'rock_09',
    'fern_02', 'dry_branches_medium_01', 'treasure_chest', 'wooden_ladder', 'old_gas_mask', 'hatchet',
    'street_lamp_01', 'wine_barrel_01', 'covered_car',
]


def get(url, out):
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists() and out.stat().st_size > 0:
        return
    req = urllib.request.Request(url, headers={'User-Agent': 'zmbland-asset-fetch'})
    with urllib.request.urlopen(req, timeout=120) as r:
        out.write_bytes(r.read())


def files(asset):
    req = urllib.request.Request(API + asset, headers={'User-Agent': 'zmbland-asset-fetch'})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


def main():
    only = set(sys.argv[1:])
    for name, res in TEXTURES.items():
        if only and name not in only:
            continue
        f = files(name)
        for key, short in (('Diffuse', 'diff'), ('nor_gl', 'nor'), ('arm', 'arm'), ('Rough', 'rough'), ('AO', 'ao')):
            if key in f and res in f[key]:
                fmt = 'jpg' if 'jpg' in f[key][res] else 'png'
                get(f[key][res][fmt]['url'], SRC / 'tex' / name / f'{short}.{fmt}')
        print('texture', name)
    if not only or HDRI in only:
        f = files(HDRI)
        get(f['hdri']['1k']['hdr']['url'], SRC / 'hdri' / f'{HDRI}_1k.hdr')
        get(f['hdri']['4k']['hdr']['url'], SRC / 'hdri' / f'{HDRI}_4k.hdr')
        print('hdri', HDRI)
    for name in MODELS:
        if only and name not in only:
            continue
        f = files(name)
        g = f['gltf']['1k']['gltf']
        get(g['url'], SRC / 'models' / name / f'{name}.gltf')
        for path, inc in g.get('include', {}).items():
            get(inc['url'], SRC / 'models' / name / path)
        print('model', name)


if __name__ == '__main__':
    main()
