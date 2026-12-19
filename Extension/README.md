# Bellevigne · six quartiers et un mini-golf

![Plan de conception des quartiers et des trois pistes](Plan.png)

Prototype de jeu pour Unreal Engine 5.6 sur la base de ue5 à b92f69cd. Le cadre de 450 × 400 m inclut le complexe, les bâtiments et les zones non accessibles. Le plan est une vue des données. Le rendu Unreal et les performances restent à vérifier.

## Raccordement par Claude

Depuis une copie de travail propre de ue5, vérifier les changements en cours de U11, notamment les données de population. Ne pas fusionner toute la branche graphique. Le générateur utilise Python 3 standard et ajoute les acteurs C++ au module existant.

```sh
git fetch origin graphics-v3
git restore --source=origin/graphics-v3 --worktree -- Extension
python Extension/construire.py
python Extension/construire.py --appliquer
git diff --stat
git status --short
```

Le script préserve les positions et identifiants initiaux et ajoute les entrées en fin de liste pour conserver les indices de sauvegarde. Il refuse un second passage. Inclure au commit les cinq nouveaux fichiers de Monde (ZQuartiers.cpp, ZQuartiers.h, ZParcours.h, ZPlan.inl, ZRects.inl), les fichiers modifiés et le générateur. Conserver les .inl même si Git les ignore localement. Après une réexportation des données de base, rétablir les nouvelles entrées avant de tester. La génération n'est pas automatique au lancement.

Régénérer les fichiers de projet, compiler ZMBLANDEditor et ouvrir L_LaBreche. Sur une copie de la carte, relancer zmb_navigation.py après compilation pour étendre le volume. Ce script de navigation sauvegarde le niveau courant. Contrôler le navmesh dynamique en jeu, les raccords ouest et est aux rues à Z 25, 85 et 157 puis l'accès sud depuis le camp. Vérifier les obstacles existants et l'absence de passage autour du barrage à Z 119. Le contrôle 2D porte uniquement sur les nouvelles formes, hors collisions de la carte importée.

## Le parcours du collègue

Depuis les résidences, monter au bois des Pins. Premier départ en coordonnées carte X −177,6 et Z −67. Se placer près de la balle jaune, regarder dans la direction du tir puis utiliser la commande d'interaction. Incliner la vue vers le bas pour réduire la puissance. Chaque piste se joue vers l'est. La suivante commence 14 m plus au sud. Après le troisième trou, rejoindre son départ pour rejouer. Le score est local à la session. Sans interruption du combat ni changement de caméra.

Le test de physique fonctionne en dehors du moteur.

```sh
g++ -std=c++17 -Wall -Wextra -Werror Extension/test_golf.cpp -o test_golf
./test_golf
```

## Étendue et vérifications

- 45 bâtiments traversants en volumes de travail, 180 fouilles supplémentaires, 15 zombies ajoutés, 6 repères sur le plan, voies et wagons, camping, kiosque, maison Mercier et horlogerie avec coffre à cadenas. Contrôler la densité de butin et les connexions aux quêtes. Les accès au labo secret et au métro depuis ces nouveaux sites, les animaux et l'évacuation en autocar restent à intégrer.
- Décor instancié, mobilier et enseignes créés à proximité par cellules de 48 m, conservés après visite avec distance de visibilité. Sol et enveloppes créés au lancement. Aucun déchargement mémoire complet. Le sapin requiert le modèle nature/sapin dans le registre. Aucun cube de remplacement pour les arbres manquants.
- Contrôler les temps de chargement, la mémoire et le coût de la navigation sur GTX 1050 Ti. Les bâtiments utilisent des formes provisoires à habiller, avec des matériaux du projet. Les marques d'impact prévues par Entraide ciblent des composants statiques et peuvent nécessiter une adaptation aux instances créées en jeu.
- Pour refaire le schéma avec NumPy et Matplotlib, exécuter python Extension/plan.py depuis la racine.
