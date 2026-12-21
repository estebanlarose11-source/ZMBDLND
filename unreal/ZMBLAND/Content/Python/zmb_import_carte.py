# -*- coding: utf-8 -*-
"""
ZMBLAND - La Brèche, lot U1 : pose la carte dans la carte Unreal /Game/ZMB/Cartes/L_LaBreche.

Dans l'éditeur, après zmb_setup_projet.py : Outils > Exécuter un script Python... > Content/Python/zmb_import_carte.py
(long la première fois : plusieurs centaines de fichiers à importer ; les fois suivantes, seul ce qui manque est importé).

Entrée : unreal/Import/Carte (décor en glTF + layout_ue.json, repère carte) et unreal/Import/Textures.
  1. calibrage : importe un triangle connu et mesure comment l'import glTF d'Unreal a tourné les axes et changé
     l'échelle, pour poser ensuite chaque chose exactement à ses coordonnées du repère carte (même règle que ZCoord.h) ;
  2. matières : un matériau maître M_ZMB_Surface, puis une instance par matière (bibliothèque materiaux.json,
     matières anonymes de layout_ue.json) avec ses textures ;
  3. morceaux : la géométrie faite par le code (murs, sols, maisons, rues…), Nanite, collision fine ;
  4. modèles : les modèles posés (registre assets_ue.json : un modèle de la direction artistique remplace le modèle
     provisoire dès que son chemin est rempli) ;
  5. instances multiples (herbes, papiers, kit), lumières ; sauvegarde.

Relancer le script repose tout (les acteurs posés portent l'étiquette « zmb_carte ») ; il ne réimporte pas ce qui
existe déjà, sauf avec run(reimporter=True).
"""
import json
import math
import os
import sys

import unreal

CARTE = "/Game/ZMB/Cartes/L_LaBreche"
IMPORT = os.path.normpath(os.path.join(unreal.Paths.project_dir(), "..", "Import"))
DOSSIER_CARTE = os.path.join(IMPORT, "Carte")
DOSSIER_TEX = os.path.join(IMPORT, "Textures")
DATA = os.path.join(unreal.Paths.project_content_dir(), "Data")
DEST = "/Game/ZMB/_Import"
TAG = "zmb_carte"

at = unreal.AssetToolsHelpers.get_asset_tools()
eal = unreal.EditorAssetLibrary
mel = unreal.MaterialEditingLibrary

journal = []


def log(msg):
    journal.append(msg)
    unreal.log("ZMB carte : " + msg)


def avert(msg):
    journal.append("ATTENTION " + msg)
    unreal.log_warning("ZMB carte : " + msg)


def nom_propre(s):
    return "".join(c if c.isalnum() else "_" for c in s)


# ------------------------------------------------------------------------------------------------- import de fichiers
REPRISE = os.path.join(unreal.Paths.project_saved_dir(), "ZMB_reprise.json")
_reprise = None
_depuis_pause = 0
PAUSE_TOUS = 8          # imports entre deux pauses (compilations finies, mémoire libérée)


def reprise():
    """Saved/ZMB_reprise.json : le fichier en cours d'import et le nombre de plantages par fichier.
    Si Unreal plante pendant un import, « en_cours » reste écrit : au lancement suivant, le dossier de ce fichier
    (peut-être à moitié écrit) est effacé puis refait ; après 2 plantages sur le même fichier, il est sauté (ATTENTION
    dans le rapport) pour que le reste de l'import passe quand même."""
    global _reprise
    if _reprise is None:
        try:
            with open(REPRISE, encoding="utf-8") as f:
                _reprise = json.load(f)
        except (OSError, ValueError):
            _reprise = {}
        _reprise.setdefault("plantages", {})
        cours = _reprise.pop("en_cours", None)
        if cours:
            n = _reprise["plantages"].get(cours["fichier"], 0) + 1
            _reprise["plantages"][cours["fichier"]] = n
            avert("Unreal s'est arrêté pendant l'import de %s (%d fois) : son dossier %s est refait"
                  % (cours["fichier"], n, cours["dossier"]))
            if eal.does_directory_exist(cours["dossier"]):
                eal.delete_directory(cours["dossier"])
            ecrire_reprise()
    return _reprise


_refaire = None


def _rel(fichier):
    return os.path.relpath(os.path.normpath(fichier), IMPORT).replace(os.sep, "/")


def a_refaire(fichier):
    """Vrai si ce fichier source a été corrigé (Import/REIMPORTER.json) et que l'import du projet date d'avant."""
    global _refaire
    if _refaire is None:
        try:
            with open(os.path.join(IMPORT, "REIMPORTER.json"), encoding="utf-8") as f:
                _refaire = set(json.load(f)["fichiers"])
        except (OSError, ValueError, KeyError):
            _refaire = set()
    rel = _rel(fichier)
    return rel in _refaire and os.path.isfile(fichier) and \
        reprise().setdefault("sources", {}).get(rel) != os.path.getsize(fichier)


def importe_ok(fichier):
    """Note la taille du fichier source importé (pour a_refaire)."""
    if os.path.isfile(fichier):
        reprise().setdefault("sources", {})[_rel(fichier)] = os.path.getsize(fichier)
        ecrire_reprise()


def ecrire_reprise():
    with open(REPRISE + ".tmp", "w", encoding="utf-8") as f:
        json.dump(_reprise, f, ensure_ascii=False, indent=1)
    os.replace(REPRISE + ".tmp", REPRISE)


def attendre_zmb(liberer):
    """Utiliser la fonction réfléchie si le wrapper Python généré manque."""
    fn = getattr(unreal.ZEditorOutils, "attendre_compilation", None)
    if callable(fn):
        return fn(liberer)
    try:
        objet = unreal.get_default_object(unreal.ZEditorOutils)
        return objet.call_method("AttendreCompilation", (liberer,))
    except Exception as exc:
        raise RuntimeError("Diagnostic v2 : appel C++ AttendreCompilation impossible : " + str(exc)) from exc


def pause_import(forcer=False):
    """Laisse Unreal finir ses compilations (textures, Nanite, shaders) et libérer la mémoire avant la suite."""
    global _depuis_pause
    _depuis_pause += 1
    if not forcer and _depuis_pause < PAUSE_TOUS:
        return
    _depuis_pause = 0
    attendre_zmb(True)


def texture_valide(tx):
    """Une texture importée vide (image illisible, WebP) fait planter le rendu : on la refuse.
    Une taille 0 peut aussi être une texture encore en compilation : on attend la fin des compilations avant de juger."""
    def taille():
        try:
            return tx.blueprint_get_size_x() > 0 and tx.blueprint_get_size_y() > 0
        except Exception:   # noqa: BLE001
            return False
    if taille():
        return True
    attendre_zmb(False)
    return taille()


