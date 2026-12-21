# -*- coding: utf-8 -*-
"""
ZMBLAND - textures V4 (pack de la direction artistique, branche graphics-v3, dossier GraphicsV3 à la racine du dépôt).

Dans l'éditeur : Outils > Exécuter un script Python... > Content/Python/zmb_textures_v4.py
(zmb_import_carte.py l'appelle aussi à la fin : relancer l'import de la carte garde les textures V4).

Ce qu'il fait, sans toucher à la carte ni au code :
  1. importe les surfaces de GraphicsV3/ZMBLAND/textures sous /Game/ZMB/Textures/V4/<surface> :
     T_<surface>_BC (Diffuse, sRGB), T_<surface>_N (nor_dx, DirectX, vert non inversé), T_<surface>_ORM (arm, linéaire :
     R occlusion, G rugosité, B métal) ;
  2. pour chaque matière de V4/UE5/Correspondances.json retenue à la revue (REVUE, plus bas), règle SUR PLACE l'instance de la carte
     /Game/ZMB/Materiaux/Instances/Carte/MI_<matière> (BC, N, ORM, Teinte, Rugosite, Metal) : tout ce qui la porte
     change d'un coup, et un nouvel import de la carte ne défait rien ;
  3. EchelleUV = taille réelle de l'ancienne texture / taille réelle de la nouvelle (Sources.csv, en mm) : un mur de
     parpaings garde des parpaings de 40 cm, un plancher des lames à la bonne largeur.
Les autres matières (proposition d'une autre nature) gardent leurs textures. Les surfaces asphalt_02, concrete_debris
et gravel_floor sont arrivées ensuite (livraison AtelierUE5) : seuls les gravats et le gravier les prennent, les
propositions d'asphalte sur des sols en béton ou des toits sont écartées (autre nature). Journal : Saved/zmb_textures_v4.txt.
"""
import csv
import json
import os

import unreal

RACINE = os.path.normpath(os.path.join(unreal.Paths.project_dir(), "..", ".."))
PACK = os.path.join(RACINE, "GraphicsV3", "ZMBLAND")
SURFACES = os.path.join(PACK, "textures")
CORRESP = os.path.join(PACK, "V4", "UE5", "Correspondances.json")
SOURCES = os.path.join(PACK, "Sources.csv")
BIBLIO = os.path.join(unreal.Paths.project_content_dir(), "Data", "materiaux.json")
TEX = "/Game/ZMB/Textures/V4"
INSTANCES = "/Game/ZMB/Materiaux/Instances/Carte"

