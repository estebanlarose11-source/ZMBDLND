# « Arbres au loin » : chaque sapin (déjà à 1 m, assets/nature/<nom>.glb) vu de face, en EXR linéaire :
# <nom>_col.exr (couleur + transparence) et <nom>_nor.exr (normales vues de la caméra : x droite, y haut, z vers nous).
#   bl/bin/python tools/blender/nature/loin.py -- <assets/nature> <dossier de travail> sapin sapin2 pin
import bpy, sys, os, math

a = sys.argv[sys.argv.index("--") + 1:]
SRC, WORK, NAMES = a[0], a[1], a[2:]
os.makedirs(WORK, exist_ok=True)

def setup(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, name + ".glb"))
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.04                 # 1 m de haut + une marge
    cam.location = (0, -10, 0.5)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = 832, 1024   # 0,85 m de large : les branches du sapin ne sont pas coupées
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("w")
    return sc

def rewire(mode):
    """Chaque matériau : émission = couleur de base (ou normale vue de la caméra), transparence de la texture."""
    for m in bpy.data.materials:
        if not m.use_nodes:
            continue
        nt = m.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        col_link = next((l for l in nt.links if l.to_socket == bsdf.inputs["Base Color"]), None)
        alpha_link = next((l for l in nt.links if l.to_socket == bsdf.inputs["Alpha"]), None)
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        em = nt.nodes.new("ShaderNodeEmission")
        if mode == "col":
            if col_link:
                nt.links.new(col_link.from_socket, em.inputs["Color"])
            else:
                em.inputs["Color"].default_value = bsdf.inputs["Base Color"].default_value
        else:
            geo = nt.nodes.new("ShaderNodeNewGeometry")
            vt = nt.nodes.new("ShaderNodeVectorTransform")
            vt.vector_type = "NORMAL"; vt.convert_from = "WORLD"; vt.convert_to = "CAMERA"
            nt.links.new(geo.outputs["Normal"], vt.inputs["Vector"])
            # cartes d'aiguilles vues de dos : on retourne la normale vers la caméra
            fl = nt.nodes.new("ShaderNodeVectorMath"); fl.operation = "MULTIPLY"
            bf = nt.nodes.new("ShaderNodeMath"); bf.operation = "MULTIPLY_ADD"
            bf.inputs[1].default_value = -2.0; bf.inputs[2].default_value = 1.0
            nt.links.new(geo.outputs["Backfacing"], bf.inputs[0])
            nt.links.new(vt.outputs["Vector"], fl.inputs[0])
            nt.links.new(bf.outputs[0], fl.inputs[1])
            nt.links.new(fl.outputs["Vector"], em.inputs["Color"])
        if alpha_link:
            tr = nt.nodes.new("ShaderNodeBsdfTransparent")
            mx = nt.nodes.new("ShaderNodeMixShader")
            nt.links.new(alpha_link.from_socket, mx.inputs["Fac"])
            nt.links.new(tr.outputs[0], mx.inputs[1])
            nt.links.new(em.outputs[0], mx.inputs[2])
            nt.links.new(mx.outputs[0], out.inputs["Surface"])
        else:
            nt.links.new(em.outputs[0], out.inputs["Surface"])

for name in NAMES:
    for mode in ("col", "nor"):
        sc = setup(name)
        rewire(mode)
        sc.render.filepath = os.path.join(WORK, "%s_%s.exr" % (name, mode))
        bpy.ops.render.render(write_still=True)
        print("LOIN", name, mode)
