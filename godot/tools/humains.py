#!/usr/bin/env python3
"""Les humains du jeu : avatars Microsoft Rocketbox (licence MIT) → godot/assets/humains/*.glb

    python3 (avec bpy) humains.py <dossier Assets de Rocketbox> perso <id> <Dossier/Avatar> [options json]
    python3 (avec bpy) humains.py <dossier Assets de Rocketbox> anims <h|f>

Chaque perso garde son squelette (81 os), son visage (formes des sons pour la parole, paupières, regard, sourcils,
sourire) et ses textures (tête 2K, corps 2K). Les mouvements (acteurs filmés) vont dans anims_h.glb et anims_f.glb :
des rotations d'os communes à tous les personnages du même squelette.
"""
import bpy, sys, os, glob, json, math
import numpy as np
from mathutils import Matrix, Quaternion, Vector
SRC, MODE = sys.argv[1], sys.argv[2]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'humains')
TMP = os.environ.get('ZB_TMP', '/tmp/humains'); os.makedirs(TMP, exist_ok=True); os.makedirs(OUT, exist_ok=True)

FORMES = {  # nom Rocketbox → nom court dans le jeu
    **{f'AA_VI_{i:02d}_{n}': f'v_{n.lower()}' for i, n in enumerate(['Sil', 'PP', 'FF', 'TH', 'DD', 'KK', 'CH', 'SS', 'nn', 'RR', 'aa', 'E', 'I', 'O', 'U']) if i},
    'AK_09_EyeBlinkLeft': 'clin_g', 'AK_10_EyeBlinkRight': 'clin_d', 'AK_01_BrowDownLeft': 'fronce_g', 'AK_02_BrowDownRight': 'fronce_d',
    'AK_03_BrowInnerUp': 'inquiet', 'AK_04_BrowOuterUpLeft': 'haut_g', 'AK_05_BrowOuterUpRight': 'haut_d',
    'AK_19_EyeSquintLeft': 'plisse_g', 'AK_20_EyeSquintRight': 'plisse_d', 'AK_21_EyeWideLeft': 'grand_g', 'AK_22_EyeWideRight': 'grand_d',
    'AK_25_JawOpen': 'bouche', 'AK_30_MouthFrownLeft': 'triste_g', 'AK_31_MouthFrownRight': 'triste_d',
    'AK_44_MouthSmileLeft': 'sourire_g', 'AK_45_MouthSmileRight': 'sourire_d', 'AK_50_NoseSneerLeft': 'rage_g', 'AK_51_NoseSneerRight': 'rage_d',
    'AU_61_EyesTurnLeft': 'yeux_g', 'AU_62_EyesTurnRight': 'yeux_d', 'AU_63_EyesUp': 'yeux_h', 'AU_64_EyesDown': 'yeux_b',
}
VISAGE = ('Eye', 'Jaw', 'Lip', 'Tongue', 'Mouth', 'Masseter', 'Caninus', 'Cheek', 'brow', 'Nose')

def vide():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def image(chemin, taille, gris=False, inverse=None):
    im = bpy.data.images.load(chemin)
    t = min(max(im.size), taille)                        # toujours carrée (casques et outils ont de petites images longues)
    if tuple(im.size) != (t, t): im.scale(t, t)
    a = np.empty(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a)
    return a.reshape(im.size[1], im.size[0], 4)

def ecrire(a, nom, couleur=True, alpha=False):
    h, w = a.shape[:2]
    im = bpy.data.images.new(nom, w, h, alpha=alpha)
    im.colorspace_settings.name = 'sRGB' if couleur else 'Non-Color'
    im.pixels.foreach_set(a.astype(np.float32).ravel())
    im.filepath_raw = f"{TMP}/{nom}.{'png' if alpha else 'jpg'}"; im.file_format = 'PNG' if alpha else 'JPEG'
    bpy.context.scene.render.image_settings.quality = 92
    im.save(quality=92) if not alpha else im.save()
    im2 = bpy.data.images.load(im.filepath_raw); im2.colorspace_settings.name = im.colorspace_settings.name; im2.name = nom
    return im2