# Revue de Correspondances.json (19 déc. 2026) : seules les matières de la même famille sont prises (béton pour béton,
# carrelage pour carrelage, brique pour brique, tôle pour tôle, planches pour bois, skaï pour skaï). Les propositions
# qui changeraient la nature d'une surface (tuiles en parpaings, draps et sacs de sable en jean, plastique en enduit,
# sang en tôle rouillée, rideaux de fer à lames en tôle lisse…) sont écartées : ces matières gardent leurs textures
# en attendant une surface du bon type. Valeur : la surface du pack à poser (parfois une autre que la proposition).
REVUE = {
    "coque_f_gal": "concrete_floor_damaged_01", "coque_f_labo": "dirty_tiles", "coque_f_hangar": "chipped_concrete",
    "coque_f_c": "concrete_floor_damaged_01", "coque_wall_raw": "concrete_wall_004",
    "coque_wall_block": "concrete_block_wall", "coque_low_raw": "green_metal_rust", "coque_low_tiles": "dirty_tiles",
    "coque_ceil_raw": "chipped_concrete", "coque_s_brick": "factory_brick", "coque_s_pave": "factory_brick",
    "coque_s_conc": "chipped_concrete", "coque_s_floor": "chipped_concrete", "coque_s_tile": "dirty_tiles",
    "coque_s_tile_b": "dirty_tiles",
    "batiments_pharma_in": "damaged_plaster", "batiments_pharma_floor": "dirty_tiles",
    "batiments_police_in": "damaged_plaster", "batiments_police_floor": "dirty_tiles",
    "batiments_super_in": "damaged_plaster", "batiments_super_floor": "dirty_tiles",
    "batiments_kiosk_ext": "damaged_plaster", "batiments_ecole_ext": "factory_brick",
    "batiments_ecole_in": "damaged_plaster", "batiments_ecole_floor": "dirty_tiles",
    "batiments_hosp_in": "damaged_plaster", "batiments_hosp_floor": "dirty_tiles", "batiments_bloc_wall": "dirty_tiles",
    "batiments_door": "blue_metal_plate", "batiments_plank": "brown_planks_04", "batiments_plank_in": "brown_planks_04",
    "batiments_wood": "distressed_painted_planks", "batiments_gym_floor": "brown_planks_04",
    "batiments_plywood": "brown_planks_04", "batiments_acier": "blue_metal_plate", "batiments_cadre": "green_metal_rust",
    "batiments_barres": "green_metal_rust", "batiments_chariot": "blue_metal_plate", "batiments_oxy": "blue_metal_plate",
    "batiments_oxy_vert": "blue_metal_plate", "batiments_tapis": "brown_leather", "batiments_matelas": "brown_leather",
    "batiments_siege": "brown_leather",
    "campagne_siding": "distressed_painted_planks", "campagne_gable": "brown_planks_04",
    "campagne_plaster": "damaged_plaster", "campagne_floor": "dirty_tiles",
    "souterrain_rust": "green_metal_rust", "souterrain_steel": "blue_metal_plate", "souterrain_wood": "brown_planks_04",
    "souterrain_tile": "dirty_tiles", "souterrain_debris": "concrete_debris", "souterrain_brick": "factory_brick",
    "souterrain_margelle": "chipped_concrete", "souterrain_conc": "concrete_panels",
    "ville_machine": "blue_metal_plate", "ville_tuyau": "green_metal_rust", "ville_beton": "concrete_panels",
    "ville_sol": "concrete_floor_damaged_01",
    "complexe_trim": "blue_metal_plate", "complexe_metal": "green_metal_rust", "complexe_door": "blue_metal_plate",
    "complexe_cab": "blue_metal_plate", "complexe_cab2": "blue_metal_plate",
    "kit_metal": "blue_metal_plate", "kit_pierre": "concrete_panels", "kit_beton": "concrete_panels",
    "kit_contreplaque": "brown_planks_04", "kit_porte_acier": "blue_metal_plate",
    "maison_brique": "factory_brick", "maison_enduit_use": "damaged_plaster", "maison_bardage": "brown_planks_04",
    "maison_planches": "distressed_painted_planks", "maison_soubassement": "chipped_concrete",
    "maison_volet": "brown_planks_04", "maison_bois": "distressed_painted_planks", "maison_perron": "chipped_concrete",
    "jardin_fer": "green_metal_rust",
    # livraison AtelierUE5 : gravats en gravats, gravier en gravier (même nature)
    "coque_s_gravel": "gravel_floor", "souterrain_rubble": "concrete_debris", "complexe_rubble": "concrete_debris",
    "complexe_rubble2": "concrete_debris",
}

at = unreal.AssetToolsHelpers.get_asset_tools()
eal = unreal.EditorAssetLibrary
mel = unreal.MaterialEditingLibrary
journal = []


def log(msg):
    journal.append(msg)
    unreal.log("[ZMB textures V4] " + msg)


def avert(msg):
    journal.append("ATTENTION : " + msg)
    unreal.log_warning("[ZMB textures V4] " + msg)


def nom_propre(s):
    return "".join(c if c.isalnum() else "_" for c in s)


def lire_json(chemin):
    with open(chemin, encoding="utf-8-sig") as f:
        return json.load(f)


def tailles_sources():
    """Surface -> taille réelle en mètres (largeur), d'après Sources.csv."""
    t = {}
    if not os.path.exists(SOURCES):
        return t
    with open(SOURCES, encoding="utf-8-sig", newline="") as f:
        for r in csv.DictReader(f):
            if r.get("Dossier") != "textures":
                continue
            try:
                dims = json.loads(r["Dimensions source (mm)"])
                t[r["Asset"]] = float(dims[0]) / 1000.0
            except (ValueError, KeyError, IndexError, TypeError):
                pass
    return t


def taille_ancienne(e):
    """Mètres couverts par une répétition de l'ancienne texture (cuits dans les UV des morceaux de carte), ou None."""
    if not e:
        return None
    if e.get("coque") and e.get("taille"):
        return float(e["taille"])
    for cle in ("monde", "uv", "echelle"):
        v = e.get(cle)
        if isinstance(v, (int, float)) and v > 0:
            return 1.0 / float(v)
    return None


def texture(surface, tag, fichier, reimporter):
    nom = "T_%s_%s" % (surface, tag)
    dossier = TEX + "/" + surface
    chemin = dossier + "/" + nom
    if eal.does_asset_exist(chemin) and not reimporter:
        return eal.load_asset(chemin)
    t = unreal.AssetImportTask()
    t.set_editor_property("filename", fichier)
    t.set_editor_property("destination_path", dossier)
    t.set_editor_property("destination_name", nom)
    t.set_editor_property("automated", True)
    t.set_editor_property("replace_existing", True)
    t.set_editor_property("save", False)
    at.import_asset_tasks([t])
    faits = t.get_editor_property("imported_object_paths")
    if not faits:
        avert("import impossible : " + fichier)
        return None
    tx = eal.load_asset(faits[0])
    tx.set_editor_property("srgb", tag == "BC")
    if tag == "N":
        tx.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_NORMALMAP)
        tx.set_editor_property("flip_green_channel", False)      # nor_dx : déjà au format DirectX d'Unreal
    elif tag == "ORM":
        tx.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_MASKS)
    eal.save_loaded_asset(tx)
    return tx


