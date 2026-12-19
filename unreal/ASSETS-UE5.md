# Modèles, textures et effets — organisation pour la direction artistique

La direction artistique (ChatGPT, côté propriétaire) fournit les modèles, textures, animations et effets.
Le code ne connaît que des **identifiants** ; un modèle arrive dans le jeu en trois gestes :

1. **Importer** le fichier dans le bon dossier `/Game/ZMB/...` (tableau plus bas), avec le bon préfixe de nom.
2. **Déclarer** son chemin dans `Content/Data/assets_ue.json`, en face de son identifiant :
   `"camp/lit_camp": "/Game/ZMB/Environnement/Ville/SM_LitCamp"`.
3. **Relancer** le jeu (ou taper `zmb.assets.relire` dans la console `~`). Plus besoin de toucher au C++.

Tant qu'un identifiant est vide, le jeu pose un **repli** (forme simple à la bonne taille) et l'écrit une fois dans le
journal (`Registre : « x » n'a pas encore de modèle`). La liste complète des 307 identifiants, avec la taille réelle
attendue, le modèle actuel comme référence (fichier, licence, auteur), est dans **`ASSETS-LISTE.csv`** (s'ouvre dans un
tableur). Après un import, relancer `python3 unreal/Outils/registre_assets.py` met la colonne « état » à jour.

On peut aussi envoyer à Claude des images ou des fichiers : il les range, remplit `assets_ue.json` et branche le code.

## Remplacer un modèle déjà posé dans la carte

La carte est posée par `zmb_import_carte.py` avec les modèles provisoires (`unreal/Import/Carte/modeles`), importés dans
`/Game/ZMB/_Import/Modeles/<identifiant>`. Chaque pose garde le repère de ce modèle provisoire. Un nouveau modèle qui
le remplace doit donc **reprendre son repère** : même pivot, même orientation, même taille. Le plus simple : ouvrir le
modèle provisoire dans l'éditeur, poser le nouveau à côté, aligner, exporter. Ensuite, mettre son chemin dans
`assets_ue.json` et relancer `zmb_import_carte.py` : toutes les poses prennent le nouveau modèle.

Pour un modèle **neuf** (qui n'a pas encore de modèle provisoire), on suit les règles ci-dessous (avant +X,
pivot au sol).

## Règles communes

- **Originalité** : rien qui vienne d'un autre jeu, pas de marque, pas de personne réelle. Modèles faits pour le jeu,
  ou sous licence CC0 / CC BY (créditer dans `CREDITS.md`). Pas de low-poly.
- **Échelle réelle** : 1 unité = 1 cm. Une porte fait 210 cm, un lit de camp 190 × 70 cm.
- **Pivot** : au sol, au centre de l'emprise (au milieu de la base). Pour une arme : à la poignée.
- **Avant** : l'avant de l'objet regarde **+X** (convention Unreal). Haut = +Z.
- **Nanite** : activé pour tout décor statique (murs, meubles, voitures, végétation dure). Pas pour les objets
  translucides ni les squelettes.
- **Collisions** : simples (boîtes, capsules, enveloppes convexes `UCX_`) ; pas de collision « complexe comme simple »
  sur les gros décors.

## Dossiers et préfixes

| Dossier | Contenu | Préfixes |
|---|---|---|
| `/Game/ZMB/Environnement/Complexe` | le complexe souterrain (sas, galeries, labo, salle forte, bureaux) | `SM_`, `MI_` |
| `/Game/ZMB/Environnement/Ville` | rues, façades, voitures, mobilier urbain, camp médical | `SM_`, `MI_` |
| `/Game/ZMB/Environnement/Maisons` | maisons, jardins, maison Valcourt | `SM_` |
| `/Game/ZMB/Environnement/Hopital` | hôpital | `SM_` |
| `/Game/ZMB/Environnement/Souterrain` | égouts et métro | `SM_` |
| `/Game/ZMB/Environnement/Nature` | arbres, herbes, feuilles, corbeaux | `SM_`, `SK_` |
| `/Game/ZMB/Personnages/Joueur` | bras du joueur (vue à la 1re personne) | `SK_`, `A_` |
| `/Game/ZMB/Personnages/Zombies` | zombies (civil, femme, soldat, brute, spéciaux, Colosse) | `SK_`, `PHYS_`, `ABP_`, `A_` |
| `/Game/ZMB/Personnages/PNJ` | Roussel, Valcourt, Delacroix, Camille Moreau, les Vance | `SK_` |
| `/Game/ZMB/Armes` | armes en main et au sol, chargeurs, munitions | `SK_` (en main), `SM_` (au sol) |
| `/Game/ZMB/Objets` | butin, documents, trousses, outils, pièces de craft, objets de décor | `SM_` |
| `/Game/ZMB/Materiaux/Maitres` | matériaux maîtres (béton, carrelage, métal peint, bois, tissu, peau, sang) | `M_` |
| `/Game/ZMB/Materiaux/Instances` | instances de matériaux | `MI_` |
| `/Game/ZMB/Textures` | textures (et ciels HDRI) | `T_` |
| `/Game/ZMB/VFX` | Niagara : sang, étincelles, fumée, poussière, douilles, flamme du chalumeau | `NS_` |
| `/Game/ZMB/Audio/...` | ambiances, effets, voix (dictaphones, radio) | `S_`, `SC_` |
| `/Game/ZMB/Animations` | animations partagées | `A_`, `BS_` |
| `/Game/ZMB/UI` | icônes du sac, polices, textures d'interface | `T_UI_` |
| `/Game/ZMB/_Import` | les modèles provisoires de la carte importés tels quels (repères provisoires) | — |

## Textures PBR

