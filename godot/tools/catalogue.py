#!/usr/bin/env python3
"""Catalogue des modèles 3D et des images du jeu → godot/data/assets.json.

    python3 godot/tools/catalogue.py

Chaque entrée : id (« dossier/nom »), fichier, source, licence, auteur, taille réelle (boîte englobante en mètres,
mesurée dans le fichier glTF), LOD (fait à l'import par Godot), collision, qualité minimale.
Le jeu charge par id (scripts/cat.gd : Cat.path / Cat.scene / Cat.inst) : aucun chemin écrit en dur dans les scripts.
À relancer après chaque ajout ou retrait de modèle ; --check (main.gd) signale un id inconnu.
"""
import json
import os
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
G = os.path.dirname(HERE)
A = os.path.join(G, "assets")

CC_BY = "CC BY 4.0"
CC0 = "CC0"
SKF = "Sketchfab"

# dossier → (source, licence, collision, qualité min) ; collision : « boite » (une boîte simple posée par le jeu),
# « aucune » (personnages, armes en main, décor qu'on ne touche pas), « grille » (le décor est bloqué par la grille)
DOSSIERS = {
    "ph":         ("Poly Haven", CC0, "grille", 0),
    "labo":       (SKF, CC_BY, "grille", 0),
    "ville":      (SKF, CC_BY, "grille", 0),
    "nature":     (SKF, CC_BY, "grille", 0),
    "armes":      (SKF, CC_BY, "aucune", 0),
    "bricole":    (SKF, CC_BY, "aucune", 0),
    "zombies3d":  (SKF, CC_BY, "aucune", 0),
    "horde":      (SKF, CC_BY, "aucune", 0),
    "souterrain": (SKF, CC_BY, "grille", 0),
    # la liste « En attente de Sketchfab » (décembre 2026, tools/sketchfab/liste.mjs)
    "craft":      (SKF, CC_BY, "aucune", 0),
    "rue":        (SKF, CC_BY, "boite", 0),
    "jardin":     (SKF, CC_BY, "boite", 0),
    "hopital":    (SKF, CC_BY, "boite", 0),
    "magasin":    (SKF, CC_BY, "boite", 0),
    "ecole":      (SKF, CC_BY, "boite", 0),
    "bureau":     (SKF, CC_BY, "boite", 0),
    "camp":       (SKF, CC_BY, "boite", 0),
    "butin":      (SKF, CC_BY, "aucune", 0),
    "recit":      (SKF, CC_BY, "aucune", 0),
    "vivant":     (SKF, CC_BY, "aucune", 0),
    # les vrais modèles à la place des objets fabriqués par le code (tools/sketchfab/objets.mjs ; auteurs : objets.json)
    "bourg":      (SKF, CC_BY, "aucune", 0),
    "haut":       (SKF, CC_BY, "aucune", 0),
    "objet":      (SKF, CC_BY, "aucune", 0),
    "golf":       (SKF, CC_BY, "aucune", 0),
    "bijou":      (SKF, CC_BY, "aucune", 0),
    "bat":        (SKF, CC_BY, "aucune", 0),
    "bowling":    (SKF, CC_BY, "aucune", 0),
    "betes":      (SKF, CC_BY, "aucune", 0),             # Rex, le chien (tools/chien.py)
    "aero":       (SKF, CC_BY, "aucune", 0),             # l'aéroport du chapitre 2 (tools/sketchfab/aeroport.mjs)
    "game":       ("ancien jeu web (à remplacer, R3)", "maison", "aucune", 0),
    "kit":        ("fait pour le jeu (Blender, tools/blender/kit/kit.py)", "maison", "grille", 0),
    "rues":       ("fait pour le jeu (tools/rues.py, d'après le plan de « Low Poly City v2 »)", "maison", "grille", 0),
}

