# ZMBLAND • Complément pour Claude

Sources indépendantes pour la branche ue5. Le plan du jeu reste inchangé. Aucun import Unreal ni remplacement automatique. Conserver CREDITS.md avec les ressources.

## Inventaire et essais

- Icones contient les trois identifiants attendus, en SVG et PNG blanc transparent de 256 px. Utiliser les mêmes réglages que les 29 précédentes.
- Armes contient 15 GLB statiques avec textures intégrées en WebP comme les originaux. Utiliser la chaîne de conversion déjà employée pour les sources. Géométrie figée au sol et échelle de présentation estimée. Contrôler en particulier les axes locaux après conversion glTF, les accessoires et la taille près du personnage. Le sens de la longueur suit X, la bouche de chaque arme n’est pas garantie vers +X.
- Hazmat contient sept FBX à 30 images/s. Sélectionner le squelette du Hazmat de 53 os, importer uniquement les animations et contrôler le nom de racine à la conversion FBX. Tester A_CoupRecu et A_Saisie sans boucle, A_Chute puis A_Ramper en boucle, A_Devorer et A_Course en boucle, A_Mort avec maintien de la dernière image. La course est sur place. Vérifier les contacts des pieds et des mains et le raccord de chute avant intégration.
- Facades contient deux modules de rue de 12 m de large avec fond opaque, sans intérieur. Enduit sur quatre niveaux et brique sur trois. Tester Nanite et ajouter des collisions simples sur le mur. Le toit et les côtés ne constituent pas un bâtiment complet.
- Douilles contient deux accessoires visuels, longueur de 1,9 et 4,47 cm. Contrôler l’échelle après import.
- Effets contient six PNG RGBA 2 048 px. Lire les 64 cases de 256 px par rangées, de gauche à droite et de haut en bas. Alpha droit. Essais suggérés en secondes par cycle ci-dessous.

| Planche | Durée | Lecture |
|---|---:|---|
| sang_impact | 0,28 | Unique |
| gouttes | 0,65 | Unique, première et dernière cases transparentes |
| fumee | 2,40 | Unique |
| poussiere | 1,20 | Unique |
| etincelles | 0,48 | Unique, additif |
| flamme | 0,36 | Additif, lecture répétée avec fondu au raccord |

- Decals contient sept paires de 1 024 px. Couleur en sRGB avec alpha pour l’opacité. Normale tangentielle suffixée _N en espace linéaire, convention Y+, inverser le canal vert pour une cible DirectX. Les cartes sont procédurales, indépendantes des anciennes sources de licence inconnue.

## Limites des vérifications

Réimport dans Blender et contrôles de structure des fichiers. Les poses, textures, collisions, transitions et performances restent à tester dans le jeu. Le lot ne contient ni nouveau PNJ, ni animal, ni véhicule, ni réenregistrement vocal, ni police. Les voix précédentes restent exclues de ce lot. Ne pas redistribuer les voix CC BY-SA comme des ressources CC BY ou CC0.
