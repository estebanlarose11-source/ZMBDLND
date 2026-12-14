#!/usr/bin/env python3
"""Télécharge les ressources Poly Haven (polyhaven.com, CC0 = domaine public) de la version PC (Godot).

    python3 godot/tools/fetch.py          # → godot/assets/ph/ (non versionné : on peut toujours le refaire)

Textures 2K (couleur, relief, occlusion/rugosité/métal) et modèles 3D glTF 1K (lampes, tuyaux, meubles…).
"""
import json, pathlib, urllib.request, sys, concurrent.futures as cf

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'ph'
API = 'https://api.polyhaven.com/files/'
UA = {'User-Agent': 'zmbland-godot-fetch'}

TEXTURES = [
    'concrete_floor_worn_001', 'hangar_concrete_floor', 'damaged_concrete_floor', 'dirty_tiles', 'garage_floor',
    'concrete_wall_006', 'concrete_block_wall', 'concrete_slab_wall', 'green_metal_rust', 'metal_plate',
    'painted_metal_shutter', 'rusty_metal_grid', 'concrete_debris', 'blue_metal_plate', 'floor_tiles_06'
]
MODELS = [
    'mounted_fluorescent_lights', 'industrial_caged_sconce', 'caged_hanging_light', 'modular_industrial_pipes_01',
    'modular_airduct_rectangular_01', 'modular_electric_cables', 'metal_office_desk', 'worn_metal_rack',
    'steel_frame_shelves_01', 'tool_cart', 'metal_tool_chest', 'metal_toolbox', 'old_military_compressor',
    'portable_generator', 'vintage_radio_transceiver', 'vintage_microscope', 'chemistry_set', 'bunsen_burner',
    'retro_multimeter', 'medical_box', 'fire_alarm', 'propane_tank', 'cardboard_box_01', 'wooden_military_crate',
    'power_box_01', 'utility_box_01', 'security_light', 'wall_clock', 'clipboard', 'industrial_pastic_container',
    'old_military_crate', 'wooden_crate_01', 'ammo_box', 'Barrel_01', 'barrel_03', 'metal_jerrycan_green',
    'old_gas_mask', 'hand_truck', 'oil_tin', 'small_lpg_tank', 'binder_notebook', 'office_notepads',
]


def get(url, out):
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists() and out.stat().st_size > 0:
        return
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r:
        data = r.read()
    out.write_bytes(data)


def files(asset):
    with urllib.request.urlopen(urllib.request.Request(API + asset, headers=UA), timeout=60) as r:
        return json.load(r)


def texture(name):
    f = files(name)
    for key, short in (('Diffuse', 'diff'), ('nor_gl', 'nor'), ('arm', 'arm')):
        if key in f:
            res = '2k' if '2k' in f[key] else '1k'
            get(f[key][res]['jpg']['url'], OUT / 'tex' / f'{name}_{short}.jpg')
    return name


def model(name):
    f = files(name)['gltf']
    res = '1k' if '1k' in f else sorted(f)[0]
    g = f[res]['gltf']
    d = OUT / 'models' / name
    get(g['url'], d / (name + '.gltf'))
    for rel, inc in g.get('include', {}).items():
        get(inc['url'], d / rel)
    return name


def main():
    only = set(sys.argv[1:])
    jobs = [(texture, n) for n in TEXTURES] + [(model, n) for n in MODELS]
    with cf.ThreadPoolExecutor(6) as ex:
        for r in ex.map(lambda j: j[0](j[1]) if not only or j[1] in only else None, jobs):
            if r:
                print('ok', r, flush=True)


if __name__ == '__main__':
    main()
