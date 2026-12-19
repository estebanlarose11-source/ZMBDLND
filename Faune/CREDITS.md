# Faune infectée • deuxième passe

Importer séparément du dossier Bestiaire et choisir une seule version par espèce. GLB en mètres, avant +X, 27 os, 30 images/seconde. Le pelage est teinté par les couleurs des sommets. Conserver COLOR_0.

## Déplacements intégrés à A_BondAttaque

| Modèle | Avance | Hauteur libre maximale | Durée | Mouvement |
|---|---:|---:|---:|---|
| Chien | 118 cm | 32 cm | 31/30 s | Bond et fermeture de la mâchoire |
| Sanglier | 148 cm | 0 cm | 38/30 s | Charge basse |
| Cerf | 167 cm | 47 cm | 35/30 s | Bond tête baissée |

La racine conserve l’avance en fin d’attaque. Choisir soit le déplacement de la racine, soit celui du contrôleur avec extraction du déplacement. Vérifier la capsule, les obstacles et la transition vers la marche dans le moteur. A_Esquive se décale de 52 cm et revient. A_CoupRecu et A_Mort se jouent une fois. Maintenir la pose finale de mort. A_Grondement est une animation sans audio.

Les cycles de marche et de course restent sur place. Premier réglage des vitesses du contrôleur en cm/s, à ajuster sur la carte pour limiter le glissement des appuis.

| Espèce | Marche | Course |
|---|---:|---:|
| Chien | 51 | 222 |
| Sanglier | 41 | 126 |
| Cerf | 57 | 304 |

Contrôles par réimport Blender 4.3.2 sur les 21 clips. Mesure du point le plus bas à chaque image et comparaison des poses initiales et finales des boucles. Aucun test de collision dans Unreal. Les animaux restent des prototypes procéduraux.

Géométrie, matériaux, armature et animations originaux ZMBLAND avec assistance ChatGPT, proposés sous CC0 1.0 dans la mesure des droits disponibles.
https://creativecommons.org/publicdomain/zero/1.0/
https://github.com/estebanlarose11-source/ZMBDLND/tree/graphics-v3/Faune
