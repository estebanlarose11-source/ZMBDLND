# Arbres et rochers du dehors (acte 2 en plein jour) : modèles Sketchfab CC BY (voir CREDITS.md), remis à l'échelle
# (arbres : 1 m de haut, le jeu les agrandit ; rochers : taille réelle), pied au centre, troncs allégés, textures WebP.
# Fait aussi les « arbres au loin » : une image de face de chaque sapin (couleur + relief) pour les forêts des collines.
#   bl/bin/python tools/blender/nature/arbres.py -- <pack K1TT3N> <pack Dari> <sortie assets/nature>
import bpy, bmesh, sys, os, math, mathutils
import numpy as np

a = sys.argv[sys.argv.index("--") + 1:]
PINE, DARI, OUT = a[0], a[1], a[2]
os.makedirs(OUT, exist_ok=True)

def gltf_of(d):
    for r, _, fs in os.walk(d):
        for f in fs:
            if f.endswith(".gltf"):
                return os.path.join(r, f)

def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def imp(path):
    bpy.ops.import_scene.gltf(filepath=path)
    for o in bpy.context.scene.objects:
        o.select_set(False)

# [nom, pack, objets gardés (noms des parents ou des objets), tris max du tronc (0 = tel quel), hauteur cible (0 = réelle)]
JOBS = [
    ["sapin", PINE, ["Trunk_Trunk_0", "Branches_M_TreeAtlas_0"], 0, 1.0],
    ["sapin2", DARI, ["FirTree_0"], 900, 1.0],
    ["pin", DARI, ["PineTree_1"], 900, 1.0],
    ["sapin_noble", DARI, ["NobleFirTree_2"], 700, 1.0],
    ["mort", DARI, ["Coniferous Dead Tree_6"], 0, 1.0],
    ["mort2", DARI, ["Coniferous Dead Tree 2_7"], 0, 1.0],
    ["tronc", DARI, ["Coniferous Dead Log_5"], 0, 0.0],
    ["rocher", DARI, ["BoulderOutcropMossyLarge_9"], 2600, 0.0],
    ["rocher2", DARI, ["BoulderMossyLarge_8"], 0, 0.0],
]

def keep_objects(names):
    keep = []
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        p = o
        ok = False
        while p:
            if p.name in names:
                ok = True
            p = p.parent
        if ok:
            keep.append(o)
    return keep

def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

def build(job):
    name, pack, names, maxtri, H = job
    fresh()
    imp(gltf_of(pack))
    objs = keep_objects(names)
    assert objs, name
    # tout dans le monde : on applique les transformations (parents compris)
    for o in objs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    for o in list(bpy.context.scene.objects):
        if o not in objs:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in objs:
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # tronc / gros rochers trop détaillés : on allège (le feuillage, en cartes, reste tel quel)
    for o in objs:
        alpha = any(m and m.name.lower().startswith(("branch", "m_tree")) for m in o.data.materials)
        if maxtri and not alpha and tris(o) > maxtri:
            mod = o.modifiers.new("dec", "DECIMATE")
            mod.ratio = maxtri / tris(o)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier="dec")
    # pied au centre du tronc (le bas du plus gros objet sans transparence), hauteur cible
    pts = np.array([v.co[:] for o in objs for v in o.data.vertices])
    lo, hi = pts.min(0), pts.max(0)
    base = pts[pts[:, 2] < lo[2] + (hi[2] - lo[2]) * 0.03]
    cx, cy = (base[:, 0].mean(), base[:, 1].mean()) if len(base) else ((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2)
    k = H / (hi[2] - lo[2]) if H > 0 else 1.0
    for o in objs:
        for v in o.data.vertices:
            v.co = mathutils.Vector(((v.co.x - cx) * k, (v.co.y - cy) * k, (v.co.z - lo[2]) * k))
        o.data.update()
    print("ARBRE", name, "tris", sum(tris(o) for o in objs), "taille %.2f x %.2f x %.2f" % ((hi[0] - lo[0]) * k, (hi[1] - lo[1]) * k, (hi[2] - lo[2]) * k), "hauteur d'origine %.2f" % (hi[2] - lo[2]))
    # un seul objet (tronc + feuillage = 2 surfaces d'un même maillage) : le jeu les pose par milliers d'un coup
    if len(objs) > 1:
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        objs = [bpy.context.view_layer.objects.active]
    objs[0].name = name
    # textures : 1K pour l'écorce et les rochers, 2K pour le feuillage
    for im in bpy.data.images:
        if im.size[0] == 0:
            continue
        lim = 2048 if any(t in im.name.lower() for t in ("branch", "atlas")) else 1024
        if im.size[0] > lim:
            im.scale(lim, lim * im.size[1] // im.size[0])
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=False,
                              export_image_format="WEBP", export_image_quality=88, export_apply=True)
    return objs

def impostor(name, size=(512, 1024)):
    """Image de face du sapin (déjà à 1 m) : couleur + transparence, et relief (normales vues de face)."""
    fresh()
    imp(os.path.join(OUT, name + ".glb"))
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.0          # 1 m de haut ; image 1:2 → 0,5 m de large
    cam.location = (0, -10, 0.5)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 32
    sc.cycles.device = "CPU"
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = size
    vl = sc.view_layers[0]
    vl.use_pass_diffuse_color = True
    vl.use_pass_normal = True
    w = bpy.data.worlds.new("w"); sc.world = w
    sc.use_nodes = True
    tree = sc.node_tree
    for n in list(tree.nodes):
        tree.nodes.remove(n)
    rl = tree.nodes.new("CompositorNodeRLayers")
    base = os.path.join(OUT, "_imp_" + name)
    fo = tree.nodes.new("CompositorNodeOutputFile")
    fo.base_path = base
    fo.format.file_format = "OPEN_EXR"
    fo.file_slots.clear()
    for s in ("DiffCol", "Normal", "Alpha"):
        fo.file_slots.new(s)
        tree.links.new(rl.outputs[s], fo.inputs[s])
    sc.render.filepath = base + "/img.png"
    bpy.ops.render.render(write_still=False)

def compositor_ok():
    return hasattr(bpy.types.Scene, "node_tree")

for j in JOBS:
    build(j)