def importer(fichier, dossier, reimporter=False, classe=None):
    """Importe un fichier dans `dossier` (un dossier par fichier) ; renvoie le premier asset de la classe voulue."""
    r = reprise()
    if not reimporter and a_refaire(fichier):
        log("refait (fichier source corrigé) : " + fichier)
        reimporter = True
    if not reimporter and eal.does_directory_exist(dossier):
        for p in eal.list_assets(dossier, recursive=True, include_folder=False):
            a = eal.load_asset(p)
            if classe is None or isinstance(a, classe):
                return a
    if r["plantages"].get(fichier, 0) >= 2:
        avert("sauté (Unreal a planté 2 fois sur ce fichier ; effacer Saved/ZMB_reprise.json pour réessayer) : "
              + fichier)
        return None
    trace_import(fichier)
    r["en_cours"] = {"fichier": fichier, "dossier": dossier}
    ecrire_reprise()
    t = unreal.AssetImportTask()
    t.set_editor_property("filename", fichier)
    t.set_editor_property("destination_path", dossier)
    t.set_editor_property("automated", True)
    t.set_editor_property("replace_existing", True)
    t.set_editor_property("save", True)
    at.import_asset_tasks([t])
    trouve = None
    for p in t.get_editor_property("imported_object_paths") or []:
        a = eal.load_asset(p)
        if isinstance(a, unreal.Texture2D) and not texture_valide(a):
            avert("texture vide après import (image illisible ?) : %s dans %s" % (p, fichier))
            if classe is unreal.Texture2D:
                continue
        if a and (classe is None or isinstance(a, classe)) and trouve is None:
            trouve = a
    r.pop("en_cours", None)
    r["plantages"].pop(fichier, None)
    if trouve is not None:
        importe_ok(fichier)
    ecrire_reprise()
    if trouve is None:
        avert("import sans résultat : %s" % fichier)
    pause_import()
    return trouve


# -------------------------------------------------------------------------------------------------------- calibrage
S = [[100.0, 0.0, 0.0], [0.0, 0.0, 100.0], [0.0, 100.0, 0.0]]   # repère carte (m, Y en haut) -> Unreal (cm, Z en haut)
C_INV = None


def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def calibrer(reimporter):
    """L'import met un sommet v du glTF en C·v (repère du maillage Unreal). On mesure C sur le triangle (1,0,0),(0,2,0),
    (0,0,3) : sur chaque axe Unreal, la valeur extrême dit quel axe du glTF y est arrivé, avec quel signe et quelle
    échelle."""
    global C_INV
    m = importer(os.path.join(DOSSIER_CARTE, "calibrage.glb"), DEST + "/Calibrage", reimporter, unreal.StaticMesh)
    if m is None:
        raise RuntimeError("calibrage impossible : calibrage.glb ne s'importe pas")
    b = m.get_bounding_box()
    mn = [b.min.x, b.min.y, b.min.z]
    mx = [b.max.x, b.max.y, b.max.z]
    vals = []
    for j in range(3):
        if abs(mn[j]) > 1e-2 and abs(mx[j]) > 1e-2:
            avert("le maillage de calibrage a été recentré par l'import (axe %d : %.2f..%.2f) : désactiver « pivot au "
                  "centre » dans les réglages d'import glTF" % (j, mn[j], mx[j]))
        vals.append(mx[j] if abs(mx[j]) >= abs(mn[j]) else mn[j])
    f = min(abs(v) for v in vals)
    if f < 1e-6:
        raise RuntimeError("Calibrage GLB dégénéré : %s" % vals)
    C = [[0.0] * 3 for _ in range(3)]
    pris = set()
    for j, v in enumerate(vals):
        i = int(round(abs(v) / f)) - 1
        if i not in (0, 1, 2) or i in pris:
            raise RuntimeError("calibrage incohérent : %s" % vals)
        pris.add(i)
        C[j][i] = math.copysign(f, v)
    C_INV = [[C[j][i] / (f * f) for j in range(3)] for i in range(3)]   # C est f × permutation signée
    det = (C[0][0] * (C[1][1] * C[2][2] - C[1][2] * C[2][1]) - C[0][1] * (C[1][0] * C[2][2] - C[1][2] * C[2][0])
           + C[0][2] * (C[1][0] * C[2][1] - C[1][1] * C[2][0]))
    log("calibrage : import glTF = %s (échelle %.0f, %s)" % (C, f, "repère inversé" if det < 0 else "MIROIR"))


def transform_ue(t):
    """12 nombres du repère carte (base en colonnes x, y, z puis origine) -> unreal.Transform posant un maillage importé."""
    B = [[t[c * 3 + r] for c in range(3)] for r in range(3)]
    M = mat_mul(mat_mul(S, B), C_INV)
    o = [t[9], t[10], t[11]]
    loc = unreal.Vector(o[0] * 100.0, o[2] * 100.0, o[1] * 100.0)
    cols = [[M[r][c] for r in range(3)] for c in range(3)]
    sc = [math.sqrt(sum(x * x for x in col)) or 1e-6 for col in cols]
    R = [[cols[c][r] / sc[c] for c in range(3)] for r in range(3)]
    det = (R[0][0] * (R[1][1] * R[2][2] - R[1][2] * R[2][1]) - R[0][1] * (R[1][0] * R[2][2] - R[1][2] * R[2][0])
           + R[0][2] * (R[1][0] * R[2][1] - R[1][1] * R[2][0]))
    if det < 0:
        sc[0] = -sc[0]
        for r in range(3):
            R[r][0] = -R[r][0]
    tr = R[0][0] + R[1][1] + R[2][2]
    if tr > 0:
        s = math.sqrt(tr + 1.0) * 2
        w, x, y, z = 0.25 * s, (R[2][1] - R[1][2]) / s, (R[0][2] - R[2][0]) / s, (R[1][0] - R[0][1]) / s
    elif R[0][0] > R[1][1] and R[0][0] > R[2][2]:
        s = math.sqrt(1.0 + R[0][0] - R[1][1] - R[2][2]) * 2
        w, x, y, z = (R[2][1] - R[1][2]) / s, 0.25 * s, (R[0][1] + R[1][0]) / s, (R[0][2] + R[2][0]) / s
    elif R[1][1] > R[2][2]:
        s = math.sqrt(1.0 + R[1][1] - R[0][0] - R[2][2]) * 2
        w, x, y, z = (R[0][2] - R[2][0]) / s, (R[0][1] + R[1][0]) / s, 0.25 * s, (R[1][2] + R[2][1]) / s
    else:
        s = math.sqrt(1.0 + R[2][2] - R[0][0] - R[1][1]) * 2
        w, x, y, z = (R[1][0] - R[0][1]) / s, (R[0][2] + R[2][0]) / s, (R[1][2] + R[2][1]) / s, 0.25 * s
    out = unreal.Transform()
    out.translation = loc
    out.rotation = unreal.Quat(x, y, z, w)
    out.scale3d = unreal.Vector(sc[0], sc[1], sc[2])
    return out


IDENTITE = [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]


# --------------------------------------------------------------------------------------------------------- matières
MAITRE = "/Game/ZMB/Materiaux/Maitres/M_ZMB_Surface"
_tex_cache = {}


