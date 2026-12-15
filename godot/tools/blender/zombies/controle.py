# Contrôle d'un personnage animé : quelques images de chaque animation, rendu Cycles rapide.
import bpy, sys, math, os
from mathutils import Vector
ARGS = sys.argv[sys.argv.index("--") + 1:]
blend, outdir = ARGS[0], ARGS[1]
shots = [s.split(":") for s in ARGS[2].split(",")]       # action:image
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
A = [o for o in sc.objects if o.type == "ARMATURE"][0]
H = 1.8
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam)
cam.data.lens = 50
d = 5.2
cam.location = (d * 0.5, -d, 1.0); cam.rotation_euler = (math.radians(88), 0, math.atan2(d * 0.5, d))
sc.camera = cam
for (loc, e, sz) in [((-2, -3, 3), 900, 3), ((3, 2, 2), 400, 3), ((0, -4, 0.3), 120, 4)]:
    L = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA")); L.data.energy = e; L.data.size = sz
    L.location = loc; sc.collection.objects.link(L)
    L.rotation_euler = (Vector((0, 0, 1)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.1, 0.1, 0.11, 1)
fl = bpy.data.objects.new("sol", bpy.data.meshes.new("sol")); sc.collection.objects.link(fl)
fl.data.from_pydata([(-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0)], [], [(0, 1, 2, 3)])
sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.use_denoising = True; sc.cycles.device = "CPU"
sc.render.resolution_x = 300; sc.render.resolution_y = 420
sc.view_settings.view_transform = "AgX"
for tr in A.animation_data.nla_tracks: tr.is_solo = False; tr.mute = True
for i, (act, fr) in enumerate(shots):
    for tr in A.animation_data.nla_tracks:
        tr.mute = tr.name != act
    if act == "repos":
        for tr in A.animation_data.nla_tracks: tr.mute = True
    sc.frame_set(int(fr))
    sc.render.filepath = os.path.join(outdir, "c%02d_%s_%s.png" % (i, act.replace("zombie_02_", ""), fr))
    bpy.ops.render.render(write_still=True)
    print("IMAGE", sc.render.filepath)