def matiere(nom, col, nor, orm, alpha=False):
    m = bpy.data.materials.new(nom); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']
    def tex(i):
        n = t.nodes.new('ShaderNodeTexImage'); n.image = i; return n
    c = tex(col); t.links.new(c.outputs[0], b.inputs['Base Color'])
    if alpha: t.links.new(c.outputs[1], b.inputs['Alpha'])
    if nor:
        n = tex(nor); nm = t.nodes.new('ShaderNodeNormalMap'); t.links.new(n.outputs[0], nm.inputs[1]); t.links.new(nm.outputs[0], b.inputs['Normal'])
    if orm:
        n = tex(orm); s = t.nodes.new('ShaderNodeSeparateColor'); t.links.new(n.outputs[0], s.inputs[0]); t.links.new(s.outputs[1], b.inputs['Roughness'])
    else: b.inputs['Roughness'].default_value = 0.6
    b.inputs['Metallic'].default_value = 0.0
    m.use_backface_culling = not alpha
    return m

def perso(ident, avatar, opt):
    vide()
    d = f'{SRC}/Avatars/{avatar}'
    bpy.ops.import_scene.fbx(filepath=glob.glob(d + '/Export/*_facial.fbx')[0])
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    me = next(o for o in bpy.data.objects if o.type == 'MESH')
    for o in list(bpy.data.objects):
        if o not in (arm, me): bpy.data.objects.remove(o)
    arm.animation_data_clear()
    # formes du visage utiles seulement
    kb = me.data.shape_keys.key_blocks
    for k in list(kb)[1:]:
        if k.name in FORMES: k.name = FORMES[k.name]; k.value = 0.0
        else: me.shape_key_remove(k)
    tx = {os.path.basename(f).split('.')[0].split('_', 1)[1].replace('_acu', '').replace('_color_blue', '_color'): f for f in glob.glob(d + '/Textures/*.tga')}
    print(ident, sorted(tx), [m.name for m in me.data.materials])
    taille = opt.get('taille', 2048)
    for i, sl in enumerate(me.material_slots):
        n = sl.material.name.split('_', 1)[1].split('.')[0]          # head, body, opacity…
        base = n if n + '_color' in tx else ('opacity' if n != 'body' and 'opacity_color' in tx else 'body')
        a = image(tx[base + '_color'], taille // 2 if base == 'opacity' else taille)
        a = retouche(a, base, opt)
        alpha = base == 'opacity'
        col = ecrire(a, f'{ident}_{base}', True, alpha)
        nor = orm = None
        if base + '_normal' in tx:
            nn = image(tx[base + '_normal'], taille if base == 'head' else taille // 2); nn[..., 3] = 1
            nor = ecrire(nn, f'{ident}_{base}_n', False)
        if base + '_specular' in tx:
            s = image(tx[base + '_specular'], taille // 2)[..., :3].mean(2)
            r = np.clip((0.78 if base == 'head' else 0.92) - s * (0.9 if base == 'head' else 0.7), 0.32, 0.96)
            o = np.ones(s.shape + (4,), np.float32); o[..., 1] = r; o[..., 2] = 0
            orm = ecrire(o, f'{ident}_{base}_orm', False)
        sl.material = matiere(f'{ident}_{base}', col, nor, orm, alpha)
    me.name = 'Corps'; arm.name = 'Humain'
    exporter(f'{OUT}/{ident}.glb', morph=True)

def retouche(a, base, opt):
    """Teinte des vêtements, insignes effacés : voir data du casting."""
    t = opt.get(base)
    if t:
        g = a[..., :3] @ np.array([.3, .59, .11], np.float32)
        c = np.array(t['teinte'], np.float32); k = t.get('force', 1.0)
        a[..., :3] = np.clip(a[..., :3] * (1 - k) + (g[..., None] * c) * k, 0, 1)
    if opt.get('treillis'):                                     # treillis gris → vert et brun (aucune armée réelle)
        r, g, bl = a[..., 0], a[..., 1], a[..., 2]
        k = np.clip((g - r + 0.03) * 25, 0, 1)[..., None]
        l = (a[..., :3] @ np.array([.3, .59, .11], np.float32))[..., None]
        c = np.where(l < .22, np.array([.95, .88, .66]), np.where(l < .36, np.array([.86, 1.0, .60]), np.array([.98, .92, .66])))
        a[..., :3] = a[..., :3] * (1 - k) + np.clip(l * c * .82, 0, 1) * k
    a = a[::-1].copy()                                          # coordonnées de haut en bas pour les insignes
    if opt.get('golfeur'): golfeur(a, base)
    if opt.get('pull') and base == 'body':                      # Lina : le haut magenta devient jaune
        h, w = a.shape[:2]; yy, xx = np.mgrid[0:h, 0:w] / np.array([h, w], np.float32)[:, None, None]
        k = np.clip((np.minimum(a[..., 0], a[..., 2]) - a[..., 1] - .06) * 9, 0, 1) * (yy < .9) * (xx > .32) * (xx < .68)
        v = np.maximum(a[..., 0], a[..., 2])[..., None] / .75
        a[..., :3] = a[..., :3] * (1 - k[..., None]) + np.clip(v * np.array(opt['pull'], np.float32), 0, 1) * k[..., None]
    for x0, y0, x1, y1, dx, dy in opt.get('effacer_' + base, []):  # insigne : recouvert par le tissu pris à (dx, dy)
        h, w = a.shape[:2]; X0, X1, Y0, Y1 = int(x0*w), int(x1*w), int(y0*h), int(y1*h); DX, DY = int(dx*w), int(dy*h)
        yy, xx = np.mgrid[Y0:Y1, X0:X1]
        m = np.clip(np.minimum(np.minimum(xx - X0, X1 - 1 - xx), np.minimum(yy - Y0, Y1 - 1 - yy)) / (0.006 * w), 0, 1)[..., None]
        a[Y0:Y1, X0:X1, :3] = a[Y0:Y1, X0:X1, :3] * (1 - m) + a[Y0+DY:Y1+DY, X0+DX:X1+DX, :3] * m
    a = a[::-1].copy()
    return a

def golfeur(a, base):
    """Hubert : cheveux et sourcils gris, pull bordeaux à losanges verts et crème, pantalon clair."""
    h, w = a.shape[:2]; yy, xx = np.mgrid[0:h, 0:w] / np.array([h, w], np.float32)[:, None, None]
    l = a[..., :3] @ np.array([.3, .59, .11], np.float32)
    if base == 'head':
        poil = np.clip((0.40 - l) * 7, 0, 1) * (yy < .47) * ((xx < .36) | (xx > .64))
        ear = ((xx > .215) & (xx < .275) & (yy > .322) & (yy < .43)) | ((xx > .725) & (xx < .785) & (yy > .322) & (yy < .43))
        poil[ear] = 0
        sourcil = np.clip((0.46 - l) * 8, 0, 1) * (yy > .235) * (yy < .272) * (xx > .37) * (xx < .63)
        k = np.maximum(poil, sourcil * .45)[..., None]
        g = np.clip(l * 1.75 + .17, 0, .86)[..., None] * np.array([1.0, .985, .95], np.float32)
        a[..., :3] = a[..., :3] * (1 - k) + g * k
        return
    sat = a[..., :3].max(2) - a[..., :3].min(2)
    jean = ((yy < .43) | ((yy < .47) & (sat > .045))) & ((xx < .315) | (xx > .69))
    pull = ~jean & (yy < .84) & (sat < .13) & ~((yy > .70) & ((xx < .29) | (xx > .69)) & (sat > .05))
    bas = l[jean][..., None]
    a[..., :3][jean] = np.clip((.34 + bas * 1.35) * np.array([1.0, .90, .70], np.float32), 0, .92)
    L = l[pull][..., None]
    noir = np.clip((.16 - L) * 14, 0, 1); blanc = np.clip((L - .58) * 8, 0, 1)
    c = np.clip(L * np.array([1.05, .24, .27], np.float32) * 1.15, 0, 1)
    c = c * (1 - noir) + (L * 1.4 + .02) * np.array([.55, 1.0, .62], np.float32) * noir
    c = c * (1 - blanc) + L * np.array([1.0, .93, .74], np.float32) * blanc
    a[..., :3][pull] = c

def exporter(f, morph=False, anim=False):
    bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', export_image_format='AUTO', export_yup=True, export_apply=False,
        export_morph=morph, export_morph_normal=False, export_animations=anim, export_animation_mode='ACTIONS', export_force_sampling=False,
        export_tangents=False, export_skins=True, export_def_bones=False, export_optimize_animation_size=True, export_rest_position_armature=True)
    print('écrit', f, os.path.getsize(f) // 1024, 'ko')

ANIMS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'humains.json')))['anims']

