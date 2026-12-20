# Trois mécaniques de survie pour La Brèche

Décisions du propriétaire pour H9, H10, H12 et H16. Écarter les faux morts et ne pas ajouter de filtre audio derrière les murs. Ne pas supprimer les traitements sonores déjà en place. Conserver la caméra stable.

## Intégration par Claude

Correctif autonome basé sur ue5 au commit fffeb24e. Sur une copie propre de ue5, depuis la racine du dépôt, après avoir vérifié les éventuelles évolutions de U11.

```sh
git fetch origin graphics-v3
git restore --source=origin/graphics-v3 --worktree -- Survie
git apply --check Survie/survie.patch && git apply Survie/survie.patch
git diff --check
git add unreal/ZMBLAND/Source/ZMBLAND/ZSurvie.h
```

Inclure aussi les sept fichiers C++ modifiés dans le commit. Les deux ordres d’application avec Furtivite/h9.patch ont donné les mêmes sources. Si le contrôle échoue, comparer avec les changements de Claude avant intégration. Ne pas fusionner toute la branche graphique.

## Ce que couvre le test isolé

```sh
g++ -std=c++17 -Iunreal/ZMBLAND/Source/ZMBLAND Survie/test.cpp -o test_survie
./test_survie
```

Calcul du stress à quatre cadences, récupération, résistance et réutilisation des traverses, seuils et indépendance des dégâts par os. La compilation du module Unreal et les contrôles ci-dessous restent à faire.

## Contrôles en jeu sous UE 5.6

1. **Souffle.** Rester à l’arrêt à proximité d’un zombie en chasse, prendre un coup puis se mettre à l’abri. La respiration se calme progressivement. Sous 30 % de santé elle reste audible. Vérifier la retenue du souffle à la lunette. La même piste sert à la fatigue et au stress. Aucun effet de caméra. La proximité est calculée en 3D quatre fois par seconde, sans filtrage des murs.
2. **Barricade temporaire.** Déverrouiller une porte normale du complexe, attendre la fin de son ouverture puis se retourner vers elle à environ un mètre. Maintenir E ou X 1,6 s. Une présence dans le passage empêche la pose. Retrait en 0,8 s sans réparation. Tester trois coups d’un poursuivant seul et deux d’une brute. Les traverses bloquent les pions, laissent passer les tirs et gardent le trajet de navigation pour que les poursuivants approchent. Les impacts sont simulés par la porte selon la présence de poursuivants à portée de l’autre côté. Vérifier les collisions des rampants et les montants. Pas de sauvegarde des renforts entre les sessions. Modèles temporaires en métal, sans meuble à déplacer.
3. **Membres.** Vérifier les Physics Assets et le canal Balle sur chaque modèle. Les impacts localisés demandent une tête, un tronc et des membres reconnus. Sinon le jeu garde sa capsule. Sur un zombie ordinaire vivant, cumuler sur un même os 30 % de la vie maximale pour un bras ou 45 % pour une jambe. Tester aussi la chevrotine. Un bras perdu retire la saisie et réduit les dégâts des attaques suivantes de 35 %. Une jambe perdue déclenche chute et reptation si les deux animations existent. Les brutes sont exclues de ces ruptures. Le membre est masqué sur le squelette, sans morceau détaché ni modèle de coupe. Contrôler le ragdoll et la présence de collisions sur les os restants. Vérifier le coût des requêtes physiques sur la GTX 1050 Ti.
