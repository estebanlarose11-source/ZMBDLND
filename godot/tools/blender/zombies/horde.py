# La horde : un zombie « léger » pour en afficher des centaines (dessinés tous ensemble par la carte graphique).
# Le modèle animé du jeu (assets/zombies3d/<id>.glb) est allégé, puis chaque image de ses animations est enregistrée
# dans une texture : une colonne par sommet, une rangée par image (positions en demi-flottants, normales en octets).
# Le maillage exporté porte le numéro de chaque sommet dans sa 2e UV : le shader horde.gdshader va chercher la
# position du sommet dans la texture (animation par textures, « VAT »).
#   BL=bl/bin/python ; $BL tools/blender/zombies/horde.py -- assets/zombies3d/civil.glb civil 1.8 <travail> 3200
# Sortie dans <travail> : <id>.glb (maillage fixe, textures 1024), <id>.pos / <id>.nrm (données brutes),
# <id>.json (clips) ; tools/horde_res.gd les range ensuite dans assets/horde/ (ressources Godot).
import bpy, sys, os, json, math
import numpy as np
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
SRC, ID, H, OUT = ARGS[0], ARGS[1], float(ARGS[2]), ARGS[3]
MAXTRI = int(ARGS[4]) if len(ARGS) > 4 else 3200
# clip du jeu : (nom dans le modèle, images par seconde de l'échantillon, boucle sans la dérive du bassin)
CLIPS = [("walk", "Walk", 24), ("run", "Run", 24), ("idle", "Idle", 8), ("attack", "Attack", 12)]
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
sc = bpy.context.scene
A = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
meshes = [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
for o in [o for o in bpy.data.objects if o.type == "MESH" and o not in meshes]:
    bpy.data.objects.remove(o)
# un seul maillage
bpy.ops.object.select_all(action="DESELECT")
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1: bpy.ops.object.join()
M = bpy.context.view_layer.objects.active
# sommets soudés (certains modèles ont chaque triangle à part : l'allègement ne marcherait pas)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.0005); bpy.ops.object.mode_set(mode="OBJECT")
tris = sum(len(p.vertices) - 2 for p in M.data.polygons)
if tris > MAXTRI:
    dm = M.modifiers.new("allege", "DECIMATE"); dm.ratio = MAXTRI / tris
    M.modifiers.move(M.modifiers.find(dm.name), 0)
    bpy.ops.object.modifier_apply(modifier=dm.name)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.object.mode_set(mode="OBJECT")
me = M.data
NV = len(me.vertices)
print("HORDE", ID, "sommets", NV, "triangles", len(me.polygons))
# 2e UV = numéro du sommet (même valeur sur toutes les copies d'un sommet coupé par les coutures)
while len(me.uv_layers) > 1: me.uv_layers.remove(me.uv_layers[-1])
uv = me.uv_layers.new(name="vat")
li = np.zeros(len(me.loops), dtype=np.int32); me.loops.foreach_get("vertex_index", li)
co = np.zeros(len(me.loops) * 2, dtype=np.float32)
co[0::2] = (li + 0.5) / NV; co[1::2] = 0.5
uv.data.foreach_set("uv", co)

def act(name):
    for a in bpy.data.actions:
        if a.name.endswith(name) and "2" not in a.name.replace("zombie_02", ""): return a
    raise SystemExit("animation introuvable : " + name)

head = [b for b in A.pose.bones if "Head" in b.name and "Top" not in b.name][0]
hips = [b for b in A.pose.bones if "Hips" in b.name][0]
def setf(f):
    sc.frame_set(int(math.floor(f)), subframe=f - math.floor(f))

def sample():
    dg = bpy.context.evaluated_depsgraph_get()
    ev = M.evaluated_get(dg)
    m2 = ev.to_mesh()
    p = np.zeros(NV * 3, dtype=np.float32); m2.vertices.foreach_get("co", p)
    n = np.zeros(NV * 3, dtype=np.float32); m2.vertices.foreach_get("normal", n)
    ev.to_mesh_clear()
    W = np.array(M.matrix_world, dtype=np.float32)
    p = p.reshape(-1, 3) @ W[:3, :3].T + W[:3, 3]
    n = n.reshape(-1, 3) @ np.linalg.inv(W[:3, :3])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
    return p, n

def to_godot(v):          # Blender (z en haut) → Godot (y en haut, avant = +z)
    return np.stack([v[:, 0], v[:, 2], -v[:, 1]], axis=1)

# échelle : la même que zombie.gd (tête à la 1re image du repos, + 0,17 m = hauteur du type)
A.animation_data.action = act("Idle")
setf(0); bpy.context.view_layer.update()
hy = (A.matrix_world @ head.head).z
K = H / (hy + 0.17)
print("HORDE", ID, "échelle", round(K, 4))

POS, NRM, clips, row = [], [], {}, 0
for key, nm, fps in CLIPS:
    a = act(nm)
    A.animation_data.action = a
    f0, f1 = a.frame_range
    length = (f1 - f0) / 24.0
    n = max(2, round(length * fps))
    # dérive du bassin sur la boucle (l'animation avance toute seule) : retirée, le jeu déplace le zombie
    setf(f0); bpy.context.view_layer.update(); h0 = A.matrix_world @ hips.head
    setf(f1); bpy.context.view_layer.update(); h1 = A.matrix_world @ hips.head
    drift = np.array([h1.x - h0.x, h1.y - h0.y, 0.0], dtype=np.float32)
    if math.hypot(drift[0], drift[1]) < 0.05: drift[:] = 0
    for i in range(n):
        f = f0 + (f1 - f0) * i / n
        setf(f)
        p, nn = sample()
        p = p - drift * (i / n)
        POS.append(to_godot(p) * K); NRM.append(to_godot(nn))
    clips[key] = {"row": row, "n": n, "fps": n / length}
    row += n
    print("HORDE", ID, key, n, "images", round(length, 2), "s", "dérive", np.round(drift, 2))

P = np.stack(POS)            # [images, sommets, 3]
N = np.stack(NRM)
pos = np.concatenate([P, np.ones(P.shape[:2] + (1,), np.float32)], axis=2).astype(np.float16)
nrm = np.concatenate([N * 0.5 + 0.5, np.ones(N.shape[:2] + (1,), np.float32)], axis=2)
nrm = np.clip(np.round(nrm * 255), 0, 255).astype(np.uint8)
pos.tofile(os.path.join(OUT, ID + ".pos")); nrm.tofile(os.path.join(OUT, ID + ".nrm"))
lo, hi = P.reshape(-1, 3).min(0), P.reshape(-1, 3).max(0)
json.dump({"id": ID, "w": NV, "h": int(P.shape[0]), "clips": clips, "k": K,
           "aabb": [float(v) for v in lo] + [float(v) for v in (hi - lo)]}, open(os.path.join(OUT, ID + ".json"), "w"))

# maillage fixe (pose de repos, sans squelette) avec ses textures, 1024 au plus
for m in list(M.modifiers): M.modifiers.remove(m)
M.parent = None
for im in bpy.data.images:
    if im.size[0] > 1024: im.scale(1024, max(1, 1024 * im.size[1] // im.size[0]))
# seule la couleur sert (horde.gdshader) : pas de relief ni de rugosité dans le fichier
for mat in bpy.data.materials:
    if not mat.node_tree: continue
    keep = set()
    for ln in mat.node_tree.links:
        if ln.to_node.type == "BSDF_PRINCIPLED" and ln.to_socket.name in ("Base Color", "Alpha"):
            n = ln.from_node
            while n.type != "TEX_IMAGE" and n.inputs and any(i.is_linked for i in n.inputs):
                n = [i for i in n.inputs if i.is_linked][0].links[0].from_node
            keep.add(n)
    for nd in list(mat.node_tree.nodes):
        if nd.type == "TEX_IMAGE" and nd not in keep:
            mat.node_tree.nodes.remove(nd)
bpy.ops.object.select_all(action="DESELECT"); M.select_set(True)
out = os.path.join(OUT, ID + ".glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False,
    export_skins=False, export_morph=False, export_image_format="WEBP", export_image_quality=85, export_yup=True,
    export_apply=False, export_texcoords=True, export_normals=True)
print("HORDE", ID, "export", os.path.getsize(out) // 1024, "Ko")
