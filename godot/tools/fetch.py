#!/usr/bin/env python3
"""Télécharge les ressources Poly Haven (polyhaven.com, CC0 = domaine public) de la version PC (Godot).

    python3 godot/tools/fetch.py          # → godot/assets/ph/ (non versionné : on peut toujours le refaire)

Textures 2K (couleur, relief, occlusion/rugosité/métal), et en 4K pour les murs, sols et plafonds (qualité HAUTE et
ULTRA, dossier tex4k/), modèles 3D glTF 1K (lampes, tuyaux, meubles…), un ciel d'intérieur (HDRI) pour les reflets, et
les coulures d'humidité / fissures d'ambientCG (ambientcg.com, CC0) pour les décalcomanies (dossier acg/).
"""
import json, pathlib, urllib.request, sys, zipfile, io, concurrent.futures as cf

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'ph'
API = 'https://api.polyhaven.com/files/'
UA = {'User-Agent': 'zmbland-godot-fetch'}

TEXTURES = [
    'concrete_floor_worn_001', 'hangar_concrete_floor', 'damaged_concrete_floor', 'dirty_tiles', 'garage_floor',
    'concrete_wall_006', 'concrete_block_wall', 'concrete_slab_wall', 'green_metal_rust', 'metal_plate',
    'painted_metal_shutter', 'rusty_metal_grid', 'concrete_debris', 'blue_metal_plate', 'floor_tiles_06',
    'rocky_terrain_02',
    # acte 2 en plein jour (décembre 2026) : sol des collines, sous-bois de pins, herbe sèche, roche des montagnes
    'forrest_ground_03', 'grass_ground', 'aerial_grass_rock', 'rocky_terrain_03', 'aerial_rocks_02',
    # le sol de la ville de près : bitume usé et fissuré, béton des trottoirs et des allées
    'asphalt_02', 'cracked_concrete', 'dirty_concrete',
    # les maisons de près : bardage de planches usé, toits en bardeaux
    'weathered_plank_siding', 'grey_roof_01',
    # le souterrain (étape 14 bis e) : égouts en brique, collecteur en béton, grilles, quai, voie
    'brick_moss_001', 'brick_wall_02', 'concrete_wall_004', 'concrete_floor_damaged_01', 'metal_grate_rusty',
    'granite_tile_02', 'rusty_metal_02', 'gravel_floor', 'concrete_moss', 'dirty_concrete',
    # R1 : le kit modulaire (portes et boiseries peintes, contreplaqué des fenêtres condamnées, rideaux de fer, appuis
    # et corniches en béton peint, tôle nervurée) et les sols des intérieurs de R2 (linoléum)
    'wood_cabinet_worn_long', 'plywood', 'rusty_metal_shutter', 'painted_concrete', 'box_profile_metal_sheet',
    'old_linoleum_flooring_01', 'linoleum_brown', 'rubber_tiles',
    # R2 : la ville réaliste. Sol : dalles de trottoir, allées, herbe sèche, chaussée abîmée, feuilles mortes
    'concrete_pavement', 'grooved_concrete_driveway', 'withered_grass', 'road_damaged', 'dry_decay_leaves',
    # maisons : brique, enduits, bardage, tuiles et ardoises, volets, porte de garage
    'red_brick', 'white_plaster_rough_01', 'yellow_plaster', 'worn_cracked_plaster', 'exterior_wall_cladding',
    'clay_roof_tiles_02', 'grey_roof_tiles', 'wood_shutter', 'wooden_garage_door', 'distressed_painted_planks',
    # R5 : tissus (draps, rideaux, matelas et sièges en skaï, toile de jute des sacs de sable)
    'rough_linen', 'fabric_leather_02', 'hessian_230',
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
    # habillage du sas (décembre 2026)
    'concrete_road_barrier', 'metal_jerrycan', 'cement_bag', 'old_tyre', 'plastic_crate_02', 'flood_lights',
    'security_camera_01', 'korean_fire_extinguisher_01', 'can_rusted', 'trashbag', 'crowbar_01', 'sledgehammer_01',
    'metal_trash_can', 'industrial_storage_cart', 'stick_grenade',
    # acte 2 : la ville (décembre 2026)
    'street_lamp_01', 'modular_chainlink_fence', 'fire_hydrant', 'concrete_road_barrier_02',
    'water_manhole_cover', 'barrel_stove', 'utility_box_02', 'covered_car', 'rusted_wheel_rim_01',
    # le souterrain (étape 14 bis e)
    'modular_pipes', 'industrial_wall_lamp', 'hanging_industrial_lamp', 'ladder_sectioned_01', 'pipe_wrench',
    'vintage_flashlight', 'plastic_crate_03', 'wooden_crate_02',
    # R2 : la ville réaliste (gouttières, volets roulants, lampadaire, poteaux, banc, bac, végétation sauvage)
    'modular_metal_gutter', 'rollershutter_window_01', 'street_lamp_02', 'modular_electricity_poles',
    'modular_street_seating', 'planter_box_01', 'shrub_01', 'shrub_02', 'grass_medium_01',
    # R2 d : clôtures, haies, mobilier des jardins et des rues, herbes folles
    'shrub_03', 'shrub_04', 'grass_medium_02', 'exterior_aircon_unit',
    'garden_hose_wall_mounted_01', 'painted_wooden_bench', 'planter_box_02', 'plastic_monobloc_chair_01',
    'outdoor_table_chair_set_01', 'garden_gnome', 'watering_can_metal_01',
    'power_box_01', 'utility_box_01',
    # R5 : le mobilier et les objets des cinq bâtiments en vrais modèles (sans texte étranger visible)
    'SchoolDesk_01', 'SchoolChair_01', 'standing_chalkboard_01', 'wheelchair_01', 'bleach_bottle',
    'multi_cleaner_bottle', 'plastic_bottle_gallon', 'security_camera_02', 'vintage_crutches_01', 'medical_tape',
    'modern_arm_chair_01', 'CoffeeCart_01', 'projector_screen', 'plastic_container', 'stationery_supplies',
    'portable_searchlight', 'Megaphone_01', 'plastic_broom', 'dustpan', 'painted_wooden_cabinet',
    'wooden_bookshelf_worn',
]
# murs, sols, plafonds : aussi en 4K
TEX4K = ['concrete_floor_worn_001', 'damaged_concrete_floor', 'floor_tiles_06', 'hangar_concrete_floor', 'garage_floor',
         'concrete_wall_006', 'concrete_block_wall', 'green_metal_rust', 'dirty_tiles', 'concrete_slab_wall',
         'brick_moss_001', 'brick_wall_02', 'concrete_wall_004', 'concrete_floor_damaged_01', 'granite_tile_02']
