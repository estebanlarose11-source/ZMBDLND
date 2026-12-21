"""Le kit modulaire du décor, aux vraies mesures → godot/assets/kit/<pièce>.glb

    python3 godot/tools/blender/kit/kit.py          (module bpy de Blender : pip install bpy)

Repère de chaque pièce dans Godot : longueur sur +X de 0 à 1 m (le jeu l'étire à la longueur voulue, le profil ne
change pas), hauteur sur +Y, la face vue tournée vers +Z (vers la pièce ou vers la rue), le dos contre le mur à z = 0.
Coordonnées de texture en mètres (1 unité = 1 m) : les matières de la bibliothèque (data/materiaux.json, « kit_… »)
gardent leur taille réelle quelle que soit la longueur posée.
Chaque surface porte le nom de sa matière (peinture, metal, pierre, caoutchouc, inox, verre, beton) : le jeu
(scripts/kit.gd) la remplace par la matière voulue.

Mesures (France, 2026) : plinthe 10 cm, chambranle 7 cm, porte 0,90 x 2,10 m (40 mm), poignée à 1,05 m, appui de
fenêtre en béton à larmier, profilé de vitrine alu 50 x 120 mm, barreaux Ø 16 mm au pas de 12 cm, lames de rideau de
fer de 10 cm, rail de faux plafond en T de 24 mm (dalles 60 x 60), marches de 17 x 28 cm avec nez de 2 cm, quai de
livraison à 1,20 m avec cornière d'acier, butoir de quai 50 x 25 cm.
"""
import math
import os

import bpy  # avant bmesh : c'est bpy qui le rend importable
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "kit"))

# couleurs de repli (le jeu met les vraies matières)
COLS = {"peinture": (0.85, 0.85, 0.82, 1), "metal": (0.45, 0.47, 0.48, 1), "pierre": (0.7, 0.69, 0.66, 1),
        "caoutchouc": (0.05, 0.05, 0.05, 1), "inox": (0.8, 0.8, 0.8, 1), "verre": (0.6, 0.7, 0.75, 0.3),
        "beton": (0.6, 0.6, 0.58, 1)}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.diffuse_color = COLS[name]
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = COLS[name]
            bsdf.inputs["Metallic"].default_value = 1.0 if name in ("metal", "inox") else 0.0
            bsdf.inputs["Roughness"].default_value = 0.35 if name == "inox" else 0.7
    return m


def box_uv(bm):
    """Coordonnées de texture en mètres, projetées selon l'axe dominant de chaque face (comme un plaquage cubique)."""
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for lp in f.loops:
            co = lp.vert.co
            if ax == 0:
                lp[uv].uv = (co.y if n.x > 0 else -co.y, co.z)
            elif ax == 1:
                lp[uv].uv = (-co.x if n.y > 0 else co.x, co.z)
            else:
                lp[uv].uv = (co.x, co.y if n.z > 0 else -co.y)


def new_obj(name, bm, material, smooth_angle=35.0):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    box_uv(bm)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(material))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    # lissage par angle : arrondis lisses, arêtes vives nettes
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=math.radians(smooth_angle))
    except AttributeError:
        pass
    return ob


def profile(name, pts, material, length=1.0):
    """Profil (d, h) extrudé sur la longueur : d = saillie vers la pièce (Godot +Z), h = hauteur (Godot +Y).
    Blender : x = longueur, y = -d, z = h (l'export glTF passe en Y vers le haut)."""
    bm = bmesh.new()
    a = [bm.verts.new((0.0, -d, h)) for d, h in pts]
    b = [bm.verts.new((length, -d, h)) for d, h in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return new_obj(name, bm, material)


def cube(bm, x0, x1, y0, y1, z0, z1):
    """Pavé (Blender) ajouté à un bmesh."""
    v = [bm.verts.new((x, y, z)) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([v[i] for i in f])


def bevel_obj(ob, width, segs=2):
    m = ob.modifiers.new("arrondi", "BEVEL")
    m.width = width
    m.segments = segs
    m.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.modifier_apply(modifier="arrondi")


def cyl(bm, r, x0, x1, y, z, seg=12, axis="x"):
    """Cylindre plein (axe x, y ou z) ajouté à un bmesh."""
    ring0, ring1 = [], []
    for k in range(seg):
        a = 2 * math.pi * k / seg
        c, s = r * math.cos(a), r * math.sin(a)
        if axis == "x":
            ring0.append(bm.verts.new((x0, y + c, z + s))); ring1.append(bm.verts.new((x1, y + c, z + s)))
        elif axis == "y":
            ring0.append(bm.verts.new((y + c, x0, z + s))); ring1.append(bm.verts.new((y + c, x1, z + s)))
        else:
            ring0.append(bm.verts.new((y + c, z + s, x0))); ring1.append(bm.verts.new((y + c, z + s, x1)))
    for k in range(seg):
        j = (k + 1) % seg
        bm.faces.new((ring0[k], ring0[j], ring1[j], ring1[k]))
    bm.faces.new(list(reversed(ring0)))
    bm.faces.new(ring1)


def arc(cx, cy, r, a0, a1, n):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
            for i in range(n + 1)]


def export(name, objs=None):
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in (objs or bpy.context.scene.objects):
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_normals=True, export_texcoords=True)
    print("kit", name)


