# Ce qui manque encore dans Unreal (pour la direction artistique)

Liste tenue par Claude. Le jeu tourne déjà sans ces éléments : tant qu'un modèle manque, il pose une forme simple à
la bonne taille. Tout ce qui est fourni suit `ASSETS-UE5.md` (dossier `/Game/ZMB/...`, préfixe, échelle réelle 1 unité
= 1 cm, avant +X, pivot au sol, Nanite pour le décor statique) puis se déclare dans `Content/Data/assets_ue.json`.
La liste complète des 310 identifiants (taille, triangles, squelette, fichier actuel, licence, auteur) :
`ASSETS-LISTE.csv`. Règles : réaliste, rien d'un autre jeu, pas de marque ni de personne réelle, CC0 ou CC BY
seulement (à créditer dans `CREDITS.md`), pas de low-poly.

## 1. À importer et régler dans Unreal (les fichiers existent déjà dans `unreal/Import/Sources/`)

| Quoi | Fichiers | Ce qu'il faut dans Unreal |
|---|---|---|
| 11 zombies animés | `zombies3d/*.glb` (civil, femme, blouse, costume, employee, ouvrier, policier, soldat, brute, hazmat, colosse) | importés par `zmb_import_zombies.py` (SK_, physics asset automatique, animations) ; reste à vérifier dans l'éditeur les corps du `PHYS_` (tête, cuisses, mollets, bras, avant-bras) pour le ragdoll |
| 10 armes à la 1re personne avec bras | `armes/*.glb` (xd, deagle, sniper, kdw, scorpion, saiga, spas12, m4a1, ak74, m134) | `SK_` en main avec ses animations (tir, rechargement, sortie, visée) + une version `SM_` posée au sol (armes des caches) |
| 5 armes d'établi | `bricole/*.glb` (riveteuse, arbalète, chalumeau, masse, bâton électrique) | `SK_` en main et `SM_` au sol |
| Horde derrière le grillage | `horde/*.glb` (9 silhouettes allégées) | instances animées (Vertex Animation ou Anim Sharing) |
| Corbeau, feuilles mortes | `vivant/corbeau.glb` (14 animations), `vivant/feuilles.glb` | `SK_` animé ; Niagara pour les feuilles |
| Décor pas encore posé | `kit/` (15 profils : moulures, plinthes, rails, rideau de fer…), `nature/` (arbres, sapins, rochers, fougères, souches), `souterrain/` (rame de métro, portillon, distributeur, banc, ventilation, affiches), `jardin/`, `rue/`, `ville/`, `bureau/`, `magasin/`, `recit/porte.glb`, `labo/armoire_labo.glb` (porte animée) | `SM_` (Nanite) ; la rame et l'armoire de labo gardent leur animation |
| Objets de butin | `butin/` (clés, piles, trousse) | `SM_` (affichés au sol et dans le sac) |
| Voix de la radio (Roussel) | `radio/*.ogg` (66 phrases) | `S_` dans `/Game/ZMB/Audio/Radio` (lot U8) |
| Dictaphones | `dicta/*.ogg` (d03, d05, d14, d18) | `S_` dans `/Game/ZMB/Audio/Dictaphones` (lot U7b) |
| Haut-parleur de l'armée | `vivant/hautparleur.ogg` | `S_` (lot U11) |
| Décalcomanies | `decals/*.png` (sang, fissures, salissures, fuites, suie, rouille) | matériaux de decal `M_Decal_*` |
| Textures françaises | `labo_fr/`, `ville_fr/`, `rues/` (lierre, panneaux), `hopital/` (housses) | `T_` sur les matériaux concernés |
| Polices | `fonts/` (Bebas Neue, Inter, Liberation Serif) | `Font` pour l'interface (lot U10) |

## 2. À produire (rien n'existe encore)

- **Animations de zombies en capture de mouvement** : les 5 reçues (saisie, coup reçu, chute, ramper, dévorer) sont des
  essais procéduraux ; à remplacer par des versions plus naturelles si elles sonnent faux en jeu. Le modèle hazmat
  a un autre squelette (53 os) : ces 5 animations ne lui vont pas, il lui faut les siennes.
- **PNJ** : Roussel, Dr Henri Valcourt (homme), Marc Delacroix, Camille Moreau, les pillards des Vance (`SK_` animés).
- **Animaux infectés réalistes** (H18) : chien de garde infecté d'abord (plaques osseuses à l'épaule, animations de
  grondement, bond, esquive), puis sanglier cuirassé et cerf muté. Le chien et le sanglier du pack V4 sont trop
  « dessin animé » : à refaire réalistes.
- **Véhicules et façades réalistes** : ceux du pack V4 font environ 4 600 triangles, trop simples (pas de low-poly).
- **Effets Niagara** : sang (impacts, gouttes des plaies), étincelles, fumée, poussière, douilles, flamme du chalumeau,
  feuilles qui volent.
- **Ciels HDRI** : `hdri/debris_basement_corridor`, `hdri/kloppenheim_07_puresky` (Poly Haven, CC0).
- **38 modèles Poly Haven** (CC0) pas encore dans Unreal : caged_hanging_light, concrete_road_barrier_02,
  exterior_aircon_unit, garden_hose_wall_mounted_01, grass_medium_01, grass_medium_02, hanging_industrial_lamp,
  industrial_wall_lamp, korean_fire_extinguisher_01, ladder_sectioned_01, metal_jerrycan_green, metal_toolbox,
  modular_airduct_rectangular_01, modular_chainlink_fence, modular_electric_cables, modular_electricity_poles,
  modular_industrial_pipes_01, modular_metal_gutter, modular_pipes, modular_street_seating, mounted_fluorescent_lights,
  pipe_wrench, plastic_crate_03, portable_searchlight, projector_screen, retro_multimeter, rollershutter_window_01,
  shrub_01 à shrub_04, standing_chalkboard_01, stick_grenade, street_lamp_02, vintage_flashlight, wooden_crate_02
  (à télécharger sur polyhaven.com en glTF, importer en `SM_`).

## Reçu de la direction artistique (livraison AtelierUE5, branche graphics-v3)

- **29 icônes** du sac et du HUD (CC0) : `unreal/Import/Icones/`, importées par `zmb_import_icones.py`, déclarées dans
  le registre (`icones/<id>`).
- **Surfaces** `asphalt_02`, `concrete_debris`, `gravel_floor` (Poly Haven, CC0) : `GraphicsV3/ZMBLAND/textures/`,
  posées par `zmb_textures_v4.py` sur les gravats et le gravier (l'asphalte attend une matière de route).
- **5 animations de zombie** (FBX, armature de `zombies3d/costume.glb`, CC BY 4.0) : `unreal/Import/Animations/`,
  importées sur chaque squelette par `zmb_import_zombies.py` et jouées par AZZombie.

## 3. Les systèmes de jeu (côté Claude, en C++)

Pas pour la direction artistique, pour mémoire : troc, butin des zombies, dictaphones (U7b), radio et quêtes (U8),
refuges et sauvegarde (U9), HUD final, menus et carte (U10), bruit, peur, horde, effets (U11), établi (U12),
Colosse et fins (U13), puis H9 à H18. Voir `../A-FAIRE.md`.