HDRI = 'debris_basement_corridor'       # couloir de sous-sol, néons : les reflets des métaux
HDRI_OUT = 'kloppenheim_07_puresky'   # acte 2, dehors : ciel couvert de fin d'après-midi (R2 ; 2K suffit, ciel lisse)
ACG = ['Leaking001', 'Leaking003', 'Leaking005', 'Leaking006', 'AsphaltDamage001',
       'LeafSet029', 'LeafSet017']  # R2 d bis : feuilles de lierre (tools/lierre.py)
# 2026 : textures récentes d'ambientCG (CC0), rangées comme celles de Poly Haven (_diff, _nor, _arm)
ACG_TEX = ['PaintedPlaster017', 'Concrete034', 'Concrete046', 'Concrete048', 'MetalPlates017A', 'Metal009', 'Tiles133A',
           'Tiles040', 'OfficeCeiling003', 'Plastic010', 'Plastic006', 'Rubber004',
           'Facade021A', 'Facade022A', 'Facade023A', 'Facade024A', 'Facade025A', 'Road007', 'Asphalt031',
           'Tiles133D', 'Tiles134D']        # carrelage du métro : blanc biseauté sale et cassé, bandeau bleu
ACG_TEX4K = ['PaintedPlaster017', 'Concrete048', 'MetalPlates017A', 'Tiles133A', 'Tiles040', 'OfficeCeiling003', 'Tiles133D']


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


