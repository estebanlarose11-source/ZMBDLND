# -*- coding: utf-8 -*-
"""
ZMBLAND - apparence finale des matières de la carte, d'après Content/Data/apparence_ue.json (calculé par Outils/apparence.py).

Trois matériaux maîtres :
  M_ZMB_Surface  opaque (zmb_import_carte.graphe) ;
  M_ZMB_Masque   découpé ou tramé, deux faces : herbes, grillages, panneaux, papiers, traces de sang, vitres sales, feu.
                 Le maître opaque dessinait tout le rectangle de l'image : d'où les plaques blanches et rouges au sol ;
  M_ZMB_Sol      chaussée et trottoirs de la ville : 4 surfaces à la vraie échelle, mélangées d'après une carte du sol
                 (feuilles mortes, bitume abîmé, peinture des passages piétons, pelouses), plaquées au monde.
Utilisé par zmb_import_carte.py (import complet) et zmb_reparer_visuel.py (carte déjà importée).
"""
import hashlib
import json
import os

import unreal

eal = unreal.EditorAssetLibrary
mel = unreal.MaterialEditingLibrary
at = unreal.AssetToolsHelpers.get_asset_tools()
MAITRES = "/Game/ZMB/Materiaux/Maitres"
INSTANCES = "/Game/ZMB/Materiaux/Instances/Carte"
FICHIER = os.path.join(unreal.Paths.project_content_dir(), "Data", "apparence_ue.json")
VERSION = 1                 # à augmenter quand un graphe change : les maîtres et les instances sont refaits
_table = None
_maitres = {}


def table():
    global _table
    if _table is None:
        with open(FICHIER, encoding="utf-8") as f:
            _table = json.load(f)
    return _table


def oublier():
    global _table
    _table = None
    _maitres.clear()


class Graphe:
    """Petites aides pour écrire un graphe de matériau sans répéter les mêmes lignes."""

    def __init__(self, m):
        self.m = m
        self.y = -1200

    def noeud(self, cls, x, **props):
        self.y += 90
        e = mel.create_material_expression(self.m, cls, x, self.y)
        for k, v in props.items():
            e.set_editor_property(k, v)
        return e

    def relier(self, a, sa, b, eb):
        if mel.connect_material_expressions(a, sa, b, eb) is False:
            raise RuntimeError("Graphe %s : liaison %s.%s impossible" % (self.m.get_name(), b.get_class().get_name(), eb))

    def op(self, cls, a, b, x=-300):
        n = self.noeud(cls, x)
        self.relier(a[0], a[1], n, "A")
        self.relier(b[0], b[1], n, "B")
        return (n, "")

    def mul(self, a, b, x=-300):
        return self.op(unreal.MaterialExpressionMultiply, a, b, x)

    def ajouter(self, a, b, x=-300):
        return self.op(unreal.MaterialExpressionAdd, a, b, x)

    def moins(self, a, b, x=-300):
        return self.op(unreal.MaterialExpressionSubtract, a, b, x)

    def melange(self, a, b, k, x=-200):
        n = self.noeud(unreal.MaterialExpressionLinearInterpolate, x)
        self.relier(a[0], a[1], n, "A")
        self.relier(b[0], b[1], n, "B")
        self.relier(k[0], k[1], n, "Alpha")
        return (n, "")

    def masque(self, a, canaux):
        n = self.noeud(unreal.MaterialExpressionComponentMask, -900, r="r" in canaux, g="g" in canaux, b="b" in canaux, a="a" in canaux)
        self.relier(a[0], a[1], n, "")
        return (n, "")

    def scalaire(self, nom, v):
        return (self.noeud(unreal.MaterialExpressionScalarParameter, -1300, parameter_name=nom, default_value=v), "")

    def vecteur(self, nom, v):
        return (self.noeud(unreal.MaterialExpressionVectorParameter, -1300, parameter_name=nom, default_value=unreal.LinearColor(*v)), "")

    def constante(self, v):
        return (self.noeud(unreal.MaterialExpressionConstant, -1000, r=v), "")

    def texture(self, nom, uv, genre="couleur", partage=False):
        S = unreal.MaterialSamplerType
        n = self.noeud(unreal.MaterialExpressionTextureSampleParameter2D, -800, parameter_name=nom)
        if genre == "relief":
            n.set_editor_property("sampler_type", S.SAMPLERTYPE_NORMAL)
            n.set_editor_property("texture", eal.load_asset("/Engine/EngineMaterials/DefaultNormal"))
        else:
            if genre == "lineaire":
                n.set_editor_property("sampler_type", S.SAMPLERTYPE_LINEAR_COLOR)
            n.set_editor_property("texture", eal.load_asset("/Engine/EngineResources/WhiteSquareTexture"))
        if partage:
            n.set_editor_property("sampler_source", unreal.SamplerSourceMode.SSM_WRAP_WORLD_GROUP_SETTINGS)
        self.relier(uv[0], uv[1], n, "UVs")
        return n

    def sortie(self, a, prop):
        if mel.connect_material_property(a[0], a[1], getattr(unreal.MaterialProperty, prop)) is False:
            raise RuntimeError("Graphe %s : sortie %s impossible" % (self.m.get_name(), prop))


