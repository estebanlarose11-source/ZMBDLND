# Ce qui reste à faire : campagne survival-horror (demandes du propriétaire du 15 décembre 2026)

À lire en premier pour reprendre dans une nouvelle conversation (puis `REPRENDRE.md` pour le reste du projet).
Version PC = `godot/` (Godot 4.8). Travail poussé directement sur `main` (choix du propriétaire).
**La grosse amélioration des graphismes « sur plusieurs jours » est arrêtée** (demande du propriétaire) : on garde tout
ce qui est déjà fait, mais on ne la continue pas. **Pas de version 7 de l'installateur** avant que le propriétaire le demande.

## Les 3 demandes du propriétaire à faire ensemble

1. **Campagne survival-horror** : la radio, la menace continue sans manches (temps + éliminations), les modes Normal /
   Compliqué, les armes achetées par zone et la caisse mystère difficile à atteindre restent. On ajoute :
   - l'ambiance (zones sombres, léger brouillard, lampe torche utile, sons de tension) et peu de soins ;
   - les **Z-Dollars** et les munitions lâchées par les zombies ;
   - 5 quêtes enchaînées, détaillées plus bas, avec un boss géant et une victoire.
2. **Craft et armes** :
   - des pièces à ramasser partout, dedans **et dehors** ;
   - **un seul établi**, à côté de la caisse mystère ;
   - 7 armes bricolées, 3 pièces chacune ;
   - le **Bâton Électrique**, arme ultime à 4 pièces, très fort contre le boss (le message du propriétaire était
     coupé à « Rôle » : c'est ce qu'on a compris) ;
   - une partie **plus longue** et une **sauvegarde** de la partie.