# Les chemins des PNG sont lus dans le layout, y compris pour un ancien export WebP.
CLES_PNG = (
    "anon_2dbbd227", "anon_301f7d90", "anon_330da288", "anon_35714df1",
    "anon_3ac31e52", "anon_3cb0cfc5", "anon_4202a026", "anon_42892e0b",
    "anon_472a458c", "anon_565f9497", "anon_61278fb4",
)


def chemin_png(rel):
    if rel and rel.lower().endswith(".webp"):
        return rel[:-5] + ".png"
    return rel


def verifier_png(layout):
    """Contrôler les sources avant toute modification du niveau."""
    sources = set()
    erreurs = []
    for cle, mat in layout["matieres"].items():
        for champ in ("tex", "tex_n"):
            valeur = mat.get(champ)
            if valeur and (cle in CLES_PNG or valeur.lower().endswith(".webp")):
                sources.add(chemin_png(res_vers_rel(valeur) or valeur))
    for source in layout.get("textures", []):
        if source.lower().endswith(".webp"):
            sources.add(chemin_png(res_vers_rel(source) or source))
    for rel in sorted(sources):
        try:
            with open(os.path.join(DOSSIER_TEX, rel), "rb") as f:
                debut = f.read(24)
            if not debut.startswith(b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR") or len(debut) != 24:
                erreurs.append(rel + " (PNG invalide ou pointeur Git LFS)")
        except OSError as exc:
            erreurs.append(rel + " : " + str(exc))
    if erreurs:
        raise RuntimeError("Import arrêté avant modification de la carte. Vérifier la branche ue5 et Pull origin :\n"
                           + "\n".join(erreurs))
    log("Contrôle PNG : %d fichiers vérifiés dans %s" % (len(sources), DOSSIER_TEX))


def appliquer_png(mi, cle, mat):
    """Réparer les deux paramètres concernés sans changer les réglages de l'artiste."""
    total = 0
    for champ, genre, param in (("tex", "bc", "BC"), ("tex_n", "n", "N")):
        if not mat.get(champ):
            continue
        rel = chemin_png(res_vers_rel(mat[champ]))
        tx = texture(rel, genre, False)
        if not tx or not mel.set_material_instance_texture_parameter_value(mi, param, tx):
            raise RuntimeError("Texture non affectée : %s / %s / %s" % (cle, param, rel))
        total += 1
    mel.update_material_instance(mi)
    if not eal.save_loaded_asset(mi, only_if_is_dirty=False):
        raise RuntimeError("Sauvegarde impossible : " + mi.get_path_name())
    return total


def texture(rel, kind, reimporter):
    """rel : chemin sous Import/Textures (ex. ph/tex/Concrete034_diff.jpg). kind : bc | n | orm."""
    rel = chemin_png(rel)
    if not rel:
        return None
    if rel in _tex_cache:
        return _tex_cache[rel]
    f = os.path.join(DOSSIER_TEX, rel)
    if not os.path.exists(f):
        _tex_cache[rel] = None
        return None
    dossier = "/Game/ZMB/Textures/Import/" + nom_propre(os.path.splitext(rel)[0])
    tx = importer(f, dossier, reimporter, unreal.Texture2D)
    if tx and kind == "bc" and rel.lower().endswith(".png") and (
            tx.get_editor_property("compression_settings") == unreal.TextureCompressionSettings.TC_NORMALMAP):
        # Interchange peut détecter une normale pour une image de couleur.
        tx.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_DEFAULT)
        tx.set_editor_property("srgb", True)
        eal.save_loaded_asset(tx)
    if tx and kind in ("n", "orm"):
        if tx.get_editor_property("srgb"):
            tx.set_editor_property("srgb", False)
        if kind == "n":
            if tx.get_editor_property("compression_settings") != unreal.TextureCompressionSettings.TC_NORMALMAP:
                tx.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_NORMALMAP)
            opengl = not rel.startswith("sol/")                  # sol/ : relief DirectX ; le reste : OpenGL (glTF)
            if tx.get_editor_property("flip_green_channel") != opengl:
                tx.set_editor_property("flip_green_channel", opengl)
        else:
            voulu = unreal.TextureCompressionSettings.TC_BC7 if rel.endswith(("chaussee.png", "trottoir.png")) \
                else unreal.TextureCompressionSettings.TC_MASKS              # carte du sol : 4 canaux
            if tx.get_editor_property("compression_settings") != voulu:
                tx.set_editor_property("compression_settings", voulu)
        eal.save_loaded_asset(tx)
    _tex_cache[rel] = tx
    return tx


def maitre():
    """Matériau maître : couleur = BC × Teinte (× couleur des sommets si UtiliserSommets), relief N, ORM (occlusion,
    rugosité, métal) multipliés par Rugosite et Metal, émission. Les UV sont déjà cuites par l'export ; EchelleUV
    (1 par défaut) les multiplie, pour qu'une texture d'une autre taille réelle garde la bonne taille à l'écran.
    Un maître d'avant EchelleUV est refait sur place (les instances gardent leurs réglages)."""
    if eal.does_asset_exist(MAITRE):
        m = eal.load_asset(MAITRE)
        if "EchelleUV" in [str(x) for x in mel.get_scalar_parameter_names(m)]:
            return m
        mel.delete_all_material_expressions(m)
        graphe(m)
        log("matériau maître refait (EchelleUV)")
        return m
    m = at.create_asset("M_ZMB_Surface", "/Game/ZMB/Materiaux/Maitres", unreal.Material, unreal.MaterialFactoryNew())
    graphe(m)
    log("matériau maître créé")
    return m


