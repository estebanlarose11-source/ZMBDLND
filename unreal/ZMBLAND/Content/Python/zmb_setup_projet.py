# -*- coding: utf-8 -*-
"""
ZMBLAND - La Brèche : préparation du projet Unreal (à lancer une fois, puis à chaque nouvelle version de ce script).

Dans l'éditeur : Outils > Exécuter un script Python... > Content/Python/zmb_setup_projet.py
(ou dans la console Python de l'éditeur : import zmb_setup_projet; zmb_setup_projet.run())

Ce que fait le script :
  1. crée l'arborescence /Game/ZMB/... où ranger les modèles de la direction artistique (voir ASSETS-UE5.md) ;
  2. crée (ou rouvre) la carte /Game/ZMB/Cartes/L_LaBreche avec un éclairage tout dynamique : soleil voilé,
     atmosphère, lumière du ciel en temps réel (Lumen), brouillard, volume de post-traitement ;
  3. pose une maquette grise du complexe lue dans Content/Data/game.json (sols des salles, obstacles, portes),
     aux coordonnées exactes du jeu d'origine. Elle sert à vérifier le passage des coordonnées (ZCoord) : le joueur
     doit apparaître debout dans le sas d'entrée, face aux galeries. Elle sera remplacée par la vraie carte (lot U1).

Le script peut être relancé : il efface ce qu'il avait posé (étiquette « zmb_gris ») avant de reposer.
"""
import json
import os

import unreal

CARTE = "/Game/ZMB/Cartes/L_LaBreche"
TAG = "zmb_gris"

DOSSIERS = [
    "/Game/ZMB/Cartes",
    "/Game/ZMB/Environnement/Complexe",
    "/Game/ZMB/Environnement/Ville",
    "/Game/ZMB/Environnement/Maisons",
    "/Game/ZMB/Environnement/Hopital",
    "/Game/ZMB/Environnement/Souterrain",
    "/Game/ZMB/Environnement/Nature",
    "/Game/ZMB/Personnages/Joueur",
    "/Game/ZMB/Personnages/Zombies",
    "/Game/ZMB/Personnages/PNJ",
    "/Game/ZMB/Armes",
    "/Game/ZMB/Objets",
    "/Game/ZMB/Materiaux/Maitres",
    "/Game/ZMB/Materiaux/Instances",
    "/Game/ZMB/Textures",
    "/Game/ZMB/VFX",
    "/Game/ZMB/Audio/Ambiances",
    "/Game/ZMB/Audio/Effets",
    "/Game/ZMB/Audio/Voix",
    "/Game/ZMB/Animations",
    "/Game/ZMB/UI",
    "/Game/ZMB/Donnees",
    "/Game/ZMB/_Import",
]


# --- coordonnées : même règle que Source/ZMBLAND/Core/ZCoord.h --------------------------------------------------
def ue(x, y, z):
    """(x, y = hauteur, z) (repère carte) en mètres -> unreal.Vector en centimètres."""
    return unreal.Vector(x * 100.0, z * 100.0, y * 100.0)


def donnees(nom):
    chemin = os.path.join(unreal.Paths.project_content_dir(), "Data", nom + ".json")
    with open(chemin, encoding="utf-8") as f:
        return json.load(f)


# --- carte ----------------------------------------------------------------------------------------------------------
def ouvrir_carte():
    les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if unreal.EditorAssetLibrary.does_asset_exist(CARTE):
        if not les.load_level(CARTE):
            raise RuntimeError("Ouverture impossible : " + CARTE)
    elif not les.new_level(CARTE):
        raise RuntimeError("Création impossible : " + CARTE)
    return les


def effacer_ancien():
    eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    for a in eas.get_all_level_actors():
        if unreal.Name(TAG) in a.tags:
            eas.destroy_actor(a)


def poser(classe, lieu, rot=None, nom=None, dossier="ZMB"):
    eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    a = eas.spawn_actor_from_class(classe, lieu, rot or unreal.Rotator(0.0, 0.0, 0.0))
    a.tags = [unreal.Name(TAG)]
    if nom:
        a.set_actor_label(nom)
    a.set_folder_path(dossier)
    return a


