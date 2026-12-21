# Ce qui pousse au sol (acte 2 en plein jour) : modèles Poly Haven CC0 (grass_medium_01 / 02, fern_02, dry_branches_medium_01,
# tree_stump_01, shrub_03), téléchargés en glTF 2K.
#  - herbe_col.webp : 4 « cartes » d'herbe haute (1,2 × 0,6 m, touffes mêlées vues de face, couleur + transparence) que le jeu
#    pose en croix par milliers sur les pelouses et les collines ;
#  - fougere.glb, fougere2.glb, branches.glb, souche.glb, buisson.glb : vrais modèles allégés, pied à l'origine, taille réelle.
#   bl/bin/python tools/blender/nature/sol.py -- <dossier des téléchargements> <dossier de travail> <assets/nature>
import bpy, sys, os, math, random
import numpy as np

a = sys.argv[sys.argv.index("--") + 1:]
DL, WORK, OUT = a[0], a[1], a[2]
os.makedirs(WORK, exist_ok=True)
CW, CH, PX = 1.2, 0.6, 1024          # une carte : 1,2 × 0,6 m, 1024 × 512 pixels

def gltf_of(name):
    d = os.path.join(DL, name)
    for r, _, fs in os.walk(d):
        for f in fs:
            if f.endswith(".gltf"):
                return os.path.join(r, f)

def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def tex(name, kind):
    p = os.path.join(DL, name, "textures", "%s_%s_2k.jpg" % (name, kind))
    return bpy.data.images.load(p, check_existing=True) if os.path.exists(p) else None