3. **Ses 5 remarques d'avant** :
   - le pistolet de départ et les **mires** (les lunettes visent bien, pas les mires) ;
   - la qualité graphique choisie dans une **liste** ;
   - les zombies doivent **contourner** les tables ;
   - les **corps qui tombent** en vraie 3D (« par moment on dirait qu'ils sont en 2D »).

## Déjà fait (poussé sur main)

- **Z-Dollars (Ƶ)** à la place des points, partout : barre du bas, prix des portes, armes, caisse, sérums, écran de fin,
  textes. Ils s'écrivent avec `G.money(n)` (« 1 250 Ƶ ») et `G.num(n)`. Bebas Neue n'a pas le signe Ƶ : il vient d'Inter
  (repli dans `Paint.font`).
- **Butin des zombies** (`scripts/loot.gd`, nouveau, `G.loot`) :
  - Boîtes de munitions : la chance monte quand on a peu de munitions (16 à 42 %), avec une boîte garantie au moins
    tous les 9 zombies.
  - Trousses de soin : environ 4 %, un peu plus quand on est blessé sans trousse.
  - On les ramasse en marchant dessus. Elles clignotent puis disparaissent après 50 s ; 14 au plus au sol.
  - Une boîte de munitions recharge toutes les armes portées, sauf les armes de la caisse (Fulgurant, Souffleur).
- **Soins limités** (`player.gd`) :
  - Trousses : 1 au départ, 3 au plus. Touche **H** ou croix du bas de la manette : +55 % de vie en 1,4 s.
  - La vie ne remonte plus toute seule qu'**au haut du quart entamé**. Des repères à 25 / 50 / 75 % sont dessinés sur
    la barre de vie, et « TROUSSE ×N » s'affiche en dessous.
  - Testé (`--only=butin`) : 40 zombies tués donnent 13 boîtes et 1 trousse ; réserve passée de 10 à 96 au ramassage.
- **Qualité graphique en liste** (`hud.gd`, `OptionButton`) : on choisit une fois, c'est appliqué une seule fois.
- **Zombies qui contournent** (`Grid.walk_clear` + `zombie.gd`) : un zombie ne fonce tout droit que si le chemin est
  vraiment libre ; sinon il suit le chemin calculé. Testé (`--only=contourne`) : bureau du sas, paillasse du labo,
  étagère et caisses, tous contournés.

- **Ambiance survival-horror** (`main.gd`, `level.gd`, `act2.gd`, `player.gd`, `director.gd`) :
  - brouillard en volume 0,017 → 0,026 ; néons faibles 0,26 → 0,12 ; dans les couloirs (pièces de 5 m de large au
    plus) 17 % de néons cassés en plus, plus de néons faibles et qui clignotent ;
  - « PC léger » et BASSE (pas de brouillard en volume) : brouillard de profondeur sombre de 11 à 48 m (`_ambience`
    d'`act2.gd`), lumière d'ambiance du PC léger 0,23 → 0,26 pour rester lisible de près ;
  - dehors : brume qui commence plus près (22 m), un peu plus dense, toujours en plein jour ;
  - lampe torche 7,5 et 34 m ;
  - sons d'horreur lointains (`python3 tools/sfx.py horror` : cris, métal qui gémit, coups contre une porte, souffle,
    ferraille) joués au hasard toutes les 25 à 60 s sur une brèche à 15–45 m (`horror()` de `director.gd`).
  - Captures : `--only=couloir` (nouvelle vue des galeries de service).

- **Campagne en 5 quêtes** (`radio.gd` `_steps()` et `QUESTS`, `campagne.gd` nouveau, `G.campagne`) :
  - Q1 · Sortir du confinement (galeries, labo 1) ; Q2 · La purge du réacteur (couloir, 3 pièces, plan, passage
    secret jusqu'à la salle forte, SECTEUR TECHNIQUE, 3 vannes de purge, tenir 60 s) ; Q3 · Le vaccin (sortir, maison de
    la docteure Valcourt, glacière) ; Q4 · Livrer le vaccin (sas de dépôt du camp médical) ; Q5 · Le Colosse.
  - Charges de démolition et descente vers la Brèche supprimées (`act2.gd`, `main.gd`, démo).
  - Maison du docteur bâtie en code (`HOUSE` [61, 59, 75, 70], porte côté rue, bureau du fond, glacière `COOLER`),
    marquée dans la grille par `Campagne.stamp()` ; dedans, l'ambiance du dehors est à moitié (plus sombre) ; deux
    zombies attendent dans le bureau. Pas d'herbe dans la maison ni sous le camp (`covers()`, lu par `nature.gd`).
  - Camp médical `DEPOT` [13, 141, 22, 148] : module blanc, vitre dépolie avec 3 silhouettes de médecins qui passent,
    sas de dépôt `HATCH`, tentes, caisses, barrières.
  - Q5 : au dépôt, `G.director.final` arrête les arrivées normales ; dernière vague de 14 (Normal) / 22 (Compliqué) par
    les égouts, le Colosse sort au bout de 7 s. Victoire quand il est mort et `alive_count() == 0` → « ZONE LIBÉRÉE ·
    VICTOIRE » 9 s plus tard.
  - Radio : `tools/radio.py` dit « zède-dollars », 4e élément = locuteur (Valcourt = 0 « jessica ») ; `radio.json`
    garde `who`, le sous-titre affiche « DR VALCOURT · ZONE DE RECHERCHE » en bleu. Voix : `PIPER_VOICE=…onnx`.
  - Démo : 4e rangée de raccourcis (maison du docteur, donner le vaccin, camp médical, livrer : le Colosse).
  - Essai : `--only=campagne` (maison, glacière, séjour, camp, sas, pause, le Colosse, victoire).

- **Le Colosse** (`zombie.gd` `boss`, `player.gd` `slam_hit`, `hud.gd` barre du boss) : la brute agrandie ×2,2
  (`BOSS_K`), 25 000 PV, coups ×2,2 et portée plus longue, zone de tir agrandie (`ray_hit`). Toutes les 6 à 9 s, quand
  le joueur est entre 2,2 et 9 m, il **frappe le sol** (`_slam`) : onde de poussière, secousse, dégâts selon la distance
  (rayon 7 m) et recul. Barre « LE COLOSSE » en haut de l'écran (jaune quand il est étourdi, `stun`, pour le Bâton).
  Essai `--only=colosse` : frappe à 5 m, vie 100 → 74.
  **Son modèle** (donné par le propriétaire) : « GORETHAX // The Chainbound Devourer » d'Atahan3D (Sketchfab, CC BY,
  `CREDITS.md`), allégé de 310 000 à 50 000 triangles, recalé sur le squelette du soldat et animé avec ses
  animations : `tools/blender/zombies/colosse.sh` (poids à la distance des os, cou et tête placés à la main) →
  `assets/zombies3d/colosse.glb`, entrée `colosse` de `MODELS` (`mkey` = modèle montré, `type` reste « brute » pour
  les statistiques). Chargé au démarrage avec les autres (`build_shared`).

