"""Objets CC0 de Poly Haven (art/src/models) → modèles légers pour le jeu (assets/models/p_<id>.glb, gun_p38.glb, gun_mosin.glb).

    python3 art/props.py            (tout)
    python3 art/props.py guns       (les 2 armes)
"""
import bpy, bmesh, glob, sys, math, pathlib
from mathutils import Vector, Matrix

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / 'art' / 'src' / 'models'
OUT = ROOT / 'assets' / 'models'

# id : (faces max, taille des textures)
PROPS = {
    'Barrel_01': (2000, 512), 'barrel_03': (1500, 512), 'ammo_box': (1500, 256), 'boulder_01': (3000, 512),
    'covered_car': (6000, 1024), 'dead_tree_trunk': (4000, 512), 'dry_branches_medium_01': (3000, 512),
    'fern_02': (3000, 512), 'metal_jerrycan_green': (2000, 256), 'old_military_crate': (4000, 512),
    'old_tyre': (1500, 256), 'rock_moss_set_01': (8000, 1024), 'rock_moss_set_02': (8000, 1024),
    'rusted_spade_01': (1500, 256), 'stick_grenade': (1200, 256), 'stone_fire_pit': (2500, 512),
    'street_lamp_01': (3000, 512), 'tree_stump_01': (3000, 512), 'wine_barrel_01': (2500, 512),
    'wooden_barrels_01': (6000, 1024), 'wooden_crate_01': (2000, 512), 'wooden_lantern_01': (2000, 256),
    'wooden_military_crate': (3000, 512), 'treasure_chest': (5000, 1024), 'hatchet': (1200, 256),
    'old_gas_mask': (2500, 256), 'wooden_ladder': (2000, 512),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load(pid):
    f = glob.glob(str(SRC / pid / '*.gltf'))[0]
    bpy.ops.import_scene.gltf(filepath=f)
    return [o for o in bpy.context.scene.objects if o.type == 'MESH']


def faces(objs):
    return sum(len(o.data.polygons) for o in objs)


def join(objs, name):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    # parents : on garde la position dans le monde
    for o in objs:
        mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
    bpy.ops.object.make_single_user(object=True, obdata=True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(objs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name; ob.data.name = name
    return ob


def decimate(ob, maxf):
    n = len(ob.data.polygons)
    if n <= maxf:
        return
    m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = maxf / n
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier='d')


def shrink_images(size):
    for img in bpy.data.images:
        if img.size[0] > size:
            img.scale(size, size * img.size[1] // max(1, img.size[0]))


def clean():
    for o in list(bpy.context.scene.objects):
        if o.type != 'MESH':
            bpy.data.objects.remove(o)


def export(objs, path):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
        for c in o.children_recursive:
            c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', use_selection=True, export_apply=True,
                              export_image_format='WEBP', export_image_quality=82, export_yup=True)
    print('→', path.name, f'{path.stat().st_size / 1024:.0f} Ko')


def prop(pid):
    reset()
    objs = load(pid)
    maxf, size = PROPS[pid]
    clean()
    ob = join(objs, 'p_' + pid.lower())
    decimate(ob, maxf)
    shrink_images(size)
    export([ob], OUT / f'p_{pid.lower()}.glb')


def empty(name, loc, parent):
    e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e)
    e.location = loc; e.parent = parent
    return e


def gun(src, gid, keep, drop, anchors_fn, size=1024, maxf=12000):
    """Arme du commerce de Poly Haven → mêmes conventions que guns.py : +Y = bouche, +Z en haut, origine = détente."""
    reset()
    objs = load(src)
    for o in objs:
        if (keep and not keep(o.name)) or any(d in o.name for d in drop):
            bpy.data.objects.remove(o)
    clean()
    objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    trig = [o for o in objs if 'trigger' in o.name]
    ob = join(objs, gid)
    # bouche vers +X dans le fichier → rotation de +90° autour de Z (X → Y)
    ob.data.transform(Matrix.Rotation(math.radians(90), 4, 'Z'))
    vs = [v.co for v in ob.data.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
    a = anchors_fn(lo, hi)
    o0 = Vector(a.pop('origin'))
    ob.data.transform(Matrix.Translation(-o0))
    decimate(ob, maxf)
    shrink_images(size)
    root = bpy.data.objects.new(f'gun_{gid}_root', None); bpy.context.scene.collection.objects.link(root)
    ob.parent = root
    for k, v in a.items():
        empty(k, Vector(v) - o0, root)
    export([root], OUT / f'gun_{gid}.glb')


def p38(lo, hi):
    # pistolet a (crosse en bois) : bouche en hi.y, haut de la culasse en hi.z
    L = hi.y - lo.y; top = hi.z
    trig = (0, hi.y - 0.62 * L, top - 0.085)
    bore = top - 0.017
    return dict(origin=trig, muzzle=(0, hi.y, bore), sight=(0, lo.y + 0.03, top + 0.004), front=(0, hi.y - 0.01, top + 0.006),
                rh=(0, trig[1] - 0.045, trig[2] - 0.045), lh=(0, trig[1] - 0.03, trig[2] - 0.06))


def mosin(lo, hi):
    L = hi.y - lo.y
    trig = (0, lo.y + 0.37 * L, lo.z + 0.6 * (hi.z - lo.z) - 0.03)
    bore = hi.z - 0.035
    return dict(origin=trig, muzzle=(0, hi.y, bore), sight=(0, lo.y + 0.48 * L, bore + 0.03), front=(0, hi.y - 0.02, bore + 0.025),
                rh=(0, trig[1] - 0.06, trig[2] - 0.05), lh=(0, trig[1] + 0.33, trig[2] + 0.01))


def guns():
    gun('service_pistol', 'p38', lambda n: n.endswith('_a'), ['bullet', 'magazine'], p38, 1024, 9000)
    gun('bolt_action_rifle_7_62', 'mosin', None, ['scope', 'bullet'], mosin, 1024, 9000)


if __name__ == '__main__':
    args = sys.argv[1:]
    if not args or 'guns' in args:
        guns()
    if not args or 'props' in args:
        for pid in PROPS:
            prop(pid)