- Nommage : `T_<Nom>_BC` (couleur de base, sRGB), `T_<Nom>_N` (normales, format DirectX : vert inversé par rapport
  à OpenGL si la source vient de Blender/glTF), `T_<Nom>_ORM` (R = occlusion, G = rugosité, B = métal, linéaire),
  `T_<Nom>_E` (émission), `T_<Nom>_H` (hauteur, si besoin).
- Résolution : 2048 pour les objets courants, 4096 pour les grandes surfaces et les héros (armes en main, visages),
  1024 pour les petits objets. Puissances de 2. Les textures virtuelles (VT) sont activées dans le projet.
- Valeurs réalistes : couleur de base sans éclairage cuit ; métal 0 ou 1 ; béton rugosité 0,8–0,95.

## Personnages et animations

- Squelette humain standard (compatible avec le mannequin d'Unreal pour pouvoir **recibler** les animations).
- Zombies : un `SK_` par type, son `PHYS_` (ragdoll : à la mort, et pour le démembrement du lot H10 les os
  `thigh_l/r`, `calf_l/r`, `upperarm_l/r`, `lowerarm_l/r`, `head` doivent exister), un `ABP_` qui lit les variables
  données par le C++ : `Vitesse`, `Etat` (erre, cherche, chasse, mange, rampe), `Attaque`, `Touche`, `Mort`.
- Animations attendues par zombie : marche lente, marche rapide, course, attente, attaque (2), saisie, coup reçu,
  chute, ramper, manger (penché sur un corps), se relever.
- **Ce que lit le C++ dès le lot U4** (avant l'`ABP_`, qui viendra avec les animations complètes) : le maillage
  `zombies3d/<type>` (registre), les **pieds à l'origine, face à +X**, à sa vraie taille ; son physics asset
  (ragdoll à la mort ; sans lui, le zombie joue `zombies3d/anim_death`) ; et cinq animations partagées, sur place
  (sans déplacement du bassin) : `zombies3d/anim_idle`, `anim_walk` (pas à 0,9 m/s), `anim_run` (1,6 m/s),
  `anim_attack` (le bras s'abat vers la moitié du geste), `anim_death`. Le C++ règle la vitesse de lecture sur la
  vitesse réelle du zombie. L'os de la tête doit finir par « head » (tir à la tête : la tête disparaît).
- Bras du joueur : un `SK_` de bras par arme (ou un seul bras + armes attachées), animations : sortir, ranger,
  attente, tir, recharger (chargeur vide / partiel), désenrayer, garnir un chargeur, viser.

## Ce que le code attend déjà (lots en cours)

Voir la colonne « identifiant » de `ASSETS-LISTE.csv`. Les premiers utiles, par ordre d'arrivée dans la migration :
1. le décor du sas d'entrée et des galeries (lot U1) ;
2. le pistolet de départ `armes/xd` et ses bras (lot U3) ;
3. le zombie civil (lot U4) ;
4. les icônes du sac (lot U5).

## Icônes du sac (lot U5)

L'écran du sac cherche `icones/<id>` dans `assets_ue.json` (texture carrée, fond transparent, 256 × 256, trait clair
sur transparent : le code la teinte). Sans icône, il écrit l'initiale. Identifiants : les objets de
`Content/Data/sac.json` (trousse, bouteille, brique, conserve, cigarettes, alcool, cafe, antibio, entretien, bandage,
attelle, dose), les boîtes de cartouches `mun_9mm`, `mun_556`, `mun_762`, `mun_545`, `mun_50ae`, `mun_12`, et les
pictos de l'interface : sac, poids, coeur, pile, souffle, repere, alerte, rouage, souris, fusil, pistolet.

## Revue du pack V4 (graphics-v3, 19 décembre 2026)

- **Textures** (`GraphicsV3/ZMBLAND/textures`, Poly Haven CC0, créditées) : prises. `Content/Python/zmb_textures_v4.py`
  les importe et règle sur place les instances de la carte, à la taille réelle (EchelleUV). Sur les 139 propositions
  de `Correspondances.json`, 78 sont retenues (même famille de surface ; quelques-unes posées sur une surface plus juste
  du pack : parpaings → concrete_block_wall, briques → factory_brick, carrelages → dirty_tiles, skaï → brown_leather).
  Écartées : tuiles et ardoises (pas de surface de toit dans le pack), enduits lisses blancs et jaunes, plastiques,
  tissus (lin, jute, toile : le jean n'en est pas), caoutchouc, rideaux de fer à lames, inox, grilles, sang, plafonds
  de bureau. Manquent au pack alors que `Correspondances.json` les cite : asphalt_02, concrete_debris, gravel_floor.
  À fournir pour aller plus loin : une tuile mécanique, une ardoise, un enduit blanc gratté, un plastique sale, un lin,
  une toile de jute, un caoutchouc, une tôle ondulée à lames, un inox brossé, un plafond de bureau, et les trois manquants.
- **Véhicules et façades** (`V4/Ville`) : pas posés. Environ 4 600 triangles par véhicule : trop simple pour la règle
  « pas de low-poly » (une voiture réaliste en jeu : 40 000 à 150 000 triangles avec Nanite). Les façades sont des
  modules sans intérieur, la carte garde les siennes (ouvertures et collisions faites par le code).
- **Chien et sanglier** (`V4/Faune`) : pas posés. Style dessin animé (pointes sur le dos, collier clouté, formes
  taillées) : hors de la règle « 100 % réaliste ». Pour H18, il faut un vrai berger (ou molosse) et un vrai sanglier,
  peau et poil réalistes, sur un squelette de quadrupède avec ses animations (veille, trot, galop, menace, attaque,
  impact, mort).
