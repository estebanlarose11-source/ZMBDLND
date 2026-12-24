#!/usr/bin/env python3
"""Rex, le chien de la sûreté (« Police Dog » de Chenchanchong, Sketchfab, CC BY 4.0) → assets/betes/chien.glb

    python (avec bpy) chien.py <modèle.glb>

839 os → 33, 65 000 triangles → ≈ 17 000, gestes gardés : repos, marche, trot, course, aboie, flaire, dort, assis (pose).
"""
import bpy, sys, os, re, json, glob
from mathutils import Matrix, Vector
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'betes', 'chien.glb')
GESTES = {'Dog  idle 0_30': 'repos', 'Dog Walk 1_55': 'marche', 'Dog Fast walk 1_27': 'trot', 'Dog run 1_18': 'course', 'Dog Bark 0_52': 'aboie',
          'Dog Sneaking 1_64': 'flaire', 'Dog sleep 1_120': 'dort', 'Happy dog  stand  pos': 'content'}
PARENT = {'spine.004': None, 'spine.005': 'spine.004', 'spine.006': 'spine.005', 'spine.007': 'spine.006', 'spine.008': 'spine.007', 'spine.009': 'spine.008',
          'spine.010': 'spine.009', 'spine.011': 'spine.010', 'jaw': 'spine.011', 'tongue': 'jaw', 'ear.L': 'spine.011', 'ear.R': 'spine.011',
          'spine': 'spine.004', 'spine.001': 'spine', 'spine.002': 'spine.001', 'spine.003': 'spine.002'}
for s in 'LR':
    PARENT.update({f'shoulder.{s}': 'spine.007', f'front_thigh.{s}': f'shoulder.{s}', f'front_shin.{s}': f'front_thigh.{s}', f'front_foot.{s}': f'front_shin.{s}', f'f_middle.01.{s}': f'front_foot.{s}',
                   f'thigh.{s}': 'spine.004', f'shin.{s}': f'thigh.{s}', f'foot.{s}': f'shin.{s}', f'r_middle.01.{s}': f'foot.{s}'})
court = lambda n: re.sub(r'_\d+$', '', n).replace('DEF-', '')

def vers(n):
    """L'os gardé qui remplace l'os n."""
    if n in PARENT: return n
    m = re.match(r'(.*)\.([LR])(\.\d+)?$', n); b, s = (m[1], m[2]) if m else (n, '')
    if b in ('front_thigh', 'front_shin', 'front_foot', 'thigh', 'shin', 'foot', 'ear'): return f'{b}.{s}'
    if b.startswith('f_palm'): return f'front_foot.{s}'
    if b.startswith('r_palm'): return f'foot.{s}'
    if b.startswith('f_'): return f'f_middle.01.{s}'
    if b.startswith('r_'): return f'r_middle.01.{s}'
    if b == 'front_toe': return f'f_middle.01.{s}'          # les griffes
    if b == 'toe': return f'r_middle.01.{s}'
    if b == 'neutral_bone': return 'spine.006'              # l'antenne du boîtier
    if b.startswith('pelvis'): return 'spine.004'
    if b.startswith('breast'): return 'spine.006'
    if b.startswith('tongue'): return 'tongue'
    if b.startswith(('teeth.B', 'lip.B', 'chin', 'jaw')): return 'jaw'
    return 'spine.011'

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[1])
src = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
mail = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == src]
real = {court(b.name): b.name for b in src.data.bones if b.name.startswith('DEF-')}
sc = bpy.context.scene
src.animation_data.action = None
for p in src.pose.bones: p.matrix_basis = Matrix()
bpy.context.view_layer.update()
W = src.matrix_world.copy()
dims = [W @ v for o in mail for v in [Vector(c) for c in o.bound_box]]
# le squelette allégé, dans le monde (z en haut), mis à l'échelle
KH = 0.90
haut = max((o.matrix_world @ v.co).z for o in mail for v in o.data.vertices); bas = min((o.matrix_world @ v.co).z for o in mail for v in o.data.vertices)
_c = [o.matrix_world @ v.co for o in mail for v in o.data.vertices]; CX = (min(c.x for c in _c) + max(c.x for c in _c)) / 2; CY = (min(c.y for c in _c) + max(c.y for c in _c)) / 2
S = Matrix.Scale(KH / (haut - bas), 4) @ Matrix.Translation((-CX, -CY, -bas))
print('échelle', KH / (haut - bas), 'haut', haut, 'bas', bas)
dat = bpy.data.armatures.new('Chien'); arm = bpy.data.objects.new('Chien', dat); sc.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
rest = {}
for n, p in PARENT.items():
    b = src.data.bones[real[n]]; M = S @ W @ b.matrix_local
    e = dat.edit_bones.new(n); L = b.length * M.to_scale().x
    q = M.to_quaternion().to_matrix().to_4x4(); q.translation = M.translation
    e.head = (0, 0, 0); e.tail = (0, max(L, 0.02), 0); e.matrix = q; e.parent = dat.edit_bones[p] if p else None