def imp(name):
    """Le glTF de Poly Haven n'a pas la transparence (couleur en JPG) : on branche son masque « alpha » à part."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=gltf_of(name))
    objs = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    al = tex(name, "alpha")
    if al:
        al.colorspace_settings.name = "Non-Color"
        for m in {s.material for o in objs for s in o.material_slots if s.material}:
            nt = m.node_tree
            bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = al
            uv = next((n for n in nt.nodes if n.type == "TEX_IMAGE" and n.inputs["Vector"].is_linked), None)
            if uv:
                nt.links.new(uv.inputs["Vector"].links[0].from_socket, t.inputs["Vector"])
            nt.links.new(t.outputs["Color"], bsdf.inputs["Alpha"])
    return objs

def dry_variant(name, objs):
    """Copie « herbe sèche » du matériau (couleur dry_diff de Poly Haven)."""
    dd = tex(name, "dry_diff")
    if not dd:
        return None
    m = objs[0].material_slots[0].material.copy()
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    l = next(l for l in nt.links if l.to_socket == bsdf.inputs["Base Color"])
    l.from_node.image = dd
    return m

def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

# ------------------------------------------------------------------ cartes d'herbe
def emission_col():
    for m in bpy.data.materials:
        if not m.use_nodes:
            continue
        nt = m.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        cl = next((l for l in nt.links if l.to_socket == bsdf.inputs["Base Color"]), None)
        al = next((l for l in nt.links if l.to_socket == bsdf.inputs["Alpha"]), None)
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        em = nt.nodes.new("ShaderNodeEmission")
        if cl:
            nt.links.new(cl.from_socket, em.inputs["Color"])
        if al:
            tr = nt.nodes.new("ShaderNodeBsdfTransparent")
            mx = nt.nodes.new("ShaderNodeMixShader")
            nt.links.new(al.from_socket, mx.inputs["Fac"])
            nt.links.new(tr.outputs[0], mx.inputs[1])
            nt.links.new(em.outputs[0], mx.inputs[2])
            nt.links.new(mx.outputs[0], out.inputs["Surface"])
        else:
            nt.links.new(em.outputs[0], out.inputs["Surface"])

def card(k):
    """Une carte : des touffes mêlées sur 1,2 m, de plus en plus hautes et clairsemées d'une carte à l'autre."""
    fresh()
    g1, g2 = imp("grass_medium_01"), imp("grass_medium_02")
    dry = {id(o.data): d for grp in (g1, g2) for d in [dry_variant("grass_medium_01" if grp is g1 else "grass_medium_02", grp)] for o in grp}
    tpl = [o for o in g1 + g2 if "tiny" not in o.name]
    tall = [o for o in tpl if "tall" in o.name or o.name.endswith(("_02_d", "_02_e"))]
    for o in tpl:
        o.location = (0, 0, -50)           # les modèles d'origine hors de l'image
    rnd = random.Random(17 + k * 101)
    n = [36, 30, 26, 40][k]
    sc = bpy.context.scene
    for i in range(n):
        t = rnd.choice(tall) if rnd.random() < [0.35, 0.5, 0.7, 0.45][k] else rnd.choice(tpl)
        hmax = [0.42, 0.5, 0.58, 0.36][k]
        s = min(rnd.uniform(1.2, 1.9), hmax / max(t.dimensions.z, 0.05))
        r = max(t.dimensions.x, t.dimensions.y) * s * 0.5
        o = bpy.data.objects.new("c%d" % i, t.data)
        sc.collection.objects.link(o)
        if dry.get(id(t.data)) and rnd.random() < 0.55:          # plus d'une touffe sur deux déjà sèche
            o.material_slots[0].link = "OBJECT"
            o.material_slots[0].material = dry[id(t.data)]
        o.location = (rnd.uniform(-CW / 2 + r, CW / 2 - r) * (0.92 if i % 3 else 1.0), rnd.uniform(-0.22, 0.22), 0)
        o.rotation_euler = (0, 0, rnd.uniform(0, math.tau))
        o.scale = (s, s, s * rnd.uniform(0.9, 1.15))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = CW
    cam.location = (0, -10, CH / 2)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 32
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.cycles.transparent_max_bounces = 64
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = PX, int(PX * CH / CW)
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("w")
    emission_col()
    p = os.path.join(WORK, "herbe_%d.exr" % k)
    sc.render.filepath = p
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(p)
    w, h = im.size
    return np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]

def dilate(rgb, alpha, it=24):
    m = (alpha > 0.5).astype(np.float32)
    c = rgb * m[..., None]
    for _ in range(it):
        acc = np.zeros_like(c); n = np.zeros_like(m)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            acc += np.roll(c, (dy, dx), (0, 1)); n += np.roll(m, (dy, dx), (0, 1))
        grow = (m == 0) & (n > 0)
        c[grow] = acc[grow] / n[grow][:, None]
        m = np.maximum(m, grow.astype(np.float32))
    return c

def atlas():
    rows = []
    for k in range(4):
        c = card(k)
        al = np.clip(c[..., 3], 0, 1)
        rgb = np.where(al[..., None] > 1e-3, c[..., :3] / np.maximum(al[..., None], 1e-3), 0)
        srgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055)
        srgb = dilate(np.clip(srgb, 0, 1), al)
        al[-2:] = 0                         # rien sur le bord du bas (sinon une ligne sous l'herbe au loin)
        rows.append(np.dstack([srgb, al]))
        print("CARTE", k, "couverture %.2f" % (al > 0.5).mean())
    at = np.concatenate(rows, 0)
    h, w = at.shape[:2]
    im = bpy.data.images.new("herbe", w, h, alpha=True)
    im.colorspace_settings.name = "Non-Color"   # déjà en sRGB : on l'écrit tel quel
    im.pixels[:] = at[::-1].ravel()
    im.filepath_raw = os.path.join(OUT, "herbe_col.webp")
    im.file_format = "WEBP"
    bpy.context.scene.render.image_settings.quality = 92
    im.save()
    print("ATLAS herbe", at.shape)

# ------------------------------------------------------------------ vrais modèles
def export(name, objs, maxtri, scale=1.0):
    for o in list(bpy.data.objects):
        if o not in objs:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in objs:
        o.location = (0, 0, 0)
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in objs:
        if maxtri and tris(o) > maxtri:
            mod = o.modifiers.new("dec", "DECIMATE")
            mod.ratio = maxtri / tris(o)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier="dec")
    pts = np.array([v.co[:] for o in objs for v in o.data.vertices])
    lo, hi = pts.min(0), pts.max(0)
    cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
    for o in objs:
        for v in o.data.vertices:
            v.co.x = (v.co.x - cx) * scale; v.co.y = (v.co.y - cy) * scale; v.co.z = (v.co.z - lo[2]) * scale
        o.data.update()
    if len(objs) > 1:
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    for im in bpy.data.images:
        if im.size[0] > 1024:
            im.scale(1024, 1024 * im.size[1] // im.size[0])
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                              export_image_format="WEBP", export_image_quality=88, export_apply=True)
    print("MODELE", name, "tris", tris(o), "taille %.2f x %.2f x %.2f" % tuple((hi - lo) * scale))

def model(pack, keep, name, maxtri, scale=1.0):
    fresh()
    objs = imp(pack)
    objs = [o for o in objs if any(o.name.endswith(k) for k in keep)]
    assert objs, name
    export(name, objs, maxtri, scale)

atlas()
model("fern_02", ["_b"], "fougere", 0, 1.15)
model("fern_02", ["_c"], "fougere2", 0, 1.1)
model("dry_branches_medium_01", ["_a"], "branches", 900)
model("tree_stump_01", ["tree_stump_01"], "souche", 2400)
model("shrub_03", ["_a"], "buisson", 900, 2.2)