def graphe(m):
    blanc = eal.load_asset("/Engine/EngineResources/WhiteSquareTexture")
    plat = normale_neutre()
    E = unreal

    def expr(cls, x, y):
        return mel.create_material_expression(m, cls, x, y)

    uv = expr(E.MaterialExpressionTextureCoordinate, -1400, 300)
    ech = expr(E.MaterialExpressionScalarParameter, -1400, 420)
    ech.set_editor_property("parameter_name", "EchelleUV")
    ech.set_editor_property("default_value", 1.0)
    uvs = expr(E.MaterialExpressionMultiply, -1150, 340)
    mel.connect_material_expressions(uv, "", uvs, "A")
    mel.connect_material_expressions(ech, "", uvs, "B")

    bc = expr(E.MaterialExpressionTextureSampleParameter2D, -900, -300)
    bc.set_editor_property("parameter_name", "BC")
    bc.set_editor_property("texture", blanc)
    teinte = expr(E.MaterialExpressionVectorParameter, -900, -50)
    teinte.set_editor_property("parameter_name", "Teinte")
    teinte.set_editor_property("default_value", E.LinearColor(1, 1, 1, 1))
    vc = expr(E.MaterialExpressionVertexColor, -900, 100)
    use_vc = expr(E.MaterialExpressionScalarParameter, -900, 250)
    use_vc.set_editor_property("parameter_name", "UtiliserSommets")
    un = expr(E.MaterialExpressionConstant3Vector, -700, 100)
    un.set_editor_property("constant", E.LinearColor(1, 1, 1, 1))
    lerp = expr(E.MaterialExpressionLinearInterpolate, -500, 120)
    mel.connect_material_expressions(un, "", lerp, "A")
    mel.connect_material_expressions(vc, "", lerp, "B")
    mel.connect_material_expressions(use_vc, "", lerp, "Alpha")
    mul1 = expr(E.MaterialExpressionMultiply, -500, -200)
    mel.connect_material_expressions(bc, "RGB", mul1, "A")
    mel.connect_material_expressions(teinte, "", mul1, "B")
    mul2 = expr(E.MaterialExpressionMultiply, -300, -150)
    mel.connect_material_expressions(mul1, "", mul2, "A")
    mel.connect_material_expressions(lerp, "", mul2, "B")
    mel.connect_material_property(mul2, "", E.MaterialProperty.MP_BASE_COLOR)

    n = expr(E.MaterialExpressionTextureSampleParameter2D, -900, 400)
    n.set_editor_property("parameter_name", "N")
    n.set_editor_property("sampler_type", E.MaterialSamplerType.SAMPLERTYPE_NORMAL)
    n.set_editor_property("texture", plat)
    mel.connect_material_property(n, "RGB", E.MaterialProperty.MP_NORMAL)

    orm = expr(E.MaterialExpressionTextureSampleParameter2D, -900, 700)
    orm.set_editor_property("parameter_name", "ORM")
    orm.set_editor_property("sampler_type", E.MaterialSamplerType.SAMPLERTYPE_LINEAR_COLOR)
    orm.set_editor_property("texture", blanc)
    rug = expr(E.MaterialExpressionScalarParameter, -700, 850)
    rug.set_editor_property("parameter_name", "Rugosite")
    rug.set_editor_property("default_value", 0.9)
    met = expr(E.MaterialExpressionScalarParameter, -700, 950)
    met.set_editor_property("parameter_name", "Metal")
    mr = expr(E.MaterialExpressionMultiply, -400, 750)
    mel.connect_material_expressions(orm, "G", mr, "A")
    mel.connect_material_expressions(rug, "", mr, "B")
    mel.connect_material_property(mr, "", E.MaterialProperty.MP_ROUGHNESS)
    mm = expr(E.MaterialExpressionMultiply, -400, 900)
    mel.connect_material_expressions(orm, "B", mm, "A")
    mel.connect_material_expressions(met, "", mm, "B")
    mel.connect_material_property(mm, "", E.MaterialProperty.MP_METALLIC)
    mel.connect_material_property(orm, "R", E.MaterialProperty.MP_AMBIENT_OCCLUSION)

    em = expr(E.MaterialExpressionVectorParameter, -700, 1100)
    em.set_editor_property("parameter_name", "Emission")
    em.set_editor_property("default_value", E.LinearColor(0, 0, 0, 1))
    emk = expr(E.MaterialExpressionScalarParameter, -700, 1250)
    emk.set_editor_property("parameter_name", "EmissionForce")
    emm = expr(E.MaterialExpressionMultiply, -400, 1150)
    mel.connect_material_expressions(em, "", emm, "A")
    mel.connect_material_expressions(emk, "", emm, "B")
    mel.connect_material_property(emm, "", E.MaterialProperty.MP_EMISSIVE_COLOR)

    for t in (bc, n, orm):
        mel.connect_material_expressions(uvs, "", t, "UVs")

    mel.recompile_material(m)
    eal.save_loaded_asset(m)


def couleur(c, defaut=(1, 1, 1)):
    if isinstance(c, str) and c.startswith("#") and len(c) >= 7:
        return unreal.LinearColor(int(c[1:3], 16) / 255.0, int(c[3:5], 16) / 255.0, int(c[5:7], 16) / 255.0, 1.0)
    if isinstance(c, (list, tuple)) and len(c) >= 3:
        return unreal.LinearColor(float(c[0]), float(c[1]), float(c[2]), 1.0)
    return unreal.LinearColor(defaut[0], defaut[1], defaut[2], 1.0)


def res_vers_rel(res):
    return res[len("res://assets/"):] if res and res.startswith("res://assets/") else None


_mi_cache = {}
GRIS = (0.42, 0.42, 0.41)


def reste_blanc(mi, e):
    """Instance de la bibliothèque faite quand sa texture manquait : BC est resté le blanc du maître (toit « enneigé »)
    alors qu'une texture (tex ou tex_repli) est maintenant là, ou qu'il faut au moins une couleur."""
    if e is None:
        return False
    dispo = any(os.path.exists(os.path.join(DOSSIER_TEX, "ph", "tex", "%s_diff.%s" % (t, x)))
                for t in (e.get("tex"), e.get("tex_repli")) if t for x in ("jpg", "png"))
    if not dispo and (e.get("couleur") or e.get("teinte")):
        return False    # pas de texture, mais sa couleur est déjà posée
    try:
        bc = mel.get_material_instance_texture_parameter_value(mi, "BC")
    except Exception:   # noqa: BLE001
        return False
    if bc is None or bc.get_name() == "WhiteSquareTexture":
        return True
    if not dispo:
        return False
    # Anciennes importations incomplètes : une couleur seule masque l'absence de relief.
    for canal in ("N", "ORM"):
        try:
            tx = mel.get_material_instance_texture_parameter_value(mi, canal)
        except Exception:
            return True
        if not tx or tx.get_name() in ("WhiteSquareTexture", "DefaultNormal"):
            return True
    return False


