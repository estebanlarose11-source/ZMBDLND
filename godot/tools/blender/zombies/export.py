# Exporte un personnage animé (sortie de squelette.py) en GLB pour le jeu : maillage allégé si besoin,
# textures 2048 au plus en WebP, une animation par piste NLA (noms du soldat).
import bpy, sys, os
ARGS = sys.argv[sys.argv.index("--") + 1:]
blend, out = ARGS[0], ARGS[1]
maxtri = int(ARGS[2]) if len(ARGS) > 2 else 40000
bpy.ops.wm.open_mainfile(filepath=blend)
M = [o for o in bpy.data.objects if o.type == "MESH"][0]
A = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
tris = sum(len(p.vertices) - 2 for p in M.data.polygons)
if tris > maxtri:
    dm = M.modifiers.new("allege", "DECIMATE"); dm.ratio = maxtri / tris
    while M.modifiers[0] != dm: bpy.ops.object.modifier_move_up({"object": M}, modifier=dm.name) if False else M.modifiers.move(M.modifiers.find(dm.name), 0)
    bpy.context.view_layer.objects.active = M
    bpy.ops.object.modifier_apply(modifier=dm.name)
    print("allégé", tris, "→", sum(len(p.vertices) - 2 for p in M.data.polygons))
for im in bpy.data.images:
    if im.size[0] > 2048:
        im.scale(2048, 2048 * im.size[1] // im.size[0])
# reflets spéculaires (KHR_materials_specular) : Godot ne les lit pas, inutile de les embarquer
for mat in bpy.data.materials:
    if not mat.node_tree: continue
    for nd in list(mat.node_tree.nodes):
        if nd.type == "TEX_IMAGE" and nd.image and "specular" in nd.image.name.lower():
            mat.node_tree.nodes.remove(nd)
for a in list(bpy.data.actions):
    if a.name.endswith("_donneur"): bpy.data.actions.remove(a)
bpy.ops.object.select_all(action="DESELECT")
M.select_set(True); A.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animation_mode="NLA_TRACKS",
    export_image_format="WEBP", export_image_quality=88, export_skins=True, export_morph=False, export_def_bones=False,
    export_apply=False, export_yup=True, export_force_sampling=True, export_optimize_animation_size=True)
print("EXPORT", out, os.path.getsize(out) // 1024, "Ko")