# fichier → (titre d'origine, auteur, adresse) ; repris de CREDITS.md (à tenir à jour ensemble)
AUTEURS = {
    # liste « En attente de Sketchfab » (décembre 2026)
    "craft/ferraille": ("Scrap Metal", "Rurre", "https://sketchfab.com/models/1e57de80d46442a38c8c5b2fb06888f4"),
    "craft/ressort": ("Close End Coil Spring ( 2.5cm )", "chaebol-shhi", "https://sketchfab.com/models/fc3784f48d824164b76693ab01f9d092"),
    "craft/chassis": ("Skeleton AR / M4 Pistol Grip", "Socksthecat", "https://sketchfab.com/models/a22db108f086406ba0deabe35fd4c967"),
    "craft/disque": ("Circular saw blade", "YouniqueĪdeaStudio", "https://sketchfab.com/models/219c51b8284345568e4a5a80156125ef"),
    "craft/moteur": ("Electric Motor", "Scarecrow_original", "https://sketchfab.com/models/66b2ea9eb6e5468d91d814395036a537"),
    "craft/bobine_e": ("Cable Spool", "wolfgar74", "https://sketchfab.com/models/22ddb8e02f944fb7b5662f14fdc50e5e"),
    "craft/condo": ("Capacitor", "necrophob30", "https://sketchfab.com/models/24f534d985f24e9090ae901acfe53add"),
    "craft/tube": ("2L Gas Cylinder", "Bowen154", "https://sketchfab.com/models/d91a0e517c274641b17f75ae01913336"),
    "craft/batterie_l": ("Car Battery", "DutchTheWood", "https://sketchfab.com/models/1ec2c58d7a514b5ea779381a5a49e763"),
    "craft/fiole": ("SciFi Cylinder Canisters", "Billy Jackman", "https://sketchfab.com/models/27c4732f619b4b458638e0405708d4c9"),
    "craft/pompe": ("Water Pump", "OOtis_Pro", "https://sketchfab.com/models/76ca12fd7aec4748b96445892b1a5d95"),
    "craft/gaz": ("Gas Cylinder_10MB", "Mehdi Shahsavan", "https://sketchfab.com/models/8b34f343620a446db693ffe9eb93449c"),
    "craft/piezo": ("Lighter (Game Model)", "Michael Makivic", "https://sketchfab.com/models/d593d46b2ad240d5a482ad6944bc3db3"),
    "craft/tuyau": ("Garden Hose - Curled", "PolyDavid", "https://sketchfab.com/models/ade8e50bdde04ac6815e7e5f37332515"),
    "craft/arc": ("Recurve Bow", "Sengchor", "https://sketchfab.com/models/6cfcb941316b4ac5a5ba11952c205950"),
    "craft/charge": ("Pipe Bomb", "Eugenia_K", "https://sketchfab.com/models/dab23b02f41f4d67ae06198fe0946c18"),
    "craft/masse_t": ("Weathered Wrench (Game Model)", "Michael Makivic", "https://sketchfab.com/models/66b29c557ce04bb0b14bdde2cc204a2f"),
    "craft/cuivre": ("Copper wire", "happybohra709", "https://sketchfab.com/models/d86e390c9d65434ca830fb29ea97b0ad"),
    "craft/cellule": ("18650 Battery - Rechargeable Li-Ion Cells", "YouniqueĪdeaStudio", "https://sketchfab.com/models/251370a5725c41d18e6c507193701fbc"),
    "craft/hampe": ("Metal Pipe", "lionclaw0612", "https://sketchfab.com/models/88e1ab84b33e4a98b69c1c51c24d751a"),
    "craft/anneau": ("20190_L 350UH TOROIDAL", "NEGINYOUSEFFII", "https://sketchfab.com/models/9c7d558004a04d958595470a0173b39e"),
    "craft/accu": ("Sci-Fi Power Cell Prop", "pixelgrapher", "https://sketchfab.com/models/e43322345d39429d82396a8642bb8d70"),
    "rue/velo": ("Old bicycle", "stanislau.see", "https://sketchfab.com/models/5b55b189c3ec4cc3baf427ca937afa84"),
    "rue/velo2": ("Old Bicycle", "Tidominer", "https://sketchfab.com/models/17ab00cb733443a2b552a2b620a68087"),
    "rue/boite_lettres": ("Box letter (France)", "chabychab", "https://sketchfab.com/models/d0ca6444213e4c6cbfd754a26d83be32"),
    "rue/abribus": ("Modern Bus Stop Shelter", "Ottto3d", "https://sketchfab.com/models/2904d92a65b947e7bed44319bc320e84"),
    "rue/poubelle_roulettes": ("[CC0] Garbage Bin - Ready to Unity HDRP", "karlwirbelwind", "https://sketchfab.com/models/27ae2319ba184d2588ba015f08058cbc"),
    "rue/poubelle_roulettes2": ("[CC0] Garbage Bin - Ready to Unity HDRP", "karlwirbelwind", "https://sketchfab.com/models/27ae2319ba184d2588ba015f08058cbc"),
    "rue/hautparleurs": ("Old Loudspeakers on the Pole", "TwilightFox", "https://sketchfab.com/models/ee600f20ed7e48f79deceee2a079941b"),
    "rue/sac_sable": ("Weathered Sandbag - 2048px²", "Mark Peters", "https://sketchfab.com/models/aff19e0501834ccaaf2c178a0f23751e"),
    "jardin/balancoire": ("Old Swings", "crow", "https://sketchfab.com/models/d50ec77532da4bb5be9e8445cf4da0f5"),
    "jardin/toboggan": ("Old Playground Slide", "crow", "https://sketchfab.com/models/df79bfbdfe06443e8b20ffa35f94a714"),
    "jardin/herbe_haute": ("Weeds and grass", "spoon420", "https://sketchfab.com/models/7e2b98aab6064d63bb2fc3fda8450c27"),
    "jardin/touffe_seche": ("Weeds and grass", "spoon420", "https://sketchfab.com/models/7e2b98aab6064d63bb2fc3fda8450c27"),
    "jardin/touffe_verte": ("Weeds and grass", "spoon420", "https://sketchfab.com/models/7e2b98aab6064d63bb2fc3fda8450c27"),
    "jardin/mauvaise_herbe": ("Weeds and grass", "spoon420", "https://sketchfab.com/models/7e2b98aab6064d63bb2fc3fda8450c27"),
    "hopital/lit": ("Hospital Bed", "Ansh_Singla", "https://sketchfab.com/models/0e974ea6eb9a4c069c56f152ae5162a4"),
    "hopital/brancard": ("Hospital Bed", "Carlos.Maciel", "https://sketchfab.com/models/6ce83644385c46f1968caddf7c9f5715"),
    "hopital/brancard_armee": ("Army Stretcher", "4mecharmi", "https://sketchfab.com/models/aa9beef8fca84e27a5e34f3f31a9f242"),
    "hopital/perfusion": ("Crutch and IV Drip", "Matt LeMoine", "https://sketchfab.com/models/5cc65c6aed374220b67f7d60e679153e"),
    "hopital/housses": ("smartinius body bag 3D asset", "honky", "https://sketchfab.com/models/48d33832605545828f8297b64ddf599d"),
    "magasin/caisse": ("Cash Register", "bretzel44", "https://sketchfab.com/models/1efcbed7fd124a89a9265c693d91b655"),
    "magasin/terminal": ("GAME READY POS-TERMINAL ASSET", "Oxygen3D", "https://sketchfab.com/models/0691a65af11f41008852691cfebefb1e"),
    "magasin/gondole": ("General Supermarket - Furniture", "Léonard_Doye / Leoskateman", "https://sketchfab.com/models/281dfe46d8cf495c8c6a9649ba344f8c"),
    "magasin/gondole_basse": ("General Supermarket - Furniture", "Léonard_Doye / Leoskateman", "https://sketchfab.com/models/281dfe46d8cf495c8c6a9649ba344f8c"),
    "magasin/congelateur": ("General Supermarket - Furniture", "Léonard_Doye / Leoskateman", "https://sketchfab.com/models/281dfe46d8cf495c8c6a9649ba344f8c"),
    "magasin/frigo": ("General Supermarket - Furniture", "Léonard_Doye / Leoskateman", "https://sketchfab.com/models/281dfe46d8cf495c8c6a9649ba344f8c"),
    "magasin/etal": ("General Supermarket - Furniture", "Léonard_Doye / Leoskateman", "https://sketchfab.com/models/281dfe46d8cf495c8c6a9649ba344f8c"),
    "magasin/vitrine_frais": ("Display Case for Groceries", "Kirill Chechin", "https://sketchfab.com/models/2b777f898a3d4ee9bf124390f0440b31"),
    "magasin/conserves": ("Tin can", "Ya", "https://sketchfab.com/models/f7562dd4f11f4cbaa2cac58c38a85e1c"),
    "ecole/cartable": ("School Backpack", "MadeByYeshe", "https://sketchfab.com/models/524d7fc724094ead9f203ed06bae76e1"),
    "ecole/tableau": ("Blackboard", "barism09", "https://sketchfab.com/models/34e922aab07a47df9f6032a8ac700cfd"),
    "bureau/armoire_tiroirs": ("Filing Cabinet - 6MB", "Mehdi Shahsavan", "https://sketchfab.com/models/d217a4bbdfa2426eb32ebf3b1007a8c3"),
    "bureau/armoire_ouverte": ("Filing Cabinet - 6MB", "Mehdi Shahsavan", "https://sketchfab.com/models/d217a4bbdfa2426eb32ebf3b1007a8c3"),
    "bureau/classeur": ("Office storage filing cabinet", "Chenchanchong", "https://sketchfab.com/models/e46d17161fb349059ce23e9f972e2f67"),
    "bureau/vestiaire": ("Locker Room - 1MB", "Mehdi Shahsavan", "https://sketchfab.com/models/cce67ec0e42b417a969869482c5b2d3a"),
    "bureau/casiers": ("Metal School Lockers", "Zixel", "https://sketchfab.com/models/7f1460adacd346a4a68c3e5f7a5d0d43"),
    "bureau/trousse_murale": ("Wall mount first aid kit", "AlexKurts", "https://sketchfab.com/models/e6177c57f52e4e76970d1349472a21eb"),
    "camp/lit_camp": ("Camping bed (comfort not guaranteed)", "Freyorr Res Bina", "https://sketchfab.com/models/6c9d6c64d2634ddeabd625d704862175"),
    "butin/trousse": ("First Aid Kit Box first aid", "meipal", "https://sketchfab.com/models/9be7228c7dfa4ec08e8dbfea5cbd5b39"),
    "butin/fusible": ("Electronic Fuse", "Zillious", "https://sketchfab.com/models/2c09b1e3e1d6475a99172ebe2f18cd51"),
    "butin/badge": ("A lanyard holding an ID badge", "franko981", "https://sketchfab.com/models/faef17b5db2845f19847ff6eff6d6a55"),
    "butin/caisse_mystere": ("Weapons Crate", "Sousinho", "https://sketchfab.com/models/6597d3858df94da698ece8e0038f50b7"),
    "butin/cles": ("Keys", "stfuaahil", "https://sketchfab.com/models/2dbcae14689b42ba9b55912d8be15326"),
    "butin/piles": ("AA Battery", "HusarL", "https://sketchfab.com/models/d3e533bb1bd948f68bf0a7ead9a5e211"),
    "recit/dictaphone": ("Voice Recorder", "Zack_Taylor", "https://sketchfab.com/models/ee1e07ac6f834e8eb0fac87504c4dbb3"),
    "recit/porte": ("Old Door", "Game Ready Art", "https://sketchfab.com/models/f2f77bd326c9486eaee65b87e84e9be9"),
    "recit/papier1": ("Dirty Crumpled Pieces of Paper - 6 Piece Set", "Sunbox Games", "https://sketchfab.com/models/7f8b8e5eeb74428f9f326a398baccb5d"),
    "recit/papier2": ("Dirty Crumpled Pieces of Paper - 6 Piece Set", "Sunbox Games", "https://sketchfab.com/models/7f8b8e5eeb74428f9f326a398baccb5d"),
    "recit/papier3": ("Dirty Crumpled Pieces of Paper - 6 Piece Set", "Sunbox Games", "https://sketchfab.com/models/7f8b8e5eeb74428f9f326a398baccb5d"),
    "recit/pile_papiers": ("Paper Stack", "Vivify Productions", "https://sketchfab.com/models/e8b337d31a5a44eaa7265c2dbc63fc1c"),
    "vivant/corbeau": ("Animated Crow", "emptypen2477", "https://sketchfab.com/models/0609852ae9084d8a8643517e4eae68e1"),
    "vivant/feuilles": ("Leftover tree leaves", "matousekfoto", "https://sketchfab.com/models/9b7df4b198854ccb885dd7796011796a"),
    "souterrain/portillon": ("Subway Turnstile", "Gunnar Correa", "https://sketchfab.com/models/eed7f05ffcff4251a3f1cbef98342093"),
    "souterrain/distributeur": ("train ticket vending machine", "neosearch", "https://sketchfab.com/models/bd7a03a15df947f6bd40bb89da218e77"),
    "souterrain/banc": ("Plastic Bench", "cguick", "https://sketchfab.com/models/af3ba1ecfaa242f3b5eadaa2d5b34932"),
    "souterrain/ventilation": ("Tunnel ventilation system", "ROY", "https://sketchfab.com/models/2056ff9f52ec47bcba45c2166e20c84d"),
    "zombies3d/soldat": ("Zombie Soldier", "Peter_D", "https://sketchfab.com/models/176e930e63d144cc8f615b8dd3a8c74f"),
    "zombies3d/hazmat": ("Zombie Hazmat", "LxNazarov", "https://sketchfab.com/models/49b3b4307f6a4d2386fdb02354158d04"),
    "zombies3d/civil": ("Zombie (Male 1)", "LokitoBlu", "https://sketchfab.com/3d-models/zombie-male-1-f40dda49b8b94f2faedf58679f676763"),
    "zombies3d/femme": ("Zombie (Female 1)", "LokitoBlu", "https://sketchfab.com/3d-models/zombie-female-1-ce037bf3c08e40eea92df46e4ec32b16"),
    "zombies3d/blouse": ("Medic undead | Zombie medic", "UndeadWorld", "https://sketchfab.com/3d-models/medic-undead-zombie-medic-9457320a7ab94d819877c48f1e131709"),
    "zombies3d/brute": ("Buffed Mutant", "Luka25876", "https://sketchfab.com/3d-models/buffed-mutant-c8ff306e9898424691ae516d2d151b28"),
    "zombies3d/costume": ("Undead businessman | Zombie businessman", "UndeadWorld", "https://sketchfab.com/3d-models/undead-businessman-zombie-businessman-66c454fa8eb84ee099197f2ffdc6b5cd"),
    "zombies3d/ouvrier": ("Male Zombie", "PJ8080!", "https://sketchfab.com/3d-models/male-zombie-549da820841b4c4d82d7f8b879cfa682"),
    "zombies3d/policier": ("Old Man Police Zombie", "Saqib Ali", "https://sketchfab.com/3d-models/old-man-police-zombie-d6831709893d438db66d41f50bed3de5"),
    "zombies3d/employee": ("Zombie Worker", "ancestralthz", "https://sketchfab.com/3d-models/zombie-worker-cc477591cc2840beac0a5d964060ae58"),
    "zombies3d/colosse": ("GORETHAX // The Chainbound Devourer", "Atahan3D", "https://sketchfab.com/3d-models/gorethax-the-chainbound-devourer-eb3b33890c1a49e48518ff5728de2c39"),
    "ville/ville": ("Low Poly City v2", "Riyan", "https://sketchfab.com/3d-models/low-poly-city-v2-9c06dab22dfa4292b5d6390a5148dda4"),
    "ville/carcasses": ("Burned-out Cars", "kryik1023", "https://sketchfab.com/models/701066df6b914fd08318524c7ccd96a7"),
    "ville/sacs": ("Sandbag Wall 02", "PieterSnauwaert", "https://sketchfab.com/models/6ab8f2c7db3d46f49b5b58ae0b686e2e"),
    "ville/treteau": ("Wooden barricade", "BlackMike", "https://sketchfab.com/models/4de45fef6da2497c828ef76d195e9f7f"),
    "ville/gravats": ("Rubble Pile", "meerschaumdigital", "https://sketchfab.com/models/0e6f85da3433468db226866bd43a43e7"),
    "ville/briques": ("Brick Pile", "3dwalkabout", "https://sketchfab.com/models/a61ea99ff8da40c8998741afb8a57a84"),
    "ville/papiers": ("Paper debris", "sousinho", "https://sketchfab.com/models/457624d2526744d8890d50d811ef45d7"),
    "nature/sapin": ("Pine Tree [Game-ready]", "Oskar « K1TT3N » Adamczyk", "https://sketchfab.com/3d-models/pine-tree-game-ready-dc3fbd9205cf4027a4455d1f415e0478"),
    "armes/xd": ("FPS pistol animations", "Cransh (arme : raimeiyonke, bras : DJMaesen)", "https://sketchfab.com/models/0d7a343dcb6f401197a73c91aee93f6d"),
    "armes/ak74": ("FPS AK-74m animations", "Cransh (arme : creationwasteland, bras : DJMaesen)", "https://sketchfab.com/models/94be8385c402474cacd39bc096c6ca14"),
    "armes/sniper": ("FPS animations sniper rifle", "Cransh (arme : Oleg Anufriev, bras : DJMaesen)", "https://sketchfab.com/models/c15ae8393d824f5b929e3f69691cdd31"),
    "armes/kdw": ("SMG FPS Animations", "Cransh (arme : eNse7en, bras : DJMaesen)", "https://sketchfab.com/models/ca37ea9148dc4fcc9cc632175d311b23"),
    "armes/saiga": ("FPS Saiga animations", "Cransh (arme : rwroclav, bras : DJMaesen)", "https://sketchfab.com/models/8c911e4dbe9145dfaf7b269bb351f6b4"),
    "armes/spas12": ("FPS Character Animation Pack Saps-12", "Cristian David Duque Camacho", "https://sketchfab.com/models/3e5ebbd4ace24f2e92eadb7252927b31"),
    "armes/m4a1": ("M4 - FPS Weapon Animations Pack (v.1)", "barcodegames", "https://sketchfab.com/models/662fc74dda2646cfb48fc610705768ef"),
    "armes/deagle": ("Desert Eagle | First Person Animations", "1Matzh (arme : ELIZION, bras : Blue-Spirit)", "https://sketchfab.com/models/09a213d8510a42d1b747135e85712eff"),
    "armes/scorpion": ("Scorpion | First Person Animations (2026 Remake)", "1Matzh (arme : AlexFinsher, bras : Blue-Spirit)", "https://sketchfab.com/models/f2bdfac775344004ad38d0318f0664a4"),
    "armes/m134": ("Minigun M-134 | First Person Animations", "1Matzh (arme : nik_vega, bras : NoneCG)", "https://sketchfab.com/models/be0238198a6742faaac6055dd24ef90e"),
    "bricole/etabli": ("Old Work Bench", "Oliver Triplett", "https://sketchfab.com/3d-models/old-work-bench-9fbc30ba31a546fe9370e6de2dcc0707"),
    "bricole/riveteuse": ("Silent Nail Gun", "kutejnikov", "https://sketchfab.com/3d-models/silent-nail-gun-92469b95a180407e87d2eb7dbc12c6f1"),
    "bricole/lancescie": ("R.I.P. Saw", "Andrew Jepson", "https://sketchfab.com/3d-models/rip-saw-7bb1e97f5f204c449a87fd7305d8aa83"),
    "bricole/impulsion": ("Improvised Lightgun", "Christian Rudorff", "https://sketchfab.com/3d-models/improvised-lightgun-e2c072b89454484bace2b7675f7577a2"),
    "bricole/acide": ("Chemical Launcher", "PabloDebusschere", "https://sketchfab.com/3d-models/chemical-launcher-9c46e3ec5a01483ca1000beca4620a93"),
    "bricole/chalumeau": ("Flamethrower", "Willy Decarpentrie", "https://sketchfab.com/3d-models/flamethrower-5054829f46a14bf28f70f27424327c71"),
    "bricole/arbalete": ("CROSSBOW RIGGED AND ANIMATED", "Pieter Ferreira", "https://sketchfab.com/3d-models/crossbow-rigged-and-animated-d480e45befc84d9bb56f52a4b516c122"),
    "bricole/masse": ("Electric Melee Weapons", "Lagst", "https://sketchfab.com/3d-models/electric-melee-weapons-3561fa37547045bbaa663b54ef52fb16"),
    "bricole/baton": ("Cyber-Futuristic Staff", "KyleMan", "https://sketchfab.com/3d-models/cyber-futuristic-staff-40539f43c4d247f981b90303406847c8"),
    "ville/police_brulee": ("Free Burned Police Cars", "Renafox", "https://sketchfab.com/models/ad16f7085cb047b494997cf9efed5059"),
    "ville/police_retournee": ("Free Burned Police Cars", "Renafox", "https://sketchfab.com/models/ad16f7085cb047b494997cf9efed5059"),
    "labo/baie_serveurs": ("Server Rack", "Spellkaze", "https://sketchfab.com/models/62f6779cb7e448b19aaf58544c3c7218"),
    "labo/ordinateur": ("Desktop Computer", "Tytan", "https://sketchfab.com/models/561abc2fc95941609fc7bc6f232895c2"),
    "labo/chaise_bureau": ("Office Chair Modern", "thethieme", "https://sketchfab.com/models/675f34f7304e4d92812a41e9750539aa"),
    "labo/microscope": ("Microscope", "VeeRuby Technologies", "https://sketchfab.com/models/2435e338bf7541a4b919e53df50eeeea"),
    "labo/panneaux_virus": ("Warning Signs | Virus Laboratory", "Naked Singularity Studio", "https://sketchfab.com/models/4759b716961d4e9d904088ddb5ff8360"),
    "labo/armoire_labo": ("Laboratory Cabinet Storage", "Naked Singularity Studio", "https://sketchfab.com/models/6c5d3bde09dd4f55ad973d8429441190"),
    "labo/masque_gaz": ("Gas Mask \"Hamster\"", "DenisKorablyov", "https://sketchfab.com/models/81f4750839c74cb0bb088de8ff79cd11"),
    "labo/extincteur": ("Modern Fire Extinguisher", "louis-muir", "https://sketchfab.com/models/d5aa2d0ead914e8794a7d46acc12d2d9"),
    "souterrain/rame": ("Subway Car (R62A)", "subink", "https://sketchfab.com/models/eeccd33aab144e76937c1ebdbc1faa74"),
}
VOITURES = ("Generic passenger car pack", "Comrade1280", "https://sketchfab.com/models/20f9af9b8a404d5cb022ac6fe87f21f5")
SERVICES = ("Generic civil service vehicles pack", "Comrade1280", "https://sketchfab.com/models/8ff2a13f30914932a70c7950cfa58465")
for n in ("berline", "suv", "citadine", "pickup", "monospace", "familiale", "compacte", "tout_terrain", "coupe"):
    AUTEURS["ville/" + n] = VOITURES