def usages(m):
    """Permet Nanite et les instances multiples aussi dans le jeu empaqueté (l'éditeur ne les coche qu'à la demande)."""
    for u in ("MATUSAGE_NANITE", "MATUSAGE_INSTANCED_STATIC_MESHES"):
        try:
            mel.set_material_usage(m, getattr(unreal.MaterialUsage, u))
        except Exception as ex:   # noqa: BLE001
            unreal.log_warning("ZMB apparence : usage %s non coché sur %s (%s)" % (u, m.get_name(), ex))


def graphe_masque(m):
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
    m.set_editor_property("two_sided", True)
    m.set_editor_property("opacity_mask_clip_value", 0.4)
    g = Graphe(m)
    uv = g.mul((g.noeud(unreal.MaterialExpressionTextureCoordinate, -1500), ""), g.scalaire("EchelleUV", 1.0), -1200)
    # feu : 4 × 4 images à 14 par seconde (Anime = 1) ; sinon les UV du maillage
    t = (g.noeud(unreal.MaterialExpressionTime, -1700), "")
    im = g.noeud(unreal.MaterialExpressionFloor, -1500)
    g.relier(*g.mul(t, g.constante(14.0)), im, "")
    im = (im, "")
    ligne = g.noeud(unreal.MaterialExpressionFloor, -1300)
    g.relier(*g.mul(im, g.constante(0.25)), ligne, "")
    dec = g.noeud(unreal.MaterialExpressionAppendVector, -1200)
    g.relier(im[0], "", dec, "A")
    g.relier(ligne, "", dec, "B")
    uvf = g.mul(g.ajouter((g.noeud(unreal.MaterialExpressionTextureCoordinate, -1500), ""), (dec, "")), g.constante(0.25))
    uv = g.melange(uv, uvf, g.scalaire("Anime", 0.0), -1000)
    bc = g.texture("BC", uv)
    n = g.texture("N", uv, "relief")
    vc = (g.noeud(unreal.MaterialExpressionVertexColor, -900), "")
    blanc = (g.noeud(unreal.MaterialExpressionConstant3Vector, -900, constant=unreal.LinearColor(1, 1, 1, 1)), "")
    teinte = g.vecteur("Teinte", (1, 1, 1, 1))
    c = g.mul(g.mul((bc, "RGB"), teinte), g.melange(blanc, vc, g.scalaire("UtiliserSommets", 0.0)))
    g.sortie(c, "MP_BASE_COLOR")
    # Unreal retourne la normale au dos d'une matière deux faces : la moitié des touffes d'herbe étaient noires (NormaleFixe = 1)
    signe = g.melange(g.constante(1.0), (g.noeud(unreal.MaterialExpressionTwoSidedSign, -900), ""), g.scalaire("NormaleFixe", 0.0))
    g.sortie(g.mul((n, "RGB"), signe), "MP_NORMAL")
    g.sortie(g.scalaire("Rugosite", 0.9), "MP_ROUGHNESS")
    g.sortie(g.scalaire("Metal", 0.0), "MP_METALLIC")
    g.sortie(g.mul(g.mul((bc, "RGB"), g.vecteur("Emission", (0, 0, 0, 1))), g.scalaire("EmissionForce", 0.0)), "MP_EMISSIVE_COLOR")
    alpha = g.mul((bc, "A"), g.scalaire("Opacite", 1.0))
    # tramage : une trace de sang ou une vitre à 60 % s'affiche un pixel sur deux ou trois, lissé par l'anticrénelage
    trame = alpha
    fn = eal.load_asset("/Engine/Functions/Engine_MaterialFunctions02/Utility/DitherTemporalAA")
    if fn:
        appel = g.noeud(unreal.MaterialExpressionMaterialFunctionCall, -500, material_function=fn)
        try:
            g.relier(alpha[0], "", appel, "Alpha Threshold")
            trame = (appel, "")
        except RuntimeError as ex:
            unreal.log_warning("ZMB apparence : tramage indisponible (%s), découpe simple" % ex)
    g.sortie(g.melange(alpha, trame, g.scalaire("Tramage", 0.0)), "MP_OPACITY_MASK")


