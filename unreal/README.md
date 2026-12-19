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

## La carte (lot U1)

7. Toujours dans l'éditeur : **Outils > Exécuter un script Python…** → `Content/Python/zmb_import_carte.py`.
   La première fois, c'est long (des centaines de fichiers : 98 morceaux de décor, 169 modèles, 150 groupes
   d'instances, 186 textures) : une barre de progression s'affiche, on peut annuler et relancer (ce qui est déjà
   importé ne l'est pas deux fois). La maquette grise est remplacée par la vraie carte, aux mêmes coordonnées.
8. Jouer : on doit être dans le vrai sas d'entrée. Envoyer à Claude des captures (sas, galeries, la ville) et le
   fichier `unreal/ZMBLAND/Saved/zmb_import_carte.txt` (le journal de l'import, avec le calibrage des axes).

D'où vient la carte : `godot/tools/export_ue5.gd` (lancé par Claude) a écrit `unreal/Import/Carte` (décor en glTF,
modèles, instances, lumières, `layout_ue.json`) ; `unreal/Outils/preparer_textures.py` a écrit `unreal/Import/Textures`.

## Le joueur, les armes et les sons (lots U2–U3)

9. Recompiler (Unreal le propose à l'ouverture, ou *Générer la solution* dans Visual Studio).
10. **Outils > Exécuter un script Python…** → `Content/Python/zmb_import_sons.py` (262 sons, fabriqués par
    `godot/tools/sfx.py`, déjà prêts dans `unreal/Import/Sons`).
11. Jouer. Touches : clic gauche tirer, clic droit viser, **R** recharger (maintenu : garnir les chargeurs une
    cartouche à la fois avec les cartouches en vrac), molette ou **1 / 2 / 3** (« & é " » en AZERTY) changer d'arme,
    **T** secouer la lampe, **Maj** en visée à la lunette : retenir son souffle. Manette : RT / LT, X, Y, croix.
    On commence avec le Springfield XD (16 + un chargeur de rechange, 18 cartouches en vrac). En bas à gauche :
    vie, souffle, lampe ; en bas à droite : l'arme, les munitions et son état (usée, enrayée…).
12. À vérifier et envoyer à Claude : le tir (son, recul qui revient seul, balle qui s'arrête sur les murs), le
    rechargement (son placé dans le geste ; un chargeur entamé « tombe »), courir jusqu'à l'essoufflement (souffles),
    la lampe qui baisse, le journal `Saved/Logs/ZMBLAND.log` (lignes `LogZMB` : « Armes : 10 armes lues »,
    « Sons : … groupes trouvés »).

## Les zombies (lot U4)

13. Recompiler, puis **Outils > Exécuter un script Python…** → `Content/Python/zmb_navigation.py` : il pose le
    volume de navigation autour de la carte (touche **P** dans la vue : le sol où les zombies marchent devient vert).
    `zmb_import_carte.py` le fait aussi tout seul désormais.
14. Jouer. 89 zombies sont posés une fois pour toutes (population fixe : plus de vagues), surtout dans la ville ;
    aucun près du sas de départ ni des refuges. Tant que leurs modèles n'existent pas, ce sont des colonnes grises
    de leur taille. Ils errent, certains face à un mur, d'autres dorment debout ; ils vous voient devant eux
    (plus loin si la lampe est allumée), entendent les tirs et les pas de course, et viennent voir.
    Pour visiter sans zombies : console (touche ²) `zmb.sanszombies 1` puis relancer.
15. À envoyer à Claude : le journal (`Population : 89 zombies posés`, `Navigation : volume de …`), une capture d'un
    zombie qui vient vers vous, et ce qui cloche (zombie qui traverse un mur, qui reste bloqué, coups qui ne portent pas).

## Le sac (lot U5)

16. Recompiler et jouer. **Tab** ou **I** (manette : bouton Vue) ouvre le sac ; le jeu se met en pause derrière un flou.
    Grille 6 × 4 à gauche, détail de l'objet à droite, équipement (2 armes longues + 1 de poing) et ceinture.
    Souris : cliquer pour choisir, glisser pour ranger ailleurs (cadre vert : ça rentre, rouge : non).
    Clavier : flèches ou ZQSD, **E** utiliser, **R** jeter, **F** équiper, **1** à **4** les onglets, Échap / Tab / I fermer.
    Manette : croix, A utiliser, X jeter, Y équiper, LB / RB onglets, B fermer. On part avec une trousse de soins.
17. À envoyer à Claude : une capture du sac ouvert (en 1920 × 1080 si possible), et ce qui cloche (textes qui
    débordent, objet qui ne se pose pas, touche sans effet).

## Les blessures (lot U6)

19. Recompiler et jouer. La vie ne remonte plus seule. Un coup de zombie peut ouvrir une plaie (elle saigne : la vie
    baisse), mordre (l'infection monte en 12 min jusqu'à la mort) ou toucher la jambe (on boite, pas de course) ;
    une chute de plus de 6 m aussi. **H** (manette : croix bas) bande une plaie, sinon prend la trousse ; dans le sac,
    E sur un bandage, une attelle ou une dose. L'état s'affiche au-dessus de la vie et sur la silhouette du sac.
    Pour visiter sans mourir : console `zmb.dieu 1`. À envoyer à Claude : une capture du sac avec une blessure.

## Les textures de la direction artistique (pack V4)

18. Après `zmb_import_carte.py` (ou à tout moment) : **Outils > Exécuter un script Python…** →
    `Content/Python/zmb_textures_v4.py`. Il importe les surfaces de `GraphicsV3/ZMBLAND/textures` et les pose sur
    78 matières de la carte (béton, carrelage, brique, tôle, planches, skaï), à leur taille réelle. Le maître
    `M_ZMB_Surface` est refait une fois (paramètre EchelleUV). L'import de la carte le relance tout seul à la fin.
    À envoyer à Claude : `Saved/zmb_textures_v4.txt` et des captures du sas, d'une galerie, d'une maison en brique.

## Dossiers

    unreal/ZMBLAND/
      ZMBLAND.uproject
      Config/                 réglages (Lumen, Nanite, ombres virtuelles, entrées, données à emporter)
      Source/ZMBLAND/
        Core/                 mode de jeu, contrôleur, ZCoord (coordonnées Godot -> Unreal)
        Donnees/              lecture des JSON, registre des modèles
        Joueur/               le joueur (endurance, souffle, lampe, pas)
        Armes/                les armes (chargeurs, calibres, usure, enrayement, tir)
        Audio/                les sons (groupes de versions, rechargements placés, atténuation, murs)
        Interface/            le HUD (provisoire jusqu'au lot U10)
        Zombies/              les zombies et leur population fixe
        Outils/               fonctions pour les scripts de l'éditeur (volume de navigation)
        Monde/                la carte, les portes, les refuges… (lots suivants)
      Content/
        Data/                 les mêmes JSON que la version Godot (+ assets_ue.json, le registre des modèles)
        Python/               scripts de l'éditeur (préparation, import des modèles, construction de la carte)
        ZMB/                  les assets Unreal (créés par l'éditeur : à ne pas écrire à la main)
    unreal/Import/            la carte exportée de la version Godot (glTF + layout_ue.json), ses textures, les sons
    unreal/Outils/            scripts à lancer hors d'Unreal (registre des modèles, textures, sons)