for n in ("police", "ambulance", "pompiers", "bus", "taxi"):
    AUTEURS["ville/" + n] = SERVICES
FORET = ("Coniferous Forest Assets Pack", "Dari", "https://sketchfab.com/3d-models/coniferous-forest-assets-pack-240ce9cf0ad3474f809a59f9446e63cd")
for n in ("sapin2", "pin", "sapin_noble", "mort", "mort2", "tronc", "rocher", "rocher2", "buisson", "fougere", "fougere2",
          "souche", "branches"):
    AUTEURS["nature/" + n] = FORET
for n in ("blouse", "brute", "civil", "costume", "employee", "femme", "ouvrier", "policier", "soldat"):
    AUTEURS["horde/" + n] = AUTEURS["zombies3d/" + n]


with open(os.path.join(HERE, "sketchfab", "objets.json"), encoding="utf-8") as f:
    OBJETS = json.load(f)
for n, v in OBJETS.items():
    AUTEURS[n] = (v[0], v[1], "https://sketchfab.com/models/" + v[2])


def read_gltf(path):
    if path.endswith(".glb"):
        with open(path, "rb") as f:
            data = f.read()
        magic, _ver, _len = struct.unpack_from("<III", data, 0)
        assert magic == 0x46546C67, path
        off = 12
        j = None
        while off < len(data):
            clen, ctype = struct.unpack_from("<II", data, off)
            if ctype == 0x4E4F534A:
                j = json.loads(data[off + 8:off + 8 + clen])
            off += 8 + clen
        return j
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def node_matrix(n):
    if "matrix" in n:
        return np.array(n["matrix"], dtype=float).reshape(4, 4).T
    t = np.array(n.get("translation", [0, 0, 0]), dtype=float)
    q = n.get("rotation", [0, 0, 0, 1])
    s = np.array(n.get("scale", [1, 1, 1]), dtype=float)
    x, y, z, w = q
    r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                  [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m = np.eye(4)
    m[:3, :3] = r * s
    m[:3, 3] = t
    return m


def bounds(j):
    """Boîte englobante du modèle en mètres (unités glTF), nœuds et échelles compris."""
    lo = np.full(3, np.inf)
    hi = np.full(3, -np.inf)
    nodes = j.get("nodes", [])
    scenes = j.get("scenes", [{"nodes": list(range(len(nodes)))}])
    roots = scenes[j.get("scene", 0)]["nodes"]
    tris = 0

    def walk(i, parent):
        nonlocal lo, hi, tris
        n = nodes[i]
        m = parent @ node_matrix(n)
        if "mesh" in n:
            for p in j["meshes"][n["mesh"]]["primitives"]:
                acc = j["accessors"][p["attributes"]["POSITION"]]
                if "min" not in acc:
                    continue
                a, b = acc["min"], acc["max"]
                for cx in (a[0], b[0]):
                    for cy in (a[1], b[1]):
                        for cz in (a[2], b[2]):
                            v = m @ np.array([cx, cy, cz, 1.0])
                            lo = np.minimum(lo, v[:3])
                            hi = np.maximum(hi, v[:3])
                if "indices" in p:
                    tris += j["accessors"][p["indices"]]["count"] // 3
                else:
                    tris += acc["count"] // 3
        for c in n.get("children", []):
            walk(c, m)

    for r in roots:
        walk(r, np.eye(4))
    if not np.isfinite(lo).all():
        return None, tris
    return [round(float(v), 3) for v in (hi - lo)], tris


def lod_on(path):
    imp = path + ".import"
    if not os.path.exists(imp):
        return False
    with open(imp, encoding="utf-8") as f:
        return "meshes/generate_lods=false" not in f.read()


def main():
    out = {}
    files = []
    for d in sorted(DOSSIERS):
        root = os.path.join(A, d)
        if not os.path.isdir(root):
            continue
        for dp, _dn, fn in os.walk(root):
            for f in sorted(fn):
                if f.endswith((".glb", ".gltf")):
                    files.append((d, os.path.join(dp, f)))
    for d, p in files:
        name = os.path.splitext(os.path.basename(p))[0]
        if d == "game":
            if not name.startswith(("gun_", "arms")):
                continue
            key = "web/" + name
        else:
            key = d + "/" + name
        if d == "bowling" and key not in OBJETS:
            continue                                # les anciens modèles du bowling : chargés par leur chemin (bowling.gd)
        src, lic, col, q = DOSSIERS[d]
        if key in OBJETS:
            lic = OBJETS[key][3]
        j = read_gltf(p)
        size, tris = bounds(j)
        anims = [a.get("name", "") for a in j.get("animations", [])]
        e = {
            "fichier": "res://" + os.path.relpath(p, G).replace(os.sep, "/"),
            "source": src,
            "licence": lic,
            "taille": size,
            "triangles": tris,
            "lod": lod_on(p),
            "collision": col,
            "qualite_min": q,
        }
        if key.startswith("zombies3d/r_"):
            e.update({"source": "Microsoft Rocketbox", "licence": "MIT", "titre": "Rocketbox Avatars (transformé en infecté, tools/infectes.py)",
                      "auteur": "Microsoft", "adresse": "https://github.com/microsoft/Microsoft-Rocketbox"})
        elif key in AUTEURS:
            t, a, u = AUTEURS[key]
            e.update({"titre": t, "auteur": a, "adresse": u})
        elif d == "ph":
            e.update({"titre": name, "auteur": "Poly Haven", "adresse": "https://polyhaven.com/a/" + name.lower()})
        elif d == "game":
            e.update({"auteur": "jeu web d'origine"})
        elif d in ("kit", "rues"):
            e.update({"auteur": "ZMBDLND"})
        else:
            print("ATTENTION : pas d'auteur pour", key, file=sys.stderr)
        if anims:
            e["animations"] = len(anims)
        if j.get("skins"):
            e["squelette"] = True
        out[key] = e
    # les deux ciels HDRI (Poly Haven, CC0)
    for h in sorted(os.listdir(os.path.join(A, "ph", "hdri"))):
        if h.endswith(".hdr"):
            n = h[:-4]
            out["hdri/" + n] = {"fichier": "res://assets/ph/hdri/" + h, "source": "Poly Haven", "licence": CC0,
                                "auteur": "Poly Haven", "adresse": "https://polyhaven.com/a/" + n}
    with open(os.path.join(G, "data", "assets.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1, sort_keys=True)
    print(len(out), "entrées →", os.path.join("data", "assets.json"))


if __name__ == "__main__":
    main()