VIT = {}
def anims(g):
    vide()
    ref = {'h': 'Adults/Male_Adult_07', 'f': 'Adults/Female_Adult_14'}[g]
    bpy.ops.import_scene.fbx(filepath=glob.glob(f'{SRC}/Avatars/{ref}/Export/*_facial.fbx')[0])
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    me = next(o for o in bpy.data.objects if o.type == 'MESH')
    for o in list(bpy.data.objects):
        if o is not arm: bpy.data.objects.remove(o)
    arm.animation_data_clear(); arm.name = 'Humain'
    os_corps = [b.name for b in arm.data.bones if not any(v in b.name for v in VISAGE)]
    Aw = arm.matrix_world.copy(); Ar = Aw.to_quaternion()
    haut = (Aw @ arm.data.bones['Bip01 Pelvis'].head_local).z
    sc = bpy.context.scene; faits = []
    for nom, e in ANIMS.items():
        fic = e['f'] if isinstance(e, dict) else e
        fic = fic.replace('*', 'm' if g == 'h' else 'f')
        L = glob.glob(f'{SRC}/Animations/*/{fic}.max.fbx') or glob.glob(f"{SRC}/Animations/*/m{fic[1:]}.max.fbx")
        if not L: print('ABSENT', fic); continue
        avant = set(bpy.data.objects); acts = set(bpy.data.actions)
        bpy.ops.import_scene.fbx(filepath=L[0])
        nv = [o for o in bpy.data.objects if o not in avant]
        s = next(o for o in nv if o.type == 'ARMATURE')
        f0, f1 = 1, max(int(a.frame_range[1]) for a in bpy.data.actions if a not in acts)
        f1 = min(f1, f0 + (e.get('max', 260) if isinstance(e, dict) else 260))
        act = bpy.data.actions.new(nom); arm.animation_data_create(); arm.animation_data.action = act
        prec = {}; trace = []
        def bassin(f):
            sc.frame_set(f); bpy.context.view_layer.update()
            return (s.matrix_world @ s.pose.bones['Bip01 Pelvis'].matrix).translation.copy()
        p0, p1 = bassin(f0), bassin(f1); av = Vector((p1.x - p0.x, p1.y - p0.y, 0))
        if av.length < 0.5: av *= 0                          # un pas : on retire l'avance (le jeu déplace le corps)
        else: VIT[nom] = round(av.length / ((f1 - f0) / 30), 3)
        for f in range(f0, f1 + 1):
            sc.frame_set(f); bpy.context.view_layer.update()
            Sw = s.matrix_world; W = {}
            for n in os_corps:
                pb = s.pose.bones.get(n)
                if pb: W[n] = (Sw @ pb.matrix).to_quaternion()
            pel = (Sw @ s.pose.bones['Bip01 Pelvis'].matrix).translation - av * ((f - f0) / (f1 - f0))
            trace.append(pel.copy())
            mats = {}
            for b in arm.data.bones:                         # parents d'abord
                n = b.name; p = b.parent
                if p: M = mats[p.name] @ (p.matrix_local.inverted() @ b.matrix_local)
                else: M = b.matrix_local.copy()
                q = Ar.inverted() @ W[n] if n in W else M.to_quaternion()
                pos = M.translation if p else Aw.inverted() @ Vector((pel.x, pel.y, pel.z))
                N = Matrix.Translation(pos) @ q.to_matrix().to_4x4(); mats[n] = N
                if n not in W: continue
                B = M.inverted() @ N; pb = arm.pose.bones[n]; pb.rotation_mode = 'QUATERNION'
                qq = B.to_quaternion()
                if n in prec and prec[n].dot(qq) < 0: qq.negate()
                prec[n] = qq.copy(); pb.rotation_quaternion = qq
                pb.keyframe_insert('rotation_quaternion', frame=f - f0)
                if not p: pb.location = B.translation; pb.keyframe_insert('location', frame=f - f0)
        a, b = trace[0], trace[-1]
        print(nom, fic, f1 - f0 + 1, 'images', 'bassin', [round(v, 2) for v in a], '→', [round(v, 2) for v in b], 'haut ref', round(haut, 2), flush=True)
        faits.append(act); act.use_fake_user = True
        for o in nv: bpy.data.objects.remove(o)
        for x in list(bpy.data.actions):
            if x not in acts and x is not act: bpy.data.actions.remove(x)
    sc.frame_set(0)
    exporter(f'{OUT}/anims_{g}.glb', anim=True)
    json.dump(VIT, open(f'{OUT}/vitesses_{g}.json', 'w'))

if MODE == 'perso': perso(sys.argv[3], sys.argv[4], json.loads(sys.argv[5]) if len(sys.argv) > 5 else {})
else: anims(sys.argv[3])