def texture(name, res='2k', sub='tex'):
    f = files(name)
    for key, short in (('Diffuse', 'diff'), ('nor_gl', 'nor'), ('arm', 'arm')):
        if key in f:
            r = res if res in f[key] else '2k' if '2k' in f[key] else '1k'
            get(f[key][r]['jpg']['url'], OUT / sub / f'{name}_{short}.jpg')
    return name


def texture4k(name):
    return texture(name, '4k', 'tex4k') + ' (4K)'


def hdri(name):
    f = files(name)['hdri']
    get(f['2k']['hdr']['url'], OUT / 'hdri' / f'{name}.hdr')
    return name


def acg(name):
    """Décalcomanie ambientCG 1K : on garde la couleur et l'opacité."""
    d = OUT / 'acg'
    if (d / f'{name}_Color.jpg').exists():
        return name
    url = f'https://ambientcg.com/get?file={name}_1K-JPG.zip'
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r:
        z = zipfile.ZipFile(io.BytesIO(r.read()))
    d.mkdir(parents=True, exist_ok=True)
    for zn in z.namelist():
        for kind in ('Color', 'Opacity', 'NormalGL'):
            if zn.endswith(f'_{kind}.jpg'):
                (d / f'{name}_{kind}.jpg').write_bytes(z.read(zn))
    return name


def acg_texture(name, res='2K', sub='tex'):
    """Texture ambientCG → <nom>_diff.jpg, _nor.jpg (OpenGL) et _arm.jpg (occlusion, rugosité, métal), comme Poly Haven."""
    from PIL import Image
    d = OUT / sub
    if (d / f'{name}_arm.jpg').exists():
        return name
    url = f'https://ambientcg.com/get?file={name}_{res}-JPG.zip'
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=300) as r:
        z = zipfile.ZipFile(io.BytesIO(r.read()))
    maps = {}
    for zn in z.namelist():
        for kind in ('Color', 'NormalGL', 'Roughness', 'Metalness', 'AmbientOcclusion'):
            if zn.endswith(f'_{kind}.jpg'):
                maps[kind] = Image.open(io.BytesIO(z.read(zn)))
    d.mkdir(parents=True, exist_ok=True)
    maps['Color'].convert('RGB').save(d / f'{name}_diff.jpg', quality=92)
    maps['NormalGL'].convert('RGB').save(d / f'{name}_nor.jpg', quality=92)
    size = maps['Color'].size
    grey = lambda k, v: maps[k].convert('L').resize(size) if k in maps else Image.new('L', size, v)
    Image.merge('RGB', (grey('AmbientOcclusion', 255), grey('Roughness', 128), grey('Metalness', 0))).save(d / f'{name}_arm.jpg', quality=92)
    return name


def acg_texture4k(name):
    return acg_texture(name, '4K', 'tex4k') + ' (4K)'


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
    jobs = [(texture, n) for n in TEXTURES] + [(model, n) for n in MODELS] + [(texture4k, n) for n in TEX4K] + [(hdri, HDRI), (hdri, HDRI_OUT)] + [(acg, n) for n in ACG] + [(acg_texture, n) for n in ACG_TEX] + [(acg_texture4k, n) for n in ACG_TEX4K]
    with cf.ThreadPoolExecutor(6) as ex:
        for r in ex.map(lambda j: j[0](j[1]) if not only or j[1] in only else None, jobs):
            if r:
                print('ok', r, flush=True)


if __name__ == '__main__':
    main()
