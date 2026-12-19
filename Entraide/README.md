# Fouille, combats, alliés et refuges

Correctif C++ pour ZMBLAND, branche ue5 à b92f69cd. Cette révision inclut déjà MiniCarte et Furtivite. Ne pas les appliquer une seconde fois. Survie reste indépendant. Les changements communs aux fichiers des zombies et des armes ont été appliqués dans les deux ordres sur cette révision.

## Intégration par Claude

Depuis une copie propre de ue5, comparer avec les changements plus récents, en particulier les impacts de U11.

```sh
git fetch origin graphics-v3
git restore --source=origin/graphics-v3 --worktree -- Entraide
git apply --check Entraide/entraide.patch && git apply Entraide/entraide.patch
git diff --check
git add unreal/ZMBLAND/Source/ZMBLAND/Monde/ZSecours.* unreal/ZMBLAND/Source/ZMBLAND/ZEntraide.h
```

Inclure aussi les sources modifiées au commit. Si le contrôle échoue, intégrer les différences à la main. Régénérer les fichiers de projet et compiler ZMBLANDEditor 5.6. Tester sur une sauvegarde de travail. Pour le test isolé des règles sans Unreal, lancer les commandes suivantes.

```sh
g++ -std=c++17 -Iunreal/ZMBLAND/Source/ZMBLAND Entraide/test.cpp -o test_entraide
./test_entraide
```

## Préparation des alliés

Importer deux personnages originaux en +X, pivot au sol, avec animations sur leur squelette. Les prototypes masqués d’Equipe peuvent servir aux essais. Dans chacun des dossiers /Game/ZMB/Secours/Soins et /Game/ZMB/Secours/Veille, nommer les assets SK_Allie, A_Repos et A_Marche. Inclure ces dossiers au cooking des assets chargés par chemin. Sans ces imports seul le nom apparaît. Vérifier la navigation au sol dans l’hôpital et l’école. Le cri réutilise le groupe horror_cri existant. Les phrases françaises sont des messages écrits, sans nouveau doublage. Vérifier le son retenu à l’écoute.

## Essais en jeu

- Dans le sas, essayer le bureau et le classeur. Relâcher pendant l’ouverture, reprendre, vider le haut puis le bas. Les 15 meubles doubles partagent un seul tirage de zéro à deux objets. Les 19 autres meubles animés ont un battant ou un tiroir. Les pièces mobiles sont des façades ajoutées au décor fixe. Contrôler leur centrage, les collisions visuelles et l’ouverture depuis les deux côtés. Les véhicules ne figurent pas dans les points de fouille de jeu.json.
- Remplir le sac. Vérifier que seules les récompenses refusées restent, sauvegarder entre les deux tiroirs puis recharger. Les catégories refusées sont conservées. Pour les munitions, la quantité et le calibre sont déterminés par GiveLoot lors de la prise. Contrôler aussi le document d10 de la commode et les caches d’armes. Les 32 scénarios autonomes simulent les transitions, sans sérialisation Unreal.
- Toucher le haut du bras ou la jambe sur un zombie ordinaire avec au moins 8 % de sa vie maximale en un impact. Vérifier rotation ou perte d’équilibre prolongée. La capsule estime la zone si le nom d’os est absent. Essayer aussi une brute et la combinaison avec Survie.
- Tirer sur des surfaces statiques bloquantes. Les 96 dernières marques restent pendant la session du composant d’arme. À la 97e vérifier le recyclage de la première. Les marques sont des disques instanciés provisoires, sans collision ni sauvegarde. Éviter les doublons avec les effets temporaires de U11.
- Approcher de l’hôpital puis de l’école. Maintenir E ou X près de chaque personne pendant 1,2 s. La secouriste rend 20 points sous 35 % de vie à moins de 2,2 m toutes les 90 s au maximum. L’éclaireur repousse un poursuivant proche toutes les 12 s au maximum. Les alliés utilisent le navmesh et tentent un regroupement en cas de séparation prolongée. Vérifier les portes, les changements d’étage et les sauvegardes. Ils ne remplacent pas le survivant du gymnase.
- Sauver un allié et terminer quatre fouilles. Au prochain repos dans chaque refuge sécurisé, vérifier la borne éclairée et la recharge de lampe. Après deux sauvetages et douze fouilles, vérifier la trousse et la remontée à au moins 75 % de vie. Chaque refuge conserve son niveau. Les alliés secourus réapparaissent près du joueur après chargement. Les délais de leurs compétences repartent à zéro.