def instance_matiere(cle, biblio, anonymes, reimporter):
    if cle in _mi_cache:
        return _mi_cache[cle]
    import zmb_apparence
    mi = zmb_apparence.instance(cle, sys.modules[__name__])      # la table apparence_ue.json (couleurs linéaires, maîtres)
    if mi:
        _mi_cache[cle] = mi
        return mi
    chemin = "/Game/ZMB/Materiaux/Instances/Carte/MI_" + nom_propre(cle)
    if eal.does_asset_exist(chemin) and not reimporter:
        mi = eal.load_asset(chemin)
        if cle in CLES_PNG and cle in anonymes:
            appliquer_png(mi, cle, anonymes[cle])
        if not reste_blanc(mi, biblio.get(cle)):
            _mi_cache[cle] = mi
            return mi
        log("MI_%s : restée sans texture au premier import, refaite" % nom_propre(cle))
    if eal.does_asset_exist(chemin):
        mi = eal.load_asset(chemin)
    else:
        mi = at.create_asset("MI_" + nom_propre(cle), "/Game/ZMB/Materiaux/Instances/Carte",
                             unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
    mel.set_material_instance_parent(mi, maitre())
    e = biblio.get(cle)
    bc = n = orm = None
    if e is not None:
        # « tex_repli » : une texture déjà là, en attendant la vraie (souterrain, lot U8e)
        for tex in (e.get("tex"), e.get("tex_repli")):
            if not tex or bc:
                continue
            bc = texture("ph/tex/%s_diff.jpg" % tex, "bc", reimporter) or texture("ph/tex/%s_diff.png" % tex, "bc", reimporter)
            n = texture("ph/tex/%s_nor.jpg" % tex, "n", reimporter) or texture("ph/tex/%s_nor.png" % tex, "n", reimporter)
            orm = texture("ph/tex/%s_arm.jpg" % tex, "orm", reimporter) or texture("ph/tex/%s_arm.png" % tex, "orm", reimporter)
        # une texture absente ne laisse jamais du blanc pur (les toits de la campagne paraissaient enneigés)
        teinte = couleur(e.get("couleur") or e.get("teinte"), (1, 1, 1) if bc else GRIS)
        if not bc:
            avert("MI_%s : aucune texture trouvée (%s), couleur seule" % (nom_propre(cle), e.get("tex")))
        rug = float(e.get("rugosite", 1.0 if orm else 0.9))
        met = float(e.get("metal", 0.0))
        emission = e.get("emission")
        double = bool(e.get("double_face"))
        sommets = bool(e.get("teinte_sommets"))
    else:
        d = anonymes.get(cle, {})
        bc = texture(res_vers_rel(d.get("tex")), "bc", reimporter) if d.get("tex") else None
        n = texture(res_vers_rel(d.get("tex_n")), "n", reimporter) if d.get("tex_n") else None
        teinte = couleur(d.get("couleur"), (0.6, 0.6, 0.6))
        rug = float(d.get("rugosite", 0.9))
        met = float(d.get("metal", 0.0))
        emission = None
        if d.get("emission"):
            em = d["emission"]
            emission = [[em[0], em[1], em[2]], em[3]]
        double = bool(d.get("double_face"))
        sommets = bool(d.get("teinte_sommets"))
    if cle in CLES_PNG and cle in anonymes:
        if not bc or (anonymes[cle].get("tex_n") and not n):
            raise RuntimeError("Échec des textures PNG pour " + cle)
    if bc:
        mel.set_material_instance_texture_parameter_value(mi, "BC", bc)
    if n:
        mel.set_material_instance_texture_parameter_value(mi, "N", n)
    if orm:
        mel.set_material_instance_texture_parameter_value(mi, "ORM", orm)
    mel.set_material_instance_vector_parameter_value(mi, "Teinte", teinte)
    mel.set_material_instance_scalar_parameter_value(mi, "Rugosite", rug)
    mel.set_material_instance_scalar_parameter_value(mi, "Metal", met)
    mel.set_material_instance_scalar_parameter_value(mi, "UtiliserSommets", 1.0 if sommets else 0.0)
    if emission:
        mel.set_material_instance_vector_parameter_value(mi, "Emission", couleur(emission[0], (0, 0, 0)))
        mel.set_material_instance_scalar_parameter_value(mi, "EmissionForce", float(emission[1]) * 4.0)
    if double:
        try:
            o = mi.get_editor_property("base_property_overrides")
            o.set_editor_property("override_two_sided", True)
            o.set_editor_property("two_sided", True)
            mi.set_editor_property("base_property_overrides", o)
        except Exception as ex:   # noqa: BLE001 (selon la version d'Unreal)
            avert("double face non réglée pour %s : %s" % (cle, ex))
    eal.save_loaded_asset(mi)
    _mi_cache[cle] = mi
    return mi


def habiller(mesh, biblio, anonymes, reimporter):
    """Remplace les matières provisoires « ZM_<clé> » du maillage importé par les instances de la carte."""
    mats = mesh.get_editor_property("static_materials")
    change = False
    for i, sm in enumerate(mats):
        nom = str(sm.get_editor_property("material_slot_name"))
        mat = sm.get_editor_property("material_interface")
        if mat and nom in ("None", ""):
            nom = mat.get_name()
        if "ZM_" not in nom:
            continue
        cle = nom[nom.index("ZM_") + 3:]
        mesh.set_material(i, instance_matiere(cle, biblio, anonymes, reimporter))
        change = True
    return change


def trace_import(msg):
    # Le journal Unreal peut perdre ses dernières lignes lors d'un crash natif.
    with open(os.path.join(unreal.Paths.project_saved_dir(), "ZMB_derniere_etape.txt"), "w", encoding="utf-8") as f:
        f.write(str(msg) + "\n")


def normale_neutre():
    tx = eal.load_asset("/Engine/EngineMaterials/DefaultNormal")
    if not isinstance(tx, unreal.Texture2D):
        raise RuntimeError("DefaultNormal introuvable. Vérifier l'installation du moteur.")
    return tx


def reparer_materiau(mi):
    """Un matériau importé (instance de M_Default / M_Transmission… d'Interchange, ou des nôtres) dont un paramètre de
    texture est vide ou pointe sur une texture vide : « Texture not valid! UE-23902! », puis plantage du rendu.
    Relief -> normale neutre du moteur, autre -> blanc. Jamais les matériaux du moteur."""
    if not isinstance(mi, unreal.MaterialInstanceConstant) or not mi.get_path_name().startswith("/Game/ZMB/"):
        return False
    base = mi.get_base_material()
    if not base:
        avert("Matériau parent absent : " + mi.get_path_name())
        return False
    change = False
    for param in mel.get_texture_parameter_names(base):
        nom = str(param)
        tx = mel.get_material_instance_texture_parameter_value(mi, param)
        if tx is None:
            # vide dans l'instance : seule la normale est obligatoire (M_Default n'a pas de texture par défaut)
            if nom.lower() != "normaltexture":
                continue
        elif not isinstance(tx, unreal.Texture2D) or texture_valide(tx):
            continue
        relief = "normal" in nom.lower()
        neuf = normale_neutre() if relief else eal.load_asset("/Engine/EngineResources/WhiteSquareTexture")
        if not mel.set_material_instance_texture_parameter_value(mi, param, neuf):
            raise RuntimeError("%s impossible à réparer : %s" % (nom, mi.get_path_name()))
        avert("%s %s, %s appliquée : %s" % (nom, "absente" if tx is None else "vide (texture illisible)",
                                            "normale neutre" if relief else "blanc", mi.get_path_name()))
        change = True
    if change:
        mel.update_material_instance(mi)
        if not eal.save_loaded_asset(mi):
            raise RuntimeError("Sauvegarde impossible : " + mi.get_path_name())
    return change


def proteger_mesh(mesh, rame=False):
    """Seulement les ressources générées, jamais les matériaux du moteur."""
    chemin = mesh.get_path_name()
    if not chemin.startswith(("/Game/ZMB/_Import/", "/Game/ZMB/Environnement/PolyHaven/")):
        return
    trace_import(chemin)
    verre = rame or "souterrain__rame" in chemin.lower() or "souterrain_rame" in chemin.lower()
    for slot in mesh.get_editor_property("static_materials"):
        mi = slot.get_editor_property("material_interface")
        if not mi:
            continue
        if mi.get_name().lower() in ("glass", "frostedglass"):
            verre = True
        base = mi.get_base_material()
        if base and base.get_editor_property("blend_mode") not in (unreal.BlendMode.BLEND_OPAQUE, unreal.BlendMode.BLEND_MASKED):
            verre = True
        reparer_materiau(mi)
    if verre:
        regler_nanite(mesh, False)
    return verre


def regler_nanite(mesh, actif):
    ns = mesh.get_editor_property("nanite_settings")
    if ns.get_editor_property("enabled") != actif:
        ns.set_editor_property("enabled", actif)
        sub = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
        sub.set_nanite_settings(mesh, ns, apply_changes=True)
        if not eal.save_loaded_asset(mesh):
            raise RuntimeError("Nanite non enregistré : " + mesh.get_path_name())


def proteger_niveau():
    monde = unreal.EditorLevelLibrary.get_editor_world()
    if not monde or monde.get_path_name().split(".")[0] != CARTE:
        return
    vus = set()
    for acteur in eas.get_all_level_actors():
        if not isinstance(acteur, unreal.StaticMeshActor):
            continue
        comp = acteur.get_component_by_class(unreal.StaticMeshComponent)
        mesh = comp and comp.get_editor_property("static_mesh")
        if mesh and mesh.get_path_name() not in vus:
            vus.add(mesh.get_path_name())
            proteger_mesh(mesh)


def regler_maillage(mesh, nanite=True):
    try:
        bs = mesh.get_editor_property("body_setup")
        if bs:
            bs.set_editor_property("collision_trace_flag", unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
    except Exception as ex:   # noqa: BLE001
        avert("collision non réglée pour %s : %s" % (mesh.get_name(), ex))
    if not proteger_mesh(mesh, not nanite):
        regler_nanite(mesh, nanite)
    eal.save_loaded_asset(mesh)


# ---------------------------------------------------------------------------------------------------------- acteurs
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)


def effacer():
    n = 0
    for a in eas.get_all_level_actors():
        tags = [str(t) for t in a.tags]
        if TAG in tags or ("zmb_gris" in tags and str(a.get_folder_path()).startswith("ZMB/Gris")):
            eas.destroy_actor(a)
            n += 1
    log("%d acteurs de l'import précédent ou de la maquette grise effacés" % n)


def poser_maillage(mesh, t, label, dossier, tags=()):
    a = eas.spawn_actor_from_class(unreal.StaticMeshActor, unreal.Vector(0, 0, 0))
    a.static_mesh_component.set_static_mesh(mesh)
    a.set_actor_transform(transform_ue(t), False, False)
    a.set_actor_label(label)
    a.set_folder_path(dossier)
    a.tags = [unreal.Name(TAG)] + [unreal.Name(x) for x in tags]
    return a


CANDELAS = 60.0         # une énergie Godot de 1


def lumiere(d):
    t = d["t"]
    o = (t[9], t[10], t[11])
    loc = unreal.Vector(o[0] * 100.0, o[2] * 100.0, o[1] * 100.0)
    if d["type"] == "soleil":
        return None
    cls = unreal.SpotLight if d["type"] == "spot" else unreal.PointLight
    a = eas.spawn_actor_from_class(cls, loc)
    comp = a.get_component_by_class(unreal.SpotLightComponent if d["type"] == "spot" else unreal.PointLightComponent)
    comp.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
    comp.set_editor_property("intensity_units", unreal.LightUnits.CANDELAS)
    comp.set_editor_property("intensity", float(d["energie"]) * CANDELAS)
    comp.set_editor_property("light_color", unreal.Color(r=int(255 * min(1, d["couleur"][0])), g=int(255 * min(1, d["couleur"][1])),
                                                         b=int(255 * min(1, d["couleur"][2])), a=255))
    comp.set_editor_property("attenuation_radius", float(d.get("portee", 8.0)) * 100.0)
    comp.set_editor_property("cast_shadows", bool(d.get("ombres", False)))
    if d["type"] == "spot":
        comp.set_editor_property("outer_cone_angle", float(d.get("angle", 45.0)))
        comp.set_editor_property("inner_cone_angle", float(d.get("angle", 45.0)) * 0.6)
        # un projecteur du layout éclaire vers -Z local ; dans Unreal, vers +X
        fx, fy, fz = -t[6], -t[7], -t[8]
        a.set_actor_rotation(unreal.MathLibrary.make_rot_from_x(unreal.Vector(fx, fz, fy)), False)
    a.set_actor_label("Lumiere_" + nom_propre(d.get("nom", "")))
    a.set_folder_path("Carte/Lumieres/" + d.get("groupe", ""))
    a.tags = [unreal.Name(TAG)]
    return a


ETIQUETTE_SAS = "zmb_sas_accueil_v1"
LUMIERES_SAS = (
    ("Confinement", 9., 3.14, .37, (1., .17, .08), .48, 2.3),
    ("Ecran_accueil", 7.9, 1.53, 6.93, (.32, .72, 1.), .24, 1.65),
    ("Secours_technicien", 13.45, 2.34, 8.15, (1., .73, .44), 1.25, 3.3),
)


def etiquettes(acteur):
    return [str(t) for t in acteur.tags]


def preparer_sas(biblio, anonymes, reimporter=False):
    """Importe et habille le décor de l'accueil. None si un sas V1 posé à la main doit être conservé."""
    if any(ETIQUETTE_SAS in etiquettes(a) and TAG not in etiquettes(a) for a in eas.get_all_level_actors()):
        avert("Sas V1 posé manuellement, conservé. Pour le rendu PBR, retirer Sas_Accueil_V1 puis réimporter.")
        return None
    sas = importer(os.path.join(DOSSIER_CARTE, "SM_Sas_Accueil_PBR.glb"),
                   DEST + "/Sas/AccueilPBR", reimporter, unreal.StaticMesh)
    if not sas:
        raise RuntimeError("Maillage du sas introuvable")
    # Les noms des slots peuvent être préfixés par Interchange.
    habiller(sas, biblio, anonymes, reimporter)
    slots = sas.get_editor_property("static_materials")
    actives = {slot.get_editor_property("material_interface").get_name() for slot in slots
               if slot.get_editor_property("material_interface")}
    attendues = {"MI_" + cle for cle in biblio if cle.startswith("sas01_")}
    if not attendues.issubset(actives):
        avert("Surfaces du sas à contrôler : " + ", ".join(sorted(attendues - actives)))
    eal.save_loaded_asset(sas)
    log("Sas accueil : %d/%d surfaces PBR" % (len(actives & attendues), len(attendues)))
    return sas


def poser_sas(sas):
    accueil = poser_maillage(sas, IDENTITE, "Sas_Accueil_PBR", "Carte/Sas", (ETIQUETTE_SAS,))
    accueil.set_actor_enable_collision(False)
    accueil.static_mesh_component.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
    return accueil


def lumieres_sas(deja=()):
    """Petites sources locales, sans ombres dynamiques. Le signal de porte reste rouge sur la signalétique de
    confinement, indépendamment de la couleur du lecteur. `deja` : noms d'acteurs à ne pas poser deux fois."""
    n = 0
    for nom, x, y, z, teinte, energie, portee in LUMIERES_SAS:
        if "Lumiere_" + nom in deja:
            continue
        lumiere(dict(nom=nom, groupe="Sas", type="omni", t=IDENTITE[:9] + [x, y, z],
                     couleur=teinte, energie=energie, portee=portee, ombres=False))
        n += 1
    return n


def lire_json(chemin):
    with open(chemin, encoding="utf-8") as f:
        return json.load(f)


def ecrire_registre(nouveaux):
    """Remplit assets_ue.json pour les identifiants encore vides (le modèle provisoire importé)."""
    chemin = os.path.join(DATA, "assets_ue.json")
    reg = lire_json(chemin)
    n = 0
    for groupe in reg.values():
        for ident in groupe:
            if ident in nouveaux and (not groupe[ident] or not eal.does_asset_exist(groupe[ident])):
                groupe[ident] = nouveaux[ident]
                n += 1
    with open(chemin, "w", encoding="utf-8") as f:
        json.dump(reg, f, ensure_ascii=False, indent="\t", sort_keys=True)
        f.write("\n")
    log("registre : %d modèles provisoires inscrits dans assets_ue.json" % n)


def navigation():
    """Pose le volume de navigation des zombies (UZEditorOutils, C++). Sans le module compilé : on le dit."""
    if not hasattr(unreal, "ZEditorOutils"):
        avert("navigation : recompiler le projet (lot U4), puis relancer ce script ou zmb_navigation.py")
        return
    taille = unreal.ZEditorOutils.creer_navigation(unreal.EditorLevelLibrary.get_editor_world(), 300.0)
    if taille.x <= 0 or taille.y <= 0 or taille.z <= 0:
        raise RuntimeError("Navigation absente : vérifier le volume avant de jouer.")
    log("navigation : volume de %.0f x %.0f x %.0f m" % (taille.x / 100.0, taille.y / 100.0, taille.z / 100.0))


def poser_corbeaux(poses, reimporter):
    """Le corbeau est animé : il ne figure pas dans la table des maillages statiques."""
    if not poses:
        return 0
    import zmb_import_zombies
    source = os.path.join(IMPORT, "Sources", "vivant", "corbeau.glb")
    dossier = "/Game/ZMB/Environnement/Nature/Corbeau"
    if not os.path.isfile(source):
        avert("source absente : " + source)
        return 0
    modele, _ = zmb_import_zombies.importer_glb(source, dossier, reimporter)
    if not modele:
        avert("corbeau : modèle squelettique absent")
        return 0
    animations = []
    for path in eal.list_assets(dossier, recursive=True, include_folder=False):
        a = eal.load_asset(path)
        if isinstance(a, unreal.AnimSequence) and "crow_look" in a.get_name().lower():
            if a.get_editor_property("skeleton") == modele.get_editor_property("skeleton"):
                animations.append(a)
    if not animations:
        avert("corbeau : animation de repos absente")
        return 0
    n = 0
    for i, pose in enumerate(poses):
        actor = None
        try:
            actor = eas.spawn_actor_from_class(unreal.SkeletalMeshActor, unreal.Vector(0, 0, 0))
            actor.tags = [unreal.Name(TAG), unreal.Name("id:vivant/corbeau")]
            comp = actor.get_component_by_class(unreal.SkeletalMeshComponent)
            comp.set_skeletal_mesh_asset(modele)
            comp.set_collision_profile_name("NoCollision")
            comp.set_editor_property("cast_shadow", False)
            comp.set_editor_property("animation_mode", unreal.AnimationMode.ANIMATION_SINGLE_NODE)
            anim = unreal.SingleAnimationPlayData(anim_to_play=animations[i % len(animations)],
                                                 saved_playing=True, saved_looping=True,
                                                 saved_play_rate=0.9 + (i % 7) * 0.03)
            comp.set_editor_property("animation_data", anim)
            actor.set_actor_transform(transform_ue(pose["t"]), False, False)
            actor.set_actor_label("Corbeau_%02d" % i)
            actor.set_folder_path("Carte/Modeles/Vivant")
            n += 1
        except Exception as exc:
            if actor:
                eas.destroy_actor(actor)
            avert("corbeau %d non posé : %s" % (i, exc))
            break
    return n


def verifier_carte(layout):
    """Refuser un export vide, tronqué ou remplacé par un pointeur Git LFS."""
    morceaux = layout["morceaux"]
    if not morceaux:
        raise RuntimeError("Carte vide")
    vus = set()
    for m in morceaux:
        chemin = os.path.join(DOSSIER_CARTE, m["fichier"])
        cle = nom_propre(os.path.splitext(os.path.basename(chemin))[0]).casefold()
        if cle in vus or not m.get("ok", True):
            raise RuntimeError("Morceau en double ou export incomplet : " + chemin)
        vus.add(cle)
        with open(chemin, "rb") as f:
            entete = f.read(12)
        if (len(entete) != 12 or entete[:4] != b"glTF" or
                int.from_bytes(entete[4:8], "little") != 2 or
                int.from_bytes(entete[8:], "little") != os.path.getsize(chemin)):
            raise RuntimeError("Fichier GLB incomplet ou Git LFS absent : " + chemin)


def run(reimporter=False, lumieres=True, annexes=True):
    layout = lire_json(os.path.join(DOSSIER_CARTE, "layout_ue.json"))
    biblio = lire_json(os.path.join(DATA, "materiaux.json"))
    verifier_png(layout)
    verifier_carte(layout)
    journal.clear()
    _mi_cache.clear()
    _tex_cache.clear()
    reprise()
    anonymes = layout.get("matieres", {})
    registre = lire_json(os.path.join(DATA, "assets_ue.json"))
    chemins = {}
    for g in registre.values():
        chemins.update({k: v for k, v in g.items() if isinstance(v, str) and v})

    les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if eal.does_asset_exist(CARTE):
        world = unreal.EditorLevelLibrary.get_editor_world()
        if (not world or world.get_path_name().split(".")[0] != CARTE) and not les.load_level(CARTE):
            raise RuntimeError("Ouverture impossible : " + CARTE)
    elif not les.new_level(CARTE):
        raise RuntimeError("Création impossible : " + CARTE)

    trace_import("Calibrage")
    calibrer(reimporter)
    trace_import("Matériau maître")
    maitre()
    prepares = []

    morceaux = layout["morceaux"]
    modeles = layout["modeles"]
    multiples = layout["multiples"]
    total = len(morceaux) + len(modeles) + len(multiples) + len(layout["poses"]) + 3
    with unreal.ScopedSlowTask(total, "ZMBLAND : import de la carte") as tache:
        tache.make_dialog(True)

        for m in morceaux:
            if tache.should_cancel():
                raise InterruptedError("Carte annulée")
            tache.enter_progress_frame(1, "morceau " + m["fichier"])
            trace_import(m["fichier"])
            nom = os.path.splitext(os.path.basename(m["fichier"]))[0]
            mesh = importer(os.path.join(DOSSIER_CARTE, m["fichier"]), DEST + "/Carte/" + nom_propre(nom), reimporter,
                            unreal.StaticMesh)
            if mesh is None:
                raise RuntimeError("Morceau indispensable non importé : " + m["fichier"])
            habiller(mesh, biblio, anonymes, reimporter)
            regler_maillage(mesh)
            prepares.append((m, nom, mesh))

        # Préparer le décor avant de toucher aux acteurs de la carte précédente.
        sas = preparer_sas(biblio, anonymes, reimporter)

        # Laisser les anciens acteurs en place tant que la géométrie n'est pas prête.
        effacer()
        if sas:
            poser_sas(sas)
        for m, nom, mesh in prepares:
            dyn = m["groupe"].startswith("dyn-")
            poser_maillage(mesh, IDENTITE, "Morceau_" + nom, ("Carte/Dynamique/" if dyn else "Carte/Morceaux/") + m["groupe"],
                           ("zmb_dyn",) if dyn else ())

        # Ces matériaux sont aussi chargés depuis le C++ pour les portes et le mobilier dynamique.
        # Les préparer même si le décor fixe ne porte aucun emplacement correspondant.
        for cle in biblio:
            if cle.startswith("coque_s_") or cle in ("complexe_door", "complexe_dark", "complexe_metal",
                                                     "ville_beton", "kit_inox", "maison_bois"):
                instance_matiere(cle, biblio, anonymes, reimporter)

        nouveaux = {}
        mailles = {}
        for ident, e in modeles.items():
            if tache.should_cancel():
                raise InterruptedError("Carte annulée")
            tache.enter_progress_frame(1, "modèle " + ident)
            mesh = None
            if ident in chemins and eal.does_asset_exist(chemins[ident].split(".")[0]):
                mesh = eal.load_asset(chemins[ident].split(".")[0])
                if mesh is not None and not isinstance(mesh, unreal.StaticMesh):
                    mesh = None
            if mesh is None:
                dossier = DEST + "/Modeles/" + nom_propre(ident)
                mesh = importer(os.path.join(DOSSIER_CARTE, e["fichier"]), dossier, reimporter, unreal.StaticMesh)
                if mesh is None:
                    continue
                # la rame du métro a des vitres translucides : pas de Nanite (lot U8e)
                regler_maillage(mesh, nanite=not ident.startswith("souterrain/rame"))
                nouveaux[ident] = mesh.get_path_name().split(".")[0]
            else:
                proteger_mesh(mesh, ident.startswith("souterrain/rame"))
            mailles[ident] = mesh

        oiseaux = [p for p in layout["poses"] if p["id"] == "vivant/corbeau" and p["id"] not in mailles]
        nb_oiseaux = 0
        try:
            nb_oiseaux = poser_corbeaux(oiseaux, reimporter)
            log("corbeaux : %d / %d" % (nb_oiseaux, len(oiseaux)))
        except Exception as ex:
            avert("import des corbeaux : %s" % ex)
        absents = {"vivant/corbeau"}
        for p in layout["poses"]:
            tache.enter_progress_frame(1)
            mesh = mailles.get(p["id"])
            if mesh is None:
                if p["id"] not in absents:
                    avert("modèle non posé : " + p["id"])
                    absents.add(p["id"])
                continue
            dyn = p["groupe"].startswith("dyn-")
            poser_maillage(mesh, p["t"], p["id"].split("/")[-1],
                           ("Carte/Dynamique/" if dyn else "Carte/Modeles/") + p["groupe"],
                           (("zmb_dyn",) if dyn else ()) + ("id:" + p["id"],))

        groupes_poses = 0
        for mm in multiples:
            if tache.should_cancel():
                raise InterruptedError("Carte annulée")
            tache.enter_progress_frame(1, "instances " + mm["nom"])
            f = os.path.join(DOSSIER_CARTE, mm["fichier"])
            if not os.path.exists(f) or not mm["poses"]:
                continue
            nom = os.path.splitext(os.path.basename(mm["fichier"]))[0]
            mesh = importer(f, DEST + "/Multiples/" + nom, reimporter, unreal.StaticMesh)
            if mesh is None:
                continue
            habiller(mesh, biblio, anonymes, reimporter)
            leger = any(k in mm["nom"].lower() for k in ("herbe", "papier", "feuille", "fleur", "gazon"))
            regler_maillage(mesh, nanite=not leger)
            a = eas.spawn_actor_from_class(unreal.ZInstances, unreal.Vector(0, 0, 0))
            a.set_mesh(mesh)
            a.set_instances([transform_ue(t) for t in mm["poses"]])
            groupes_poses += 1
            a.set_editor_property("origine", mm["fichier"])
            if leger:
                a.get_component_by_class(unreal.InstancedStaticMeshComponent).set_collision_profile_name("NoCollision")
            a.set_actor_label("Instances_" + nom_propre(mm["nom"]))
            a.set_folder_path("Carte/Instances/" + mm["groupe"])
            a.tags = [unreal.Name(TAG)]

        tache.enter_progress_frame(1, "lumières")
        if lumieres:
            for d in layout["lumieres"]:
                lumiere(d)
            lumieres_sas()

        tache.enter_progress_frame(1, "navigation")
        # le volume de navigation des zombies autour de toute la carte (lot U4, C++ : Python ne sait pas former un volume)
        navigation()

        tache.enter_progress_frame(1, "sauvegarde")
        pause_import(True)
        if annexes:
            # les textures de la direction artistique (pack V4, dossier GraphicsV3) par-dessus les matières d'origine
            try:
                import zmb_textures_v4
                zmb_textures_v4.appliquer(reimporter)
            except Exception as ex:   # noqa: BLE001
                avert("textures V4 non posées : %s" % ex)
            # les images des documents (feuilles, affiches, photos), lues par AZDocument et l'écran de lecture
            try:
                import zmb_import_documents
                zmb_import_documents.main(reimporter)
            except Exception as ex:   # noqa: BLE001
                avert("documents non importés : %s" % ex)
            # les icônes du sac et du HUD (registre « icones/<id> »)
            try:
                import zmb_import_icones
                zmb_import_icones.main(reimporter)
            except Exception as ex:   # noqa: BLE001
                avert("icônes non importées : %s" % ex)
            # les 11 zombies animés et leurs animations (dont les 5 de la direction artistique), registre compris
            try:
                import zmb_import_zombies
                zmb_import_zombies.main(reimporter)
            except Exception as ex:   # noqa: BLE001
                avert("zombies non importés : %s" % ex)
        if nouveaux:
            ecrire_registre(nouveaux)
        if not les.save_current_level():
            raise RuntimeError("Échec de sauvegarde de la carte " + CARTE)
        if not eal.save_directory("/Game/ZMB", only_if_is_dirty=True, recursive=True):
            raise RuntimeError("Échec de sauvegarde des ressources /Game/ZMB")

    log("terminé : %d morceaux, %d modèles, %d poses, %d groupes d'instances, %d lumières"
        % (len(prepares), len(mailles), nb_oiseaux + sum(p["id"] in mailles for p in layout["poses"]),
           groupes_poses, len(layout["lumieres"]) if lumieres else 0))
    with open(os.path.join(unreal.Paths.project_saved_dir(), "zmb_import_carte.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(journal) + "\n")
    return len(prepares), len(mailles), groupes_poses, nb_oiseaux


if __name__ == "__main__":
    run()
