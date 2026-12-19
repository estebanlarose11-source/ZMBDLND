# Animaux infectés • prototypes pour les essais H18

Trois GLB à importer séparément, 27 os par animal. Le chien a des plaques d’épaule, le sanglier des défenses et une armure dorsale, le cerf des bois asymétriques. Les proportions, le pelage par couleurs de sommets et les articulations demandent une validation artistique en situation. Pas de fourrure par mèches. Conserver COLOR_0 et le multiplier par la couleur des matériaux.

Chaque fichier embarque sept clips procéduraux à 30 images/s. Réimport contrôlé dans Blender 4.3.2. Les trois animaux partagent la même logique de mouvement. À différencier et à vérifier dans Unreal, notamment les appuis, les déformations et les contacts lors du bond. Aucun son inclus.

- Boucles sur place pour A_Grondement, A_Marche et A_Course.
- A_BondAttaque avance de 43 cm puis revient. A_Esquive effectue un déplacement latéral de 52 cm puis revient. Ne pas cumuler ces translations avec celles du contrôleur.
- Jouer A_CoupRecu et A_Mort une fois. Maintenir la dernière pose de mort.
- Repère +X et sol Z nul dans Blender. Les GLB sont en mètres. Contrôler le facteur 100 lors de la conversion vers les centimètres.

Conception, géométrie, rig, matériaux et clips originaux ZMBLAND avec assistance ChatGPT, proposés sous CC0 1.0 dans la mesure des droits disponibles, https://creativecommons.org/publicdomain/zero/1.0/
https://github.com/estebanlarose11-source/ZMBDLND/tree/graphics-v3/Bestiaire
