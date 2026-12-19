# ZMBLAND · La Brèche — version Unreal Engine 5 (branche `ue5`)

Plan de migration : `MIGRATION.md`. Modèles et direction artistique : `ASSETS-UE5.md` et `ASSETS-LISTE.csv`.

## Premier lancement (lot U0)

1. Installer **Unreal Engine 5.6** (ou plus récent) depuis le launcher Epic, et **Visual Studio 2022** avec
   « Développement Desktop en C++ » et « Développement de jeux en C++ ».
2. Récupérer la branche : `git fetch origin ue5` puis `git checkout ue5` (ou télécharger la branche en ZIP sur GitHub).
3. Double-cliquer sur `unreal/ZMBLAND/ZMBLAND.uproject`.
   - Si Unreal propose de **reconstruire les modules** (« ZMBLAND could not be compiled… rebuild now? ») : **Oui**.
     La première compilation prend plusieurs minutes.
   - Si la compilation échoue : clic droit sur `ZMBLAND.uproject` → *Generate Visual Studio project files*, ouvrir
     `ZMBLAND.sln`, choisir **Development Editor** / **Win64**, menu *Générer > Générer la solution*, puis envoyer
     à Claude le contenu de la fenêtre « Liste d'erreurs » (ou de la fenêtre « Sortie »).
   - Si une version plus récente d'Unreal est installée : clic droit sur `ZMBLAND.uproject` →
     *Switch Unreal Engine version*.
4. Dans l'éditeur : **Outils > Exécuter un script Python…** → `Content/Python/zmb_setup_projet.py`.
   Le script crée les dossiers, la carte `L_LaBreche`, l'éclairage (Lumen) et une maquette grise du complexe.
5. Appuyer sur **Jouer**. On doit apparaître **debout dans le sas d'entrée** (un repère « DEPART (sas) » flotte
   au-dessus), face à la porte des galeries. ZQSD/WASD + souris, Maj pour courir, Espace pour sauter, F pour la lampe.
6. Envoyer à Claude : une capture, et le fichier `unreal/ZMBLAND/Saved/Logs/ZMBLAND.log` (ou les lignes `LogZMB`).

## Dossiers

    unreal/ZMBLAND/
      ZMBLAND.uproject
      Config/                 réglages (Lumen, Nanite, ombres virtuelles, entrées, données à emporter)
      Source/ZMBLAND/
        Core/                 mode de jeu, contrôleur, ZCoord (coordonnées Godot -> Unreal)
        Donnees/              lecture des JSON, registre des modèles
        Joueur/               le joueur
        Monde/                la carte, les portes, les refuges… (lots suivants)
      Content/
        Data/                 les mêmes JSON que la version Godot (+ assets_ue.json, le registre des modèles)
        Python/               scripts de l'éditeur (préparation, import des modèles, construction de la carte)
        ZMB/                  les assets Unreal (créés par l'éditeur : à ne pas écrire à la main)
    unreal/Outils/            scripts à lancer hors d'Unreal (registre des modèles)