def graphe_sol(m):
    m.set_editor_property("tangent_space_normal", False)
    g = Graphe(m)
    p = g.mul(g.masque((g.noeud(unreal.MaterialExpressionWorldPosition, -1700), ""), "rg"), g.constante(0.01))    # mètres : x est, y sud
    boite = g.vecteur("Boite", (0, 0, 1, 1))
    taille = g.noeud(unreal.MaterialExpressionAppendVector, -1100)
    g.relier(boite[0], "B", taille, "A")
    g.relier(boite[0], "A", taille, "B")
    carte = g.texture("Carte", g.mul(g.moins(p, g.masque(boite, "rg")), (taille, "")), "lineaire")
    met = g.vecteur("Metres", (1, 1, 1, 1))         # répétitions par mètre des surfaces A, B, C, D
    uv = {s: g.mul(p, (met[0], c)) for s, c in zip("ABCD", "RGBA")}
    bc = {s: g.texture(s + "_BC", uv[s], partage=True) for s in "ABCD"}
    nn = {s: g.texture(s + "_N", uv[s], "relief", True) for s in "ABCD"}
    rug = g.texture("A_ORM", uv["A"], "lineaire", True)
    coul = {"A": (bc["A"], "RGB")}
    for s in "BCD":
        coul[s] = g.mul((bc[s], "RGB"), g.vecteur("Teinte" + s, (1, 1, 1, 1)))
    c, n = coul["A"], (nn["A"], "RGB")
    for s, canal in (("B", "G"), ("D", "B"), ("C", "R")):
        c = g.melange(c, coul[s], (carte, canal))
        n = g.melange(n, (nn[s], "RGB"), (carte, canal))
    g.sortie(g.mul(g.mul(c, g.mul((carte, "A"), g.constante(2.0))), g.vecteur("Teinte", (1, 1, 1, 1))), "MP_BASE_COLOR")
    # relief au format DirectX, sol plat : rouge vers l'est, vert vers le sud = les axes d'Unreal
    vn = (g.noeud(unreal.MaterialExpressionVertexNormalWS, -500), "")
    plat = g.noeud(unreal.MaterialExpressionAppendVector, -400)
    g.relier(*g.masque(n, "rg"), plat, "A")
    g.relier(*g.constante(0.0), plat, "B")
    norm = g.noeud(unreal.MaterialExpressionNormalize, -200)
    g.relier(*g.ajouter(vn, (plat, "")), norm, "VectorInput")
    g.sortie((norm, ""), "MP_NORMAL")
    r = g.noeud(unreal.MaterialExpressionLinearInterpolate, -200, const_a=0.8, const_b=0.96)
    g.relier(rug, "G", r, "Alpha")
    g.sortie((r, ""), "MP_ROUGHNESS")
    g.sortie(g.constante(0.35), "MP_SPECULAR")


def maitre(genre, C):
    """genre : surface | masque | sol. C : le module zmb_import_carte."""
    if genre == "surface":
        return C.maitre()
    if genre in _maitres:
        return _maitres[genre]
    nom = {"masque": "M_ZMB_Masque", "sol": "M_ZMB_Sol"}[genre]
    chemin = MAITRES + "/" + nom
    faits = C.reprise().setdefault("maitres", {})
    if eal.does_asset_exist(chemin):
        m = eal.load_asset(chemin)
        if faits.get(nom) == VERSION:
            _maitres[genre] = m
            return m
        mel.delete_all_material_expressions(m)
    else:
        m = at.create_asset(nom, MAITRES, unreal.Material, unreal.MaterialFactoryNew())
    {"masque": graphe_masque, "sol": graphe_sol}[genre](m)
    usages(m)
    mel.recompile_material(m)
    if not eal.save_loaded_asset(m):
        raise RuntimeError("Sauvegarde impossible : " + chemin)
    faits[nom] = VERSION
    C.ecrire_reprise()
    C.log("matériau maître fait : " + nom)
    _maitres[genre] = m
    return m


