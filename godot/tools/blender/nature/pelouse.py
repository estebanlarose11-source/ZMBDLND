# Les pelouses de la ville du propriétaire, vues du dessus (pour y semer de l'herbe en vrai relief) :
# rendu de ville.glb en couleur de base et en hauteur, puis assets/nature/pelouse.png :
#   R = pelouse (même règle que city.gdshader : vert plus fort que rouge et bleu), seulement au niveau du sol,
#   G = hauteur du sol en mètres du jeu ((h + 1) × 50).
# Repère du jeu : la ville est posée en (29, 0, 85) à l'échelle 20 (act2.gd) ; x jeu = 29 + 20 x, z jeu = 85 − 20 y (Blender).
#   bl/bin/python tools/blender/nature/pelouse.py -- <assets/ville/ville.glb> <dossier de travail> <assets/nature>
import bpy, sys, os
import numpy as np

a = sys.argv[sys.argv.index("--") + 1:]
SRC, WORK, OUT = a[0], a[1], a[2]
os.makedirs(WORK, exist_ok=True)
X0, Y0, SIDE, RES = -8.7, -9.1, 17.6, 880          # carré de Blender rendu (0,4 m du jeu par pixel)
OX, OZ, S = 29.0, 85.0, 20.0

def render(mode):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC)
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = SIDE
    cam.data.clip_end = 200
    cam.location = (X0 + SIDE / 2, Y0 + SIDE / 2, 50)
    cam.rotation_euler = (0, 0, 0)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 4 if mode == "col" else 1
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.render.filter_size = 0.01 if mode == "h" else 1.0
    sc.render.resolution_x = sc.render.resolution_y = RES
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("w")
    for m in bpy.data.materials:
        nt = m.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        em = nt.nodes.new("ShaderNodeEmission")
        if mode == "col":
            l = next((l for l in nt.links if bsdf and l.to_socket == bsdf.inputs["Base Color"]), None)
            if l:
                nt.links.new(l.from_socket, em.inputs["Color"])
        else:
            geo = nt.nodes.new("ShaderNodeNewGeometry")
            sep = nt.nodes.new("ShaderNodeSeparateXYZ")
            add = nt.nodes.new("ShaderNodeMath"); add.operation = "ADD"; add.inputs[1].default_value = 1.0
            nt.links.new(geo.outputs["Position"], sep.inputs[0])
            nt.links.new(sep.outputs["Z"], add.inputs[0])
            nt.links.new(add.outputs[0], em.inputs["Color"])
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    p = os.path.join(WORK, "pelouse_%s.exr" % mode)
    sc.render.filepath = p
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(p)
    return np.array(im.pixels[:], dtype=np.float32).reshape(RES, RES, 4)[::-1]   # ligne 0 = haut = nord

col = render("col")
hgt = render("h")
c = col[..., :3]
grass = np.clip((c[..., 1] - np.maximum(c[..., 0], c[..., 2])) * 7.0, 0, 1)
h = (hgt[..., 0] - 1.0) * S                     # hauteur en mètres du jeu
hit = hgt[..., 3] > 0.5
print("sol des pelouses :", np.percentile(h[(grass > 0.5) & hit], [1, 10, 50, 90, 99]))
ground = hit & (h < 1.1)
mask = np.clip(grass / 0.33, 0, 1) * ground     # les jardins (vert terne, ≈ 0,37) comptent autant que les prés
# un léger retrait au bord (pas d'herbe collée aux murs ni sur les bordures), sans effacer les jardins étroits
k = np.minimum(np.minimum(np.roll(mask, 1, 0), np.roll(mask, -1, 0)), np.minimum(np.roll(mask, 1, 1), np.roll(mask, -1, 1)))
mask = 0.4 * mask + 0.6 * k
img = np.zeros((RES, RES, 3), np.uint8)
img[..., 0] = (mask * 255 + 0.5).clip(0, 255)
img[..., 1] = ((np.where(hit, h, 0) + 1.0) * 50).clip(0, 255)
bi = bpy.data.images.new("pelouse", RES, RES, alpha=False)
bi.colorspace_settings.name = "Non-Color"
px = np.ones((RES, RES, 4), np.float32)
px[..., :3] = img[::-1] / 255.0
bi.pixels[:] = px.ravel()
bi.filepath_raw = os.path.join(OUT, "pelouse.png")
bi.file_format = "PNG"
bi.save()
x0, z0 = OX + S * X0, OZ - S * (Y0 + SIDE)
print("PELOUSE rect jeu : Rect2(%.2f, %.2f, %.2f, %.2f)" % (x0, z0, S * SIDE, S * SIDE), "part en herbe %.3f" % (mask > 0.3).mean())
