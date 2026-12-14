#!/usr/bin/env python3
"""Aperçu rapide d'un ou plusieurs modèles (glTF/GLB) rendus par Blender (Cycles, processeur).

    python3 art/preview.py out.png fichier.glb [fichier2.glb …] [--side] [--res 640]
"""
import sys, math, bpy, mathutils

args = sys.argv[1:]
side = '--side' in args
xside = '--x' in args
res = 640
if '--res' in args:
    res = int(args[args.index('--res') + 1])
files = [a for a in args[1:] if not a.startswith('--') and not a.isdigit()]
out = args[0]

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.samples = 24
sc.cycles.use_denoising = True
sc.render.resolution_x = res * len(files) if len(files) > 1 else res
sc.render.resolution_y = res
sc.view_settings.view_transform = 'Standard'

objs_all = []
for i, f in enumerate(files):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    new = [o for o in bpy.data.objects if o not in before]
    # cadre : boîte englobante
    pts = []
    for o in new:
        if o.type == 'MESH':
            pts += [o.matrix_world @ mathutils.Vector(c) for c in o.bound_box]
    lo = mathutils.Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = mathutils.Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    size = max(hi - lo)
    s = 1.0 / size
    roots = [o for o in new if o.parent is None]
    c = (lo + hi) / 2
    for o in roots:
        o.location = (o.location - c) * s + mathutils.Vector((i * 1.2, 0, 0))
        o.scale = o.scale * s
    objs_all += new

world = bpy.data.worlds.new('w'); sc.world = world
world.use_nodes = True
world.node_tree.nodes['Background'].inputs[0].default_value = (0.5, 0.52, 0.56, 1)
world.node_tree.nodes['Background'].inputs[1].default_value = 0.6
import os
hd = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'src/hdri/studio.hdr')
if os.path.exists(hd):
    nt = world.node_tree; env = nt.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load(hd); nt.links.new(env.outputs[0], nt.nodes['Background'].inputs[0]); nt.nodes['Background'].inputs[1].default_value = 1.0
L = bpy.data.lights.new('k', 'SUN'); L.energy = 3.5
lo_ = bpy.data.objects.new('k', L); sc.collection.objects.link(lo_); lo_.rotation_euler = (math.radians(50), 0, math.radians(30))
n = len(files)
cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 1.25 * max(1, n * 1.0) if n > 1 else 1.25
co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
cx = (n - 1) * 0.6
if xside:
    co.location = (cx + 5, 0, 0); co.rotation_euler = (math.radians(90), 0, math.radians(90))
elif side:
    co.location = (cx, -5, 0); co.rotation_euler = (math.radians(90), 0, 0)
else:
    co.location = (cx + 3, -3.6, 2.2)
    d = mathutils.Vector((cx, 0, 0)) - co.location
    co.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    cam.ortho_scale *= 1.0
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
