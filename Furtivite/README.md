# H9 • Discrétion et poursuite

Correctif C++ pour ue5 au commit fffeb24e. Les fichiers concernés sont ZZombie.cpp, ZZombie.h et le nouveau ZFurtivite.h. Compatible avec le correctif MiniCarte, sans dépendance entre les deux. À intégrer sur une copie de travail propre de ue5 depuis la racine.

```sh
git fetch origin graphics-v3
git restore --source=origin/graphics-v3 --worktree -- Furtivite
git apply --check Furtivite/h9.patch && git apply Furtivite/h9.patch
git diff --check
```

Inclure aussi le nouveau ZFurtivite.h lors du commit. Si le contrôle échoue après des changements de U11, rapprocher les modifications de perception avec celles de Claude avant intégration.

## Vérification hors moteur

```sh
g++ -std=c++17 -Iunreal/ZMBLAND/Source/ZMBLAND/Zombies Furtivite/test.cpp -o test_furtivite
./test_furtivite
```

Le test couvre le cône, les seuils de perception, le temps de recherche selon la distance du bruit et la perte de contact à 15, 30, 60 et 120 images/s. Le délai de 2,5 s commence au premier contrôle négatif. Les contrôles en poursuite sont espacés de 180 à 280 ms. Un coup vérifie à nouveau la ligne de vue au moment de l’impact.

## Essais à faire dans Unreal 5.6

1. Compiler le projet. Placer un zombie calme de face à 18 m. Sans bruit, éclairer ailleurs puis le viser. Seul le faisceau dirigé doit étendre sa vision de 13 à 22,1 m hors alerte.
2. Éclairer un zombie qui tourne le dos à 12 m. Il doit enquêter avant de voir le joueur. Couper la lampe et contourner un obstacle.
3. En poursuite, tourner au coin d’un mur, s’écarter silencieusement et attendre. Le zombie doit aller à la dernière position observée puis chercher. Faire du bruit ailleurs pour détourner sa recherche.
4. Vérifier qu’une cloison bloquant le canal Visibility arrête un coup à courte distance. Vérifier aussi les portes, vitres et accessoires dont les réponses à ce canal peuvent varier.
5. Contrôler le coût des traces avec plusieurs poursuivants sur la GTX 1050 Ti. Le faisceau est estimé depuis la torche vers le centre du zombie et la visibilité depuis ses yeux vers la tête du joueur. Vérifier les cas de couverture partielle.

Cette passe ne change ni les faux morts ni les animations de repas. Les valeurs sont des réglages de départ pour les essais.