- **Pièces de craft et établi** (`scripts/craft.gd` nouveau, `G.craft`) : 25 pièces (`PARTS`, modèles faits en code
  `part_model`), places tirées au hasard à chaque partie (`reset`) : 12 dans le complexe, 13 dehors dont 3 près des
  épaves (anciennes places des charges, `OUT_SPOTS`) ; places possibles = cases atteignables depuis le sas, contre un
  mur ou un meuble (`_candidates`). Rayon vert discret (caché à moins de 2,5 m), petite lumière, cachées au-delà de
  45 m. On les ramasse avec E (« Lance-scie 1/3 »). Inventaire à l'écran sous les sérums (`_paint_craft` de `hud.gd` :
  « RIVETEUSE ●●○ », jaune quand l'arme est complète). **Établi** contre le mur sud de la salle forte, à droite de la
  caisse (`BENCH`, x 42, z −67,6 ; 2 cases pleines dans la grille) : E ouvre le menu (`G.mode = "etabli"`, le jeu
  s'arrête ; `open_bench` / `close_bench` de `main.gd`, `paint_bench` de `hud.gd`) avec une carte par arme ;
  « Fabriquer » consomme les pièces (`make`) et met l'arme en main dès qu'elle existe dans `G.weapons.W` (étape 5).
  Radio : `craft_1` (1re pièce, Roussel), `craft_baton` (les 4 pièces du Bâton, Valcourt). Démo : 5e rangée (donner
  les 25 pièces, aller à l'établi). Essai `--only=craft`.

## Reste à faire, dans cet ordre

### 5. Les 8 armes

Les armes et leurs pièces (déjà ramassables, étape 4) :

| Arme | Pièces |
|---|---|
| Riveteuse | Ferraille / tiges + Ressort haute pression + Poignée / châssis |
| Lance-scie | Disque de scie + Moteur rotatif + Bobine d'entraînement |
| Canon à impulsion | Condensateur haute tension + Tube pressurisé + Batterie de labo |
| Pistolet à acide | Fiole / réservoir chimique + Pompe / valve étanche + Buse |
| Chalumeau | Bouteille de gaz + Allumeur piézo + Tuyau renforcé |
| Arbalète | Arc / bras de lancement + Charge explosive instable + Détente |
| Masse électrique | Masse / clé lourde + Bobine de cuivre + Cellule électrique |
| **Bâton Électrique** | Noyau / cristal conducteur + Hampe en alliage + Anneau arc-électrique + Accumulateur |

Identifiants (déjà dans `ARMS` de `craft.gd`, que `make` cherche dans `G.weapons.W`) : `riveteuse`, `lancescie`,
`impulsion`, `acide`, `chalumeau`, `arbalete`, `masse`, `baton`.

Modèles « bricolés » faits en code, comme `make_souffleur()` dans `mystery.gd`, avec les ancres `muzzle`, `sight`,
`front`, `rh`, `lh`. Elles sont ajoutées à `G.WEAPONS`. Comportements prévus :

| Arme | Comportement |
|---|---|
| Riveteuse | Clous en rafale, traverse 3 zombies |
| Lance-scie | Lame lancée qui rebondit et traverse |
| Canon à impulsion | Cône qui blesse et projette, comme le Souffleur |
| Pistolet à acide | Boule lancée en cloche + flaque qui ronge |
| Chalumeau | Flamme courte en continu + brûlure |
| Arbalète | Carreau qui se plante puis explose |
| Masse électrique | Corps à corps + arc qui saute à d'autres zombies, sans munitions |
| Bâton Électrique | Éclair en chaîne sur environ 5 zombies, énergie qui se recharge ; dégâts ×4–5 et étourdit le boss |

- Les dégâts qui durent (acide, brûlure) ne doivent pas passer par `G.hit` : chaque appel donne 10 Ƶ.
- Sons à fabriquer dans `tools/sfx.py`.

### 6. Sauvegarde et rythme plus long
- La sauvegarde va dans `user://sauvegarde.json`. Elle garde :
  - le joueur : position, vie, trousses, Ƶ, armes et munitions, sérums ;
  - la partie : temps, éliminations, difficulté ;
  - portes et zones ouvertes, courant, état de l'acte 2 ;
  - l'avancée de la campagne, les pièces de craft (ramassées et en poche), les armes fabriquées.
- Bouton « Continuer » sur l'écran titre.
- Sauvegarde automatique à chaque nouvelle étape de la radio, et à la main dans la pause.
- Pour la recharger, s'aider de `demo_do()` dans `main.gd`, qui sait déjà avancer l'histoire.
- Rythme : `perMin` plus bas, un plafond de menace par quête, et un moment calme après chaque quête.

### 7. Mires et pistolet de départ
- Régler `rear`, `front`, `back`, `eye` de chaque arme dans `PACKS` (`weapons.gd`) pour que les mires tombent pile au
  centre.
- Vérifier avec une capture en visée de chaque arme.
- Améliorer le Springfield XD du départ.

### 8. Chute des corps (ragdoll)
Une poupée par points (« Verlet ») sur le squelette du zombie :
- 19 points (hanches, buste, cou, tête, bras, avant-bras, mains, cuisses, jambes, pieds) ;
- un buste rigide, des genoux qui ne se plient que dans le bon sens ;
- le sol, le dessus des meubles et les murs comptent ;
- les os sont posés avec `set_bone_global_pose`.

Comportement :
- la poussée suit la direction du tir ;
- le corps reste environ 25 s puis s'enfonce dans le sol ;
- si les os manquent, l'ancienne chute sert de repli.

## Essais
- Le jeu se charge sans erreur de script : `cd godot && timeout 600 godot --headless --path . -- --check`.
- Capture « PC léger » (3 à 5 minutes) :
  `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 1280x720 -- --tour=<dossier>/x_ --only=<essai> --quality=2`
- Essais existants : `contourne`, `butin`, `armes`, `ville`, `pause`…