def _texture(ref, genre, C):
    if not ref:
        return None
    if ref.startswith("v4:"):
        import zmb_textures_v4 as V
        jeu = _texture.v4.get(ref)
        if jeu is None:
            jeu = _texture.v4[ref] = V.jeu_de_textures(ref[3:], False) or {}
        return jeu.get({"bc": "BC", "n": "N", "orm": "ORM", "carte": "ORM"}[genre])
    return C.texture(ref, "orm" if genre == "carte" else genre, False)


_texture.v4 = {}


def instance(cle, C):
    """Crée ou met à jour MI_<clé> d'après la table. None si la clé n'y est pas."""
    s = table().get(cle)
    if s is None:
        return None
    nom = "MI_" + C.nom_propre(cle)
    chemin = INSTANCES + "/" + nom
    marque = "%d:%s" % (VERSION, hashlib.md5(json.dumps(s, sort_keys=True).encode()).hexdigest())
    faits = C.reprise().setdefault("apparence", {})
    existe = eal.does_asset_exist(chemin)
    if existe and faits.get(cle) == marque:
        return eal.load_asset(chemin)
    mi = eal.load_asset(chemin) if existe else at.create_asset(
        nom, INSTANCES, unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
    genre = s["maitre"]
    mel.set_material_instance_parent(mi, maitre(genre, C))
    mel.clear_all_material_instance_parameters(mi)
    complet = True

    def tex(param, ref, k):
        nonlocal complet
        if not ref:
            return
        tx = _texture(ref, k, C)
        if tx is None or not mel.set_material_instance_texture_parameter_value(mi, param, tx):
            C.avert("%s : texture %s non posée (%s)" % (nom, param, ref))
            complet = False

    def vec(param, v):
        mel.set_material_instance_vector_parameter_value(mi, param, unreal.LinearColor(*(list(v) + [1.0] * (4 - len(v)))))

    def sca(param, v):
        mel.set_material_instance_scalar_parameter_value(mi, param, float(v))

    vec("Teinte", s.get("teinte", [1, 1, 1]))
    if genre == "sol":
        p = s["params"]
        b = p["boite"]
        tex("Carte", p["carte"], "carte")
        vec("Boite", [b[0], b[1], 1.0 / (b[2] - b[0]), 1.0 / (b[3] - b[1])])
        vec("Metres", [1.0 / v for v in p["metres"]])
        for k in "abcd":
            if p.get(k):
                tex(k.upper() + "_BC", "sol/%s_diff.jpg" % p[k], "bc")
                tex(k.upper() + "_N", "sol/%s_nor.jpg" % p[k], "n")
            if k != "a":
                vec("Teinte" + k.upper(), p["teinte_" + k])
        tex("A_ORM", "sol/%s_arm.jpg" % p["a"], "orm")
    else:
        tex("BC", s.get("bc"), "bc")
        tex("N", s.get("n"), "n")
        sca("Rugosite", s.get("rug", 0.9))
        sca("Metal", s.get("metal", 0.0))
        sca("EchelleUV", s.get("ech", 1.0))
        sca("UtiliserSommets", 1.0 if s.get("sommets") else 0.0)
        if s.get("emission"):
            force = max(max(s["emission"]), 1e-3)
            vec("Emission", [v / force for v in s["emission"]])
            sca("EmissionForce", force)
        if genre == "surface":
            tex("ORM", s.get("orm"), "orm")
        else:
            sca("Opacite", s.get("opacite", 1.0))
            sca("Tramage", 1.0 if s.get("tramage") else 0.0)
            sca("NormaleFixe", 1.0 if s.get("normale_fixe") else 0.0)
            sca("Anime", 1.0 if s.get("anime") else 0.0)
    o = mi.get_editor_property("base_property_overrides")
    double = bool(s.get("double")) and genre == "surface"
    o.set_editor_property("override_two_sided", double)
    o.set_editor_property("two_sided", double)
    mi.set_editor_property("base_property_overrides", o)
    mel.update_material_instance(mi)
    if not eal.save_loaded_asset(mi, only_if_is_dirty=False):
        raise RuntimeError("Sauvegarde impossible : " + chemin)
    if complet:
        faits[cle] = marque
        C.ecrire_reprise()
    return mi


def appliquer_tout(C, avancer=None):
    """Toutes les matières de la table (aussi celles que seul le C++ charge : portes, meubles, quartiers)."""
    oublier()
    n = 0
    for cle in sorted(table()):
        if avancer:
            avancer(cle)
        if instance(cle, C):
            n += 1
        if n % 25 == 0:
            C.pause_import(True)
    C.log("apparence : %d matières à jour" % n)
    return n
