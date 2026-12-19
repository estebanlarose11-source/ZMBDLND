# Ce qui reste à faire : campagne survival-horror (demandes du propriétaire du 15 décembre 2026)

À lire en premier pour reprendre dans une nouvelle conversation (puis `REPRENDRE.md` pour le reste du projet).
Version PC = `godot/` (Godot 4.8). Travail poussé directement sur `main` (choix du propriétaire).
**La grosse amélioration des graphismes « sur plusieurs jours » était arrêtée** ; le 17 décembre 2026, le propriétaire
l'a relancée sous une forme nouvelle : la **refonte « 100 % réaliste »** de tout le jeu (section plus bas, étapes R1 à R6). **Pas de version 7 de l'installateur** avant que le propriétaire le demande.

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

- **Les 8 armes bricolées** (`scripts/bricole.gd` nouveau, `G.bricole` ; statistiques dans `data/armes.json`, clé
  `craft`) : Riveteuse (`riveteuse`, clous en rafale, tir normal, traverse 3), Lance-scie (`lancescie`, lame qui
  rebondit 4 fois et traverse), Canon à impulsion (`impulsion`, cône qui blesse et projette), Pistolet à acide
  (`acide`, boule en cloche + flaque 6 s), Chalumeau (`chalumeau`, flamme 5,5 m + brûlure 3 s), Arbalète (`arbalete`,
  carreau planté qui explose après 1,1 s), Masse électrique (`masse`, corps à corps 520 + arc sur 3 voisins, sans
  munitions, « — » à l'écran), Bâton Électrique (`baton`, chaîne sur 5 zombies, 10 charges qui reviennent seules toutes
  les 1,1 s, ×4,5 et 1,4 s d'étourdissement sur le Colosse). Brûlure et flaque passent par `_dot` (pas de Ƶ par tick).
  Sons : `python3 tools/sfx.py craft`. Masse et bâton exclus des recharges du butin. Essai `--only=bricole`
  (captures b_<arme>, b_<arme>_visee et b_<arme>_tir, résultats « BRICOLE … », point rouge du viseur ≈ (0, 0)).

- **Établi et armes bricolées en vrais modèles Sketchfab** (CC BY, crédités dans `CREDITS.md`) : `godot/tools/sketchfab/
  bricole.mjs` télécharge, nettoie (pièces en trop retirées, couleurs, verre), tourne, met à la bonne taille et allège
  chaque modèle → `assets/bricole/<id>.glb` (établi 2,05 m, armes 0,4 à 1,15 m, ≈ 13 Mo en tout ; `node bricole.mjs
  [id…]` pour en refaire un). Dans le jeu : `SKF` de `bricole.gd` (bout du canon, mains, œil de visée de chaque modèle),
  `_skf_model` ; un **viseur soudé** (anneau + point rouge, `_mire`) sur les armes dont le dessus cache la vue (le point
  rouge est pile au centre de l'écran en visée). Anciens modèles en code gardés en repli (`model`). Établi : `etabli.glb`
  dans `_build_bench` de `craft.gd` (panneau ÉTABLI au-dessus du panneau à outils).

- **Visée et tir refaits** (demande du propriétaire : « dès qu'on vise, ça va là où on vise ») : `weapons.gd`
  `spread_now` (en visée, au sol, la 1re balle après 0,28 s sans tirer part pile au centre, `FIRST_SHOT` ; en rafale la
  dispersion monte bien moins qu'à la hanche ; le réticule du HUD fait le même calcul), recul sur le côté qui revient
  tout seul (`P.recoil_h`, avant : la visée dérivait pour de bon), arme presque immobile en visée (balancement ×0,04,
  le recul la pousse vers l'arrière au lieu de la faire pencher). Traçantes, lueur et projectiles partent du **vrai bout
  du canon** vu à l'écran (`muzzle_world` : l'arme est dessinée avec son propre champ de vision). Armes bricolées :
  lame, boule d'acide et carreau partent du canon **vers le point sous le réticule** (`aim_hit`), retombée calculée
  (`_launch` de `bricole.gd` : tir tendu, en cloche au-delà de la portée) ; l'éclair du Bâton frappe d'abord le zombie
  sous le réticule ; les flammes vont vers le point visé.
- **Le SPAS-12 remplace le Benelli M4** (demande du propriétaire du 16 décembre 2026 : « quand on vise, on voit la manche
  en haut, on voit la main… un truc mieux, plus moderne ») : pack « FPS Character Animation Pack Saps-12 » de DuqueCD7
  (CC BY) → `assets/armes/spas12.glb` (`armes.mjs` : sa crosse repliée passait au-dessus de la ligne de mire, enlevée
  par `CUT` ; rechargement cartouche par cartouche mis bout à bout par `SEQ` : entrée, 2 cartouches, sortie). En visée
  la main gauche tient la pompe par-dessous : rien au-dessus des mires. Mêmes caractéristiques que le Benelli
  (`data/armes.json`, id `spas12`), même place au mur (galeries de service) et dans la caisse. Une ancienne sauvegarde
  avec le Benelli reçoit le SPAS-12 (`OLD_IDS` de `sauvegarde.gd`). Sons : `python3 tools/sfx.py guns` (le fichier
  `shot_spas12_*` remplace `shot_benelli_*`). `benelli.glb` supprimé.
  Toutes les armes : les animations des packs avancent à la main dans `update_viewmodel` (`ap.advance`) et la visée lit
  les mires dans la pose de l'os (`_sight_g`) : avant, le recalage avait une image de retard (le coup de recul du
  SPAS-12 sortait l'arme de l'écran en visée) ; mires au centre à 0,0001 près (avant 0,003).

- **Sauvegarde** (`scripts/sauvegarde.gd` nouveau, `G.sauve`, fichier `user://sauvegarde.json`) : joueur (position,
  vie, trousses, Ƶ, sérums, armes et munitions), temps, éliminations, difficulté, portes ouvertes, pièces du plan et
  courant, vannes / turbine / ville vue, vaccin et combat final, pièces de craft (place et état) et armes fabriquées.
  Écrite toute seule à chaque nouvelle étape de la radio (« PARTIE SAUVEGARDÉE ») et avec le bouton « Sauvegarder » de
  la pause ; jamais en mode démo ; effacée à la victoire. Écran titre : carte « CONTINUER » (touche C ou 4) avec la
  quête et le temps de jeu. Reprise = partie neuve puis tout remis en place (`load_game`). Essai `--only=sauve`.
- **Rythme plus long** (`director.gd`, `data/game.json`) : `perMin` 0,38 en NORMAL (0,55 avant), 0,7 en COMPLIQUÉ (1
  avant) ; plafond de menace par quête (`CAP` : 3,2 · 5,6 · 7,4 · 8,8 · sans limite, +1,5 en COMPLIQUÉ) ; à la fin de
  chaque quête, 45 s de calme (`calm`, appelé par la radio) : plus d'arrivées et menace ×0,6.

- **Mires** (`weapons.gd`) : les mires ne sont plus réglées à la main. Au chargement de chaque arme en main,
  `_measure_sights` calcule la pose d'attente du modèle (peau calculée ici, `_posed_vertices`), suit le dessus de
  l'arme sur son axe (enveloppe convexe du profil, guidon = sommet près de `front`, cran = sommet d'avant), corrige
  l'arme un peu tournée, et prend le haut du modèle d'origine porté par l'os de l'arme (arme penchée). Cran, guidon et
  « haut » sont accrochés à l'os ; en visée, `_align_sights` recale l'arme à chaque image : mires pile au centre et
  arme droite, même pendant l'animation. Mesure refusée si trop loin de `rear` / `front` de `PACKS` (valeurs gardées).
  Contrôles : `--only=armes` (captures hanche, visée, tir, recharge ; lignes « MIRE mesure »), `--reperes` (points
  sur les mires), `--nuage` (sommets calculés en jaune par-dessus l'arme dessinée).
- **Pistolet de départ** (Springfield XD) : plus clair, reflets d'acier (`shine` dans `PACKS`), un peu plus loin à la
  hanche ; plus fort (58 de dégâts au lieu de 42, 460 coups/min, rechargement 1,3 s, 112 balles de réserve, plus
  précis).
- **Benelli** : en visée, l'œil est reculé derrière le cran (`back` 11 → 16) : la manche et la main gauche de
  l'animation ne cachent plus le tiers gauche de l'écran. (Remplacé depuis par le SPAS-12, voir plus haut.)
- **Chute des corps** (`scripts/poupee.gd`, nouveau, classe `Poupee`) : à la mort, une poupée par points (Verlet)
  remplace l'animation de mort :
  - 19 points pris sur le squelette (bassin, ventre, buste, cou, tête, bras, avant-bras, mains, cuisses, jambes,
    pieds, orteils), trouvés par leur nom (avec ou sans « mixamorig_ ») ;
  - buste rigide, genoux qui ne plient que vers l'avant, coudes qui ne cassent pas à l'envers, tête tenue au buste ;
  - sol, dessus des meubles et murs de la grille ; la horde (hors grille) prend la hauteur du terrain (`h_at`) ;
  - les os suivent les points par rotations relatives à la pose au moment de la mort (le dos, les épaules et les
    doigts suivent leurs parents) ;
  - poussée dans le sens du coup (`push_v` / `push_pt`, posés par `damage_zombie` : plus fort pour une grosse arme,
    plus fort près de l'endroit touché) ; le Souffleur et le canon à impulsion lancent le corps (`impulse`) ;
  - la poupée s'endort quand plus rien ne bouge (plus aucun calcul) ; 5 poupées éveillées au plus en « PC léger »
    (10 sinon), 18 corps au sol au plus (36 sinon) : au-delà, les plus anciens s'enfoncent plus tôt ;
  - le corps reste 25 s (`CORPSE_T`), s'enfonce en 2,5 s puis disparaît ; sans les os qu'il faut, l'ancienne chute ;
  - environ 0,3 ms de calcul par corps et par image tant qu'il bouge. Essai : `--only=poupee`.

## Reste à faire, dans cet ordre

**Règle du PC léger, pour toutes les étapes qui restent** (décision du propriétaire du 16 décembre 2026, pour avancer
plus vite) : à chaque étape, **vérifier seulement que le PC léger marche**. Le jeu se lance, l'image reste lisible et il
n'y a pas de grosse chute d'images par seconde. Pas de réglages fins pour lui (l'étape 19 est arrêtée le 17 décembre 2026 : on n'améliore plus le PC léger).
On garde le PC léger (son PC portable n'a pas de carte graphique).

### Améliorations demandées le 16 décembre 2026 (« tout ce que t'as dit, tu le fais »)
9. **Corrections vues au tournage** — FAIT :
   - pistolet de départ : en visée, l'œil est plus loin derrière les mires (`back` 0,28 → 0,36 dans `PACKS`) : l'arme
     et la manche prennent moins de place et le centre reste dégagé ;
   - coup au sol du Colosse annoncé (`_boss_tick` de `zombie.gd`) : 1,05 s d'annonce (`SLAM_WIND`) pendant laquelle
     les bras montent au ralenti, un cercle rouge de 7 m s'allume au sol (anneau qui se resserre jusqu'au coup), le
     sol gronde ; un coup du Bâton pendant l'annonce l'annule ;
   - Colosse plus long : 30 000 PV (25 000 avant), Bâton ×1,6 sur lui (×4,5 avant : il tombait en 3 s), étourdi
     puis 3,5 s sans pouvoir l'être (`stun_imm`) ; **phase enragée** à mi-vie (`rage`) : rugissement, « LE COLOSSE
     EST ENRAGÉ », 5 zombies en renfort (8 en Compliqué, `boss_rage` de `campagne.gd`), +35 % de vitesse, coups au
     sol toutes les 4 à 6 s ; barre « LE COLOSSE · ENRAGÉ » avec un repère à 50 % ;
   - salle des machines : 2 projecteurs de chantier sur trépied tournés vers la turbine (sans ombre), néons un peu
     plus forts. Essais : `--only=armes --armes=xd`, `--only=colosse` (capture `colosse_annonce`), `--only=machines`.
10. **Rythme de peur** — FAIT :
    - **cycle du directeur** (`pace` de `director.gd`) : montée 55–95 s (courbe normale) → assaut 18–26 s (menace
      +1,6, arrivées ×1,8 plus serrées, un cri à 18 m annonce la vague) → accalmie 24–38 s (plus aucune arrivée,
      menace ×0,5, bruits d'horreur plus tôt, une apparition) ; arrêté pendant le calme d'après quête et le combat final ;
    - **lampe à piles** (`player.gd`) : 6 min allumée de 100 à 0 (`BATT_S`), plus faible et qui clignote sous 25 %,
      faible lueur à 0 ; **L** ou haut de la croix pour l'allumer ou l'éteindre ; **piles** lâchées par les zombies
      (`loot.gd`, 3 % et jusqu'à 33 % quand la lampe faiblit, +60 %) ; « LAMPE 64 % » sous les trousses ; sauvegardée ;
    - **coupures** (`blackout` de `level.gd`) : les néons proches grésillent, s'éteignent, puis reviennent ;
      `torch_cut` de `player.gd` fait lâcher la lampe en même temps ;
    - **apparitions** (`scripts/peur.gd` nouveau, `G.peur`, une toutes les 70 s au plus, pendant les accalmies, jamais en
      démo ni au combat final) : silhouette (tout s'éteint, un zombie immobile à 6–9,5 m dans l'axe, éclairé en ombre
      chinoise, coup de son, nouvelle coupure, il a disparu ; `statue` de `zombie.gd`), un coureur qui crie dans le dos,
      une porte fermée martelée, une coupure avec un souffle grave ;
    - **sons en 3D** : pas des zombies à moins de 10 m (plus forts quand ils sont dans le dos), placement gauche / droite
      renforcé (`audio/general/3d_panning_strength` = 1). Essai `--only=peur`.
11. **Zombies spéciaux** (originaux) — FAIT (`scripts/speciaux.gd` nouveau, `G.speciaux`) : à partir du niveau 2,
    quelques-uns seulement (au plus 1 hurleur, 2 gonflés, 3 rampants en même temps), avec un léger contour lumineux
    pour les reconnaître :
    - **hurleur** (modèle femme, plus grand et maigre) : s'il voit le joueur entre 3 et 14 m, il s'arrête, lève les bras
      et hurle 2,2 s ; au bout, 3 coureurs arrivent (5 en Compliqué) et la menace monte ; le blesser fort (30 % de sa
      vie) ou l'étourdir étrangle le cri ;
    - **gonflé** (modèle ouvrier, gonflé, contour vert qui pulse) : il éclate au contact ou à sa mort (dégâts autour),
      puis un nuage vert reste 6 s (3,2 m) : il ronge le joueur (7/s) et aussi les zombies dedans ;
    - **rampant** (modèle civil) : il rampe au sol (poupée de `poupee.gd` en mode « rampe » : buste couché, mains qui
      s'agrippent en alternance, tête relevée), dur à viser, on le touche avec des boules le long du corps ; à sa mort
      il retombe en poupée normale ;
    - sons : `hurleur_cri`, `gonfle_boom` (`tools/sfx.py speciaux`). Essai `--only=speciaux`.
12. **Sensation de tir** — FAIT :
    - **marque de touche** (`Cross` de `hud.gd`) : croix blanche ; **à la tête** : orangée, plus grande, avec 4 crochets
      autour et un « tink » métallique (`tick_head`) ; abattu : rouge ; tête qui tombe : rouge à crochets et un coup sec
      (`tick_headkill`) ; la marque fait un petit bond (`pop`) ;
    - **il titube** (`hit` de `zombie.gd`) : une balle dans la tête ou beaucoup de dégâts d'un coup (30 % de sa vie,
      50 % pour une brute) ; il est repoussé dans le sens du tir avec un pas de travers, buste rejeté en arrière puis il se
      rattrape (0,6–0,85 s), son attaque est annulée (le cri du hurleur aussi) ; 1,1 s sans retituber (pas de zombie bloqué
      sous une rafale) ; pas le Colosse ni le rampant ;
    - **il boite** : 40 % de sa vie pris dans les jambes → 38 % plus lent, il ne court plus, il penche ;
    - **dégâts visibles** : chaque balle (et carreau, couteau, coup) laisse une plaie sombre et luisante avec une coulure,
      posée sur la peau (ramenée depuis l'os le plus proche) et accrochée à l'os : elle suit le corps, même quand il tombe
      en poupée (8 au plus, 4 en qualité basse). Essai `--only=tir`.
13. **Vraie fin** — FAIT (`scripts/extraction.gd` nouveau, `G.extraction`) :
    - le Colosse et sa vague tombés, Roussel fait tirer une **fusée verte** sur l'avenue près de la place (`LZ` =
      (44, 78), cercle de 8 m sans obstacle) : cercle vert au sol, fumée verte, lueur ; objectif et repère ;
    - dans le cercle, l'**hélicoptère** arrive (fait en formes simples, dessin propre au jeu : cellule kaki, verrière,
      poutre de queue, rotors qui tournent, patins, gyrophare, phare qui suit le joueur ; bruit en boucle `helico`) et
      tourne au-dessus ; il faut **tenir la zone** 90 s (120 s en Compliqué) : le temps n'avance que dans le cercle
      (barre « HÉLICOPTÈRE · 0:57 », « HORS DE LA ZONE » sinon), les morts arrivent de plus en plus serrés (coureurs,
      spéciaux), une grosse vague à mi-temps ;
    - il descend et se pose (poussière, il écarte joueur et zombies) : « Monter dans l'hélicoptère » à la porte ;
    - **scène finale** : vue depuis la porte ouverte, il décolle au-dessus de la ville, fondu au noir, **épilogue** en
      4 phrases (la dernière ouvre sur les égouts de l'étape 14 bis), **générique** (`data/generique.txt`, tiré de
      CREDITS.md par `tools/generique.py`), puis l'écran de victoire ; Entrée / Échap passent ;
    - 6 nouvelles phrases de radio (`victoire` refaite, `r_lz`, `lz`, `lz_dehors`, `lz_vague`, `helico_pose`, `a_bord`
      par la docteure Valcourt) ; une sauvegarde faite après le Colosse reprend à la fusée verte ;
    - **correction au passage** : en « PC léger » (OpenGL), toutes les particules (fumée, poussière, sang, étincelles)
      étaient presque invisibles : `shaders/particle.gdshader` lisait une texture de profondeur que l'OpenGL ne
      remplit pas (en OpenGL, plus de fondu près des murs), et dehors le soleil n'éclaire pas les particules (calque 1,
      celui du complexe) : la fumée prend maintenant un peu de lumière propre dehors (`fx.outdoor()`). Essai `--only=fin`.
14. **Score et options** — FAIT :
    - **score** (`G.score()`) : 10 par zombie, 15 par tête, et à la victoire 5 000 (8 000 en Compliqué) plus un bonus de
      rapidité ; **records par mode** (`user://records.cfg`) : meilleur score et meilleur temps de victoire, montrés sur
      l'écran de fin (« NOUVEAU RECORD ! ») et sur les cartes Normal / Compliqué de l'écran titre ; pas de record en
      démo ni si une triche a servi ;
    - champ de vision et sensibilité : déjà là ; **touches du clavier** à changer dans la pause (11 actions, clic puis
      la nouvelle touche, échange si elle était prise, « Par défaut ») : tout le jeu suit (aides à l'écran, tableau
      de l'écran titre) ; **taille des sous-titres** (×0,8 à ×1,6). Essai `--only=options`.
14 bis. **La carte agrandie** (pharmacie, commissariat, supermarché, école, hôpital, égouts et métro, 8 quêtes) : voir
    la section « la carte agrandie, étape 14 bis » plus bas. À faire avant les graphismes 15 à 19.
    - **proposition faite, en attente de validation** : l'histoire et les 8 quêtes en tête de `HISTOIRE.md`, le plan
      vu de dessus dans `HISTOIRE-carte-14bis.png` (refait par `godot/tools/plan_carte.py` depuis
      `godot --headless --path . -- --check --grille=<fichier.png>`).
    - **validée par le propriétaire le 16 décembre 2026** (telle quelle : hélicoptère côté camp, supermarché et école
      au choix). Construction par morceaux, capture et validation à chaque morceau :
      - **a. rues bloquées et barrage** — fait, validé le 17 décembre 2026 : grillage de l'armée d'un bord à l'autre
        (`BARRAGE_Z` de `act2.gd`, z = 116,5) avec 3 barrages de rue (blocs de béton, sacs de sable, véhicules côté
        camp) et 3 panneaux ; carambolage en feu sur l'avenue nord et bus couché dans la rue est (`BLOCKED`). Le passage
        du milieu reste ouvert (`BARRAGE_OPEN`) tant que le souterrain n'existe pas : il se fermera au morceau f.
        Essai `--only=barrage` ;
      - **b. pharmacie et commissariat** — fait, validé le 17 décembre 2026 : `godot/scripts/batiments.gd` (`G.batiments`),
        bâtis à la place des maisons des deux pâtés au sud de la rue z = 84 (les maisons de `ville.glb` y sont retirées
        dans `_split` de `act2.gd`). Chaque bâtiment est décrit par ses murs en cases de 1 m (`BUILDINGS`) : la grille
        (`stamp()`) et le dessin viennent de la même description, et l'hôpital, l'école et le supermarché s'y ajouteront.
        Pharmacie (x 0–18, z 58–73) : rideau de fer tagué, vitrine brisée, croix verte lumineuse, comptoir, rayons
        pillés, gondole renversée, réserve fermée à clé (étagères pleines). Commissariat (x -20 à -2, z 57–72) : façade
        à deux niveaux (un seul où l'on entre), enseigne « POLICE », drapeau, sacs de sable, voiture de police ; accueil à
        guichet, bureaux, couloir, deux cellules à barreaux (une ouverte), armurerie derrière une porte blindée à code
        (râtelier presque vide). Le dedans (meubles, lumières) n'est dessiné qu'à moins de 30 m ; il n'est pas éclairé
        par le soleil (calque 1 seul, comme le complexe) ; ambiance assombrie dedans. Les deux portes fermées disent
        seulement « fermé » : la clé de la réserve et le code de l'armurerie arrivent au morceau f. Essai `--only=batiments` ;
      - **c. l'hôpital et la horde endormie** — fait, validé le 17 décembre 2026 (le propriétaire : le gros du graphisme sera
        refait aux étapes 15 à 19, donc pour les morceaux suivants, l'effort va sur le plan et le jeu) : ajouté à `BUILDINGS` de
        `batiments.gd` (x 40–78, z 97–113, trois niveaux de façade, un seul où l'on entre). Façade des urgences sur la
        rue z = 84–96 : enseigne rouge « URGENCES », panneau « H », portes vitrées condamnées par l'armée (planches,
        « ZONE CONDAMNÉE »), mur de sacs de sable, blocs de béton, ambulance abandonnée. On entre par l'arrière, le
        **quai de livraison** (ouverture `dock` : rideau de fer à moitié levé) sur la ruelle du barrage. Dedans : réserve
        (étagères, palettes, bouteilles d'oxygène), couloir est-ouest (mains courantes, brancard, panneaux), deux chambres
        (un corps sous le drap), bloc opératoire carrelé (table, scialytique, chariot), hall des urgences (accueil,
        sièges, brancards), salle de soins à rideaux, et au bout le **labo de recherche** avec la **machine de synthèse**
        (elle servira à la quête 5, morceau f). **La horde endormie** (`spawn_horde`, 8 à 26 zombies selon la qualité)
        dort debout dans l'avenue x 20–38 contre le barrage : nouvel état `dormant` de `zombie.gd` ; elle se réveille à
        un coup de feu à moins de 24 m (`WAKE_SHOT`), si le joueur arrive à moins de 3,6 m (6,5 m en courant), si on la
        touche, et chaque réveillé réveille ses voisins (`horde_wake`). Elle ne compte pas dans le nombre de zombies du
        directeur ; elle revient si elle a été effacée sans être tuée. La masse électrique ne fait plus de « coup de
        feu » (`G.shot_t`). Les fenêtres condamnées montrent les planches de dedans (plus de trou noir). Essai
        `--only=hopital` ;
      - **d. supermarché, station-service et école** — fait, validé le 17 décembre 2026 : trois entrées de plus dans
        `BUILDINGS`. **Supermarché** (x -20 à 18, z 97–113, en face de l'hôpital de l'autre côté de l'avenue) : grand
        bandeau rouge « SUPERMARCHÉ » (pas de marque), vitrines, une porte, deux vitres cassées, rideau de fer tagué
        « FERMÉ », chariots et voiture devant. Dedans : 6 caisses, 7 gondoles hautes (2,3 m : elles cachent la vue, une
        est renversée), allée centrale dégagée, frigos vitrés au fond, panneaux d'allée suspendus, produits par terre,
        traînée de sang, un tube qui grésille ; derrière la cloison, chambre froide et stock (étagères, palettes) avec
        le quai `dock` sur la ruelle. **Station-service** (boutique x -35 à -27, z 104–111) : auvent rouge
        « CARBURANTS », deux îlots de pompes, totem des prix (gazole 2,19 · SP95 2,31), voiture restée à la pompe,
        bidons ; boutique avec comptoir, rayon, frigo à boissons (le jerrican de la quête vient au morceau f).
        **École** (« Groupe scolaire des Tilleuls », x 38–78, z 37–54) : deux portes (sud et nord) reliées par le hall,
        un **raccourci** entre les deux rues ; drapeau, devise ; trois classes (pupitres, tableaux à la craie :
        « ÉVACUATION : on se retrouve tous au gymnase »), dessins d'enfants, portemanteaux et petits sacs, cantine
        (longues tables, plateaux par terre) et cuisine, couloir ; le **gymnase** est barricadé de l'intérieur (porte
        fermée « NE PAS OUVRIR », `LOCKS`) : dedans, parquet, paniers, espaliers, tapis, la barricade et le camp du
        survivant (lampe de camping, conserves, radio) ; le survivant lui-même arrive au morceau f. **Groupes
        endormis** : la horde est devenue des groupes (`GROUPS` de `batiments.gd`) : l'avenue (8 à 26), l'école
        (4 à 10, dans les classes et la cantine), le supermarché (3 à 8, dans les rayons et la chambre froide), chacun
        mis en place quand le joueur est en ville à plus de 35–40 m. Effort mis sur le plan et le jeu, le graphisme
        fin attend les étapes 15 à 19. Essai `--only=lieux` ;
      - **e. égouts et métro** — fait le 17 décembre 2026 (validation automatique), construit selon la charte
        réaliste : `godot/scripts/souterrain.gd`, dans la roche libre de la grille (x -76 à -12, z -70 à 10), au
        niveau 0 ; on y passe par un fondu au noir. Une seule description (`ROOMS`, `SUBS`) donne la grille et le dessin.
        **Égouts** : on descend par la plaque d'égout de la rue des Tilleuls (x -6, z 84, « Descendre dans les égouts ») ;
        regard d'arrivée en béton (puits carré, échelle, lumière du jour qui tombe par la plaque poussée) ; collecteur
        voûté en brique de 38 m (voûte calculée, pas de pavé), cunette d'eau sale qui coule (eau animée), trottoirs pavés,
        passerelle en caillebotis avec garde-corps, tuyaux d'eau potable rouillés et câbles, plaques bleues des rues
        (inventées), grilles de la rue au plafond (puits de lumière), appliques grillagées (une marche, une grésille, des
        mortes), déversoir derrière une grille tordue ; galerie de 31 m vers le sud ; alcôve du chantier abandonné
        (outils, masque à gaz, lampe torche restée allumée par terre, traînée de sang, éboulement) ; **chambre des
        vannes** (5,5 m de haut) : bassin, caillebotis, vanne murale (tablier, tige, volant), échelle vers une plaque
        **soudée par l'armée** (fermée), caisses militaires, brume verte de la Brèche qui monte du bassin ; deux galeries
        jusqu'au **mur cassé** qui donne sur le quai du métro. **Station Bellevigne** (ligne 4, inventée) : deux quais
        de 46 m sous une voûte carrelée (carreaux biseautés sales et cassés), margelle et bande d'éveil, voies (ballast,
        traverses, rails, rail de traction sous capot), tunnel ouest éboulé, tunnel est noir avec un feu rouge ; noms de
        la station sur plaques émaillées, affiches de l'épidémie (dépistage, couvre-feu, enfant disparue, évacuation,
        concert annulé), plans de la ligne, horloge arrêtée, bancs, poubelles, caméras, rampes de néons (quatre marchent,
        une grésille) ; l'armée est passée (caisses, projecteur renversé) ; sorties : rideau de fer baissé (place du
        Marché, fermé), éboulement (rue des Tanneurs), et l'**escalier de l'avenue de la Gare** (20 marches, grille à
        moitié levée, jour en haut) : « Monter vers la rue » ressort **derrière le barrage** (x 35, z 126), à la
        **bouche de métro** de la rue (« Descendre dans le métro » pour revenir) : une trémie ouverte dans le trottoir
        (le sol de la ville et le terrain sont percés au-dessus), dix marches, murs de béton, balustrade de fonte
        peinte, portique bleu « MÉTRO · LIGNE 4 », grille pliante à moitié tirée, avis d'évacuation collé. **La rame** : deux voitures R62A
        (subink, CC BY, voir CREDITS.md) arrêtées le long du quai ; les images d'origine (vraies affiches, plan en
        anglais) sont retirées du fichier, nos bandeaux et notre plan en français les remplacent ; deux portes
        arrachées (une côté quai 1, une côté quai 2) : on traverse la rame pour passer d'un quai à l'autre ; inox
        terni, vitres sales, éclairage mort, une lumière qui vacille. **Jeu** : zones « egouts » et « metro » (noms
        affichés en entrant), arrivées de zombies (bouches d'égout en bas ; dans le métro, sorties murées et bouts de
        quai ; les plaques d'égout de la rue n'ont plus de grille carrée sous le couvercle), deux groupes endormis de plus (`GROUPS` de `batiments.gd` : chambre des vannes et alcôve, la rame et les
        quais) ; la ville est cachée quand on est dessous ; ambiances faites par le jeu (eau, tunnel, gouttes,
        `godot/tools/souterrain_sons.py`). Images : `godot/tools/souterrain_textures.py`. Essai `--only=souterrain` ;
      - **f. les 8 quêtes, la radio, la sauvegarde, l'hélicoptère côté camp, la durée d'une partie** — fait le 17 décembre
        2026 (validation automatique). `godot/scripts/quetes.gd` (G.quetes) : **quête 3** la maison (la glacière ne
        contient que la **première dose**) ; **quête 4** la pharmacie : la clé de la réserve est sur **le pharmacien**, un
        zombie en blouse blanche trois fois plus solide qui erre dans le quartier (il revient s'il disparaît) ; tué, il lâche
        la clé (lueur dorée) ; « Ouvrir la réserve avec la clé » (le battant pivote, les cases s'ouvrent) ; le
        **stabilisant** est une mallette blanche à bande bleue sur les cartons ; **quête 5** l'hôpital par le quai de
        livraison, la **machine de synthèse** du labo (écran « SYNTHÈSE xx % », voyant orange qui clignote, puis vert
        « TERMINÉ », flacon bleu derrière la vitre) : 90 s à tenir, la machine fait du bruit (la horde l'entend) et
        12 zombies arrivent (20 en Compliqué) ; « Prendre le vaccin fini » ; **quête 6** le commissariat : le plan des
        égouts et la clé de la plaque sur un bureau ; **quête 7** le souterrain : la plaque devant le commissariat est
        **scellée** tant qu'on n'a pas la clé, puis égouts → métro → escalier derrière le barrage ; **quête 8** le sas du
        camp (refuse la première dose : « il faut le vaccin fini »), le Colosse, l'extraction. **À côté** : frapper à la
        porte du **gymnase** → le survivant parle (sa voix : celle de Roussel baissée et ralentie) et donne le **code
        4071** → « Taper le code » ouvre l'**armurerie** ; le **jerrican** de la station → le **groupe électrogène** du
        camp → trois **projecteurs** sur mâts éclairent la place du combat final. **Le barrage est fermé**
        (`BARRAGE_OPEN = false`) : le camp ne se rejoint que par le métro (vérifié par `--check` : chaque objet de quête
        atteint à pied depuis le sas ou depuis la sortie du métro) ; les arrivées de zombies du combat final et de
        l'extraction ne viennent que des bouches d'où l'on peut rejoindre le joueur. **L'hélicoptère** se pose sur le
        terrain vague après les tentes du camp (x 70, z 142 ; le taxi qui y était est parti contre le grillage est).
        **Radio** : 27 messages nouveaux ou refaits (`tools/radio.py`, Piper), 8 titres de quête, une étape ne compte que
        si ce dont elle dépend est fait (l'objectif montre toujours ce qui manque vraiment) ; le plafond du directeur
        monte quête par quête (`CAP` à 8 valeurs). **Écran** : une fois le courant revenu, le cadre des pièces du plan
        montre les **objets portés** (dose ou vaccin fini, clé, stabilisant, plan, code, jerrican). **Sauvegarde** :
        tout l'état des quêtes (portes ouvertes, objets, machine, projecteurs) ; une ancienne sauvegarde se relit (vaccin
        déjà livré : tout est fait). **Mode démo** : Q4 pharmacie, Q5 hôpital, Q6 commissariat, Q7 égouts, Q8 camp.
        Essai `--only=quetes` (tout le chemin pas à pas, sauvegarde écrite puis relue). Le soir tombe en 40 s quand le
        vaccin est livré (soleil, ciel et brume baissent : les projecteurs comptent pendant le Colosse et l'hélicoptère).
        **Durée** (estimation, pas encore une partie jouée de bout en bout) : `--check` mesure le chemin principal en
        ville et dessous, environ 610 m de marche depuis le sas (portail → maison 71 m, → pharmacie 77 m, → quai de
        l'hôpital 90 m, → machine 37 m, → commissariat 140 m, → plaque 29 m, égouts 94 m, métro 27 m, → sas 18 m),
        soit 2 à 3 min de marche pure ;
        avec les combats, la chasse au pharmacien, les 90 s de la machine, les hordes endormies du souterrain et les
        quêtes à côté : environ **20 à 30 min de plus** que la partie à 5 quêtes (30 à 45 min), donc **55 à 70 min** en
        Normal. À mesurer pour de vrai à R6 / étape 19 (partie complète chronométrée).

### 5 bis. Vrais modèles Sketchfab (demande du propriétaire)
Établi et 8 armes bricolées : faits (voir plus haut). Reste : les 25 pièces de craft (`part_model` de `craft.gd`), même
outil (`godot/tools/sketchfab/bricole.mjs`). Clé d'API Sketchfab enregistrée dans l'environnement (hôte
api.sketchfab.com, injectée par le proxy).

## Essais
- Le jeu se charge sans erreur de script : `cd godot && timeout 600 godot --headless --path . -- --check`.
- Capture « PC léger » (3 à 5 minutes) :
  `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 1280x720 -- --tour=<dossier>/x_ --only=<essai> --quality=2`
- Essais existants : `contourne`, `butin`, `armes`, `ville`, `pause`…

## Reste à faire (suite) : la carte agrandie, étape 14 bis (demande du propriétaire du 16 décembre 2026)

**À faire après l'étape 14 et AVANT les graphismes 15 à 19.** Sinon, il faudrait refaire les murs, la lumière et les
façades une 2e fois pour les nouveaux endroits.

**Ce qu'il veut** : une partie **plus longue et plus dure**. Aujourd'hui elle est prévue pour 30 à 45 minutes en Normal
(`HISTOIRE.md`). Viser **environ 60 à 75 minutes**. Ce n'est **pas** une carte simplement plus grande et vide (on
marcherait plus, sans que ce soit plus dur, et le jeu serait plus lourd sur son PC). On remplit plutôt la ville qui
existe déjà, avec des lieux à visiter, un souterrain, plus de quêtes et des chemins plus compliqués.

**Il a choisi tous les lieux proposés** : pharmacie, commissariat, supermarché, école, hôpital, égouts et métro.

**Règles** :
- **Avant de construire, proposer au propriétaire l'histoire et un plan de la carte** dans `HISTOIRE.md`, avec une image
  vue de dessus (lieux, chemins, rues bloquées), et attendre sa validation. Les quêtes ci-dessous sont une proposition.
- Tout original : pas de nom de marque sur les enseignes (« PHARMACIE », « SUPERMARCHÉ », « COMMISSARIAT »…).
- Un seul niveau par bâtiment : la grille de 1 m est à plat. Un étage de plus seulement si c'est simple à faire.
- Intérieurs dessinés seulement quand on est près ou dedans (portées de visibilité), pour son PC.
- PC léger : seulement vérifier qu'il marche (règle plus haut).
- Avancer par morceaux (a, b, c…), avec captures au propriétaire et sa validation à chaque morceau.

### a. Les bâtiments à visiter (dans la zone de jeu actuelle, `PLAY`)
Aujourd'hui seule la maison de la docteure se visite (`HOUSE` de `campagne.gd`, bâtie en code, posée dans la grille par
`Campagne.stamp()`). Faire pareil pour **5 bâtiments**, en prenant la place de maisons du modèle de la ville (grille
`data/ville.json`, `tools/ville.py`) :
- **la pharmacie** : petit commerce, comptoir, rayons renversés, réserve fermée à clé ;
- **le commissariat** : accueil, bureaux, cellules, armurerie (armes au mur, comme dans le complexe) ;
- **le supermarché** : grand plateau sombre, rayons hauts qui cachent la vue, caisses, réserve, parking avec une
  station-service ;
- **l'école** : couloir, classes, cantine, gymnase barricadé ;
- **l'hôpital** : le plus grand (accueil des urgences, couloirs, chambres, bloc, labo de recherche) ; il peut prendre la
  place de plusieurs maisons, ou élargir un peu la zone de jeu (voir e).

Chaque bâtiment a besoin de :
- sa porte et parfois un 2e accès (vitrine cassée, quai de livraison) ;
- ses zombies déjà là (avec l'étape 20, ce sont des zombies qui errent) ;
- ses places de fouille (étape 21) et de documents (étape 22), si ces étapes sont déjà faites ;
- ses pièces de craft (`OUT_SPOTS` de `craft.gd`).

### b. Le souterrain : égouts et métro
- **Égouts** : galeries basses et étroites, eau au sol, très sombres (la lampe compte). Les zombies sortent déjà des
  plaques d'égout de la ville (`act2.gd`) : on découvre enfin d'où ils viennent.
- **Station de métro abandonnée** reliée aux égouts : quai, rame arrêtée, escaliers bloqués sauf un.
- Construit comme le complexe (salles en données, grille de 1 m). L'entrée se fait par une bouche d'égout ou un
  escalier de métro dans la ville ; la sortie remonte près du camp médical.
- Le passage le plus angoissant du jeu (rythme de peur de l'étape 10 : coupures, apparitions).

### c. Plus de quêtes (8 au lieu de 5), proposition à valider
1. Sortir du confinement (inchangée).
2. La purge du réacteur (inchangée).
3. **La maison de la docteure** : la glacière est là. Mais ses notes disent que le vaccin n'est pas fini : il faut un
   stabilisant et son dossier de recherche.
4. **La pharmacie** : le stabilisant est dans la réserve fermée, et la clé est sur un zombie du quartier.
5. **L'hôpital** : le dossier de Valcourt est au labo de recherche. On y finit le vaccin (une machine à lancer, puis
   tenir pendant qu'elle tourne).
6. **Le commissariat** : l'armée a fermé la route du camp et une horde bloque la rue. On y trouve le plan des égouts et
   le badge du barrage. L'armurerie sert de récompense.
7. **Le souterrain** : traverser les égouts et la station de métro pour contourner le barrage, et ressortir près du camp.
8. **Livrer le vaccin**, puis le Colosse. L'extraction de l'étape 13 vient ensuite.

**Quêtes à côté, au choix du joueur** (récompense, pas obligatoires) :
- **le supermarché** : du carburant à la station-service pour le groupe électrogène du camp. Il allume les projecteurs
  du combat final contre le Colosse ;
- **l'école** : un survivant caché dans le gymnase. Il rejoint le camp, donne une arme ou un raccourci, et pourra servir
  plus tard pour les survivants du camp.

Ce qu'il faut mettre à jour :
- la radio : nouvelles répliques avec `tools/radio.py`, `data/radio.json`, `QUESTS` et `_steps()` de `radio.gd` ;
- la menace par quête (`CAP` de `director.gd` : 8 quêtes) et les 45 s de calme entre les quêtes ;
- la sauvegarde (`sauvegarde.gd` : quêtes, portes, objets de quête), avec les anciennes sauvegardes encore lisibles ;
- les raccourcis du mode démo et un essai par lieu.

### d. Des chemins plus compliqués
- **Rues bloquées** (épaves, barricades de l'armée, immeuble effondré, incendie) qui obligent à faire des détours.
- **Une horde dans une rue** : partie de `horde.gd`, elle ne bouge pas tant qu'on ne fait pas de bruit (étape 20).
- **Badges et clés** à trouver pour certaines portes : réserve de la pharmacie, armurerie, barrage.
- **Un raccourci dangereux** : à travers un bâtiment en feu, ou un passage plein de zombies qui errent.
- Toujours un repère clair pour savoir où aller : radio, objectif à l'écran (comme aujourd'hui).

### e. Élargir un peu la zone, seulement si besoin
Si les lieux ne tiennent pas dans la zone de jeu actuelle (`PLAY` de `horde.gd`, cordon de l'armée), ouvrir 1 ou 2 bouts
de rue du cordon (grille `ville.json`, barrages déplacés), sans plus.

### Essais
- Une partie complète en Normal avec le bot ou à la main : noter la durée (but : 60 à 75 min).
- `--only=` pour chaque lieu (`pharmacie`, `commissariat`, `supermarche`, `ecole`, `hopital`, `egouts`, `metro`).
- `--only=bench` dans le supermarché et l'hôpital (les plus grands).

## Reste à faire (suite) : la refonte « 100 % réaliste » (demande du propriétaire du 17 décembre 2026)

**La demande** : tout le jeu passe en direction artistique 100 % réaliste : ville, extérieur, intérieur, couloirs, décors,
armes, ennemis, boss et chaque objet. **Zéro style « blocs » ou jouet**. Ce qui fait « prototype » est marqué à refaire
entièrement (bilan plus bas). La refonte se fait par priorité, sans tout casser d'un coup :
architecture propre → environnement et éclairage → armes et caméra → ennemis et boss → objets et détails.

**Règles du propriétaire du 17 décembre 2026 (à suivre jusqu'à la fin de la refonte)** :
- **Validation automatique** : prendre les meilleurs modèles 3D et assets qui existent, sous licence gratuite (CC0 ou
  CC BY), et avancer sans attendre sa validation. La liste des assets et les captures lui sont quand même envoyées à
  chaque étape ; il demandera les modifications après.
- **Rien au hasard** : aucun point de la ville ni de la carte n'est laissé au hasard. On avance point par point, objet
  par objet, aussi longtemps qu'il faut, et on pousse chaque chose au maximum. Le but : un jeu 100 % réaliste.

**Comment on avance, à chaque étape** :
1. Envoyer au propriétaire la **liste exacte des assets et fichiers** à importer ou à créer (nom, source, licence,
   taille, où il sert).
2. Validation automatique (règle ci-dessus) : on n'attend pas, il corrige après.
3. Importer, puis coder l'intégration.
4. Envoyer des captures avant / après et la mesure des images par seconde (`--only=bench`).

**Le but final** : un beau jeu avec un effet réaliste partout. En arrivant aux graphismes, vérifier que chaque étape
va dans ce sens, sinon l'adapter. Les étapes 15 à 19 plus bas sont reprises dans cette refonte (correspondance à la fin
de cette section) ; leur texte est gardé pour le détail.

**Ordre** :
- 14 bis e (égouts et métro), construit directement selon la charte ci-dessous — fait le 17 décembre 2026 ;
- 14 bis f (quêtes, radio, sauvegarde, durée : surtout du jeu) — fait le 17 décembre 2026 ;
- R1 — fait le 17 décembre 2026 ;
- puis R2, R3, R4, R5 (R6 arrêtée le 17 décembre 2026 : plus de réglages pour le PC léger) ;
- puis les étapes 20 à 24.

**Sketchfab** : la refonte en a besoin pour la plupart des modèles. Le 17 décembre 2026, la clé enregistrée était
refusée (401) ; une nouvelle a été demandée au propriétaire (secret « Clé d'API Sketchfab » de l'environnement, hôte
`api.sketchfab.com`, mot `Token` devant la clé). À vérifier au début de chaque étape : `curl https://api.sketchfab.com/v3/me`.

**Mise à jour du 18 décembre 2026** : les modèles de la liste complète du propriétaire sont téléchargés, versionnés
et **branchés dans le jeu** (hôpital, supermarché, station, école, bureaux, vestiaires, camp, butin, caisse mystère,
récit, métro) : voir `REPRENDRE.md`, « La liste « En attente de Sketchfab » : branchée ». Pas trouvés (le propriétaire
s'en occupe) : Souffleur avec bras, animations des 8 armes bricolées, nouveaux zombies et leurs gestes (hurleur, gonflé,
rampant, géant du Colosse, horde), corps posés de soldats et de médecins, pièces de craft cristal / buse / détente,
pack d'animations du M4A1. Pas pris : distributeur et ventilation du métro (couleurs plates), porte de 1 m (aucune
ouverture de cette taille). La liste ci-dessous est l'historique.

**En attente de Sketchfab** (liste à donner au propriétaire à la fin de tout, demande du 17 décembre 2026 : « s'il y a
des choses sur Sketchfab que tu ne peux pas faire parce que ça ne répond pas, tu me feras la liste à la fin ») :
- 17 déc., 17 h 50 : `api.sketchfab.com` répond 504 (serveurs de Sketchfab, pas le réseau d'ici) ; avant, la clé était
  refusée (401).
- 17 déc., fin de R1 : de nouveau 401 (clé refusée). R1 n'avait besoin d'aucun modèle Sketchfab (le kit est fait dans
  Blender).
- 5 bis : les 25 pièces de craft en vrais modèles → en attente.
- 17 déc., début de R2 d et de R2 e : 401 (clé refusée). R2 d est fait avec Poly Haven, ambientCG et des modèles faits
  ici (panneaux, abribus, poubelles à roulettes : `scripts/mobilier.gd`). À prendre sur Sketchfab quand la clé marchera :
  boîtes aux lettres, vélos abandonnés, balançoires et jeux d'enfants des jardins, mauvaises herbes en touffes (les
  modèles Poly Haven sortaient noirs : remplacées par les touffes d'herbe de la vallée et de petits buissons), et de
  vrais modèles d'abribus et de poubelles à roulettes pour remplacer ceux faits ici.
- 17 déc., début de R3 : 401 (clé refusée). À prendre sur Sketchfab : le Souffleur en vrai modèle avec bras et
  animations (il reste le modèle fait ici) ; les armes bricolées en vrais modèles animés (avec 5 bis) ; des packs plus
  complets pour le pistolet XD, le fusil de précision, la Saiga et le M4A1 (geste de course et de sortie de l'arme,
  faits par le jeu en attendant).
- 17 déc., début de R4 : 401 (clé refusée). À prendre sur Sketchfab : des zombies avec plus d'animations (attaque à
  deux mains, impact devant / derrière / tête, chute et relève, ramper, course différente), de nouveaux zombies si la
  variété manque, le hurleur, le gonflé et le rampant en vrais modèles, un vrai géant pour le Colosse (marche lourde,
  charge, frappe au sol, cri, impact, mort) et la horde refaite avec eux. En attendant : gestes en miroir, réactions
  faites par le jeu, le Colosse reste la brute agrandie.
- 18 déc., début de R5 : 401 (clé refusée). R5 a est fait avec Poly Haven et des pièces faites ici. À prendre sur
  Sketchfab : lits d'hôpital modernes (à roulettes, barrières), brancards, pieds à perfusion, caisses enregistreuses
  et terminaux de paiement de 2026, gondoles et frigos de supermarché, armoires à tiroirs de bureau, sacs de sable,
  housse mortuaire, cartables, tableau d'école mural, et les objets de butin (trousse, piles, clés, badge) en vrais
  modèles. Les conserves et paquets de Poly Haven ont du texte anglais ou russe : pas pris (règle : tout en français).
- 18 déc., début de l'étape 20 (le bruit) : 401 (clé refusée). L'étape 20 n'a besoin d'aucun modèle (bouteille et
  brique faites ici).
- 18 déc., début et fin de l'étape 21 (la fouille) : 401 (clé refusée). Faits ici en attendant : casiers de vestiaire,
  trousses de secours murales, classeurs à tiroirs, chevet, commode (`scripts/fouille.gd`). À prendre sur Sketchfab :
  de vrais casiers métalliques à porte animée, une trousse murale, un classeur de bureau, des corps de soldats et de
  médecins posés (assis contre un mur, recroquevillés) plutôt que les zombies du jeu dans leur pose de mort.
- 18 déc., début de l'étape 22 (l'histoire par le décor) : 401 (clé refusée). Faits ici en attendant : lits de camp,
  dictaphones, bureau couché, porte défoncée (le modèle de porte du kit couché), papiers. À prendre sur Sketchfab : de
  vrais lits de camp militaires, un dictaphone, des sacs de sable, des corps de soldats posés (assis contre une
  caisse), une porte défoncée en morceaux, des liasses de papiers et classeurs éparpillés.
- 18 déc., début de l'étape 23 (endurance et souffle) : 401 (clé refusée). L'étape 23 n'a besoin d'aucun modèle.
- 18 déc., début de l'étape 24 (une ville vivante) : 401 (clé refusée). Faits ici en attendant : les corbeaux (corps,
  ailes qui battent ou se replient, `scripts/vivant.gd`), les haut-parleurs sur poteau. Les feuilles mortes viennent
  des photos ambientCG (CC0) et les papiers de l'atlas de la rue. À prendre sur Sketchfab : un vrai corbeau (ou
  corneille) animé (posé, picore, envol, vol plané), des feuilles mortes en petits modèles, des liasses de papiers
  froissés, un vrai poteau à haut-parleurs (pavillons de sirène).
- (chaque étape R2 à R5 ajoute ici les modèles qu'elle n'a pas pu prendre, avec ce qui les remplace en attendant)

### La charte réaliste (pour tout ce qui est fait à partir du 17 décembre 2026)

**Proportions réelles, en mètres** :
- porte 0,83 × 2,04 m ; plafond 2,5 à 3 m (commerces 3,5 à 4,5 m) ;
- marche 17 × 28 cm ; table 75 cm ; comptoir 0,9 à 1,05 m ; assise de chaise 45 cm ;
- voiture environ 4,3 × 1,8 m ; yeux du joueur à 1,65 m.

**Matières** :
- PBR complètes : couleur, relief (normale), occlusion, rugosité, métal ;
- 2K en NORMALE, 4K en HAUTE et ULTRA ;
- à la vraie échelle (une brique = 21,5 × 6,5 cm) ;
- sources : Poly Haven et ambientCG (CC0).

**Plus de couleur unie ni de pavé visible** :
- `_plain` est réservé aux petites choses qui brillent (LED, écrans, voyants) ;
- un pavé (`BoxMesh`) ne sert plus qu'aux collisions, ou à une surface plate et texturée (mur, dalle) ;
- jamais pour un meuble ou un objet.

**Usure partout** :
- saleté au pied des murs, coulures, rouille, poussière, bords abîmés, traces ;
- faite avec des décalcomanies et des masques de saleté.

**Lumière** :
- dehors : soleil, ciel HDRI, brouillard de profondeur (volumétrique en HAUTE et ULTRA) ;
- dedans : lumière précalculée (LightmapGI), peu de lampes, du chaud contre du froid, des coins sombres ;
- une sonde de reflets par pièce, et des ombres sur les lampes proches.

**Modèles** :
- en `.glb`, aux vraies proportions ;
- 2 ou 3 niveaux de détail (LOD) et une collision simple ;
- les CC BY sont crédités dans `CREDITS.md` ;
- sources : Poly Haven et ambientCG (CC0), Sketchfab (CC BY ou CC0), Blender (`bpy`) pour ce qui n'existe pas.

**Animations** : AnimationPlayer et AnimationTree (machine à états) pour tout ce qui bouge.

**Toujours** :
- tout en français ;
- tout original : aucune marque, aucun nom ni objet d'un autre jeu ;
- le jeu se passe en 2026.

**PC portable sans carte graphique** :
- le rendu complet est en HAUTE et ULTRA ;
- en PC léger : mêmes modèles, niveaux de détail plus bas, lumière précalculée (elle ne coûte presque rien), pas de
  brouillard volumétrique ;
- à chaque étape, vérifier seulement que le jeu marche ; les réglages fins se font à R6.

### Bilan au 17 décembre 2026 : ce qui est déjà réaliste, ce qui est à refaire

| Élément | Aujourd'hui | Verdict | Étape |
|---|---|---|---|
| Ville (`assets/ville/ville.glb`) | modèle « Low Poly City v2 », style low poly | **à refaire entièrement** dans la zone jouable | R2 |
| Sol de la ville (`city.gdshader`) | bitume en shader, sans vrais trottoirs | **à refaire** | R2 |
| Épaves, voitures, débris de la ville | modèles Sketchfab | réalistes : garder, vérifier l'échelle | R2 |
| Complexe du labo (`level.gd`) | textures PBR, néons, sondes, décalcomanies ; murs = pavés plats | à reprendre : plinthes, moulures, chambranles, lumière précalculée | R2 |
| 5 bâtiments de 14 bis (`batiments.gd`) | coques en pavés texturés, environ 120 pavés et couleurs unies pour le mobilier | coques avec le kit ; **mobilier à refaire entièrement** ; plan et jeu gardés | R2, R5 |
| Maison Valcourt (`campagne.gd`) | bâtie en code | **à refaire entièrement** | R2 |
| Barrage de l'armée, camp médical, machine de quête (`act2.gd`) | en partie en pavés | **à refaire** | R2, R5 |
| Hélicoptère de la fin (`extraction.gd`) | « formes simples » | **à refaire entièrement** | R5 |
| Armes à feu (`assets/armes/`) | packs Sketchfab bras + arme + animations | réalistes : garder ; vérifier chaque animation | R3 |
| 8 armes bricolées (`assets/bricole/`) | modèles Sketchfab | garder les modèles ; animations à compléter | R3 |
| Le Souffleur | fait en code (`make_souffleur`) | **à refaire entièrement** | R3 |
| Anciennes armes du jeu web (`assets/game/models/gun_*.glb`, `arms.glb`) | encore chargées en secours | à retirer si plus utilisées | R1 |
| Sang, impacts, fumée (`fx.gd`) | particules simples | à refaire selon la matière touchée | R3 |
| Zombies (8 modèles `assets/zombies3d/`) | Sketchfab, animations partagées : repos, marche, course, une attaque, une mort | garder les modèles ; **animations à compléter** | R4 |
| Zombies spéciaux (`speciaux.gd`) | contours de couleur (blanc, vert) | **à refaire** : reconnaissables par la silhouette et le son, sans contour | R4 |
| Le Colosse (`colosse.glb`) | une seule texture, animations des zombies | **à refaire entièrement** | R4 |
| Horde (`assets/horde/`) | animations en textures, mêmes modèles | garder ; suivre les nouveaux modèles | R4 |
| Corps qui tombent (`poupee.gd`) | Verlet | garder ; vérifier sur les nouveaux modèles | R4 |
| Butin : munitions, trousses, piles (`loot.gd`) | pavés colorés | **à refaire entièrement** | R5 |
| 25 pièces de craft (`craft.gd`), pièces du plan (`quest.gd`) | pavés | **à refaire entièrement** | R5 |
| Caisse mystère (`mystery.gd`) | en partie en pavés | à vérifier, à refaire si besoin | R5 |
| Établi (`etabli.glb`), environ 70 accessoires Poly Haven | vrais modèles | garder | — |
| Interface (menus, barre du bas) | 2D | hors refonte | — |

### R1. Architecture propre (rien de nouveau à l'écran, tout le reste s'appuie dessus)

**Fait le 17 décembre 2026** :
- catalogue `data/assets.json` (188 entrées) écrit par `tools/catalogue.py`, lu par `scripts/cat.gd` (`Cat.scene`,
  `Cat.path`…) ; le `--check` liste les fichiers absents et les ids inconnus (0 et 0) ;
- 96 matières `assets/materiaux/*.tres` écrites par `tools/materiaux.gd` depuis `data/materiaux.json`, lues par
  `scripts/mat.gd` (`Mat.of`) ; plus de `pbr()` ni de `SHELL` en code ; une matière absente donne une matière rose
  « manquante » et une erreur ;
- kit de 15 pièces (`tools/blender/kit/kit.py` → `assets/kit/*.glb`, `scripts/kit.gd`) : plinthe, moulure,
  chambranle, corniche, appui, profils de fenêtre et de vitrine, rail de plafond, barreau, rideau de fer, quai, porte,
  poignée, butoir, escalier ; posé dans les 5 bâtiments (corniches, plinthes, moulures, chambranles, portes à deux
  battants, vitrines, fenêtres à barreaux ronds, rideaux de fer, butoirs de quai) ;
- `scripts/anim.gd` : AnimationTree à machine à états pour les zombies et les bras des armes ;
- `--audit` écrit `user://audit.json` (pavés et couleurs unies par partie) : 7 616 pavés et 7 229 couleurs unies au
  début de R1, 7 151 et 6 764 à la fin (bâtiments 5 831 / 5 548, complexe 546 / 651, souterrain 359 / 291) ;
- ménage : zombies « pantins » du jeu web, `ZGEN`, `ZBONES`, `zombie.gdshader`, modèles `p_*` retirés.

Reste pour plus tard : les anciennes armes du jeu web servent encore à 10 armes (retirées à R3) ; les couleurs unies du
mobilier partent à R5.

- **Catalogue unique** `data/assets.json`. Pour chaque asset : id, fichier, source, licence, auteur, taille réelle,
  niveaux de détail, collision, qualité minimale. Le jeu charge par id : plus de chemins écrits en dur dans les scripts.
- **Bibliothèque de matières** `assets/materiaux/*.tres`, une par surface : plâtre peint, carrelage, béton, brique,
  bitume, métal peint, inox, bois, linoléum… En 2K ou 4K selon la qualité. Plus de matières créées en code.
- **Kit modulaire** `assets/kit/`, fait dans Blender par `tools/blender/kit/` (bpy), aux vraies mesures :
  - murs avec plinthes, encadrements de portes, portes ;
  - fenêtres et vitrines, rideaux de fer, quais ;
  - escaliers, corniches, faux plafonds.

  `batiments.gd` garde le plan (`BUILDINGS`, la grille) mais pose des pièces du kit au lieu de pavés.
- **Contrôleurs d'animation communs** :
  - un AnimationTree pour les zombies et le boss ;
  - un pour les armes.
- **Audit automatique** `--only=audit` : compte, fichier par fichier, les pavés et couleurs unies encore visibles. Le
  but est 0 à la fin de R5.
- **Ménage** : retirer ce qui ne sert plus (anciens modèles du jeu web).

### R2. Environnement et éclairage (reprend les étapes 15 à 18)

**À demander au propriétaire avant de commencer** :
- la ville le jour, le soir ou la nuit ? avec de la pluie ?
- 2 ou 3 images d'exemple.

**Ville** : dans la zone jouable, remplacer la « Low Poly City » par une ville abandonnée et en partie en ruine.
- Sol :
  - bitume fissuré, trottoirs à bordures, caniveaux, passages piétons ;
  - plaques d'égout, flaques, feuilles, papiers.
- Bâtiments :
  - façades en brique, en enduit ou en bardage ;
  - fenêtres avec encadrements et appuis, volets ;
  - gouttières, perrons, clôtures.
- Mobilier urbain : lampadaires, panneaux, abribus, poubelles.
- Végétation sauvage : herbes dans les fissures, lierre, haies non taillées.
- Au loin : des silhouettes simples mais réalistes.

**Ciel et air** : ciel HDRI, brouillard, poussière qui flotte.

**Intérieurs** : le kit de R1 partout :
- le complexe ;
- les 5 bâtiments de 14 bis ;
- la maison Valcourt ;
- les égouts et le métro.

Avec la lumière précalculée (deux états du courant dans le complexe) et l'étalonnage des couleurs (bleu-gris, contrasté,
peu saturé).

**Réponses décidées (validation automatique, 17 décembre 2026)** : la ville reste **de jour** (demande « en plein jour »
de la version 7), mais **fin d'après-midi d'automne, ciel couvert**, image bleu-gris peu saturée (plus proche de la photo
d'exemple). **Pas de pluie** (sol encore mouillé, flaques) ; le propriétaire a confirmé le 18 décembre 2026 : pas de pluie
du tout. Images d'exemple : la photo déjà montrée, et la charte réaliste.

**Avancement** :
- **R2 a fait** (17 décembre) : ciel Poly Haven « Kloppenheim 07 pure sky » (couvert), soleil voilé à 38° (ombres
  douces), lumière surtout du ciel, brume grise qui commence à 14 m, poussière qui flotte autour du joueur (dedans et
  dehors, `fx.gd`), étalonnage bleu-gris plus contrasté (`grade_lut`, contraste 1,13, saturation 0,8).
- **R2 b fait** (17 décembre) : le sol de la ville refait. `tools/rues.py` tire une fois du modèle « Low Poly City v2 »
  le plan des rues (3 × 3 rues de 12 m), les contours de la chaussée et les emprises des 47 maisons (`data/rues.json`), et
  fabrique `assets/rues/sol.glb` (trottoirs et parcelles 12 cm au-dessus de la chaussée, troués pour les bâtiments de
  14 bis, la maison et le camp, la bouche de métro ; bordures en béton tout le long, coins arrondis) et la carte du sol
  `assets/rues/sol.png`. `scripts/rues.gd` : chaussée `shaders/route.gdshader` (bitume usé, plaques abîmées et
  rapiécées, caniveaux de 30 cm, ligne du milieu et passages piétons usés, flaques, taches d'huile, feuilles mortes
  contre les bordures), trottoirs `shaders/sol_ville.gdshader` (dalles, pelouses à l'abandon, allées en béton rainuré,
  mousse, feuilles), plaques d'égout (Poly Haven), papiers au sol (`tools/papiers.py` : avis d'évacuation, journal
  local, avis de disparition, ticket, cahier, carton, prospectus, enveloppe). `Rues.floor_y` : le joueur, les zombies,
  leurs corps et les objets posés par `act2.put()` montent sur les trottoirs.
- **R2 c fait** (17 décembre) : les maisons refaites. `tools/rues.py` tire de l'ancien modèle le plan de 39 maisons
  (corps principal et une ou deux annexes, 1 ou 2 niveaux, côté de la rue, style, toit) ; `scripts/maisons.gd` les bâtit
  aux vraies mesures : murs en brique, enduit blanc, jaune ou fissuré, bardage ou planches peintes écaillées, teintés
  maison par maison, salis au pied ; soubassement ; vraies ouvertures (embrasures de 20 cm) : fenêtres à dormant et
  meneau (kit), appui de béton, vitre `shaders/vitre.gdshader` (verre sale qui reflète le ciel, rideaux, vitres
  cassées, quelques fenêtres allumées quand le courant revient), volets battants (ouverts, fermés, de travers) ou
  volets roulants à moitié baissés, fenêtres condamnées de contreplaqué ; porte d'entrée peinte (kit) sur perron de
  deux marches, parfois ouverte sur un vestibule sombre ; porte de garage sur l'annexe ; toits à deux ou quatre pans
  (tuiles ou ardoises), débords, rives, gouttières et descentes (Poly Haven), cheminées. Les maisons de l'ancien modèle
  disparaissent. Les bâtiments de 14 bis ont de vraies façades (brique pour l'école, enduits pour la pharmacie, le
  commissariat et l'hôpital, bardage pour le supermarché) et de vraies fenêtres à l'étage (encadrement de béton,
  appui, dormant, vitre, volets roulants, planches) au lieu des carrés noirs.
- **R2 d fait** (17 décembre) : jardins et rues. `scripts/jardins.gd` : devant 30 maisons, une clôture sur la limite du
  terrain (8,8 m de l'axe de la rue) et des retours le long des côtés, de cinq sortes (muret et grille de fer rouillée
  parfois tordue, palissade de planches avec des trous et des planches penchées, haie, grillage qui pend, muret enduit) ;
  portillon (ouvert, fermé ou arraché) devant la porte, ouverture devant le garage ; touffes d'herbe et petits buissons
  au pied des clôtures et des façades ; dans les jardins : jardinières, chaise renversée, nain, arrosoir, banc, table et
  chaises, sac poubelle, pneu ; climatiseur ou tuyau d'arrosage au mur. Dans les rues : poteaux électriques en bois
  (quelques-uns penchés) tous les 30 m avec trois fils qui pendent, herbe le long des bordures et des limites de
  terrain ; bancs et jardinières devant l'école, la pharmacie et l'hôpital (Poly Haven). Les clôtures et les poteaux
  bloquent (grille de déplacement). Tout ce qui restait de l'ancien modèle dans la zone jouable est retiré. Les images
  téléchargées depuis R2 c n'avaient pas de mipmaps (moiré sur la brique au loin) : `tools/imports.py` relancé, à
  refaire après chaque téléchargement.
- **R2 d bis fait** (17 décembre) : ce qui manquait de la liste R2. `scripts/mobilier.gd` : panneaux aux carrefours sur
  poteaux galvanisés (stop sur les rues qui coupent l'avenue, cédez le passage ailleurs, sens interdit devant les rues
  barrées par l'armée, 30 rue des Écoles, passages pour piétons), dos en tôle grise, quelques poteaux tordus ; plaques
  de rue émaillées à un coin de chaque carrefour (rue des Tilleuls, de la Gare, du Marché, des Écoles, avenue des
  Platanes, rue des Lilas ; `tools/panneaux.py`) ; 4 abribus (acier, verre clair sale, vitres cassées en éclats, banc,
  avis d'évacuation collé) ; poubelles à roulettes sorties devant les jardins (couvercle fermé, entrouvert ou ouvert,
  certaines couchées avec des sacs) ; lierre sur les murs de côté et de derrière des maisons et sur le grand mur du
  complexe (`tools/lierre.py`, feuilles photographiées d'ambientCG). Reste pour Sketchfab : voir la liste.
- **R2 e fait** (17 décembre) : le kit dans les intérieurs. Maison Valcourt (`scripts/valcourt.gd`, mêmes cases) :
  murs de planches percés (embrasures sur toute l'épaisseur), plâtre sale dedans, cloison du bureau, toit d'ardoises
  à quatre pans avec débords, gouttières, descentes et cheminée, soubassement, planches d'angle, fenêtres condamnées
  (appui, cadre du kit, vitre cassée, planches clouées avec des jours), porte d'entrée à deux battants (l'un pend,
  l'autre enfoncé par terre), battant ouvert au bureau, chambranles, plinthes et moulures (`kit_peinture_sale`).
  Complexe : les liserés en pavés remplacés par plinthe (inox au labo), cimaise à 1,10 m et moulure au plafond des
  salles récentes, posées par longueurs de mur. Égouts : bords de cunette en béton à cornière d'acier (profil de quai
  du kit). Métro : nez de quai béton et cornière, rideau de fer à lames sur la sortie fermée. Les 5 bâtiments de 14 bis
  avaient déjà le kit (R1). Reste à R5 : bancs, néons et rails du métro en vrais modèles.
- **R2 f fait** (17 décembre) : la lumière précalculée. LightmapGI ne se calcule que dans l'éditeur, avec une carte
  graphique ; Blender n'est pas là. Le calcul est donc fait par le jeu au chargement (0,2 s, 69 néons) : pour chaque case
  du complexe, la lumière des néons qu'elle voit (les murs l'arrêtent), adoucie de case en case et teintée par le béton
  (rebond plus chaud que les néons). Elle est rangée dans les sommets de la coque (sols, murs, plafonds) pour les **deux
  états du courant**, et `surface.gdshader` passe de l'un à l'autre quand le courant revient (secteur C : rebond rouge
  des veilleuses, puis blanc). Coût en jeu : rien (gardé en PC léger). Coins sombres gardés (occlusion des coins,
  plafonds moins éclairés). Chaud contre froid : réglettes blanc chaud dans les galeries de service, blanc froid
  ailleurs, projecteur de chantier chaud dans le sas. Rayons de jour dans la poussière (`scripts/rayons.gd`,
  `shaders/rayon.gdshader`) : par les jours du rideau de fer condamné du sas, et entre les planches des fenêtres de la
  maison Valcourt. Étalonnage bleu-gris et vignettage : déjà faits en R2 a. **R2 est fini.**

### R3. Armes et caméra

**Pour chaque arme** :
- le modèle et les bras ;
- les animations complètes : sortie, repos, marche, course, tir, visée, rechargement chargeur plein et chargeur vide ;
- le Souffleur en vrai modèle ;
- les armes bricolées animées comme les autres.

**Le feeling** :
- recul, balancement, inertie de la visée ;
- flamme au bout du canon, douilles, fumée ;
- impacts et sons selon la matière touchée (béton, métal, bois, chair).

**La caméra** : mouvement de tête, respiration, secousses, flou de profondeur en visée (HAUTE et ULTRA).

**La lampe torche** (vu au morceau 14 bis e) : sur un mur proche, elle fait un disque blanc à bord net (le mur
« brûle ») ; il faut une tache plus douce, plus chaude, qui faiblit avec la distance. Et les gouttes de sang (`fx.gd`)
brillent dans le noir de la rame quand un zombie frappe : elles doivent rester sombres hors de la lumière.

**Avancement R3** :
- **R3 a fait** (17 décembre) : la lampe torche (ampoule plus chaude, tache au centre doux qui s'éteint jusqu'au bord,
  bord du faisceau fondu, plus faible quand un mur est à moins de 4 m : le mur ne « brûle » plus) ; le sang (gouttes plus
  sombres, lumière plafonnée dans `particle.gdshader` : plus de lueur rouge sous la lampe) ; les impacts selon la
  matière (`Grid.mat`, `Grid.mat_at`) : béton (éclats gris, poussière, quelques étincelles), métal (portes blindées,
  fûts, meubles, barrages : gerbe d'étincelles, ricochet, petit trou net), bois (cartons, bacs, maison Valcourt,
  clôtures, poteaux : échardes, sciure, bruit sourd), chair (sang et sons déjà faits) ; la caméra : respiration (lente
  au repos, ample après une course, retenue en visée), tête qui bascule avec le pas, flou de profondeur en visée
  (HAUTE et ULTRA) ; la course des armes sans geste de course dans leur pack (pistolet XD, fusil de précision, Saiga,
  M4A1) : l'arme se baisse en douceur et bat la mesure des pas.
- Déjà là d'avant (étapes 7 et 12) : packs bras + arme animés (sortie, repos, marche, course, tir, rechargement chargeur
  plein et vide selon le pack), recul, balancement, flamme, lumière du canon, douilles, fumée, visée sur les vraies
  mires. Les gestes qui manquent dans un pack (sortie de l'arme, course, rechargement à vide) sont faits par le jeu.
- En attente de Sketchfab (clé refusée, 401) : voir la liste.

### R4. Ennemis et boss

**Zombies** :
- garder les 8 modèles, en ajouter si la variété manque ;
- blessures visibles ;
- animations dans un AnimationTree :
  - repos ; marche (2 façons) ; course ; attaque (2 ou 3) ;
  - impact (devant, derrière, tête) ; chute et relève ; mort (3 façons) ; ramper ;
- le corps qui tombe (`poupee.gd`) gardé.

**Spéciaux** : hurleur, gonflé et rampant en vrais modèles, sans contour de couleur.

**Le Colosse** : un vrai modèle de géant, avec ses propres animations :
- marche lourde, charge, frappe au sol ;
- cri, impact, mort.

**Horde** : refaite à partir des nouveaux modèles.

**Avancement R4** :
- **R4 a fait** (17 décembre) : une deuxième façon de marcher, de frapper et de tomber pour chaque zombie : les gestes
  du modèle en miroir, faits au chargement (`scripts/miroir.gd` : la déformation de chaque os passe à l'os symétrique,
  6 ms par geste) ; chaque zombie tire sa marche au hasard, et le bras qui frappe et sa chute à chaque fois. Les
  spéciaux n'ont plus de contour de couleur : peau livide aux veines bleues pour le hurleur, peau verdâtre marbrée et
  luisante pour le gonflé, éclairées comme le reste. Déjà là : blessures qui restent, recul sous les coups, titube,
  boite, corps qui tombe (`poupee.gd`), rampant.
- En attente de Sketchfab (clé refusée, 401) : voir la liste.

### R5. Objets et détails

**Chaque objet en vrai modèle**, animé quand il bouge (couvercle, porte, rotor) :
- le butin : boîte de munitions, trousse de soin, piles, jerrican, clés, badge ;
- les pièces du plan et les 25 pièces de craft ;
- la caisse mystère ;
- le mobilier des 5 bâtiments : rayons, caisses enregistreuses, frigos, lits d'hôpital, pupitres, chariots… ;
- le barrage, le camp médical, l'hélicoptère.

Fin de R5 : `--only=audit` doit trouver 0 pavé et 0 couleur unie visibles.

**Avancement R5** :
- **R5 a fait** (18 décembre) : les cinq bâtiments.
  - Rayons : les ~3 500 pavés de couleur des produits sont devenus de vrais emballages imprimés (atlas
    `tools/emballages.py` → `assets/ville/emballages.png`, noms inventés : boîtes de médicaments aux noms de molécules,
    épicerie « Le Panier », cartons de réserve « Fragile / Ce côté en haut », archives, classeurs, ramettes), boîtes et
    conserves (`scripts/emballage.gd`, un MultiMesh par bâtiment, la case choisie par instance). Les cartons des
    palettes aussi. Feuilles punaisées écrites à la main, dessins d'enfants signés (rangée 5 de l'atlas).
  - Mobilier : toutes les pièces taillées ont des arêtes chanfreinées et des UV en mètres (`scripts/bloc.gd`), et
    26 nouvelles matières de la bibliothèque remplacent les couleurs unies (acier, stratifié, skaï des sièges et
    matelas, lin des draps et rideaux, toile de jute des sacs de sable, ardoise du tableau…).
  - Vrais modèles Poly Haven : pupitres et chaises d'écolier, bibliothèque et buffet dans les classes, fournitures sur
    le bureau ; fauteuil roulant, béquilles, chariot à café, fauteuil d'attente, sparadrap à l'hôpital ; flacons
    d'eau de Javel, de nettoyant et bidons par terre au supermarché ; bac et bidon à la station ; mégaphone et caméras
    de surveillance au commissariat, à l'hôpital, à la station ; balai et pelle dans le hall de l'école.
  - Audit (bâtiments) : pavés 5 516 → 114 (les sacs de sable et la housse, en capsules), couleurs unies 5 185 → 214
    (le verre et les voyants lumineux). L'audit compte à part les « pièces taillées » (2 809).
  - Captures : la pharmacie, le supermarché et l'école passent ; l'hôpital ne passe plus dans le rendu logiciel d'ici
    (plus de 13 Go de mémoire, le moteur est tué ; ce n'est pas lié à R5 : avant R5, le même tour montait déjà à
    13,6 Go). Sur une vraie carte graphique, rien de tel.
- **R5 b fait** (18 décembre) : tout le reste du jeu passe aux pièces taillées (`Bloc.box`, `Bloc.cyl` avec troncs de
  cône, `Bloc.torus`) : complexe, égouts et métro, ville, quêtes, établi et pièces de craft, armes bricolées, caisse
  mystère, butin, hélicoptère de l'extraction. Les petites pièces de couleur (craft, armes bricolées, objets de
  quête, butin, hélicoptère) gardent leur couleur mais prennent la vraie surface d'une matière (relief, rugosité,
  creux du métal brossé, du plastique ou du caoutchouc : `Mat.detail`). Vitres des bâtiments en verre sale (poussière
  plus épaisse en bas, coulures de pluie, traces de mains : `tools/emballages.py` → `assets/ville/verre_sale.png`).
  Balustrades des égouts en fer peint rouillé, cadres en acier, câbles en caoutchouc, poteaux du grillage en acier
  galvanisé, boîtiers des LED en aluminium brossé.
  - Audit, tout le jeu : pavés 6 832 → 240, couleurs unies 6 400 → 521. Ce qui reste : les sacs de sable et la housse
    (capsules), les trous noirs voulus (bouches, regards), le faisceau de l'établi, quelques sphères (voyants,
    ampoules), et des pièces sans texture dans certains modèles importés.
- Reste pour R5 : les vrais modèles Sketchfab (butin, pièces du plan et du craft, caisse mystère, barrage, camp
  médical, hélicoptère) quand la clé marchera ; sacs de sable en vrai modèle.

### R6. Mesure et réglages pour le PC léger (= ancienne étape 19) · ARRÊTÉE
Voir l'étape 19 plus bas, pour tout ce que la refonte a ajouté.
**Arrêtée (demande du propriétaire du 17 décembre 2026)** : « arrête la phase 19 mesure et réglage PC léger. On va
arrêter d'améliorer le PC léger, c'est fini. » Plus de mesures ni de réglages pour le PC léger (ni ici, ni à R6, ni
« un dernier passage après l'étape 24 »). Ce qui est déjà fait pour lui reste tel quel.

### Correspondance avec les anciennes étapes
- 15 (murs de l'intérieur) → R1 (le kit) et R2 (intérieurs) ;
- 16 (lumière précalculée, couleurs) → R2 ;
- 17 (la rue) et 18 (maisons et immeubles) → R2 (ville) ;
- 19 (PC léger) → R6.

### Morceau 14 bis e (égouts et métro) : liste des assets à valider avant de coder

**Fait le 17 décembre 2026** (détail au morceau e de l'étape 14 bis). Gardé : la rame R62A de subink (les rames de
james_phan et crow.bite étaient fausses de proportions ou en anglais), les textures et modèles Poly Haven ci-dessous,
le carrelage ambientCG Tiles133D et Tiles134D. Pas gardés : portillons, distributeurs, ventilation (rendu faux ou
photo d'une vraie machine) ; les bancs du quai sont faits par le jeu (lattes de bois, pieds d'acier).

Construit directement selon la charte : pas de pavé de couleur.

**Textures Poly Haven (CC0, 2K et 4K)** :

| Texture | Où elle sert |
|---|---|
| `brick_moss_001` | voûtes en brique des égouts |
| `brick_wall_02` | voûtes en brique des égouts |
| `concrete_wall_004` | collecteur en béton |
| `concrete_floor_damaged_01` | banquettes au bord de l'eau |
| `rusty_metal_grid` | grilles |
| `metal_grate_rusty` | caillebotis |
| `dirty_tiles` | carrelage des couloirs du métro |
| `granite_tile_02` | quai |
| `rusty_metal_02` | portes techniques, rails |
| `painted_metal_shutter` | grille de la station |

**Modèles Poly Haven (CC0)** :
- déjà dans le projet (`assets/ph/models/`) : `modular_industrial_pipes_01`, `modular_electric_cables`,
  `caged_hanging_light`, `mounted_fluorescent_lights`, `trashbag`, `metal_trash_can`, `plastic_crate_02`,
  `water_manhole_cover` ;
- à télécharger : `modular_pipes`, `industrial_wall_lamp`, `hanging_industrial_lamp`, `ladder_sectioned_01`.

**Modèles Sketchfab (CC BY, téléchargeables ; la clé API sert au téléchargement)** :

Candidats trouvés le 17 décembre 2026. Avant de garder un modèle, vérifier qu'il n'a ni texte anglais ni marque, sinon
le retoucher. Les modèles lourds sont allégés par gltf-transform.

| Objet | Modèle (uid) | Auteur | Faces |
|---|---|---|---|
| Rame de métro, 1er choix | « Subway Car » (`abc21eee368448a4884376ef1fc444fa`) | james_phan | 180 k |
| Rame de métro, 2e choix | « Subway Car » (`16099d2bf71c4e0698a119879eae55f9`) | crow.bite | 139 k |
| Portillons | « Subway Turnstile » (`eed7f05ffcff4251a3f1cbef98342093`) | gunnarcorrea | 1,9 k |
| Distributeur de titres, 1er choix | « train ticket vending machine » (`bd7a03a15df947f6bd40bb89da218e77`) | neosearch | 1,4 k |
| Distributeur de titres, 2e choix | « Vending machine 9 » (`bc874afd2e6c4bf59477c6dd04b54a92`) | Jingbari | 190 k |
| Banc de quai | « Plastic Bench » (`af3ba1ecfaa242f3b5eadaa2d5b34932`) | cguick | 4,7 k |
| Ventilation du tunnel | « Tunnel ventilation system » (`2056ff9f52ec47bcba45c2166e20c84d`) | roy.3dartist | 238 k |

Écartés :
- les modèles « low poly » (contraires à la charte) ;
- ceux qui reprennent un vrai réseau ou une vraie marque (rames de New York ou de Londres, constructeur nommé) ;
- celui tiré d'un autre jeu.

**À créer (Blender `bpy` ou code)** :
- le tunnel voûté et le collecteur (kit, aux vraies mesures) ;
- l'eau sale (shader) ;
- la voie : rails, traverses, ballast ;
- le quai avec sa bande d'alerte, l'escalier de sortie ;
- les panneaux de stations aux noms inventés et le plan du réseau (image faite par nous).

## Reste à faire (suite) : graphismes réalistes, étapes 15 à 19

**Reprises dans la refonte « 100 % réaliste » (R1 à R6, plus haut)** : ce texte reste pour le détail. (demande du propriétaire du 16 décembre 2026)

**À faire après les étapes 9 à 14 et 14 bis (la carte agrandie), dans cet ordre.** Cette demande relance l'amélioration des graphismes arrêtée le
15 décembre, mais seulement pour ces étapes. Le propriétaire a demandé de ne pas les commencer tout de suite : les noter
ici pour plus tard.

**Ce qu'il veut** : il a montré une capture d'un jeu réaliste (intérieur d'une maison la nuit, vue à la 1re personne,
image non gardée dans le dépôt) et veut **ce niveau de graphismes** :
- dans les **premières quêtes** (dedans : tous les murs) ;
- dans **la ville** (dehors : route, trottoirs, maisons) ;
- **dans le thème du jeu** (labo et complexe de 2026, ville), pas une maison : la photo ne sert qu'à montrer le rendu.

Ce qui fait ce rendu sur sa photo :
- murs en plâtre peint légèrement sale, avec plinthes, moulures sous le plafond, encadrements de portes, portes vitrées
  à petits carreaux, parquet ;
- peu de lumière : une lampe chaude au fond, une lumière froide qui passe à travers des stores, de la lumière qui
  rebondit doucement, des coins sombres ;
- du décor (cadres, plantes, chaises, petit meuble) ;
- une image bleu-gris, contrastée, peu saturée.

**À demander au propriétaire avant de commencer** :
- La ville est en plein jour depuis la version 7 et sa photo est de nuit : garder le plein jour en appliquant seulement
  le style des murs et des matières, ou passer la ville en soirée ou de nuit ?
- 2 ou 3 images d'exemple pour la rue et les maisons (sinon partir de sa photo).

**Règles pour ces étapes** :
- Il joue sur un **PC portable sans carte graphique**.
  - Le plus beau rendu sera en HAUTE et ULTRA.
  - En PC léger : seulement vérifier qu'il marche (règle plus haut) ; ses réglages fins se font à l'étape 19.
  - Mesurer les images par seconde avant et après chaque étape (`--only=bench`).
- Lui envoyer des photos avant / après à chaque étape et attendre sa validation.
- L'installateur (≈ 890 Mo) va grossir : pas de nouvel installateur sans sa demande.

### 15. Les murs de l'intérieur : moulures et décor (premières quêtes)
Aujourd'hui un mur est un bloc plat avec une texture (`SHELL` de `level.gd`). Ajouter un kit posé automatiquement le
long des pièces (à partir des salles de la carte) :
- plinthes, moulures ou corniches sous le plafond, encadrements des portes (chambranles), rebords ;
- soubassement ou lambris là où ça va (bureaux, couloirs administratifs) ;
- portes vitrées à petits carreaux ou portes de bureau récentes.

Une matière par zone :
- labo 1 : plâtre blanc, plinthes inox ou PVC, bordure du faux plafond ;
- galeries de service : cornières, chemins de câbles, bordures en béton ;
- puis le sas, les couloirs A à D, la salle du plan et la salle forte ;
- puis les lieux de l'étape 14 bis : pharmacie, commissariat, supermarché, école, hôpital, égouts et métro.

Fabrication et règles :
- Profils extrudés en code ou kit Blender (bpy, comme `tools/blender/`).
- Matières Poly Haven et ambientCG (CC0).
- Décor qui va avec : cadres, plantes, chaises, stores, panneaux (Poly Haven, ou Sketchfab CC BY dans `CREDITS.md`).
- Pièces minces : elles ne bloquent rien dans la grille (sauf les meubles, avec `block()`).

### 16. La lumière précalculée et les couleurs
Lumière qui rebondit, précalculée (LightmapGI de Godot), dans les pièces des premières quêtes. C'est un beau rendu qui
ne coûte presque rien pendant la partie : la meilleure solution pour son PC.

Ce qu'il faut :
- peu de lampes, une lumière chaude contre une lumière froide, des coins sombres ;
- des rayons de lumière à travers stores ou grilles d'aération, là où il y en a.

Points à vérifier :
- **Deux états du courant** : avant et après le retour du courant (comme `bake` / `bake2` de la version web).
- **Le calcul de la lumière ici** (rendu logiciel, sans carte graphique) : s'il ne marche pas, le faire dans Blender
  (Cycles sur le processeur) et importer le résultat.

Couleurs : bleu-gris, moins saturé, plus contrasté (`grade_lut()` de `main.gd`), léger vignettage.

### 17. La rue
Sol de la ville (`city.gdshader`) :
- bitume fissuré en haute résolution, marquages au sol usés ;
- vrais trottoirs avec bordures en relief, caniveaux, passages piétons ;
- plaques d'égout, flaques, feuilles, taches et fissures (décalcomanies).

Garder la grille et les collisions (`tools/ville.py`, `data/ville.json`).

### 18. Les maisons et immeubles de la ville
Dans la partie jouable (`PLAY`), remplacer les maisons du modèle « Low Poly City v2 » (au moins les façades vues de près)
par des façades détaillées :
- brique, enduit ou bardage selon la maison ;
- fenêtres avec encadrements et appuis, volets ;
- gouttières, portes, perrons, clôtures.

Fabrication : kit modulaire Blender, ou modèles Sketchfab CC BY allégés (`tools/sketchfab/decor.mjs`).

À garder :
- les emprises (grille `ville.json`) et les fenêtres allumées (`fenetres.png`) ;
- le camp médical.

La maison de la docteure Valcourt (`HOUSE` de `campagne.gd`, bâtie en code) et les 5 bâtiments de l'étape 14 bis : les
refaire avec le kit de l'étape 15.
Au loin, la ville reste simple (`_skyline`).

### 19. Mesure et réglages pour le PC léger · ARRÊTÉE
**Arrêtée (demande du propriétaire du 17 décembre 2026)** : « arrête la phase 19 mesure et réglage PC léger. On va
arrêter d'améliorer le PC léger, c'est fini. » Plus de mesures ni de réglages pour le PC léger (ni ici, ni à R6, ni
« un dernier passage après l'étape 24 »). Ce qui est déjà fait pour lui reste tel quel.
C'est ici que le PC léger est réglé finement, **pour tout ce qui a été ajouté depuis l'étape 9** (jeu et graphismes).
- `--only=bench` sur toutes les vues.
- Réglages par qualité : kit simplifié au loin, lumière précalculée plus petite en BASSE et PC léger.
- Taille de l'installateur.
- Photos avant / après au propriétaire.
- Nouvel installateur seulement quand il le demande.

## Reste à faire (suite) : immersion survie, étapes 20 à 24 (demande du propriétaire du 16 décembre 2026)

**À faire après les étapes 9 à 14**, dans l'ordre des numéros (après les graphismes 15 à 19), sauf si le propriétaire
en décide autrement. Le but : qu'on ait l'impression de **survivre** dans un monde fini, pas seulement de tirer.

**Règles pour ces étapes** :
- **Pas de faim ni de soif**, et **pas de cycle jour-nuit complet** (jugés pénibles ou trop lourds pour son PC).
- Tout en français, tout original (textes, notes, voix, dessins).
- Léger pour son **PC portable sans carte graphique** : mesurer avant et après (`--only=bench`) ; PC léger :
  seulement vérifier qu'il marche (règle plus haut), ses réglages en un seul passage après l'étape 24.
- Une étape à la fois : captures ou courte vidéo au propriétaire, attendre sa validation avant la suivante.
- Tout ce qui se trouve ou s'ouvre (pièces fouillées, documents lus, objets à lancer) va dans la sauvegarde
  (`sauvegarde.gd`), comme les pièces de craft.

### 20. Le bruit compte
Aujourd'hui tous les zombies foncent sur le joueur (état `chase` de `zombie.gd`, champ de flux de `grid.gd`), sauf la
horde derrière le grillage, qui réagit déjà aux tirs (`horde.gd`).
- **Chaque bruit a une portée.** Fonction commune, par exemple `G.noise(pos, portée)`. Valeurs par arme dans
  `data/armes.json` :
  - armes à feu : 30 à 45 m (le SPAS-12 et le Fulgurant plus fort) ;
  - armes bricolées bruyantes (riveteuse, chalumeau) : portée moyenne ;
  - couteau, arbalète, masse électrique : presque rien ;
  - pas du joueur : sprint ≈ 8 m, marche ≈ 3 m, presque rien en visée.
  - En option : s'accroupir pour être encore plus discret (touche à choisir ; C est déjà pris).
- **Des zombies qui errent.** Nouvel état « erre » pour des zombies déjà là quand on arrive dans une zone (dans des
  pièces, dans la rue). Ils marchent sans but, sont tournés vers un mur ou penchés sur un corps. Ils viennent seulement :
  - s'ils **voient** le joueur : `Grid.line_of_sight` dans un cône devant eux, et de plus loin si la lampe est allumée ;
  - s'ils **entendent** un bruit à portée, mesurée en distance de marche (`walk_dist`), pas à vol d'oiseau.
  - Quand l'un d'eux repère le joueur : un grognement différent, sans texte à l'écran.
  - Les zombies envoyés par le directeur gardent la chasse : la menace continue reste.
- **Un gros bruit** fait aussi un peu monter la menace (`spike` de `director.gd`) et presse la horde contre le grillage.
- **Objets à lancer** (bouteille, brique) : touche G et un bouton libre de la manette, 3 au plus, trouvés en fouillant
  (étape 21). Au point d'impact, ils font du bruit : les zombies qui errent, et ceux qui chassent sans voir le joueur,
  vont voir pendant quelques secondes.
- **Alarmes de voiture** (dehors, sur quelques épaves seulement). Une balle ou une explosion dans la voiture déclenche :
  - une sirène de 20 s et des phares qui clignotent ;
  - les zombies proches qui y vont, et une petite hausse de la menace.
- L'étape 11 (le hurleur qui appelle la horde) passe par le même `G.noise`.
- Essai `--only=bruit` : un tir attire, le couteau n'attire pas, une bouteille détourne, une alarme se déclenche.

**Avancement étape 20 — fait (18 décembre)** :
- `G.noise(pos, portée, sorte)` (`g.gd`) : le son suit les couloirs, à pied (`Grid.sound_field` : murs et portes
  fermées l'arrêtent), pas à vol d'oiseau. Sortes : « tir », « pas », « leurre » (bouteille, brique, alarme), « cri ».
  Une rafale ne recalcule pas le champ à chaque balle. Un gros bruit (25 m et plus) fait monter un peu la menace
  (`director.bump`, sans alerte à l'écran) ; la horde derrière le grillage réagit toujours aux tirs (`shot_t`).
- Portées dans `data/armes.json` (« bruit », en mètres de marche) : pistolets 32 à 40, pistolets-mitrailleurs 30 à
  34, fusils d'assaut 38 à 40, précision et minigun 45, **SPAS-12 48, Fulgurant 50** ; riveteuse 20, impulsion 24,
  souffleur 18, chalumeau 16, lance-scie 14, bâton 9, acide 7, masse 4, **arbalète 3** ; couteau 1,5. Pas du joueur :
  sprint 8 m, marche 3 m, 1 m en visée.
- **Ils errent** (`zombie.gd`, état « erre ») : les groupes de l'école, du supermarché, des égouts, du métro, et deux
  nouveaux groupes dans la rue (la grande rue des urgences, la rue de l'école ; dehors seulement). La horde de
  l'avenue dort toujours debout contre le barrage. Poses : il marche lentement autour de sa place, il est tourné
  contre un mur, ou il est **penché sur un corps** (un soldat ou un scientifique couché, dos plié os par os).
  - Il **voit** le joueur dans un cône de ±60° devant lui (±75° quand il cherche), jusqu'à 13 m, 22 m lampe
    allumée, rien entre eux (`Grid.line_of_sight`) ; absorbé (mur, corps) il ne remarque que ce qui est près.
  - Il **entend** à portée de marche : il va voir l'endroit (par le champ du bruit, il contourne), regarde autour,
    puis erre de nouveau là-bas. Un coup de feu tout près : il a compris, il chasse.
  - Quand il repère le joueur : un grognement à lui (« zrepere », inspiration rauque puis aboiement qui monte), sans
    texte ; ses voisins l'entendent (« cri », 9 m) et viennent voir.
  - Les endormis : un coup de feu ou des pas les réveillent (ils chassent) ; une bouteille ou un cri les fait se
    lever pour aller voir. Ceux qui errent et les endormis ne comptent pas pour le directeur.
  - Les zombies envoyés par le directeur chassent toujours ; s'ils ne voient pas le joueur, une bouteille ou une
    alarme les détourne 4 à 6 s, puis ils reprennent la chasse.
  - Le hurleur (étape 11) passe par `G.noise` (35 m) ; le gonflé qui éclate aussi.
- **Objets à lancer** (`scripts/bruit.gd`) : bouteille (verre vert) et brique, G ou LB, 3 au plus (sauvegardés). Ils
  volent (gravité, murs), la bouteille éclate (éclats, son de verre), la brique tombe et reste par terre ; impact :
  bruit de 15 m. Un zombie touché de plein fouet encaisse un peu. Une bouteille au départ ; les autres viendront de
  la fouille (étape 21). Affichés à côté des trousses ; touche changeable dans les options.
- **Alarmes de voiture** : trois épaves (le coupé de la rue ouest, la berline, le pick-up près de la horde). Une
  balle, une explosion ou une brique : sirène 20 s, quatre clignotants orange, bruit de 40 m toutes les 3 s, menace
  un peu plus haute ; elle se réarme une minute après. Tirer le pick-up attire la horde endormie vers lui.
- Sons faits ici (`tools/sfx.py bruit`) : repérage, verre, brique, lancer, sirène.
- Essai `--only=bruit` (sans image ; les vues avec `seulvues`) : couteau → le zombie à 15 m reste où il est ; un coup
  de feu → il cherche, vient, voit le joueur et chasse (15,5 → 5,2 m) ; une bouteille lancée à 11 m → il va
  jusqu'à elle sans voir le joueur (5,0 → 1,5 m) ; un chasseur caché derrière un bâtiment est détourné puis reprend
  la chasse ; l'alarme du coupé sonne 20 s, les clignotants marchent, la menace monte (0,12 → 1,29), le zombie à 9 m
  y va. Penché : bassin du corps à 0,75 m devant ses pieds, tête 0,6 m en avant ; contre le mur : à 0,5 m.
- Captures : le rendu logiciel d'ici ne passe en ville qu'en qualité BASSE et 1024 × 576 (en MOYENNE : plus de
  mémoire, le moteur est tué ; même limite que l'hôpital).

### 21. La fouille
Aujourd'hui le butin ne vient que des zombies (`loot.gd`), plus les pièces de craft.
- **Ce qu'on fouille** :
  - casiers, tiroirs de bureau, armoires, caisses militaires, trousses murales ;
  - **corps de soldats et de scientifiques** posés dans le décor (couchés, assis contre un mur).
  - Environ 8 à 12 par quête, placés à la main aux bons endroits (pas au hasard partout).
- **Comment** : on maintient E pendant 1 à 1,5 s, avec une barre qui se remplit et un son de fouille. Même principe
  d'interaction que `quest.gd` / `craft.gd` (`interact()` qui renvoie le texte et l'action). Le meuble reste ensuite
  ouvert ou vide.
- **Ce qu'on trouve** : munitions (selon `hunger()` de `loot.gd` : plus quand on en manque), rarement une trousse,
  quelques Ƶ, des objets à lancer (étape 20), des **piles pour la lampe** (si la batterie de l'étape 10 existe), parfois
  un document (étape 22). Souvent rien : ça reste un jeu de survie.
- Repère discret seulement de près (moins de 2,5 m), pas de rayon lumineux de loin.
- Modèles : ceux du décor quand ils existent (Poly Haven), sinon Sketchfab CC BY dans `CREDITS.md`.
- Essai `--only=fouille`.

**Avancement étape 21 — fait (18 décembre)** :
- `scripts/fouille.gd` (G.fouille) : **77 points placés à la main**, pièce par pièce, d'après le plan des cases de chaque
  lieu (outil `--only=carte`) et la position des meubles du décor (outil `--only=meubles`) : complexe 18 (sas,
  galeries, labo, salle du plan, salle forte, salle des machines : 9 par quête pour les quêtes 1 et 2), maison
  Valcourt 8, pharmacie 8, hôpital 9, commissariat 8, égouts et métro 9, camp de l'armée 8 ; à côté : école 6,
  supermarché 2, station 1.
- Ce qu'on fouille : les **bureaux, armoires, caisses, caisses de l'armée, caisses de munitions, boîtes de soins,
  caisses à outils, cartons et comptoirs du décor** tels qu'ils sont ; des **casiers de vestiaire** (porte à
  persiennes qui s'ouvre), des **trousses de secours murales** (émail blanc, croix verte, la porte s'ouvre), des
  **classeurs à tiroirs**, un **chevet** et une **commode** (le tiroir du haut sort, dossiers suspendus dedans) faits
  ici ; des **corps** couchés (soldats, médecins, un policier, un ouvrier des égouts : les modèles des zombies dans leur
  dernière image de mort, bassin recalé sur sa place). Les meubles posés au sol bloquent leur case.
- **Maintenir** utiliser (E, F ou X) 1 à 1,5 s selon le meuble (corps 1,5 s) : barre fine sous le texte d'action, son
  de fouille (tiroirs, papiers, tissu) ; on lâche ou on s'éloigne : ça repart de zéro. Puis porte / tiroir ouvert, son
  de porte de casier, bruit de 2,5 m (étape 20). Un objet de quête posé sur un meuble passe avant la fouille.
- Ce qu'on trouve (une table par sorte) : souvent rien (« RIEN ») ; munitions (beaucoup plus quand on en manque :
  `loot.hunger()`), Ƶ (40 à 160), une bouteille ou une brique (briques dans les caisses à outils et les égouts), des
  piles (moins quand la lampe est pleine), rarement une trousse (sauf trousses murales et boîtes de soins) ; parfois un
  2e objet. Messages rassemblés en une ligne.
- Repère : un point pâle qui n'apparaît qu'à moins de 2,5 m, disparaît une fois fouillé. Fouillés gardés dans la
  sauvegarde.
- Sons faits ici (`tools/sfx.py fouille`) : fouille ×3, porte de casier ×2.
- Essai `--only=fouille` (sans image : `sansvue`) : les 77 points se fouillent chacun depuis une case libre devant eux
  (0 raté) ; `--check` inchangé (610 m, 230 modèles, 139 matières, 0 erreur) ; lâché à 50 % → rien, barre à zéro ; maintenu 1,2 s → casier fouillé, porte ouverte à 106°, plus proposé ;
  2000 tirages par sorte (munitions pleines / à sec) : casier rien 46 % / 30 %, munitions 14 % / 46 % ; caisse de
  l'armée munitions 41 % / 81 % ; trousse murale : trousse 58 % ; bureau : rien 47 %, Ƶ 37 % ; les caisses de l'armée
  remplissent la réserve (0 → 64) ; sauvegarde : 8 fouillés avant, 8 après, casier toujours ouvert.

### 22. L'histoire racontée par le décor
On doit comprendre ce qui s'est passé dans le complexe et en ville **sans texte à l'écran**, juste en regardant et en
lisant.
- **Documents à trouver** (15 à 20 sur les 5 quêtes) :
  - notes, rapports, mails imprimés, page de carnet, photos ;
  - lus en grand sur du papier (lecture qui met le jeu en pause) ;
  - **dictaphones** avec la voix (`tools/radio.py`, voix Piper) et des sous-titres.
  - Ils racontent l'histoire en restant cohérents avec la radio (`data/radio.json`, docteure Valcourt, Roussel) :
    les recherches du labo, la brèche, l'évacuation ratée, les soldats, d'où vient le Colosse.
  - Menu « DOCUMENTS 7/20 » dans la pause, pour les relire.
- **Scènes figées** (décor seulement, rien à faire) :
  - barricades abandonnées, dernier carré de soldats, bureau évacué en vitesse ;
  - lits de camp, messages écrits sur les murs (« NE PAS ENTRER », « ILS SONT DANS LES GAINES ») ;
  - traces de sang qui mènent à une pièce, porte défoncée de l'intérieur.
- Décalcomanies pour le sang et les écritures (légères).
- Essai `--only=documents` (captures de chaque scène et d'un document ouvert).

**Avancement étape 22 — fait (18 décembre)** :
- **20 documents** placés à la main sur les 5 lieux des quêtes (`tools/documents.py` → `data/documents.json`, papiers
  dans `assets/docs/`) : rapports, carnets, mails imprimés, lettres, notes, avis de l'armée, un dossier, **2 photos**
  (vraies photos Poly Haven recadrées : le centre de recherche, la mer) et **4 dictaphones** avec la voix (Marchal,
  la docteure Valcourt, l'infirmière Moreau, le sergent Ferrand ; voix Piper, sous-titres « DICTAPHONE · NOM »).
  Chacun est posé **sur une vraie surface** (rayon contre les meubles du décor : paillasse du labo, banc du sas,
  caisse du métro…), 2 jetés au sol, 2 punaisés au mur. Petit repère à moins de 2,5 m.
- Ils racontent, dans l'ordre des quêtes : l'abri devenu centre de recherche de Bellevigne (directeur P. Aubertin),
  le protocole RG-7 tiré de la brume de la Brèche, le sujet 01 qui grossit et qu'on descend dans la cuve (le
  Colosse), la morsure du sujet 04 (ça se transmet par la salive), le vaccin de la docteure Irène Valcourt et sa fille
  Léa, l'hôpital débordé, les mordus isolés, l'évacuation ratée, le dernier carré des soldats dans le métro et
  l'ultimatum de 72 h de l'état-major.
- **Lecture en grand** : feuille de papier (écriture à la main pour carnets, lettres et notes ; tapé pour le reste),
  photo encadrée avec sa légende ; le jeu est en pause, n'importe quelle touche referme. Deux documents sont rangés
  dans un meuble et sortent à la **fouille** (étape 21 : la photo dans la commode de la maison, la note dans la caisse à
  outils des égouts).
- Pause : bouton **« Documents n/20 »** → la liste par quête ; on relit ou on réécoute. Trouvés gardés dans la
  sauvegarde.
- **6 scènes figées** (`scripts/recit.gd`) : le camp de fortune du sas (3 lits de camp, bouteilles, sacs, radio),
  la barricade des galeries (bureau couché, caisses, chaise, douilles, sang), le bureau du labo évacué (chaise
  renversée, classeur, papiers par terre), la traînée de sang jusqu'au médecin mort, le dernier carré de 3 soldats
  dans le métro (90 douilles, caisses de munitions, masque), la porte de la maison défoncée de l'intérieur.
- **4 écritures à la bombe** : « ILS SONT DANS LES GAINES », « 40 PERSONNES ICI / AIDEZ-NOUS », « NE PAS ENTRER /
  SUJET 04 », « MORDU = ISOLÉ ».
- Essai `--only=documents,sansvue` : 20 documents posés, 0 raté (chacun sur une surface ou à sa place au sol/au mur) ;
  4 écritures avec un mur derrière et une case libre devant ; 6 scènes, 3 soldats ; lecture → mode « lire » puis
  retour au jeu ; dictaphone d05 avec sous-titre ; fouille de la commode → photo d10 ; liste « DOCUMENTS 3 / 20 » ;
  sauvegarde relue. `--only=fouille` toujours 77 points, 0 raté ; `--check` inchangé (610 m, 230 modèles, 139
  matières, 0 erreur). Captures en trois fois (`documents,doclire`, `documents,docscenes`, `documents,docville`) avec
  `LP_NUM_THREADS=2` et `--audio-driver Dummy` : le rendu logiciel monte à 12-13 Go et la machine s'arrête à 14,3 Go.
- Corrigé en route : la photo en grand sortait de l'écran (légende mesurée avant d'avoir sa largeur : boîte de 3 800 px
  de haut) → la photo et la feuille sont centrées par un CenterContainer ; une feuille qui dépassait du bord de la paillasse → chaque feuille est
  poussée vers l'intérieur du meuble jusqu'à ce que ses 4 coins soient dessus ; le battant ouvert du bureau de la
  maison Valcourt est remplacé par le battant enfoncé, couché dans le séjour (une seule porte) ; lits de camp en toile
  caoutchoutée et couvertures de lin (bord qui pend) ; bureau de la barricade couché plateau vers l'ennemi ; traînée de
  sang continue ; les sons de la fouille et du bruit (étapes 20-21) et les voix des dictaphones sont maintenant importés.

### 23. L'endurance et le souffle
Le sprint est sans limite aujourd'hui (`player.gd`) ; le cœur bat déjà quand la vie est basse (`heart_t`).
- **Endurance** : environ 7 à 9 s de sprint, puis le joueur ralentit ; elle revient en marchant.
  - Pas de grosse barre : un léger voile sur les bords de l'écran et le bruit du souffle suffisent.
  - Une petite jauge seulement si le propriétaire la veut.
- **Souffle** : respiration forte après une course, plus calme ensuite ; elle s'entend plus dans les pièces fermées.
- **Visée qui tremble** juste après une course (quelques secondes). Avec une lunette : retenir son souffle (touche Maj
  en visée) pour stabiliser quelques secondes.
- **La lampe** : sa batterie est prévue à l'étape 10. Si elle est faite, ajouter seulement : secouer la lampe pour la
  ranimer un moment (touche libre, par exemple T : F sert déjà comme E) et les piles trouvées en fouillant (étape 21).
- Essai `--only=souffle`.

**Avancement étape 23 — fait (18 décembre)** :
- **Endurance** (`player.gd`, `_stamina_tick`) : 8 s de sprint depuis le plein, puis à bout : plus de sprint tant
  qu'elle n'est pas revenue à 35 % (3 s en marchant), pleine 4,5 s plus tard ; plus vite à l'arrêt. Pas de jauge.
- **Souffle** : essoufflement qui suit l'endurance avec du retard ; on l'entend (souffles forts de plus en plus
  rapprochés, puis 3 souffles calmes), 3,5 dB plus fort dans une pièce fermée (complexe, bâtiments, maison, égouts et
  métro ; pas dans la rue). Le voile sombre des bords bat au rythme du souffle (2 à 3 fois plus sombre sur les bords à
  bout, rien au centre). La tête respire plus ample.
- **Visée qui tremble** après une course (environ 0,7° au plus) ; **souffle retenu** à la lunette : Maj (ou clic du
  stick gauche maintenu) en visée, 4 s au plus, tremblement divisé par 15, puis on relâche (bruit du souffle relâché)
  et la visée tremble 2,5 s.
- **Lampe secouée** : T (ou gauche de la croix ; touche changeable dans les options) : piles faibles → elle ne clignote
  plus pendant 6 s ; vide → faible lumière 3 s ; secousse de l'image et bruit des piles. Le HUD le rappelle quand les
  piles sont faibles. Les piles trouvées en fouillant sont déjà là (étape 21).
- Sons faits ici (`tools/sfx.py souffle`) : souffle fort ×4, souffle calme ×3, souffle relâché ×2, lampe secouée ×2.
- Essai `--only=souffle` (sans image : `sansvue`) : à bout après 8,0 s ; sprint refusé 3,0 s ; plein 4,5 s plus tard ;
  13 souffles forts puis 2 calmes ; tremblement 0 au calme, 0,0120 rad après la course, 0,0008 souffle retenu (4,0 s),
  0,0107 juste après ; lampe à 12 % : 17 images presque éteintes sur 4 s avant, 0 après l'avoir secouée ; vide
  0,12 → 0,40 ; pièce fermée : sas, pharmacie, commissariat, métro oui, rue non.

### 24. Une ville vivante dehors
Il y a déjà les colonnes de fumée, les bidons qui brûlent et le vent (`act2.gd`). Ajouter :
- **Corbeaux** sur les toits et les épaves : ils s'envolent en criant quand le joueur approche ou tire (et ce cri fait
  un petit bruit, étape 20).
- **Papiers et feuilles** qui volent avec le vent, près du joueur seulement.
- **Un hélicoptère** qui passe au loin de temps en temps sans s'arrêter (son et petit modèle). Si l'étape 13 a déjà un
  hélicoptère, réutiliser le même modèle.
- **Sons du monde** au loin : sirènes, coups de feu d'autres survivants, chiens, haut-parleur de l'armée qui répète un
  message d'évacuation.
- ~~**Pluie ou orage**, seulement si le propriétaire le veut~~ : le propriétaire n'en veut pas (18 décembre 2026).
- Essai `--only=ville` et captures.

**Avancement étape 24 — fait (18 décembre)** (`scripts/vivant.gd`, G.vivant) :
- **Corbeaux** : 12 volées, 36 oiseaux, sur le toit de 6 épaves (ambulance, taxi, voiture de police retournée, familiale, citadine, tout-terrain) et sur le faîtage de
  6 maisons près des carrefours (hauteur prise sur le toit lui-même, places à côté des cheminées écartées). Posés, ils
  se tournent, picorent, sautillent, ouvrent les ailes, crient de temps en temps. Le joueur à moins de 9 m, ou un bruit
  fort (coup de feu, brique, alarme) à moins de 45 m : ils s'envolent en criant, en s'éloignant du joueur, montent et
  disparaissent à 80 m. Le cri est un bruit (étape 20, « cri », 16 m) : les morts du coin viennent voir. Ils reviennent
  se poser 25 à 40 s plus tard, seulement si le joueur est à plus de 20 m.
- **Papiers et feuilles mortes** : 8 à 16 selon la qualité, seulement dehors et autour du joueur (moins de 14 m) ; le
  vent de l'ouest-sud-ouest souffle en rafales : ils glissent par terre, se soulèvent, virevoltent, s'arrêtent contre
  les murs et les voitures. Ceux qui sortent du cercle reviennent du côté d'où vient le vent, hors de la vue. Rien
  dedans. Les feuilles : photos de lierre d'ambientCG recolorées en brun d'octobre (`tools/feuilles.py`), à la taille
  des feuilles de platane (15 à 25 cm) ; tout ce qui est fait ici est éclairé par le soleil (calque « dehors »).
  Coût au chargement : 1,2 s (recherche des cheminées sur les toits).
- **Hélicoptère** : le modèle de l'extraction (étape 13), sans phare, passe en ligne droite à 70-95 m de haut et 110 à
  200 m du joueur, en 20 s environ, toutes les 2 à 3 min (pas pendant l'extraction). Son du rotor entendu de loin.
- **Bruits du monde au loin** : coups de feu d'autres survivants (seul, quelques coups, rafale ; 160 à 320 m), chiens
  (90 à 200 m), sirène deux tons des pompiers (260 à 420 m), plus faibles dedans. Sons faits ici
  (`tools/sfx.py vivant`).
- **Haut-parleur de l'armée** : deux poteaux (derrière le barrage, au camp médical) qui répètent toutes les 75 s le
  message d'évacuation (« Avis à la population. Ici l'armée. Le quartier est en quarantaine… », 21 s,
  `tools/vivant.py`), sous-titré phrase par phrase (« HAUT-PARLEUR · ARMÉE ») quand on est à moins de 110 m, dehors.
- **Pluie ou orage : non**, décision du propriétaire du 18 décembre 2026 (« pas de pluie dans la ville, ça sert à
  rien […] ça va rajouter de la texture pour rien »). Le sol reste mouillé avec ses flaques ; les ondes de gouttes du
  vieux shader de la ville restent coupées (`rain` = 0).
- Essai `--only=ville,sansvue --vues=aucune` (lignes `VILLE`) : 12 volées, 36 oiseaux, 0 posé au sol ; approche à
  6,7 m → envol (cri entendu par les morts : 1 bruit) ; monté à 11,7 m en 3 s, partis à 15 s ; pas revenus en 60 s
  tant que le joueur reste là, reposés 8 s après qu'il s'est éloigné, à leur place exacte ; coup de feu à 30 m →
  envol, à 60 m → rien ; papiers et feuilles : 8 actifs, 6,6 m parcourus en 30 s, 0 dans un mur, 0 dans la
  pharmacie ; hélicoptère visible 21 s, au plus près 150 m à 85 m de haut ; coups de feu à 260 m, chiens à 137 m,
  sirène à 392 m ; haut-parleur : 8 phrases sous-titrées près du barrage, rien à 120 m.

## Optimisation graphique (demande du 18 décembre 2026 : ULTRA sur une carte de 4 Go, sans baisser l'image)
- [x] O1. Mesure de départ (bench : rue, labo, sas) : rue 3 336 appels, 4,3 M triangles, 4 012 objets.
- [x] O2. Cacher ce qui est derrière les murs (occlusion : complexe, bâtiments, maisons).
- [x] O3. Objets lointains : fin d'affichage des petits objets (−26 % d'appels dans la rue, image identique).
- [x] O4. Mémoire vidéo et ULTRA : MSAA 4× retiré (FSR 2 suffit), rugosité des murs en 2K (−130 Mo), synchro
  adaptative. Effets préparés à l'export : pas possibles ici (export trop lent sans carte graphique).
  Version 8 (installateur) avec tout ça ; textures de la version 7 gardées.
- [ ] O5. Bugs vus par le propriétaire en jouant (« trop de murs transparents »…) : attendre sa liste.

## Évolutions demandées le 18 décembre 2026 (sans casser ce qui marche)
- [x] E1. Mini-carte seule ; plus de voix automatique ni de rappels à chaque étape (radio.gd) ; « Réécouter la
  radio » retiré de la pause. 18 bornes d'interphone (`scripts/interphones.gd`, `G.inter`), placées toutes seules
  près de chaque lieu d'étape (contre un mur, hors des portes, rien de visible à leur place). On l'utilise : le
  message de l'étape en cours (rejouable à l'infini) et, à droite, le plan de la zone (borne, joueur, objectif),
  affiché tant qu'on reste à côté. Voyant orange clignotant = nouveau message pas encore écouté. À chaque nouvelle
  étape : « NOUVEAU MESSAGE À L'INTERPHONE ». Captures : `--only=interphone`.
- [x] E2. Plus de points rouges des zombies sur la mini-carte. Un zombie en chasse perdu (plus de 65 m à pied, hors du
  champ de marche, ou sans progrès pendant 7,5 s) est replacé hors de vue à 14–40 m de marche (`Director.relocate` :
  point d'apparition caché, sinon case accessible derrière un mur ou dans le dos ; jamais sous les yeux du joueur avant
  20 s). Le dernier zombie de la vague finale arrive donc toujours. `--check` : « zombie perdu … replacé 1 ».
- [x] E3. Murs invisibles : `--murs=image.png` (`scripts/audit_murs.gd`) projette tout ce qui est visible entre
  0,25 et 1,9 m et le compare aux cases bloquées. Corrigé : le bus couché sur le flanc bloquait deux bandes de
  24 cases sur la grande rue (emprise des objets penchés recalculée, `Act2._solid_tilted`) ; les sacs de sable
  dépassaient ; les petits objets isolés (78 : poteaux électriques, bidons, bornes, lampadaires) se heurtent comme un
  cercle de leur taille (`Grid.post`), plus comme toute leur case de 1 m. Il reste, voulu : la rigole des égouts, les
  voies du métro et la trémie de la bouche de métro (on n'y descend pas à pied).
  - [x] Lance-flammes (chalumeau) : vrai jet de flammes, lueur, étincelles de nouveau visibles (commit 1f549ff).
- [x] E4. Temps de chargement (mesuré ici sans carte graphique : 9,2 s → 5,2 s, même jeu) :
  - journal « CHARGEMENT » : temps de chaque étape, temps des fichiers (modèles, matières, PBR) ;
  - vraie barre de progression : une étape par image, poids = durées du chargement précédent
    (user://chargement.json) ; arbre en pause et 3D coupée pendant ce temps ;
  - goulot n° 1 : les documents cherchaient leur meuble dans tous les maillages de la scène, à chaque document
    (2,2 s → 0,1 s, et la ville vivante 0,5 → 0,1 s) : index par cases de 2 m ;
  - préchargement en parallèle (`scripts/precharge.gd`, liste `data/precharge.json` écrite par `--check`) :
    240 modèles, 139 matières, 32 textures lus sur les autres cœurs pendant la construction (coupé en OpenGL) ;
  - carte des forêts gardée dans user://cache (0,3 s) ;
  - restent (calcul pur, à voir) : coque du complexe 0,66 s, matières du complexe 0,28 s, arbres 0,3 s, zombies 0,9 s.

## Passe visuelle « réaliste » des modèles Sketchfab (demande du 19 décembre 2026)
- [x] V1. Audit (`tools/audit_sf.gd` → `tools/audit_sf.json`) : 162 modèles Sketchfab, 98 avec un défaut (carrosseries
  en miroir plastique, couleurs unies de jouet, herbes sans lumière, rugosité 0). Passe automatique au chargement
  (`scripts/pbr.gd`, classe `Pbr`, appelée par `Cat.scene`) : rugosité réaliste, couleurs unies désaturées et
  assombries + crasse et rugosité variée en triplanaire monde, poussière sur les véhicules, herbes éclairées.
  Ombres de contact sous véhicules, meubles et caisses (594, par cases de 48 m). Occlusion ambiante aussi en BASSE.
  Quarantaine (`Cat.QUARANTAINE`) : `rue/velo2`, `magasin/terminal`. `ZB_SANS_PBR=1` coupe tout pour comparer.

## Refonte « FPS survival-horror réaliste » (demande du propriétaire du 19 décembre 2026)

Fin de l'approche arcade (argent, vagues, caisse au hasard). On garde la structure en modules (un script par système,
G.<module>, `--check` qui valide tout) : chaque lot ci-dessous est isolé, passe `--check`, est poussé sur main avec
des captures, et ne casse pas les autres.

### Inventaire : ce qui existe et ce qu'on en fait

| Système actuel | Où | Devient |
|---|---|---|
| Ƶ gagnés en touchant / tuant (`G.POINTS`, `shop.add_pts`, popups « +60 Ƶ ») | shop.gd, hud.gd, fouille.gd | **retiré** : on ne gagne rien en tuant. Le butin vient de la fouille |
| Portes payantes d1, d2, p1–p4 (750 à 1 250 Ƶ), l1 « 2 000 Ƶ » | data/game.json DOORS, shop.gd | **accès réalistes** : badge sur un corps, pied-de-biche, pince coupante, code lu dans un document (digicode). L'API `open_door` / `zone_open` reste (carte, apparitions, souterrain s'en servent) |
| Postes d'achat d'armes au mur (STATIONS) | shop.gd build_stations | **retirés** : armes trouvées (râtelier de l'armurerie de police, caches militaires, soldats morts) |
| Caisse mystère (950 Ƶ, BOX_POOL, `G.box`, `box_roll`) | mystery.gd, radio.gd | **retirée** : caches militaires (caisses verrouillées au camp, au barrage, dans le métro) et armurerie du commissariat |
| Sérums payants (vie +75, vitesse, rechargement, cadence) | quest.gd SERUMS, player.perks | **retirés** (pas réalistes) ; les distributeurs deviennent des armoires à pharmacie fouillables |
| Armes de science-fiction : Fulgurant, Souffleur, minigun porté à la main, canon à impulsion, pistolet à acide, lance-scie | armes.json, mystery.gd, bricole.gd | **retirées**. On garde à l'établi ce qui se bricole vraiment : cloueur (riveteuse), arbalète, chalumeau, masse électrique, **bâton électrique** (usure + batterie) |
| Monnaie | P.points | **troc** : munitions, médicaments, piles, nourriture ont une valeur d'échange auprès des survivants (Delacroix) et au camp |
| Directeur à vagues (menace qui monte avec le temps et les morts, cris de vague, `maxActive`, respawn) | director.gd, game.json MODES/THREAT | **population fixe** placée à la construction par quartier + **horde errante** en ville. Plus de réapparition à l'infini, plus de « MENACE CRITIQUE » à l'écran |
| Dernière vague du combat final (FINAL_N) | campagne.gd | **retirée** ; la fin dépend des choix (voir H12) |
| Vie qui remonte seule (`regen`) | player.gd, MODES | **retirée** : blessures localisées, soins par objets |
| Chargeurs : `mag` + réserve commune `res` | weapons.gd, player.guns | **chargeurs réels** : liste de chargeurs, recharger jette le chargeur entamé (les balles restantes sont perdues, sauf rechargement « tactique » maintenu qui le garde) |
| Sauvegarde auto à chaque étape de la radio, et depuis la pause | radio.gd, hud.gd, sauvegarde.gd | **refuges seulement** : lit (maison Valcourt, gymnase, camp) et radio du camp. Format v2 |
| Interphones (E1) | interphones.gd | gardés : c'est la voix de Roussel, qui devient ambiguë |
| Rampant (spécial), boiterie à force de tirs dans les jambes | speciaux.gd, zombie.gd, poupee.gd | **démembrement fonctionnel** : jambes perdues → il rampe (la poupée du rampant), bras perdus → il ne saisit plus |
| Horde derrière le grillage (MultiMesh) | horde.gd | gardée (décor) ; **nouvelle horde errante** de vrais zombies dans les rues |
| La docteure Valcourt (voix féminine des dictaphones) | documents.json, radio.json, tools/radio.py, HISTOIRE.md, campagne.gd | **Dr Henri Valcourt** : textes réécrits au masculin, dictaphones redits avec une voix d'homme (Piper fr_FR-mls, CC BY 4.0 ; voix distinctes pour Valcourt, Delacroix et les pillards) |
| Le pharmacien zombie qui porte la clé | quetes.gd | **Marc Delacroix vivant**, barricadé dans la pharmacie : troc, choix |

### Risques de régression et parades

- **Collisions et navigation** : les portes passent toujours par `Grid.open_door_cells` / `close_door_cells` ;
  les barricades ajoutent des cases solides → `Grid.invalidate_nav()` à chaque pose / casse (coût : le champ de flux
  est recalculé, on le limite à une pose toutes les 2 s). Le CHECK « chemin principal à pied » doit rester trouvé
  (les portes ouvertes par l'essai le restent), le CHECK « zombie perdu » aussi.
- **Zones** : `G.shop.zone_open()` est lu par director.gd (apparitions), hud.gd (carte), radio.gd, souterrain.gd. Le
  module garde ce nom (`G.shop` = accès) tant que tous ne sont pas migrés, pour ne rien casser d'un coup.
- **Sauvegarde** : VERSION 2 ; une sauvegarde v1 n'est plus proposée (« Continuer » grisé avec la raison) au lieu de
  la charger de travers. Chaque lot ajoute ses champs (inventaire, blessures, chargeurs, PNJ, choix) dans write et
  load_game, et le CHECK `SAUVE écrite / relue` compare avant / après.
- **Chargement / streaming** : les nouveaux modèles (PNJ, caches, barricades) passent par Cat et `data/precharge.json`
  (recalculé par `--check`) ; les poids de la barre de chargement se recalculent seuls (user://chargement.json).
- **Essais existants** : `--only=box`, les captures de stations, `film.gd` (bande-annonce : `P.points = 4250`), le
  mode démo `G.t_on("pts")` et les CHECK qui citent les Ƶ sont adaptés dans le lot qui retire la chose.
- **Voix** : retirer les coûts des messages de Roussel oblige à refaire ces fichiers (tools/radio.py, Piper déjà
  installé, voix upmc) ; sinon la voix dirait « 750 Ƶ » alors que le sous-titre ne le dit plus.
- **Équilibre** : moins de zombies mais plus dangereux. Chaque lot de survie est joué en essai automatique
  (`--only=…`) avant d'être poussé.

### Les lots (dans l'ordre)

- [x] **H1. Accès sans argent** (fait le 19 décembre 2026 : acces.gd ; badge sur le technicien du sas → galeries,
  code tiré au hasard sur un pense-bête d'un casier des galeries (d21) → digicode du labo 1, pied-de-biche dans une caisse
  des galeries → couloirs A à D (2,6 s, bruit de 24 m), badge du chef technicien dans la salle forte → secteur technique,
  pince coupante dans la salle des machines (servira aux caches, H3) ; postes d'achat et sérums retirés ; 9 messages de
  Roussel redits sans prix ; CHECK accès) : badges (corps de techniciens, fouillés), pied-de-biche (porte en bois / grille de
  ventilation, bruyant), pince coupante (chaînes, grillage), digicodes (code dans un document ramassé). Portes du
  complexe et l1 migrées, postes d'achat retirés, sérums → armoires fouillables, messages de Roussel sans prix.
- (ordre réel : H3 avant H2, la caisse se payait en Ƶ)
- [x] **H2. Plus de Ƶ : le troc** (fait le 19 décembre 2026 : troc.gd + data/troc.json ; on ne gagne plus rien en
  tuant ; la fouille donne des conserves, cigarettes, alcool, café, antibiotiques, troqués avec le survivant du gymnase à
  travers la porte contre munitions, piles, trousses ; écran « TROC » ; Ƶ retirés du HUD, des triches, de la sauvegarde
  et du score ; CHECK troc).
  Ancien texte du lot : : P.points retiré (HUD, popups, fouille, score) ; valeurs de troc dans data/troc.json ;
  échange auprès du survivant du gymnase et au camp (menu : je donne / je reçois).
- [x] **H3. Plus de caisse mystère** (fait le 19 décembre 2026 : caches.gd ; 7 armes posées à côté de soldats et
  d'un policier morts, 5 caisses dont 4 cadenassées (pince), la cache de la salle forte à la place de la caisse ; prendre
  une arme les mains pleines pose celle qu'on tient ; Fulgurant, Souffleur et minigun retirés, mystery.gd supprimé ;
  CHECK caches) : mystery.gd retiré, caches militaires verrouillées (pince ou code), râtelier de
  l'armurerie de police, armes sur les soldats morts ; armes de science-fiction retirées.
- [x] **H4. Inventaire limité** (fait le 19 décembre 2026 : sac.gd ; sac de 6 × 4 cases, chaque objet a sa taille,
  « SAC PLEIN » quand rien ne rentre (fini les maximums de 3 trousses / 3 objets à lancer) ; Tab ou Select ouvre le sac,
  on y jette (l'objet est posé par terre, on peut le reprendre) ; badges et outils à la ceinture ; 2 armes longues + 1 arme
  de poing (touches 1, 2, 3) ; munitions par calibre reportées à H5 avec les chargeurs ; CHECK sac).
  Ancien texte du lot : : grille (sac 6 × 4), 2 armes longues + 1 arme de poing + corps à corps ; munitions par
  calibre ; écran d'inventaire (Tab) ; jeter / ramasser.
- [x] **H5. Chargeurs réels et usure** (fait le 19 décembre 2026 : weapons.gd ; cartouches par calibre dans le sac
  (boîtes d'une case : 9 mm, 5,56, 5,45, 7,62, calibre 12, .50 AE…), chaque arme a ses chargeurs de rechange ;
  recharger met le plus plein, le chargeur entamé tombe par terre (on peut revenir le ramasser), le vide reste dans la
  poche ; R tenu : garnir les chargeurs une cartouche à la fois ; fusil à pompe chargé cartouche par cartouche ; chaque
  tir use l'arme, une arme usée s'enraye plus souvent (R : désenrayer, la cartouche coincée est perdue) ; kit
  d'entretien (fouille, troc) depuis l'écran du sac ; armes trouvées sur les morts déjà usées et à moitié chargées ;
  bâton : plus de recharge seule, accumulateur qui s'use (moins de charges, ratés), recharge sur la batterie de
  l'établi ; anciennes sauvegardes converties ; CHECK armes).
  Ancien texte du lot : chargeurs comptés, rechargement qui perd le chargeur entamé, enrayement (plus
  fréquent quand l'arme est usée), entretien ; bâton électrique : charge, dégradation, recharge sur batterie.
- [x] **H5 bis. Écran du sac dans le style de l'image du propriétaire** (demande du 19 décembre 2026, fait :
  sac_ecran.gd, shaders ui_flou et ui_grunge) : jeu flouté derrière, cadres sombres au bord usé, onglets Inventaire ·
  Carte · Quêtes · Paramètres et croix rouge ; grille 6 × 4 aux cases arrondies, objets dessinés (icônes faites en
  code) qu'on déplace à la souris ; panneau de détail (sac dessiné et « Sélectionnez un objet… » quand rien n'est
  choisi), poids porté, équipement (2 armes longues + 1 de poing, état) et ceinture ; barre des touches E utiliser,
  R jeter, F équiper, souris déplacer ; vie, lampe et souffle en haut à gauche ; manette : croix, A, X, Y, LB / RB.
- [x] **H6. Blessures localisées** (fait le 19 décembre 2026 : blessures.gd ; un coup de griffe ouvre parfois une
  plaie (jusqu'à 3, la vie coule tant qu'elle n'est pas bandée), une chute ou un coup touche la jambe (on boite, pas de
  course ; l'attelle permet de marcher, 4 min pour s'en remettre), une morsure infecte (12 min jusqu'à la mort ; la dose
  d'inhibiteur la fait redescendre et la retient 3 min) ; bandages, attelles et doses dans le sac (fouille des boîtes à
  pharmacie, troc) ; H : bandage s'il y a une plaie, sinon trousse ; la trousse arrête les saignements ; plus de vie qui
  remonte seule ; une ligne discrète au-dessus de la vie, la silhouette blessée dans l'écran du sac ; CHECK blessures).
  Ancien texte du lot : saignement (bandage), jambe touchée (boiterie → attelle), morsure (infection qui
  monte → doses d'antiviral) ; plus de vie qui remonte seule ; HUD discret (silhouette dans l'inventaire).
- [x] **H7. Sauvegarde en refuge** : lit et radio du camp, format v2, plus d'écriture auto ni depuis la pause.
  Fait : `scripts/refuges.gd` (G.refuges) pose 4 refuges — lit de camp de la salle forte, lit de la maison Valcourt
  (s'il y a la place), lit d'hôpital, radio sur caisse au camp. On n'y dort pas avec un zombie à moins de 14 m.
  Dormir = noir 1,6 s, souffle rendu, sauvegarde v2 avec « refuge » (les v1 se lisent encore). L'interphone
  n'écrit plus rien ; la pause affiche « Sauvegarde : aux refuges » (bouton grisé) ; l'écran de mort propose
  « Dernier refuge ». Vérifié par CHECK refuges. Capture : ref_forte (ref_camp dépasse la mémoire du rendu logiciel).
- [~] **H8. Population fixe** : fin des vagues et de la menace affichée ; zombies placés par quartier, moins nombreux,
  plus coriaces. Fait dans la version Unreal (lot U4).
- [ ] **H9. IA zombie** : attirés par la lampe, repas sur les corps (on peut les contourner), pistage sonore de loin,
  faux morts au sol.
- [ ] **H10. Démembrement fonctionnel** : jambes → rampe, bras → ne saisit plus.
- [ ] **H11. Horde errante** : un groupe de vrais zombies qui parcourt les rues, attiré par le bruit, qu'on contourne.
- [ ] **H12. Barricades** : fermer une porte et la bloquer avec un meuble ; les coups la cassent peu à peu.
- [ ] **H13. Histoire** : Julien Mercier, qui cherche sa sœur Élise (laborantine de Valcourt) ; Roussel ambigu ;
  Dr Henri Valcourt (dictaphones redits) ; HISTOIRE.md réécrite.
- [ ] **H14. PNJ et choix** : Marc Delacroix (pharmacien, troc), Camille Moreau (blessée : la soigner, l'emmener ou
  non), les pillards de Benoît « le Borgne » Vance (réagissent au bruit et à la vue, tirent, parlent).
- [ ] **H15. Fins multiples** : extraction seul, avec un survivant, sacrifice, révélation de la vérité.
- [ ] **H16. Son et mise en scène** : sons étouffés derrière les murs, souffle lié au stress, musique seulement en
  danger critique, coupure de courant à l'hôpital, zombie contre une vitre, scènes courtes dans le moteur (début,
  arrivée au camp, fin), voix distinctes.
- [ ] **H17. Chargement au lancement, encore trop long** (demande du propriétaire du 19 décembre 2026, à faire à la
  fin, quand tout le reste est optimisé) : la barre reste longtemps à 4 % sur « Le complexe » (level.build :
  build_shell, make_materials, et la compilation des shaders sur la vraie carte graphique, que llvmpipe ne montre
  pas). Mesurer avec ZB_CAPTURE_CHARGEMENT sur une vraie partie Windows, découper l'étape (la barre doit avancer),
  mettre en cache ce qui peut l'être (coque du complexe, matériaux, cache de shaders), charger en fond le reste.

## Migration vers Unreal Engine 5 (demande du propriétaire du 19 décembre 2026) — branche `ue5`

Demande : quitter Godot pour Unreal Engine 5 (C++ surtout, Blueprints si besoin), en gardant tout le scénario, le
gameplay, les mécaniques, les coordonnées de la carte et la progression ; préparer l'arrivée de modèles
photoréalistes, de textures PBR, de Nanite, de Lumen, d'animations squelettiques et d'effets Niagara. La direction
artistique et les modèles sont faits par le propriétaire avec ChatGPT, intégrés au fur et à mesure.
Branche à part : **`ue5`** ; `main` garde la version Godot. Plan complet : `unreal/MIGRATION.md` ;
modèles : `unreal/ASSETS-UE5.md` et `unreal/ASSETS-LISTE.csv`.

Méthode : Claude écrit le C++ et les scripts Python sans pouvoir lancer Unreal ; le propriétaire compile et joue
sur son PC, renvoie erreurs, journal (`Saved/Logs/ZMBLAND.log`) et captures. Un lot n'est coché qu'après un essai
réussi chez lui ([~] = écrit et poussé, en attente d'essai).

- [~] **U0. Socle** : projet `unreal/ZMBLAND` (module C++, Lumen, Nanite, ombres virtuelles, Enhanced Input créé dans
  le code), `ZCoord` (coordonnées Godot → Unreal), données JSON reprises telles quelles (`UZDataSubsystem`), registre
  des modèles par identifiant avec repli (`UZAssetsSubsystem`, `assets_ue.json`, 307 identifiants), mode de jeu qui
  pose le joueur au départ du sas (game.json START), joueur (marche 4,2 m/s, sprint 6,4 m/s, endurance 8 s / 7 s,
  saut, lampe à piles 6 min qui clignote sous 25 %), script `zmb_setup_projet.py` (dossiers, carte `L_LaBreche`,
  éclairage dynamique, maquette grise du complexe aux vraies coordonnées). **À essayer** : on apparaît dans le sas,
  face à la porte des galeries.
- [~] **U1. La carte** : `godot/tools/export_ue5.gd` (`--export-ue5=dossier`) exporte la carte telle que le jeu la
  construit : 98 morceaux de décor en glTF (fusionnés par groupe et par case de 64 m, sommets en coordonnées du monde,
  UV « cuites » pour les plaquages monde/objet et les coques), 169 modèles du catalogue (une maille, textures JPEG),
  1 134 poses, 150 groupes d'instances (kit, herbes, papiers : 6 700 instances), 145 lumières, un triangle de
  calibrage, `layout_ue.json` → `unreal/Import/Carte` ; `unreal/Outils/preparer_textures.py` → 186 textures (2048 px).
  `Content/Python/zmb_import_carte.py` : mesure les axes de l'import glTF sur le triangle, crée `M_ZMB_Surface` et
  une instance par matière (materiaux.json + anonymes), importe, active Nanite et la collision fine, pose tout (objets
  de jeu à part dans `Carte/Dynamique`), lumières, remplit `assets_ue.json` avec les modèles provisoires. Classe C++
  `AZInstances` (instances). Calcul de pose vérifié hors Unreal pour les 48 conventions d'axes possibles.
  **À essayer** chez le propriétaire. NavMesh : au lot U4 (navmesh dynamique, C++).
- [~] **U2. Le joueur complet** : santé, endurance (règles de player.gd), souffle retenu à la lunette, souffles qu'on
  entend, lampe qu'on secoue (T), pas qui s'entendent (bruit pour les zombies), cœur sous 50, chute de la vue à la
  mort ; la caméra ne tremble pas (demande du 18 décembre 2026), l'arme suit le pas. Sons : `UZAudioSubsystem`
  (groupes de versions comme sfx.gd, rechargements placés dans le geste, atténuation 4 → 60 m, étouffés derrière
  les murs) ; les 262 sons sont prêts dans `unreal/Import/Sons` (`Outils/preparer_sons.py`), import :
  `zmb_import_sons.py`. HUD provisoire (`AZHUD`). Écrit, à essayer sur le PC (README, étapes 9 à 12).
- [~] **U3. Les armes** : `UZWeaponComponent`, port de weapons.gd (H5) : calibres, chargeurs (le plus plein d'abord,
  entamé qui tombe, vide gardé), garnir en maintenant R, fusil à pompe cartouche par cartouche, usure et
  enrayement, tir à balles qui traversent (canal de collision « Balle »), tête, portée, recul qui revient seul,
  2 armes longues + 1 de poing. Écrit, à essayer sur le PC. Reste pour plus tard : le chargeur lâché en objet
  à ramasser (U7), les armes et bras animés (assets ChatGPT), impacts et douilles en Niagara (U11).
- [~] **U4. Les zombies** : `AZZombie` (port de zombie.gd) : erre autour de sa place, face à un mur ou endormi
  debout ; vue (cône ±60°, 13 m, ×1,7 lampe allumée, murs), ouïe (tirs, pas, cris, plus court derrière un mur),
  va voir, chasse par le navmesh (dynamique), frappe au milieu du geste, bronche, titube, boite, tête ; ragdoll
  (ou chute) et corps 25 s. **Population fixe (H8)** : `godot/tools/population_ue5.gd` → `population.json`
  (89 zombies par quartier, 180 PV de base, aucun près du départ et des refuges), `UZPopulationSubsystem`
  (posés une fois, morts retenus pour la sauvegarde). Volume de navigation : `UZEditorOutils` + `zmb_navigation.py`.
  Écrit, à essayer sur le PC (README, étapes 13 à 15). Reste : zombies spéciaux (hurleur, gonflé, rampant) avec U11,
  animations complètes (`ABP_`) quand les modèles arrivent.
- [~] **U5. Le sac** : `UZInventoryComponent` (port de sac.gd : grille 6 × 4, rangement stable, places retenues,
  boîtes de cartouches par calibre, poids, `sac.json`) et `UZSacWidget` (port de sac_ecran.gd, d'après l'image de
  référence : jeu flouté, onglets, grille, détail, équipement 2 + 1, ceinture, touches E / R / F, glisser-déposer,
  clavier ZQSD et manette ; jeu en pause). Tab / I l'ouvrent. Trousse : soigne 55 % en 1,4 s. Écrit, à essayer sur
  le PC (README, étapes 16 et 17). Reste : onglets Carte (U10) et Quêtes (U8), bandage / attelle / dose (U6),
  armes posées à reprendre (U7), objets à lancer (U11), icônes dessinées (assets ChatGPT, `icones/<id>`).
- [~] **U6. Les blessures** (H6) : `UZWoundsComponent` (port de blessures.gd) : plaies qui saignent (0,55 PV/s chacune,
  jusqu'à 3), jambe touchée (coup ou chute de plus de 11 m/s : ×0,62, pas de course ; attelle ×0,86 pendant 4 min),
  morsure (infection 12 min jusqu'à la mort, dose −35 % et 3 min de répit, fièvre qui essouffle). Bandage, attelle,
  dose depuis le sac ; H / croix bas soigne le plus urgent ; la trousse arrête les saignements ; ligne d'état au HUD,
  silhouette dans le sac ; console `zmb.dieu 1`. Écrit, à essayer sur le PC (README, étape 19). Reste : gouttes de
  sang en Niagara (U11), soins trouvés à la fouille (U7, `RollMed` prêt), sauvegarde (U9).
- [ ] **U7. Portes à clé et à code, caches, troc, fouille, documents, scènes figées** (H1–H3).
- [ ] **U8. Progression** : étapes de radio.json, interphones, quêtes, campagne.
- [ ] **U9. Refuges et sauvegarde** (H7) en `USaveGame`.
- [ ] **U10. HUD, titre, pause, mort, carte**.
- [ ] **U11. Bruit, peur, ville vivante, horde, rayons, effets Niagara**.
- [ ] **U12. Établi et armes bricolées** (sans impulsion, acide ni lance-scie).
- [ ] **U13. Colosse, extraction, fins**.
- Puis **H9 à H17** en C++ (IA, démembrement, horde errante, barricades, histoire, PNJ, fins multiples, son et mise
  en scène, temps de chargement).
- [ ] **H18. Animaux infectés** (demande du 19 décembre 2026, fiche `GraphicsV3/ANIMAUX_INFECTES.md`) : rares (un à
  la fois, environ un pour vingt infectés, des secteurs sans aucun), deux fois plus résistants qu'un zombie humain.
  D'abord un chien de garde infecté dans le périmètre militaire : griffes sur le béton et empreintes avant de le
  voir, plaques osseuses qui protègent l'épaule (le flanc reste vulnérable), il se tasse et gronde avant de bondir,
  esquive de côté possible, courte récupération après un bond raté. Plus tard : sanglier cuirassé (voies
  extérieures), cerf muté (lisières). Jamais près d'un refuge, du joueur ou juste après un gros combat. Il faut des
  modèles et animations de quadrupèdes (pas dans le pack graphique V3) ; mesurer rencontres, munitions, fuite.
