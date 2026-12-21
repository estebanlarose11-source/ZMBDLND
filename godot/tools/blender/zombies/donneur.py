# Donneur : le squelette et les 6 animations du soldat, remis en mètres, Z en haut, face vers -Y.
import bpy, sys, math
from mathutils import Matrix, Vector
src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src, guess_original_bind_pose=False)
bpy.context.view_layer.update()
A = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
mw = A.matrix_world.copy()
s = mw.to_scale()[0]
print("echelle monde", mw.to_scale(), "rot", mw.to_euler())
# détacher en gardant la place, puis appliquer rotation + échelle
# maillage du soldat au repos, gardé à part (tranches du corps pour caler les articulations)
dg = bpy.context.evaluated_depsgraph_get()
src_me = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.parent == A][0]
inv = Matrix.Rotation(-math.pi / 2, 4, 'X') @ Matrix.Scale(s, 4) @ mw.inverted()   # repère final : Z en haut, face vers -Y
me = bpy.data.meshes.new("donor_body")
me.from_pydata([tuple(inv @ (src_me.matrix_world @ v.co)) for v in src_me.data.vertices], [], [tuple(p.vertices) for p in src_me.data.polygons])
for o in list(bpy.context.scene.objects):
    if o.type == "MESH" or (o.type == "EMPTY" and o.parent == A):
        bpy.data.objects.remove(o, do_unlink=True)
body = bpy.data.objects.new("donor_body", me)
A.parent = None
A.matrix_world = mw    # (import sans « pose de liaison » : repère des nœuds, celui des animations)
bpy.context.view_layer.update()
for o in list(bpy.context.scene.objects):
    if o != A: bpy.data.objects.remove(o, do_unlink=True)
bpy.context.scene.collection.objects.link(body)
import numpy as np
co = np.array([v.co[:] for v in me.vertices]); print("CORPS", len(co), co.min(0).round(3), co.max(0).round(3))
bpy.ops.object.select_all(action="DESELECT")
A.select_set(True); bpy.context.view_layer.objects.active = A
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# les clés de position sont dans le repère local des os : seule l'échelle change
def fcurves(act):
    if hasattr(act, "fcurves"): return list(act.fcurves)
    return [f for l in act.layers for st in l.strips for cb in st.channelbags for f in cb.fcurves]
for act in bpy.data.actions:
    for fc in fcurves(act):
        if fc.data_path.endswith(".location"):
            for k in fc.keyframe_points:
                k.co[1] *= s; k.handle_left[1] *= s; k.handle_right[1] *= s
bpy.context.view_layer.update()
def wpos(n): return A.matrix_world @ A.data.bones[n].head_local
for n in ["Hips_01", "Head_054", "LeftToeBase_05", "LeftFoot_04", "LeftHand_037", "LeftArm_035"]:
    print("OS", n, tuple(round(v, 3) for v in wpos(n)))
hz = [fc for fc in fcurves(bpy.data.actions[0]) if '"Hips_01"' in fc.data_path and fc.data_path.endswith("location")]
print("HIPS clés", [(fc.array_index, round(fc.keyframe_points[0].co[1], 4)) for fc in hz])
print("ACTIONS", [(a.name, tuple(a.frame_range)) for a in bpy.data.actions])
bpy.ops.wm.save_as_mainfile(filepath=out)
