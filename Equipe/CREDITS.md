# Équipe • variantes masquées pour essais de jeu

Sept prototypes en équipement de protection. Les personnages sont différenciés par leur équipement. Ils partagent la même morphologie de base et une visière opaque. Ils ne constituent pas encore des portraits individuels. Camille et Marc utilisent la même coupe de combinaison. Henri Valcourt est le chercheur masculin avec badge et bouteilles. Roussel porte un casque et une radio. Trois pillards ont un équipement renforcé.

- Pour chaque GLB, importer le maillage, son squelette de 53 os et ses animations. Conserver la transformation du nœud Armature, y compris son facteur 0,01. Ne pas appliquer ce facteur deux fois. Vérification après réimport Blender en pose de repos, taille de 1,84 à 1,87 m avec équipement. Avant +X, pied au sol.
- Tous ont A_Repos, A_Marche et A_Parler. Les gestes de parole ne comprennent pas de synchronisation labiale.
- Les trois Vance ont aussi A_Course, A_Viser, A_Tirer, A_CoupRecu et A_Mort. Les clips sont procéduraux et partagés. Déplacements sur place. Régler la prise de l’arme par IK selon le modèle dans Unreal. Vérifier appuis et pénétrations des sangles et des équipements. Aucun branchement du gameplay dans ce lot.
- Ne pas substituer au squelette des zombies. Les poses de référence sont recalées. Réimport contrôlé dans Blender 4.3.2, test Unreal à faire.

## Attribution CC BY 4.0

Combinaison et squelette dérivés de Zombie Hazmat par LxNazarov, https://sketchfab.com/LxNazarov et https://sketchfab.com/models/49b3b4307f6a4d2386fdb02354158d04, via unreal/Import/Sources/zombies3d/hazmat.glb de la branche ue5. Licence reprise de CREDITS.md du dépôt. https://creativecommons.org/licenses/by/4.0/

Adaptation ZMBLAND avec assistance de ChatGPT, sous CC BY 4.0. Suppression de la tête infectée et des clips existants, recalage de la pose, matériaux, équipements masqués, animations et conversion des textures. Conserver les attributions.
https://github.com/estebanlarose11-source/ZMBDLND/tree/graphics-v3/Equipe
