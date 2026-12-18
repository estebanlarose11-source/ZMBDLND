# Crédits

## Zombies en modèle 3D (licence CC BY 4.0, https://creativecommons.org/licenses/by/4.0/)

- **Zombie Soldier** par Peter_D (https://sketchfab.com/better_peter), Sketchfab,
  https://sketchfab.com/models/176e930e63d144cc8f615b8dd3a8c74f
  → le zombie « soldat » (`godot/assets/zombies3d/soldat.glb`). Utilisé tel quel, un peu assombri dans le jeu.
- **Zombie Hazmat** par LxNazarov (https://sketchfab.com/LxNazarov), Sketchfab,
  https://sketchfab.com/models/49b3b4307f6a4d2386fdb02354158d04
  → le zombie en combinaison (`godot/assets/zombies3d/hazmat.glb`). Utilisé tel quel, un peu assombri, marche
  rejouée sur place dans le jeu.
- **Zombie (Male 1)** et **Zombie (Female 1)** par LokitoBlu (https://sketchfab.com/martinezequielgorno), Sketchfab,
  https://sketchfab.com/3d-models/zombie-male-1-f40dda49b8b94f2faedf58679f676763 et
  https://sketchfab.com/3d-models/zombie-female-1-ce037bf3c08e40eea92df46e4ec32b16
  → le zombie « civil » et la zombie « femme » (`civil.glb`, `femme.glb`).
- **Medic undead | Zombie medic** par UndeadWorld (https://sketchfab.com/pythonbass.py), Sketchfab,
  https://sketchfab.com/3d-models/medic-undead-zombie-medic-9457320a7ab94d819877c48f1e131709
  → le scientifique en blouse (`blouse.glb`), maillage allégé.
- **Buffed Mutant** par Luka25876 (https://sketchfab.com/Luka25876), Sketchfab,
  https://sketchfab.com/3d-models/buffed-mutant-c8ff306e9898424691ae516d2d151b28
  → la brute (`brute.glb`), assombrie dans le jeu.

- **Undead businessman | Zombie businessman** par UndeadWorld (https://sketchfab.com/pythonbass.py), Sketchfab,
  https://sketchfab.com/3d-models/undead-businessman-zombie-businessman-66c454fa8eb84ee099197f2ffdc6b5cd
  → l'homme en costume (`costume.glb`).
- **Male Zombie** par PJ8080! (https://sketchfab.com/PhilH80), Sketchfab,
  https://sketchfab.com/3d-models/male-zombie-549da820841b4c4d82d7f8b879cfa682
  → l'ouvrier (`ouvrier.glb`), maillage allégé.
- **Old Man Police Zombie** par Saqib Ali (https://sketchfab.com/Syed.Saqib.Kazmi), Sketchfab,
  https://sketchfab.com/3d-models/old-man-police-zombie-d6831709893d438db66d41f50bed3de5
  → le vieux policier (`policier.glb`), maillage allégé, peau verte repeinte en gris cadavre.
- **Zombie Worker** par ancestralthz (https://sketchfab.com/ancestralthz), Sketchfab,
  https://sketchfab.com/3d-models/zombie-worker-cc477591cc2840beac0a5d964060ae58
  → l'employée (`employee.glb`).

- **GORETHAX // The Chainbound Devourer** par Atahan3D (https://sketchfab.com/Atahan3D), Sketchfab,
  https://sketchfab.com/3d-models/gorethax-the-chainbound-devourer-eb3b33890c1a49e48518ff5728de2c39
  → le Colosse, boss de la dernière quête (`colosse.glb`) : maillage allégé (310 000 → 50 000 triangles), sans la
  texture métal / rugosité, recalé sur le squelette du soldat et animé (`godot/tools/blender/zombies/colosse.sh`).

  Ces neuf modèles (le Colosse compris) n'avaient ni squelette ni animation : ils ont été repliés dans la pose du soldat, recalés sur son
  squelette et animés avec ses animations (marche, course, attaque, mort) par `godot/tools/blender/zombies/` (Blender).
  Les modèles ainsi modifiés restent sous licence CC BY 4.0.

  La horde derrière le grillage de la ville (`godot/assets/horde/`) reprend ces mêmes modèles (civil, femme, blouse,
  soldat, brute, costume, ouvrier, policier, employée), allégés et figés en textures d'animation par `godot/tools/blender/zombies/horde.py` : même licence.

## La ville de l'acte 2 et ses épaves (licence CC BY 4.0, https://creativecommons.org/licenses/by/4.0/)

Tous sur Sketchfab ; textures réduites, modèles allégés pour le jeu (`godot/assets/ville/`) ; la ville est salie par
le jeu (pelouses jaunies, poussière, suie) ; des fenêtres s'allument avec le courant
(carte des vitres faite par `godot/tools/ville_textures.py`).

- **Low Poly City v2** par Riyan, https://sketchfab.com/3d-models/low-poly-city-v2-9c06dab22dfa4292b5d6390a5148dda4
  → la ville (`ville.glb`), envoyée par le propriétaire.
- **Burned-out Cars** par kryik1023, https://sketchfab.com/models/701066df6b914fd08318524c7ccd96a7 → les carcasses brûlées (`carcasses.glb`).
- **Sandbag Wall 02** par PieterSnauwaert, https://sketchfab.com/models/6ab8f2c7db3d46f49b5b58ae0b686e2e → les sacs de sable (`sacs.glb`).
- **Wooden barricade** par BlackMike, https://sketchfab.com/models/4de45fef6da2497c828ef76d195e9f7f → les tréteaux (`treteau.glb`).
- **Rubble Pile** par meerschaumdigital, https://sketchfab.com/models/0e6f85da3433468db226866bd43a43e7 → les gravats (`gravats.glb`).
- **Brick Pile** par 3dwalkabout, https://sketchfab.com/models/a61ea99ff8da40c8998741afb8a57a84 → les briques (`briques.glb`).
- **Paper debris** par sousinho, https://sketchfab.com/models/457624d2526744d8890d50d811ef45d7 → les papiers par terre (`papiers.glb`).

## Forêts et rochers de la vallée (licence CC BY 4.0, https://creativecommons.org/licenses/by/4.0/)

Tous sur Sketchfab ; chaque arbre réuni en un seul objet, tronc allégé, textures en WebP, et une image de face de chaque
sapin pour les forêts au loin (`godot/tools/blender/nature/arbres.py`, `loin.py`) → `godot/assets/nature/`.

- **Pine Tree [Game-ready]** par Oskar « K1TT3N » Adamczyk (https://sketchfab.com/K1TT3N),
  https://sketchfab.com/3d-models/pine-tree-game-ready-dc3fbd9205cf4027a4455d1f415e0478 → le grand sapin (`sapin.glb`).
- **Coniferous Forest Assets Pack** par Dari (https://sketchfab.com/dariiiii),
  https://sketchfab.com/3d-models/coniferous-forest-assets-pack-240ce9cf0ad3474f809a59f9446e63cd
  → sapins, pins, jeunes sapins, arbres morts, tronc couché et rochers moussus (`sapin2`, `pin`, `sapin_noble`, `mort`,
  `mort2`, `tronc`, `rocher`, `rocher2`).

## Armes en main de 2026 : bras, armes et animations (licence CC BY 4.0, https://creativecommons.org/licenses/by/4.0/)

Tous sur Sketchfab ; allégés pour le jeu par `godot/tools/sketchfab/armes.mjs` (textures réduites, animations allégées,
décor des packs enlevé) → `godot/assets/armes/`.

- **FPS pistol animations** par Cransh (https://sketchfab.com/ccransh), https://sketchfab.com/models/0d7a343dcb6f401197a73c91aee93f6d
  (pistolet Springfield Armory XD par raimeiyonke, bras « FP Arms » par DJMaesen) → le Springfield XD (`xd.glb`).
- **FPS AK-74m animations** par Cransh, https://sketchfab.com/models/94be8385c402474cacd39bc096c6ca14
  (AK-74M par creationwasteland, bras par DJMaesen) → l'AK-74M (`ak74.glb`).
- **FPS animations sniper rifle** par Cransh, https://sketchfab.com/models/c15ae8393d824f5b929e3f69691cdd31
  (fusil par Oleg Anufriev « Naches », bras par DJMaesen) → le fusil de précision (`sniper.glb`).
- **SMG FPS Animations** par Cransh, https://sketchfab.com/models/ca37ea9148dc4fcc9cc632175d311b23
  (Masterpiece Arms 30 SST par eNse7en, bras par DJMaesen) → le MPA 30 SST (`kdw.glb`).
- **FPS Saiga animations** par Cransh, https://sketchfab.com/models/8c911e4dbe9145dfaf7b269bb351f6b4
  (Saiga 9mm par rwroclav, bras par DJMaesen) → la Saiga-9 (`saiga.glb`).
- **FPS Character Animation Pack Saps-12** par Cristian David Duque Camacho (DuqueCD7,
  https://sketchfab.com/DuqueCD7), https://sketchfab.com/models/3e5ebbd4ace24f2e92eadb7252927b31 → le SPAS-12
  (`spas12.glb`, crosse repliée enlevée).
- **M4 - FPS Weapon Animations Pack (v.1)** par barcodegames (https://sketchfab.com/barcodegames),
  https://sketchfab.com/models/662fc74dda2646cfb48fc610705768ef → la M4A1 (`m4a1.glb`), envoyé par le propriétaire.
- **Desert Eagle | First Person Animations** par 1Matzh (https://sketchfab.com/1Matzh),
  https://sketchfab.com/models/09a213d8510a42d1b747135e85712eff (Desert Eagle par ELIZION, bras « Division Agent » par
  Blue-Spirit) → le Desert Eagle (`deagle.glb`).
- **Scorpion | First Person Animations (2026 Remake)** par 1Matzh, https://sketchfab.com/models/f2bdfac775344004ad38d0318f0664a4
  (CZ Scorpion Evo 3 A1 par AlexFinsher, bras par Blue-Spirit) → le CZ Scorpion (`scorpion.glb`).
- **Minigun M-134 | First Person Animations** par 1Matzh, https://sketchfab.com/models/be0238198a6742faaac6055dd24ef90e
  (Minigun M-134 par nik_vega, bras par NoneCG) → la minigun (`m134.glb`).

## Établi et armes bricolées (licence CC BY 4.0, https://creativecommons.org/licenses/by/4.0/)

Tous sur Sketchfab ; allégés, tournés et mis à l'échelle par `godot/tools/sketchfab/bricole.mjs` (textures en WebP,
maillages fusionnés, animations enlevées) → `godot/assets/bricole/`.

- **Old Work Bench** par Oliver Triplett (https://sketchfab.com/OliverTriplett),
  https://sketchfab.com/3d-models/old-work-bench-9fbc30ba31a546fe9370e6de2dcc0707 → l'établi de la salle forte (`etabli.glb`).
- **Silent Nail Gun** par kutejnikov (https://sketchfab.com/kutejnikov),
  https://sketchfab.com/3d-models/silent-nail-gun-92469b95a180407e87d2eb7dbc12c6f1 → la riveteuse (`riveteuse.glb`).
- **R.I.P. Saw** par Andrew Jepson (https://sketchfab.com/ajepson),
  https://sketchfab.com/3d-models/rip-saw-7bb1e97f5f204c449a87fd7305d8aa83 → le lance-scie (`lancescie.glb`).
- **Improvised Lightgun** par Christian Rudorff (https://sketchfab.com/ChristianRudorff),
  https://sketchfab.com/3d-models/improvised-lightgun-e2c072b89454484bace2b7675f7577a2 → le canon à impulsion
  (`impulsion.glb`), maillage allégé.
- **Chemical Launcher** par PabloDebusschere (https://sketchfab.com/PabloDebusschere),
  https://sketchfab.com/3d-models/chemical-launcher-9c46e3ec5a01483ca1000beca4620a93 → le pistolet à acide
  (`acide.glb`) : munition posée à côté enlevée, vitres du barillet passées en vert acide, maillage allégé.
- **Flamethrower** par Willy Decarpentrie (https://sketchfab.com/skudgee),
  https://sketchfab.com/3d-models/flamethrower-5054829f46a14bf28f70f27424327c71 → le chalumeau (`chalumeau.glb`).
- **CROSSBOW RIGGED AND ANIMATED** par Pieter Ferreira (https://sketchfab.com/Badboy17Aiden),
  https://sketchfab.com/3d-models/crossbow-rigged-and-animated-d480e45befc84d9bb56f52a4b516c122 → l'arbalète
  (`arbalete.glb`) : bras enlevés, maillage allégé.
- **Electric Melee Weapons** par Lagst (https://sketchfab.com/Lagst),
  https://sketchfab.com/3d-models/electric-melee-weapons-3561fa37547045bbaa663b54ef52fb16 → la masse électrique
  (`masse.glb`, seulement le marteau du pack).
- **Cyber-Futuristic Staff** par KyleMan (https://sketchfab.com/KyleMan),
  https://sketchfab.com/3d-models/cyber-futuristic-staff-40539f43c4d247f981b90303406847c8 → le Bâton Électrique
  (`baton.glb`) : cristal passé en bleu électrique, maillage allégé.

## Véhicules de 2026 et mobilier du laboratoire (licence CC BY 4.0, https://creativecommons.org/licenses/by/4.0/)

Tous sur Sketchfab ; découpés et allégés par `godot/tools/sketchfab/decor.mjs` → `godot/assets/ville/` et `godot/assets/labo/`.

- **Generic passenger car pack** par Comrade1280 (https://sketchfab.com/comrade1280), https://sketchfab.com/models/20f9af9b8a404d5cb022ac6fe87f21f5
  → berline, SUV, citadine, pick-up, monospace, familiale, compacte, tout-terrain, coupé.
- **Generic civil service vehicles pack** par Comrade1280, https://sketchfab.com/models/8ff2a13f30914932a70c7950cfa58465
  → voiture de police, ambulance, camion de pompiers, bus, taxi. Modifiés : inscriptions passées en français (« URGENCE 17 »,
  « SAPEURS-POMPIERS 18 », girouette du bus « HOPITAL NORD ») par `godot/tools/ville_textures.py` ; gyrophares ajoutés par le jeu.
- **Free Burned Police Cars** par Renafox (https://sketchfab.com/kryik1023), https://sketchfab.com/models/ad16f7085cb047b494997cf9efed5059
  → les voitures de police brûlée et retournée.
- **Server Rack** par Spellkaze, https://sketchfab.com/models/62f6779cb7e448b19aaf58544c3c7218 → les baies de serveurs.
- **Desktop Computer** par Tytan (https://sketchfab.com/tylerhalterman), https://sketchfab.com/models/561abc2fc95941609fc7bc6f232895c2 → les ordinateurs.
- **Office Chair Modern** par thethieme, https://sketchfab.com/models/675f34f7304e4d92812a41e9750539aa → les chaises de bureau.
- **Microscope** par VeeRuby Technologies (https://sketchfab.com/veerubyinc), https://sketchfab.com/models/2435e338bf7541a4b919e53df50eeeea → les microscopes.
- **Warning Signs | Virus Laboratory** et **Laboratory Cabinet Storage** par Naked Singularity Studio (https://sketchfab.com/nakedsingularity),
  https://sketchfab.com/models/4759b716961d4e9d904088ddb5ff8360 et https://sketchfab.com/models/6c5d3bde09dd4f55ad973d8429441190
  → les panneaux « danger biologique » et les armoires du labo.
  Modifiés : textes des panneaux traduits en français et écran des ordinateurs redessiné (`godot/tools/labo_textures.py`).
- **Gas Mask "Hamster"** par DenisKorablyov, https://sketchfab.com/models/81f4750839c74cb0bb088de8ff79cd11 → les masques à gaz.
- **Modern Fire Extinguisher** par louis-muir (https://sketchfab.com/louir-muir), https://sketchfab.com/models/d5aa2d0ead914e8794a7d46acc12d2d9 → les extincteurs.

## Le souterrain : la rame de métro (licence CC BY 4.0, https://creativecommons.org/licenses/by/4.0/)

- **Subway Car (R62A)** par subink (https://sketchfab.com/subink), https://sketchfab.com/models/eeccd33aab144e76937c1ebdbc1faa74
  (récupéré par le jeu de données Objaverse, licence d'origine conservée) → les deux voitures arrêtées à la station
  Bellevigne (`godot/assets/souterrain/rame.glb`). Modifiées : les deux images d'origine (affiches réelles, plan en anglais)
  sont retirées du fichier et remplacées par nos images en français (`godot/tools/souterrain_textures.py`), deux portes
  arrachées (triangles retirés au chargement), inox terni, vitres salies, éclairage éteint (`godot/scripts/souterrain.gd`).

## Voix de la radio (licence CC BY-SA 4.0, https://creativecommons.org/licenses/by-sa/4.0/)

- Voix française « pierre » du modèle `fr_FR-upmc-medium` (Université Pierre-et-Marie-Curie), synthèse Piper
  (https://github.com/rhasspy/piper). Les phrases de Roussel (`godot/assets/radio/`, fabriquées par
  `godot/tools/radio.py`) passent dans un filtre « radio » ; elles sont sous la même licence CC BY-SA 4.0.
- Voix « jessica » du même modèle pour la docteure Valcourt ; le survivant du gymnase est la voix « pierre » baissée
  et ralentie (ffmpeg), même licence.
- Le haut-parleur de l'armée de l'étape 24 (`godot/assets/vivant/hautparleur.ogg`, fabriqué par
  `godot/tools/vivant.py`) : voix « pierre » du même modèle, un peu ralentie, filtre « mégaphone » et échos sur les
  façades ; même licence CC BY-SA 4.0.
- Les 4 dictaphones de l'étape 22 (`godot/assets/dicta/`, fabriqués par `godot/tools/documents.py`) : voix « pierre »
  et « jessica » du même modèle (Marchal, Valcourt, l'infirmière Moreau, le sergent Ferrand), filtre « petit
  haut-parleur » ; même licence CC BY-SA 4.0.

## Décors, textures et éclairage (CC0)

- Poly Haven (https://polyhaven.com) : textures, modèles du décor, photos HDRI (dont le ciel de l'acte 2,
  « Kloppenheim 07 (pure sky) », ciel couvert depuis R2 (avant : « Kiara 7 late afternoon ») ; le sol de la vallée : grass_ground, forrest_ground_03, rocky_terrain_03, aerial_grass_rock ;
  ce qui pousse au sol : grass_medium_01 et 02 (herbes hautes), fern_02 (fougères), shrub_03 (buissons),
  dry_branches_medium_01 (branches mortes), tree_stump_01 (souches), allégés par `godot/tools/blender/nature/sol.py` ;
  les maisons de la ville (R2) : red_brick, white_plaster_rough_01, yellow_plaster, worn_cracked_plaster,
  exterior_wall_cladding, distressed_painted_planks, clay_roof_tiles_02, grey_roof_tiles, wood_shutter,
  wooden_garage_door, modular_metal_gutter ; les jardins et les rues (R2 d) : modular_electricity_poles, shrub_02 à 04,
  painted_wooden_bench, planter_box_01 et 02, plastic_monobloc_chair_01, outdoor_table_chair_set_01,
  garden_gnome, watering_can_metal_01, exterior_aircon_unit, garden_hose_wall_mounted_01, power_box_01,
  utility_box_01, green_metal_rust).
  ; les deux photos des documents (étape 22), recadrées en perspective par `godot/tools/documents.py` :
  overcast_industrial_courtyard (le centre de recherche) et fish_hoek_beach (la mer)
  ; le mobilier des bâtiments (R5) : SchoolDesk_01, SchoolChair_01, standing_chalkboard_01, wheelchair_01,
  vintage_crutches_01, medical_tape, CoffeeCart_01, modern_arm_chair_01, security_camera_02, Megaphone_01,
  bleach_bottle, multi_cleaner_bottle, plastic_bottle_gallon, plastic_container, stationery_supplies,
  plastic_broom, dustpan, painted_wooden_cabinet, wooden_bookshelf_worn, projector_screen, portable_searchlight ;
  tissus : rough_linen, fabric_leather_02, hessian_230 — CC0
- ambientCG (https://ambientcg.com) : textures, décalcomanies et façades des tours de bureaux au loin (Facade021A, 022A, 024A, 025A) ;
  carrelage du métro (Tiles133D, Tiles134D) ; feuilles de lierre (LeafSet029, LeafSet017) pour `godot/tools/lierre.py` ; LeafSet017 aussi pour les feuilles mortes que
  le vent pousse (étape 24, `godot/tools/feuilles.py`, recolorées en brun d'automne).
- Ambiances du souterrain (eau, tunnel, gouttes) : faites par le jeu à partir de bruit filtré (`godot/tools/souterrain_sons.py`).
