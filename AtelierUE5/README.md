# ZMBLAND • Atelier graphique UE 5.6

Livraison intermédiaire de sources. Branche graphics-v3, référence ue5 c6a89cc. Aucune modification du scénario, du C++, des cartes ou du registre. Ne pas fusionner toute la branche graphique dans ue5.

## Pour Claude

1. Extraire le dossier AtelierUE5 hors de Content. Le ZIP contient les données lourdes. Depuis GitHub seul, lancer `python Import/polyhaven.py` dans AtelierUE5 avec Python 3 et curl, puis copier depuis GraphicsV3/ZMBLAND/textures les dossiers asphalt_02, concrete_debris et gravel_floor dans Surfaces. Vérifier 38 lignes OK et aucun ECHEC.
2. Ouvrir une copie de travail du projet sur ue5. Activer Python Editor Script Plugin, Editor Scripting Utilities et Interchange glTF. Exécuter Import/Importer.py par le menu Python de l’éditeur. Examiner Saved/Rapport_ZMB.csv. Le premier passage simule les opérations. Le rapport fourni dans Controles est une simulation hors éditeur.
3. Mettre LANCER à True dans la copie du script pour traiter les 29 PNG, deux HDR et neuf cartes de surface DirectX. Pour les modèles, examiner d’abord les textures, inscriptions, marques, visages, provenance et niveau de détail. Inscrire seulement les identifiants acceptés dans VALIDES, par exemple `VALIDES={'ph/concrete_road_barrier_02'}`. Les dossiers déjà présents sont ignorés, y compris les imports interrompus. Vérifier les journaux. Les GLB du projet restent dans unreal/Import/Sources. Le script ne télécharge rien.
4. Dans /Game/ZMB_Atelier, contrôler les dimensions en cm, la face avant +X, le haut +Z, le pivot au contact du sol, les collisions et les matériaux. Les glTF sont en mètres. Contrôler la conversion sur la barrière de 1,11 m de haut avant traitement par lot. Vérifier Nanite dans l’éditeur pour le décor opaque ou masqué. Pour les surfaces, utiliser Diffuse en sRGB, nor_dx en normale et arm linéaire avec R occlusion, G rugosité, B métal. Ne pas doubler la normale avec nor_gl. Vérifier les HDR comme TextureCube, dont un panorama intérieur et un ciel extérieur.
5. Déplacer et renommer uniquement les objets validés dans l’éditeur selon Controles/Sources.csv et unreal/ASSETS-UE5.md. Les chemins cibles sont indicatifs. Renseigner les identifiants concernés dans Content/Data/assets_ue.json puis relire avec zmb.assets.relire. Vérifier les cinq niveaux, les collisions et le coût GPU. Aucun placement automatique.

## Animation et physique

Les cinq FBX contiennent chacun une action sur l’armature de zombies3d/costume.glb, sans géométrie. Réimport testée dans Blender 4.3.2. Importer en animation seule avec un squelette compatible. Si hiérarchie ou racine différente entre glTF et FBX, utiliser un squelette intermédiaire et IK Retargeter. Contrôler orientation, appuis, contacts, transitions et boucles de Ramper et Devorer. Les mouvements sont des essais procéduraux, sans capture ni validation en jeu.

Pour chaque SK_ final, contrôler les corps PHYS_ de tête, cuisse, mollet, bras et avant-bras des deux côtés. Mapper Head, UpLeg, Leg, Arm et ForeArm aux noms réellement importés. Créer l’ABP_ avec Vitesse, Etat, Attaque, Touche et Mort après confirmation des types C++. ZZombie.cpp utilise AnimationSingleNode et PlayAnimation, qui peuvent court-circuiter l’ABP. Ne pas remplacer le pilote sans test. Pour chaque arme séparer les bras avant de créer le SM_ de ramassage.

## État et limites

Controles/Migration.csv vérifie les chemins Git de 1 713 lignes, dont 356 destinations renseignées. Ce contrôle ne prouve ni présence dans une carte ni import. Controles/PolyHaven.csv donne les résultats Blender pour les 36 modèles nommés et deux panoramas. Les fichiers sources restent en revue, en particulier les objets avec inscriptions et les maillages simplifiés. Deux autres identifiants ne sont pas précisés si le total visé est 38 modèles hors HDRI.

Les voix CC BY-SA, les polices et les fichiers sans licence compatible confirmée sont écartés. Réenregistrer les 71 pistes en français avec droits compatibles et corriger la référence à Henri Valcourt, homme. Vérifier aussi les decals et textures locales avant réemploi. La horde légère et les anciens modèles V4 restent exclus.

Restent à produire ou valider les PNJ Roussel, Dr Henri Valcourt, Marc Delacroix, Camille Moreau et pillards Vance, le chien infecté puis le sanglier et le cerf, les véhicules et façades réalistes et les sept systèmes Niagara (sang, étincelles, fumée, poussière, douilles, flamme, feuilles). Aucun uasset, PHYS, ABP ou niveau livré. Unreal Editor indisponible sur la machine de préparation.

## Crédits à conserver

- Poly Haven, CC0 1.0, https://polyhaven.com/license et liens individuels dans Controles/PolyHaven.csv. Surfaces https://polyhaven.com/a/asphalt_02 • https://polyhaven.com/a/concrete_debris • https://polyhaven.com/a/gravel_floor
- Icônes vectorielles originales et rendus PNG de cette livraison mis à disposition sous CC0 1.0 https://creativecommons.org/publicdomain/zero/1.0/
- « Undead businessman | Zombie businessman » par UndeadWorld (https://sketchfab.com/pythonbass.py), Sketchfab, https://sketchfab.com/3d-models/undead-businessman-zombie-businessman-66c454fa8eb84ee099197f2ffdc6b5cd • CC BY 4.0 https://creativecommons.org/licenses/by/4.0/ • Adaptation du squelette et de la pose avec cinq nouvelles animations sous CC BY 4.0. Conserver cette mention lors de la redistribution.
- Pour chaque source du dépôt, garder également les crédits originaux et consigner les modifications. Une licence dans le registre ne garantit pas la conformité visuelle.