# ------------------------------------------------------------------ profils étirés
def plinthe():
    # plinthe en bois peint de 10 cm, 16 mm d'épaisseur, haut arrondi
    pts = [(0, 0), (0.016, 0), (0.016, 0.086)] + arc(0.006, 0.086, 0.010, 0, 90, 5) + [(0, 0.096), (0, 0.10)]
    reset(); profile("plinthe", pts, "peinture"); export("plinthe")


def moulure():
    # gorge de plafond (cornière concave) 7 x 7 cm : contre le mur (d = 0) et sous le plafond (h = 0,07)
    pts = [(0, 0)] + list(reversed(arc(0.07, 0.0, 0.064, 90, 180, 8))) + [(0.07, 0.07), (0, 0.07)]
    reset(); profile("moulure", pts, "peinture"); export("moulure")


def chambranle():
    # chambranle de porte, 70 x 18 mm, moulure sur le bord intérieur (posé à plat sur le mur, h = largeur)
    pts = [(0, 0), (0.010, 0), (0.012, 0.002), (0.013, 0.006), (0.013, 0.030), (0.016, 0.040),
           (0.018, 0.050), (0.018, 0.062), (0.016, 0.067), (0.012, 0.070), (0, 0.070)]
    reset(); profile("chambranle", pts, "peinture"); export("chambranle")


def corniche():
    # corniche de façade en béton peint, 30 cm de haut, 15 cm de saillie, larmier dessous
    pts = [(0, 0), (0.025, 0), (0.025, 0.02), (0.02, 0.025), (0.02, 0.035), (0.045, 0.05)]
    pts += arc(0.045, 0.11, 0.06, -90, 0, 6)[1:]
    pts += [(0.11, 0.17), (0.14, 0.19), (0.15, 0.20), (0.15, 0.265), (0.14, 0.275), (0.10, 0.285), (0, 0.30)]
    reset(); profile("corniche", pts, "pierre"); export("corniche")


def appui():
    # appui de fenêtre en béton : 6 cm de saillie, dessus en pente, larmier, 5 cm d'engagement dans le mur
    pts = [(-0.05, 0.0), (0.026, 0.0), (0.026, 0.008), (0.033, 0.008), (0.033, 0.0), (0.06, 0.0), (0.06, 0.04),
           (0.056, 0.045), (-0.05, 0.058)]
    reset(); profile("appui", pts, "pierre"); export("appui")


def profil_fenetre():
    # montant de fenêtre (PVC ou alu laqué) 60 x 70 mm, feuillure du vitrage (h = largeur vue, d = profondeur)
    pts = [(0, 0), (0.07, 0), (0.07, 0.006), (0.066, 0.010), (0.066, 0.040), (0.045, 0.040), (0.045, 0.052),
           (0.040, 0.060), (0, 0.060)]
    reset(); profile("profil_fenetre", pts, "metal"); export("profil_fenetre")


def profil_vitrine():
    # montant de vitrine en aluminium 50 x 120 mm, arêtes adoucies, rainures de vitrage des deux côtés
    pts = [(0, 0.004), (0.004, 0), (0.116, 0), (0.12, 0.004), (0.12, 0.046), (0.116, 0.05), (0.07, 0.05), (0.07, 0.044),
           (0.062, 0.044), (0.062, 0.05), (0.058, 0.05), (0.058, 0.044), (0.05, 0.044), (0.05, 0.05), (0.004, 0.05), (0, 0.046)]
    reset(); profile("profil_vitrine", pts, "metal"); export("profil_vitrine")


def rail_plafond():
    # rail en T de faux plafond, semelle 24 mm, âme de 38 mm avec bourrelet (d = largeur, h = hauteur, semelle en bas)
    pts = [(-0.012, 0), (0.012, 0), (0.012, 0.003), (0.002, 0.003), (0.002, 0.030), (0.004, 0.032), (0.004, 0.038),
           (-0.004, 0.038), (-0.004, 0.032), (-0.002, 0.030), (-0.002, 0.003), (-0.012, 0.003)]
    reset(); profile("rail_plafond", pts, "metal"); export("rail_plafond")


def barreau():
    # barreau rond Ø 16 mm, 1 m (le jeu l'étire à la hauteur de la grille)
    reset()
    bm = bmesh.new()
    cyl(bm, 0.008, 0.0, 1.0, 0.0, 0.0, 12, "x")
    new_obj("barreau", bm, "metal", 50)
    export("barreau")