def jeu_de_textures(surface, reimporter):
    d = os.path.join(SURFACES, surface)
    fichiers = {"BC": "Diffuse.jpg", "N": "nor_dx.jpg", "ORM": "arm.jpg"}
    if not all(os.path.isfile(os.path.join(d, f)) for f in fichiers.values()):
        return None
    jeu = {tag: texture(surface, tag, os.path.join(d, f), reimporter) for tag, f in fichiers.items()}
    return jeu if all(jeu.values()) else None


def appliquer(reimporter=False):
    if os.path.isfile(os.path.join(unreal.Paths.project_content_dir(), "Data", "apparence_ue.json")):
        # les surfaces V4, avec leurs vraies teintes, sont déjà dans la table des matières
        import zmb_apparence
        import zmb_import_carte
        return zmb_apparence.appliquer_tout(zmb_import_carte)
    if not os.path.exists(CORRESP):
        avert("pack absent : %s (récupérer la branche graphics-v3)" % CORRESP)
        return 0
    spec = lire_json(CORRESP)
    biblio = lire_json(BIBLIO) if os.path.exists(BIBLIO) else {}
    tailles = tailles_sources()
    maitre = eal.load_asset("/Game/ZMB/Materiaux/Maitres/M_ZMB_Surface")
    if maitre is None:
        avert("M_ZMB_Surface absent : lancer d'abord zmb_import_carte.py")
        return 0
    if "EchelleUV" not in [str(x) for x in mel.get_scalar_parameter_names(maitre)]:
        try:
            import zmb_import_carte
            zmb_import_carte.maitre()          # refait le graphe du maître avec EchelleUV
        except Exception as ex:                # noqa: BLE001
            avert("maître sans EchelleUV (%s) : les textures gardent l'échelle des UV" % ex)

    jeux = {}
    ecartees = []
    absentes = set()
    faites = 0
    with unreal.ScopedSlowTask(len(spec), "ZMBLAND : textures V4") as tache:
        tache.make_dialog(True)
        for cle, s in sorted(spec.items()):
            if tache.should_cancel():
                break
            tache.enter_progress_frame(1, cle)
            surf = REVUE.get(cle)
            if surf is None:
                ecartees.append(cle)
                continue
            if surf not in jeux:
                jeux[surf] = jeu_de_textures(surf, reimporter)
            jeu = jeux[surf]
            if jeu is None:
                absentes.add(surf)
                continue
            chemin = INSTANCES + "/MI_" + nom_propre(cle)
            if eal.does_asset_exist(chemin):
                mi = eal.load_asset(chemin)
            else:
                mi = at.create_asset("MI_" + nom_propre(cle), INSTANCES, unreal.MaterialInstanceConstant,
                                     unreal.MaterialInstanceConstantFactoryNew())
                mel.set_material_instance_parent(mi, maitre)
            for tag, tx in jeu.items():
                mel.set_material_instance_texture_parameter_value(mi, tag, tx)
            t = s.get("tint", [1, 1, 1])
            mel.set_material_instance_vector_parameter_value(mi, "Teinte", unreal.LinearColor(t[0], t[1], t[2], 1.0))
            mel.set_material_instance_scalar_parameter_value(mi, "Rugosite", float(s.get("rough", 1.0)))
            mel.set_material_instance_scalar_parameter_value(mi, "Metal", float(s.get("metal", 0.0)))
            vieille = taille_ancienne(biblio.get(cle))
            neuve = tailles.get(surf)
            ech = 1.0
            if vieille and neuve:
                ech = max(0.05, min(20.0, vieille / neuve))
            mel.set_material_instance_scalar_parameter_value(mi, "EchelleUV", ech)
            mel.update_material_instance(mi)
            eal.save_loaded_asset(mi)
            faites += 1
            log("%s <- %s (échelle %.2f)" % (cle, surf, ech))
    if ecartees:
        log("écartées à la revue (gardent leurs textures) : " + ", ".join(ecartees))
    if absentes:
        avert("surfaces absentes du pack, matières inchangées : " + ", ".join(sorted(absentes)))
    log("%d matières sur %d habillées en V4" % (faites, len(spec)))
    with open(os.path.join(unreal.Paths.project_saved_dir(), "zmb_textures_v4.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(journal) + "\n")
    return faites


if __name__ == "__main__":
    appliquer()