bpy.ops.object.mode_set(mode='OBJECT')
for b in dat.bones: rest[b.name] = b.matrix_local.copy()
# le maillage : poids regroupés, triangles réduits
for o in mail:
    noms = [vers(court(g.name)) for g in o.vertex_groups]; poids = []
    for v in o.data.vertices:
        w = {}
        for g in v.groups: w[noms[g.group]] = w.get(noms[g.group], 0) + g.weight
        poids.append(w)
    o.vertex_groups.clear(); gr = {}
    for i, w in enumerate(poids):
        for n, x in w.items():
            if x < 0.004: continue
            if n not in gr: gr[n] = o.vertex_groups.new(name=n)
            gr[n].add([i], x, 'REPLACE')
    for m in list(o.modifiers): o.modifiers.remove(m)
    MW = S @ o.matrix_world; o.parent = None; o.matrix_world = Matrix(); o.data.transform(MW)
    if o.data.shape_keys: o.shape_key_clear()
    n = len(o.data.polygons); mat = o.data.materials[0].name; but = {'body': 9500, 'body_hair': 3700, 'armor': 3600}[mat]
    bpy.context.view_layer.objects.active = o
    if mat == 'body':                                       # langue et dents : très denses pour rien
        import bmesh
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.to_mesh(o.data); bm.free()
        g2 = o.vertex_groups.new(name='dense')
        for v in o.data.vertices:
            t = max(v.groups, key=lambda g: g.weight, default=None)
            nm = o.vertex_groups[t.group].name if t else ''
            tete = nm in ('spine.011', 'jaw', 'ear.L', 'ear.R')
            g2.add([v.index], 1.0 if nm == 'tongue' else (0.12 if tete else 0.6), 'REPLACE')
    if n > but:
        d = o.modifiers.new('d', 'DECIMATE'); d.ratio = but / n; d.use_collapse_triangulate = True
        if mat == 'body': d.vertex_group = 'dense'; d.vertex_group_factor = 1.0
        bpy.ops.object.modifier_apply(modifier='d')
    if 'dense' in o.vertex_groups: o.vertex_groups.remove(o.vertex_groups['dense'])
    o.name = {'body': 'Corps', 'body_hair': 'Poils', 'armor': 'Harnais'}[mat]
    bpy.ops.object.shade_smooth() if False else [setattr(p, 'use_smooth', True) for p in o.data.polygons]
    o.parent = arm; a = o.modifiers.new('Armature', 'ARMATURE'); a.object = arm
    print(o.name, n, '→', len(o.data.polygons))
# les gestes : relus image par image sur l'ancien squelette
arm.animation_data_create(); faits = {}
for act in list(bpy.data.actions):
    cle = next((g for k, g in GESTES.items() if act.name.strip().startswith(k.strip())), None)
    if not cle: continue
    src.animation_data.action = act
    if hasattr(act, 'slots') and act.slots: src.animation_data.action_slot = act.slots[0]
    f0, f1 = map(int, act.frame_range); new = bpy.data.actions.new(cle); arm.animation_data.action = new
    pattes = []
    for f in range(f0, f1 + 1):
        sc.frame_set(f); bpy.context.view_layer.update()
        P = {}
        for n in PARENT:
            M = S @ W @ src.pose.bones[real[n]].matrix; q = M.to_quaternion().to_matrix().to_4x4(); q.translation = M.translation; P[n] = q
        for n, p in PARENT.items():
            r = rest[n] if not p else rest[p].inverted() @ rest[n]; l = P[n] if not p else P[p].inverted() @ P[n]
            b = arm.pose.bones[n]; b.rotation_mode = 'QUATERNION'
            m = r.inverted() @ l
            av = b.rotation_quaternion.copy(); q = m.to_quaternion(); q.make_compatible(av) if f > f0 else None
            b.rotation_quaternion = q; b.location = m.to_translation()
            b.keyframe_insert('rotation_quaternion', frame=f - f0)
            if not p or b.location.length > 0.002: b.keyframe_insert('location', frame=f - f0)
        pattes.append((P['f_middle.01.L'].translation.copy(), P['spine.004'].translation.copy()))
    v = [(pattes[i + 1][0].y - pattes[i][0].y) * 24 for i in range(len(pattes) - 1) if pattes[i][0].z < min(p[0].z for p in pattes) + 0.03]
    faits[cle] = {'images': f1 - f0, 'vitesse': round(sum(v) / max(1, len(v)), 2), 'bassin': [round(x, 2) for x in pattes[0][1]], 'fin': [round(x, 2) for x in pattes[-1][1]]}
