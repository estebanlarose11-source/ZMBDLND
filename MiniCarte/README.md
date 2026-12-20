# Mini-carte du souterrain et direction de l’objectif

Correctif pour ue5, révision fffeb24e (U10c). À appliquer depuis la racine du dépôt, sur une copie de travail propre de ue5. Garder la branche graphics-v3 séparée.

```sh
git fetch origin graphics-v3
git restore --source=origin/graphics-v3 --worktree -- MiniCarte
git apply --check MiniCarte/mini-carte.patch && git apply MiniCarte/mini-carte.patch
git diff --check
```

Le test facultatif `python MiniCarte/test_plan.py` requiert g++ et Python 3. Il extrait le calcul du cap, le découpage des salles et la sélection des sorties, avec des types simplifiés. Le test suppose la disposition U8e. Les fichiers modifiés sont ZHUD.cpp, ZSouterrain.cpp et ZSouterrain.h.

## À contrôler dans Unreal 5.6

- Compiler ZMBLANDEditor. Au sas, conserver le fond de surface. Vérifier un objectif lointain en diagonale puis un objectif proche.
- Descendre dans les égouts. La mini-carte doit afficher les passages en vert grisé, le métro en ocre et le nom du secteur sous la carte. Les carrés verts creux signalent les remontées, uniquement dans le cadre. Le plan montre les salles voisines même avant leur exploration. Il ne représente ni les obstacles mobiles ni le chemin à suivre.
- Vérifier les deux remontées près de (-16,5 m, 5,45 m) et (-46,5 m, -60,2 m). Les deux accès condamnés ne doivent pas avoir de carré vert.
- Remonter et vérifier le retour du plan de ville. Contrôler la lisibilité à 720p et 1080p. Le grand plan du sac reste inchangé.