def rideau_fer():
    # rideau de fer : 10 lames ondulées de 10 cm sur 1 m de haut, tôle de 1 mm (le jeu en empile pour la hauteur)
    front, back = [], []
    n = 10 * 16
    for i in range(n + 1):
        h = i / n
        ph = (h * 10.0) % 1.0
        d = 0.009 * math.sin(ph * math.pi) + (0.004 if ph > 0.92 or ph < 0.08 else 0.0)   # bombé de la lame, agrafe
        front.append((0.006 + d + 0.0005, h))
        back.append((0.006 + d - 0.0005, h))
    pts = front + list(reversed(back))
    reset(); profile("rideau_fer", pts, "metal"); export("rideau_fer")


def quai():
    # bord de quai de livraison : béton à 1,20 m, cornière d'acier 60 x 60 sur l'arête (dessus à h = 1,205)
    reset()
    profile("quai_beton", [(-0.6, 0), (0, 0), (0, 1.199), (-0.6, 1.199)], "beton")
    profile("quai_corniere", [(0, 1.14), (0.006, 1.14), (0.006, 1.205), (-0.06, 1.205), (-0.06, 1.199), (0, 1.199)], "metal")
    export("quai")


# ------------------------------------------------------------------ objets à leur taille
def porte():
    # porte isoplane à deux panneaux, 0,90 x 2,10 m, 40 mm : montants 12 cm, traverses 15 / 20 cm, panneaux en creux de
    # 6 mm à bords biseautés. Repère : charnières à x = 0, porte jusqu'à x = 0,9 ; épaisseur centrée sur z = 0.
    reset()
    W, H, T = 0.90, 2.10, 0.040
    bm = bmesh.new()
    st, rb, rm, rt = 0.12, 0.20, 0.15, 0.15
    y0, y1 = -T / 2, T / 2
    cube(bm, 0, st, y0, y1, 0, H)
    cube(bm, W - st, W, y0, y1, 0, H)
    cube(bm, st, W - st, y0, y1, 0, rb)
    zm = 1.0
    cube(bm, st, W - st, y0, y1, zm - rm / 2, zm + rm / 2)
    cube(bm, st, W - st, y0, y1, H - rt, H)
    ob = new_obj("porte_cadre", bm, "peinture")
    bevel_obj(ob, 0.003)
    bm = bmesh.new()
    pi = 0.012
    for z0, z1 in ((rb, zm - rm / 2), (zm + rm / 2, H - rt)):
        cube(bm, st - 0.001, W - st + 0.001, -T / 2 + 0.006, T / 2 - 0.006, z0 - 0.001, z1 + 0.001)
    pan = new_obj("porte_panneaux", bm, "peinture")
    bevel_obj(pan, pi, 1)
    export("porte")


def poignee():
    # béquille de porte en inox des deux côtés, rosace Ø 52 mm ; repère : axe du carré à l'origine, porte de 40 mm
    reset()
    bm = bmesh.new()
    for sd in (-1, 1):
        cyl(bm, 0.026, sd * 0.020, sd * 0.028, 0.0, 0.0, 20, "y")      # rosace
        cyl(bm, 0.009, sd * 0.028, sd * 0.075, 0.0, 0.0, 12, "y")      # col
        cube(bm, -0.125, 0.0, sd * 0.062 - 0.008, sd * 0.062 + 0.008, -0.009, 0.009)   # levier vers l'intérieur de la porte
    ob = new_obj("poignee", bm, "inox", 40)
    bevel_obj(ob, 0.002, 1)
    export("poignee")


def butoir():
    # butoir de quai en caoutchouc 50 x 25 x 11 cm sur une platine, 4 boulons
    reset()
    bm = bmesh.new()
    cube(bm, -0.125, 0.125, -0.11, 0.0, 0.0, 0.5)
    ob = new_obj("butoir_bloc", bm, "caoutchouc")
    bevel_obj(ob, 0.012, 2)
    bm = bmesh.new()
    for x in (-0.09, 0.09):
        for z in (0.05, 0.45):
            cyl(bm, 0.014, -0.118, -0.112, x, z, 6, "y")
    new_obj("butoir_boulons", bm, "metal", 50)
    export("butoir")


def escalier():
    # volée droite de 10 marches : 17 cm de haut, 28 cm de giron, nez de marche de 2 cm ; largeur 1 m (étirée) sur X ;
    # on monte vers +Z (Godot) ; dessous en paillasse de béton de 15 cm
    pts = [(0, 0)]
    d, h = 0.0, 0.0
    for i in range(10):
        pts += [(d, h + 0.15), (d - 0.02, h + 0.15), (d - 0.02, h + 0.17)]
        h += 0.17
        d += 0.28
        pts.append((d, h))
    pts[-1] = (d - 0.02, h)        # palier : le dernier giron s'arrête au nu
    pts += [(d - 0.02, h - 0.18), (0.2, 0)]
    reset(); profile("escalier", pts, "beton", 1.0); export("escalier")


PIECES = [plinthe, moulure, chambranle, corniche, appui, profil_fenetre, profil_vitrine, rail_plafond, barreau,
          rideau_fer, quai, porte, poignee, butoir, escalier]

if __name__ == "__main__":
    import sys
    only = set(sys.argv[1:])
    for f in PIECES:
        if not only or f.__name__ in only:
            f()