print(json.dumps(faits, ensure_ascii=False))
for o in list(bpy.data.objects):
    if o is not arm and o.parent is not arm: bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    if a.name not in GESTES.values(): bpy.data.actions.remove(a)
def harnais(t):
    """Le mot du harnais : « SÛRETÉ » à la place de celui du modèle ; l'écran du boîtier est effacé."""
    import tempfile, subprocess
    d = tempfile.mkdtemp(); a, b = d + '/a.png', d + '/b.png'
    im = t.image; im.file_format = 'PNG'; im.save(filepath=a)
    subprocess.run(['/usr/bin/python3', '-c', '''
import sys
from PIL import Image, ImageDraw, ImageFont
im = Image.open(sys.argv[1]).convert("RGB"); w, h = im.size; d = ImageDraw.Draw(im)
fond = im.getpixel((int(.02 * w), int(.012 * h)))
x0, y0, x1, y1 = [int(v * w) for v in (.026, .02, .122, .338)]; d.rectangle([x0, y0, x1, y1], fill=fond)
z = Image.new("RGB", (y1 - y0, x1 - x0), fond); f = ImageFont.truetype(sys.argv[3], int((x1 - x0) * .86)); q = ImageDraw.Draw(z)
b = q.textbbox((0, 0), "SÛRETÉ", font=f); q.text(((z.width - b[2] - b[0]) / 2, (z.height - b[3] - b[1]) / 2), "SÛRETÉ", font=f, fill=(150, 150, 146))
im.paste(z.rotate(90, expand=True), (x0, y0)); d.rectangle([int(.885 * w), int(.06 * h), int(.93 * w), int(.105 * h)], fill=im.getpixel((int(.882 * w), int(.055 * h))))
im.save(sys.argv[2])''', a, b, POLICE], check=True)
    t.image = bpy.data.images.load(b)
POLICE = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
for m in bpy.data.materials:                                # textures : 1024 pour le corps, 512 pour le reste ; harnais sans texte lumineux
    if not m.node_tree: continue
    for t in [t for t in m.node_tree.nodes if t.type == 'TEX_IMAGE']:
        print(m.name, t.image.name, t.image.size[:], [l.to_socket.name for l in t.outputs[0].links])
        g = 1024 if any(l.to_socket.name == 'Base Color' for l in t.outputs[0].links) or m.name == 'body' else 512
        if max(t.image.size) > g: t.image.scale(g, g)
        if m.name == 'armor' and any(l.to_socket.name == 'Base Color' for l in t.outputs[0].links): harnais(t)
    b = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if b:
        for l in list(b.inputs['Emission Color'].links): m.node_tree.links.remove(l)
        b.inputs['Emission Color'].default_value = (0, 0, 0, 1)
for im in bpy.data.images:
    if im.size[0] and not any(im.name in (n.image.name if getattr(n, 'image', None) else '') for m in bpy.data.materials if m.name == 'body_hair' and m.node_tree for n in m.node_tree.nodes if n.type == 'TEX_IMAGE'): im.file_format = 'JPEG'
sc.render.fps = 24
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_image_format='AUTO', export_yup=True, export_morph=False, export_animations=True, export_animation_mode='ACTIONS',
    export_force_sampling=False, export_skins=True, export_def_bones=False, export_optimize_animation_size=True, export_rest_position_armature=True, export_tangents=False)
print('écrit', os.path.getsize(OUT) // 1024, 'ko')
if len(sys.argv) > 2: bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2])