def eclairage():
    # Ciel couvert de fin d'après-midi (R2 a) : soleil bas et voilé, brume légère.
    soleil = poser(unreal.DirectionalLight, unreal.Vector(0, 0, 2000),
                   unreal.Rotator(roll=0.0, pitch=-28.0, yaw=35.0), "Soleil", "ZMB/Lumiere")
    c = soleil.get_component_by_class(unreal.DirectionalLightComponent)
    c.set_editor_property("intensity", 4.0)
    c.set_editor_property("light_color", unreal.Color(r=235, g=230, b=222, a=255))
    c.set_editor_property("atmosphere_sun_light", True)
    c.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)

    poser(unreal.SkyAtmosphere, unreal.Vector(0, 0, 0), nom="Atmosphere", dossier="ZMB/Lumiere")

    ciel = poser(unreal.SkyLight, unreal.Vector(0, 0, 500), nom="LumiereDuCiel", dossier="ZMB/Lumiere")
    sc = ciel.get_component_by_class(unreal.SkyLightComponent)
    sc.set_editor_property("real_time_capture", True)
    sc.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
    sc.set_editor_property("intensity", 1.0)

    brume = poser(unreal.ExponentialHeightFog, unreal.Vector(0, 0, 0), nom="Brume", dossier="ZMB/Lumiere")
    fc = brume.get_component_by_class(unreal.ExponentialHeightFogComponent)
    fc.set_editor_property("fog_density", 0.035)
    fc.set_editor_property("fog_height_falloff", 0.25)
    fc.set_editor_property("enable_volumetric_fog", True)

    pp = poser(unreal.PostProcessVolume, unreal.Vector(0, 0, 0), nom="PostTraitement", dossier="ZMB/Lumiere")
    pp.set_editor_property("unbound", True)
    s = pp.get_editor_property("settings")
    s.set_editor_property("override_auto_exposure_min_brightness", True)
    s.set_editor_property("auto_exposure_min_brightness", 0.2)
    s.set_editor_property("override_auto_exposure_max_brightness", True)
    s.set_editor_property("auto_exposure_max_brightness", 3.0)
    s.set_editor_property("override_vignette_intensity", True)
    s.set_editor_property("vignette_intensity", 0.45)
    s.set_editor_property("override_film_grain_intensity", True)
    s.set_editor_property("film_grain_intensity", 0.18)
    pp.set_editor_property("settings", s)


def bloc(cube, x0, z0, x1, z1, y0, y1, nom, dossier, gris=0.5):
    """Pavé aligné sur le repère carte : rectangle [x0, x1] x [z0, z1] au sol, de la hauteur y0 à y1 (mètres)."""
    cx, cz = (x0 + x1) / 2.0, (z0 + z1) / 2.0
    a = poser(unreal.StaticMeshActor, ue(cx, (y0 + y1) / 2.0, cz), nom=nom, dossier=dossier)
    smc = a.static_mesh_component
    smc.set_static_mesh(cube)
    # le cube du moteur fait 1 m de côté : échelle = taille en mètres (x -> X, z -> Y, hauteur -> Z)
    a.set_actor_scale3d(unreal.Vector(max(abs(x1 - x0), 0.02), max(abs(z1 - z0), 0.02), max(y1 - y0, 0.02)))
    return a


def maquette_grise():
    cube = unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Cube.Cube")
    g = donnees("game")
    for i, r in enumerate(g["ROOMS"]):
        x0, z0, x1, z1 = r["r"]
        bloc(cube, x0, z0, x1, z1, -0.2, 0.0, "Sol_%s_%d" % (r["zone"], i), "ZMB/Gris/Sols")
        h = float(r.get("ceil", 3.0))
        bloc(cube, x0, z0, x1, z1, h, h + 0.2, "Plafond_%s_%d" % (r["zone"], i), "ZMB/Gris/Plafonds")
    for i, o in enumerate(g["OBSTACLES"]):
        x0, z0, x1, z1 = o["r"]
        bloc(cube, x0, z0, x1, z1, 0.0, float(o.get("h", 1.0)), "Obstacle_%s_%d" % (o.get("kind", "x"), i),
             "ZMB/Gris/Obstacles")
    for d in g["DOORS"]:
        x0, z0, x1, z1 = d["r"]
        bloc(cube, x0, z0, x1, z1, 0.0, 2.2, "Porte_%s" % d["id"], "ZMB/Gris/Portes")
    s = g["START"]
    repere = poser(unreal.TextRenderActor, ue(s["x"], 2.2, s["z"]), nom="Depart", dossier="ZMB/Gris")
    t = repere.get_component_by_class(unreal.TextRenderComponent)
    t.set_editor_property("text", "DEPART (sas)")
    t.set_editor_property("world_size", 30.0)
    unreal.log("ZMB : maquette grise posée (%d salles, %d obstacles, %d portes)"
               % (len(g["ROOMS"]), len(g["OBSTACLES"]), len(g["DOORS"])))


def run():
    for d in DOSSIERS:
        unreal.EditorAssetLibrary.make_directory(d)
    les = ouvrir_carte()
    effacer_ancien()
    eclairage()
    acteurs = unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors()
    if not any(unreal.Name("zmb_carte") in a.tags for a in acteurs):
        maquette_grise()
    else:
        unreal.log("ZMB : carte importée conservée, aucun obstacle gris ajouté.")
    if hasattr(unreal, "ZEditorOutils"):      # lot U4 : volume de navigation des zombies
        unreal.ZEditorOutils.creer_navigation(unreal.EditorLevelLibrary.get_editor_world(), 300.0)
    if not les.save_current_level():
        raise RuntimeError("Échec de sauvegarde : " + CARTE)
    unreal.log("ZMB : projet prêt. Appuyer sur Jouer (Alt+P) : le joueur apparaît dans le sas d'entrée.")


if __name__ == "__main__":
    run()
