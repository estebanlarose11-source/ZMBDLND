# Reprendre le travail (pour Claude, dans une nouvelle conversation)

**D'abord lire `A-FAIRE.md`** : la campagne survival-horror, le craft, la sauvegarde et le reste demandés le 15 décembre 2026
(ce qui est fait, ce qui reste, dans l'ordre).

Projet : **ZMBLAND · La Brèche**, FPS solo zombies sans manches, avec un but (atteindre le fond du complexe,
prendre l'objectif, tenir jusqu'à l'extraction). Lire `README.md` (architecture), puis ce fichier.

## Installer et fabriquer
    npm i                              # three@0.160 + esbuild
    python3 tools/build.py             # → dist/zmbland.html (un fichier, PC) + dist/web/ (page + fichiers, téléphone)
    node tools/play.js /tmp/x start wait:5000 shot:a      # essai PC (Playwright)
    node tools/phone.js /tmp/x                            # essai téléphone simulé
Textures Poly Haven : `python3 art/fetch.py` (dans art/src/, non versionné) si `assets/tex` manque.

## Évolutions E1–E4 (18–19 décembre 2026)
- E1 `scripts/interphones.gd` (`G.inter`) : bornes placées seules près des lieux d'étape ; `--only=interphone`.
- E2 `Director.relocate` : zombie perdu replacé hors de vue ; `--check` « zombie perdu ».
- E3 `--murs=image.png` (`scripts/audit_murs.gd`, à lancer avec le rendu pour voir les MultiMesh) ; `Grid.post` (cercles).
- E4 journal « CHARGEMENT » ; `data/precharge.json` à refaire par `--check` quand la construction change ;
  `ZB_SANS_PRECHARGE=1`, `ZB_SANS_CACHE=1` pour comparer ; `ZB_CAPTURE_CHARGEMENT=fichier.png` : capture de l'écran.

## Passe visuelle Sketchfab V1 (19 décembre 2026)
- `tools/audit_sf.gd` (`godot --headless --path . --script tools/audit_sf.gd`) écrit `tools/audit_sf.json` : par modèle
  Sketchfab et par matériau, textures présentes, rugosité, métal, sans lumière, couleur unie, saturation.
- `scripts/pbr.gd` (`Pbr.prepare(id, scène)`, appelé une fois par `Cat.scene`) corrige les matériaux à la volée (le
  fichier importé ne change pas) ; `Pbr.contact_shadows(main)` pose les ombres de contact (MultiMesh par case de 48 m,
  nœud `OmbresContact`). Exclus : armes, zombies, horde. `ZB_SANS_PBR=1` coupe tout (captures avant/après).
- `Cat.QUARANTAINE` : ids écartés (le jeu prend son repli) ; `--check` les affiche à part.

## Optimisation graphique (18 décembre 2026, carte de 4 Go type GTX 1650 Super)

Demande du propriétaire : le jeu ne tient pas en ULTRA sur sa GTX 1650 Super (4 Go). Optimiser **sans baisser les
graphismes**. Fait (essais : avant/après identiques à l'œil, `ZB_SANS_OPTIM=1` coupe tout pour comparer) :
- **Occlusion** (`scripts/occlusion.gd`, classe `Occ`, réglage `rendering/occlusion_culling/use_occlusion_culling`) :
  pavés invisibles dans les murs pleins du complexe (`level.gd _occluders`, 303 pavés), des bâtiments de la ville
  (`batiments.gd _wall`, 123) et dans chaque maison (`maisons.gd`). Ce qui est derrière n'est plus dessiné.
- **Petits objets lointains** (`Occ.cull_small`, appelé dans `main.gd` au démarrage) : tout objet de moins de 3 m sans
  distance d'affichage reçoit une fin à 180 × sa taille (25 à 250 m, avec fondu) ; rien d'émissif ni de shader spécial.
  4 332 objets. Mesure dans la rue (compat, qualité 0, 1024×576) : appels de dessin 3 336 → 2 484 (−26 %), objets
  4 012 → 3 142 (−22 %), 1 377 → 1 101 ms/image sous llvmpipe.
- **ULTRA** : plus de MSAA 4× par-dessus FSR 2 à pleine résolution (FSR 2 lisse déjà les bords ; ~250 Mo de mémoire
  vidéo et une bonne part du temps d'image en moins). Synchro verticale adaptative à toutes les qualités.
- **Mémoire vidéo** (outil `--texmem`, en ULTRA : ~2 Go de textures, dont ~700 Mo de murs et sols 4K) : les cartes de
  rugosité/occlusion/métal des murs restent en 2K même en ULTRA (−158 Mo au total, invisible). Couleur et relief
  restent en 4K. Les `tex4k/*_arm.jpg` ne servent plus mais restent dans `ZMBLAND_textures.pck` : la version 8 garde
  le fichier de textures de la version 7 tel quel (`TEXTURES=garder sh tools/windows.sh`), si bien qu'une
  réinstallation par-dessus ne retélécharge pas 1,8 Go (l'installateur voit que la taille est bonne).
- **Effets préparés** (`shader_baker/enabled`) : essayé, l'export s'arrête ici (Vulkan logiciel trop lent) ; laissé à
  `false`. Les premières secondes de chaque nouvel effet peuvent saccader une fois.
- Outils : `--tris` / `--tris-at=x,z,cap` (triangles par modèle, en vue), `--bench-hide=jeton,…` (« soleil » coupe
  l'ombre du soleil), `--texmem` ; la ligne `BENCH` donne aussi objets et mémoire vidéo.
- **Installateur corrigé (18 décembre 2026, soir)** : chez le propriétaire, le téléchargement des textures échouait
  (3 essais, fichier effacé « trop gros »). Maintenant : rien n'est téléchargé si le fichier est déjà là et complet ;
  adresse directe `media.githubusercontent.com` (plus de redirection) ; curl 64 bits (`Sysnative`) 2 essais, puis
  BITS (`Start-BitsTransfer`), puis PowerShell (`WebClient`) ; chaque essai écrit son code et la taille reçue dans le
  détail de l'installation, et le message d'échec les affiche.
- **Bug des installateurs 8 et 9 (corrigé le 19 décembre 2026)** : avec `TEXTURES=garder`, `ZMBLAND_textures.pck` est
  un lien ; `stat -c %s` donnait la taille du lien (54 octets), si bien que l'installateur effaçait les textures bien
  téléchargées (« reçu 1862466228 octets sur 54 »). `tools/windows.sh` prend maintenant `stat -L` et s'arrête si la
  taille est sous 100 Mo. Ne jamais republier un installateur sans voir la ligne `TEXSIZE 1862466228`.
- **Caméra sans tremblements (version 9)** : à la demande du propriétaire (« ça fait que de trembler, ça fait bugger
  les textures »), `player.gd update_camera` ne fait plus bouger la vue : ni secousses (`shake` reste calculé mais
  n'agit plus), ni balancement de la marche, ni respiration, ni visée qui tremble après une course. Restent le recul
  des armes et la chute à la mort. L'arme en main suit toujours le pas. Avec FSR 2 / TAA, ces petits mouvements
  permanents brouillaient les textures.
- Ce qui coûte encore le plus en ULTRA (pas touché, ce serait baisser l'image) : ombres du soleil (4 tranches, 160 m),
  14 néons à ombres (6 faces chacun), SDFGI + SSIL + SSR, brouillard volumétrique 128.

## La liste « En attente de Sketchfab » : branchée (18 décembre 2026)

Le propriétaire a donné le 18 décembre 2026 sa liste complète « En attente de Sketchfab » (règles : CC BY ou CC0, aucun
texte anglais ni marque, pas de « low poly », rien d'un autre jeu, chaque modèle CC BY dans `CREDITS.md`). Tous les
modèles trouvés sont téléchargés, allégés et versionnés (`godot/assets/…`, crédités dans `CREDITS.md`, section « La
liste « En attente de Sketchfab » », et dans `tools/catalogue.py` → `data/assets.json`) : **la suite n'a pas besoin de
Sketchfab**. Outils : `godot/tools/sketchfab/liste.mjs` (table `LISTE` : id → uid Sketchfab + découpe, vraie taille,
triangles, textes effacés `efface`… ; `--info` = mesures et planche des textures) et `emprunt.mjs` (copie un geste
d'un pack d'animations sur une autre arme, os associés par leur nom).

**Tout est branché**, toujours avec repli sur l'objet fait en code si le modèle manque (`Cat.has(id)`) :
- craft : les pièces de l'établi (`craft.gd`, `part_model`) ;
- armes : course du pistolet XD, du fusil de précision et de la Saiga, sortie du fusil de précision (`armes.mjs` table
  `BORROW` → `weapons.gd`) ;
- rue : abribus, poubelles à roulettes, boîte aux lettres (`mobilier.gd`), sacs de sable (`batiments.gd` `_sandbags`),
  poteau des haut-parleurs de l'armée (`vivant.gd` `_hp_make`) ; jardins (`jardins.gd`) ; le corbeau animé (`vivant.gd`) ;
- hôpital (`batiments.gd`) : `_bed` → `hopital/lit` (tourné de PI/2, 1,1 m de large, matelas à 0,77 m), `_stretcher` →
  `brancard`, `_iv` → `perfusion` ; devant les urgences : `housses` (rangée de 5) et `brancard_armee` (vue `hop_tri`) ;
- supermarché : `_super_rack` (modules `magasin/gondole` × 0,712, produits sur 4 étagères des deux côtés),
  `_chillers` (`vitrine_frais`), `_drink_fridges` (`frigo`, aussi dans la boutique de la station), caisses
  (`caisse` + `terminal`), `etal`, `gondole_basse`, 2 `congelateur`, 22 `conserves` par terre ;
- école : `ecole/tableau` dans `_classroom` (texte à la craie devant), `ecole/cartable` accrochés dans le couloir et
  par terre (remplace l'ancien MultiMesh « Sacs ») ;
- fouille (`fouille.gd`) : `_casier` → `bureau/vestiaire` (casier « 02 » seul, sa porte remise sur une charnière,
  ouverte à -1,85 rad), `_trousse` → `trousse_murale`, `_classeur` → `armoire_tiroirs` / `armoire_ouverte` (nouvel
  axe d'ouverture `"swap"` : on échange les deux modèles, `sp.open_alt`) ;
- commissariat : `bureau/classeur` (vue `police_classeur`) ; gymnase : `bureau/casiers`, `camp/lit_camp` ;
  sas du camp (`recit.gd` `_camp_sas`) : `camp/lit_camp` ;
- butin : piles (`loot.gd`, `butin/piles` × 1,6 + liseré bleu), trousse (`butin/trousse` + croix verte), fusible
  (`quest.gd` `item_model`), clé de la réserve (`quetes.gd`, `butin/cles`, l'étiquette rouge RÉSERVE est gardée),
  badge couché dans le hall des urgences ;
- caisse mystère (`mystery.gd` `_build_real`) : `butin/caisse_mystere` × 1,7/1,2 ; `_split()` coupe ses triangles à la
  jointure (0,245 dans le modèle) en corps et couvercle, le couvercle est mis sur une charnière ; `_fill_holder()` est
  commun aux deux chemins (vues `forte_caisse` et `forte_caisse_ouverte` du tour `forte`) ;
- récit : `recit/dictaphone` (`documents.gd`), `pile_papiers` + `papier1…3` froissés (bureau évacué, camp) ;
- métro (`souterrain.gd`) : `souterrain/banc`, `portillon` en haut de l'escalier (cases de la grille bloquées dans
  `stamp()`).

**Corrections faites aux modèles** : autocollant anglais « SALES » effacé dans les textures `_0` d'`etal`,
`congelateur`, `frigo`, `gondole` et `gondole_basse` ; matières d'`etal`, `congelateur` et `frigo` passées de BLEND à
MASK (seuil 0,5, sinon des trous de pixels) ; les gondoles restent en BLEND (étagères en verre).

**Mémoire** : les textures des petits objets (moins de 40 cm : clés, fusible, piles, trousse, conserves, papiers, liasse)
sont réduites à 512 px (`tex: 512` dans `liste.mjs` ; pour un fichier déjà là : réduire les images dans le GLB **et** les
`_N.webp` extraits à côté, puis réimporter). Dans la ville, les objets sous un nœud « Dedans » de `batiments.gd` ont une
distance d'affichage (30 m sous 0,8 m, 50 m sous 2,5 m) : sinon toute la carte dessinait l'intérieur de l'hôpital, du
supermarché et de l'école. `godot --headless --path . -- --tris` liste les modèles qui pèsent le plus en triangles
(instances × triangles, distance d'affichage `vr`, 0 = toujours dessiné). À voir si un jour il faut alléger : les
lampadaires (30 000 triangles chacun, × 23), les vélos, les nains de jardin, les chaises d'école, toujours dessinés.
La capture `--only=ville` complète ne passe plus dans cette machine (rendu logiciel, limite 14,3 Go, 13,5 Go au départ) :
les tests texte VILLE passent tous, et les vues `ville`, `ville_convoi`, `ville_carrefour` sont prises avant l'arrêt.

**Pas branchés, exprès** : `souterrain/distributeur` et `souterrain/ventilation` (couleurs plates sans texture, déjà
refusés en 14 bis e : rendu faux) ; `recit/porte` (porte de 1,02 m avec cadre : toutes les ouvertures des bâtiments font
2 à 3 m et la porte de Valcourt est la porte défoncée couchée, il n'y a pas de place vraie pour elle).

**Pas trouvés** (le propriétaire s'en occupe) : Souffleur avec bras, animations des 8 armes bricolées, nouveaux zombies
et leurs gestes (hurleur, gonflé, rampant, géant du Colosse, horde), corps posés de soldats et de médecins ; pièces de
craft cristal, buse et détente ; un pack d'animations compatible avec le M4A1.

**Nouvelles vues et filtres du tour** : `hopital_sanshorde_vues:hop_tri`, `batiments_vues:police_classeur`,
`fouille_meubles` (casier, trousse, classeur, avant et après), `documents_docscenes_seulcamp`, `forte` (avec
`forte_caisse` et `forte_caisse_ouverte`). Les tours hôpital et lieux coupent la radio (`G.radio.skip()`) avant chaque
vue. Captures lourdes (hôpital, supermarché) : une vue par lancement, `LP_NUM_THREADS=2`.

**Vérifier** : `godot --headless --import && python3 tools/imports.py && godot --headless --import`,
`python3 tools/catalogue.py`, `godot --headless --path . -- --check` (0 SCRIPT ERROR, chemin principal 610 m,
catalogue 307 modèles, tous les trajets des quêtes).

## Où on en est (décembre 2026)
- **Étape 1 faite et validée** : déplacements FPS, tir / rechargement / couteau, points, IA (champ de flux,
  séparation douce), menace continue temps + éliminations (Normal / Compliqué), carte : sas → galeries / dépôt →
  laboratoire 1, portes payantes, postes d'armes (version web : armes de 1940 ; version PC : armes de 2026, voir plus bas),
  écran de fin avec stats.
- Image éclaircie (plus de grain), réglage Luminosité dans la pause.
- **Zombies = les 5 images du propriétaire** (`art/zombies/src/`), **en 3D depuis le 14 décembre 2026** (demande du
  propriétaire : « trop plats, de vrais personnages ») : détourées (`art/zombies/pose.py`, rembg + mediapipe), textures
  (`art/zombies/make.py` → `assets/zombies/<id>.webp`), puis **volumes** (`art/zombies/relief.py`, numpy + scipy →
  `src/game/zgen.js` + relief `assets/zombies/<id>-n.webp`) : chaque image gonflée en volume fermé (devant + dos ; corps
  et chaque bras à part ; épaisseur = distance au bord, tête et bottes plus épaisses ; dos = la même image plus sombre,
  crâne derrière la tête), ≈ 10 000 triangles, 2 os par point. `src/game/puppet.js` les anime (marche, course, bras
  tendus devant, bras levés en sortant de la grille, coup porté en avant, chute, tête qui saute) ; ils se tournent vers
  là où ils marchent (vers le joueur de près) ; ombre portée par la lampe torche en qualité HAUTE. Contrôle :
  `art/zombies/out/<id>-relief.png`. Types dans `ZTYPES` (la brute arrive quand la menace ≥ 2).
- **Téléphone** : `src/core/touch.js` (stick gauche, glisser pour viser, boutons). Version en ligne privée publiée
  depuis `dist/web/` (les .glb sont rangés dans `models.js`).

- **Mode Démo / Test** (demandes du propriétaire du 14 décembre 2026) : 3e carte **MODE DÉMO** sur l'écran titre (touche 3) :
  80 000 points (remis à 80 000 dès qu'un achat ferait passer sous 10 000 : `TEST_PTS` / `TEST_LOW`), invincible, sans
  zombies, pièces repérées (rayon vert) ; Normal et Compliqué = partie normale. Pause : les 4 cases (`CHEAT` dans
  `settings.js`, `tOn()`) + raccourcis (ouvrir les portes, donner les 3 pièces, rétablir le courant, aller au labo / salle
  du plan / salle forte, un zombie devant moi, Le Souffleur en main). Seulement dans la version de test : `tools/build.py`
  pose `ZMB_TEST` ; **`python3 tools/build.py --release`** = sans (pour une version publique un jour).
- **Secteur C** (même demande, « étape par étape ») : au nord du labo **4 portes** à 1 000 (COULOIR A à D, `p1`…`p4` de
  `layout.js`) ; seul **C** mène plus loin (couloir coudé → **salle du plan**), A, B, D = culs-de-sac (gravats). Dans les
  couloirs, **4 distributeurs de sérums** (`SERUMS`) : Vital (vie max 175, 2 500), Célérité (+25 % de vitesse, 2 000),
  Dextérité (rechargement ×2, 3 000), Frénésie (+30 % de cadence, 2 500) : **éteints tant que le courant n'est pas là**.
  Le secteur C est sans courant : veilleuses rouges (éclairage cuit 2 fois, `bake` / `bake2`, mélangés par `POWER.value`).
- **Quête des 3 pièces** (`src/game/quest.js`) : le fusible haute tension, la carte de commande, la batterie de secours (version PC, `ITEMS_2026` de `g.gd`), cachés dès le début, chacun à
  une place tirée parmi ses cachettes (`ITEMS`, une dans un cul-de-sac). Inventaire en haut à droite (`#inv`, sérums bus
  dessous). Les poser sur le **mur « plan du complexe »** de la salle du plan (`PLAN_WALL`, 3 emplacements) → le courant
  revient (néons qui clignotent, distributeurs allumés), puis un pan de mur descend : **porte secrète** `s1` (invisible
  avant, `secret: true`) → **salle forte**.
- **Caisse mystère** (`src/game/mystery.js`, salle forte, 950 points, `BOX_POOL`) : les armes défilent 3,8 s, puis
  9 s pour la prendre. Armes puissantes, et **Le Souffleur** (rare, 2 chances sur 78 : `souffleur` de `config.js`,
  modèle fait en code `makeSouffleur`) : bourrasque en cône (16 m), chaque zombie touché est tué et projeté (`fling`
  dans `zombies.js`, il rebondit sur les murs), 3 coups par chargeur, 15 en réserve.
- **Lien de test** = l'artifact privé « ZMBLAND · La Brèche » (claude.ai), mis à jour depuis `dist/web/` (seul
  `index.html` change d'habitude ; `models.js` et `assets/` restent).

## Version PC (Godot 4.8), depuis le 14 décembre 2026
Demande du propriétaire : « tout le début du jeu » dans un vrai moteur graphique, avec de bien meilleurs sons, en
**application Windows à installer**, partagée seulement par un lien privé (sur aucune plateforme), en mode démo.
Tout est dans `godot/` (la version web reste dans `src/`). Moteur : Godot 4.8, rendu Forward+ (Vulkan / DirectX 12).

    cd godot
    python3 tools/fetch.py           # Poly Haven + ambientCG (assets/ph/, non versionné) : matériaux 2K et 4K, HDRI, décors
    python3 tools/decals.py          # taches (humidité, fissures, saleté, sang) → assets/decals/ (non versionné)
    node tools/prepare.mjs           # armes, objets, zombies de la version web → assets/game/ (non versionné)
    python3 tools/sfx.py             # fabrique tous les sons (étape 20 : `bruit`, étape 21 : `fouille`) (assets/sfx/, non versionné ; numpy, scipy, ffmpeg)
    python3 tools/souterrain_sons.py # ambiances des égouts et du métro, gouttes (assets/sfx/, non versionné)
    python3 tools/blender/kit/kit.py # le kit modulaire du décor → assets/kit/*.glb (module bpy : pip install bpy)
    python3 tools/rues.py            # R2 : plan et sol de la ville → data/rues.json, assets/rues/sol.glb + sol.png (trimesh, scipy, scikit-image, shapely, mapbox_earcut)
    python3 tools/papiers.py         # R2 : atlas des papiers au sol → assets/rues/papiers.png
    python3 tools/emballages.py      # R5 : emballages des rayons → assets/ville/emballages.png, verre sale → verre_sale.png
    python3 tools/catalogue.py       # catalogue des modèles → data/assets.json (à refaire après chaque modèle ajouté)
    godot --headless --script tools/materiaux.gd   # bibliothèque des matières data/materiaux.json → assets/materiaux/*.tres
    godot --headless --import && python3 tools/imports.py && godot --headless --import
    # ↑ à refaire après CHAQUE ajout d'images (armes, labo, ville…) : sans imports.py, les nouvelles textures partent non
    #   compressées (version 6 : installateur passé de 0,75 à 1,5 Go avant correction). Images et modèles plus utilisés :
    #   les ajouter à exclude_filter d'export_presets.cfg (sinon ils partent quand même dans l'installateur).
    sh tools/windows.sh              # → ../build/ZMBLAND-demo-installation.exe (installateur NSIS, ≈ 890 Mo en version 6, toutes les textures en pleine taille)
    # puis le mettre en ligne : cp ../build/ZMBLAND-demo-installation.exe ../telechargement/ZMBLAND-installation-windows.exe
    # (Git LFS, hôte lfs.github.com autorisé dans l'environnement) ; le propriétaire le télécharge depuis
    # https://github.com/estebanlarose11-source/ZMBDLND/raw/main/telechargement/ZMBLAND-installation-windows.exe
    # (son appli Claude n'ouvre pas les .exe envoyés dans la conversation ; GitHub refuse les « Releases » depuis Claude)
    # Depuis la version 7 : le jeu dépasse 2 Go (limite de makensis et de GitHub par fichier). Les textures du décor
    # (assets/ph/tex et tex4k) partent dans un second paquet, ZMBLAND_textures.pck (préréglage « Windows textures »,
    # export_files = tous les fichiers de ces deux dossiers : à refaire si on en ajoute), que g.gd charge au démarrage
    # (_init) s'il est à côté de l'exe ; compression LZMA par fichier (le mode SOLID dépasse 2 Go). Vérifier l'export :
    # ln -sf …/build/windows/ZMBLAND_textures.pck /opt/godot/ ; godot --headless --main-pack …/ZMBLAND.pck -- --check
    # (0 SCRIPT ERROR, 610 m) ; enlever le lien après. Ne rien exclure de l'export que le jeu utilise encore.
    # À chaque nouvel installateur : BUILD + 1 et BUILD_DATE dans scripts/g.gd, puis telechargement/version.json
    # { "build": N, "date": "…", "url": lien ci-dessus } : l'écran titre des versions installées affiche alors
    # « NOUVELLE VERSION DISPONIBLE » (hud.gd, _check_update) et ouvre le téléchargement d'un clic.

- **Captures** (pas de carte graphique ici, ≈ 1 image/s) : `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path .
  --resolution 1920x1080 -- --tour=/chemin/prefixe [--only=titre,sas,zombies,labo,plan,forte,pause]`.
- **Qualité** (pause) : BASSE · MOYENNE · HAUTE · ULTRA (`apply_settings` de `scripts/main.gd` : éclairage indirect
  SDFGI / SSIL, ombres des néons, brouillard en volume, reflets, résolution FSR). `--quality=N` la force.
- **« ZMBLAND (PC léger) »** (2e raccourci de l'installateur) = `--rendering-method gl_compatibility -- --quality=0`
  (OpenGL, pour les PC sans carte graphique ; lumière ambiante et exposition relevées pour compenser).
- **BASSE plus fluide et plus lumineuse** (demande du propriétaire du 14 décembre 2026, version n° 3) : lampe torche sans
  ombre, petits objets du décor plus dessinés au-delà de 13 m (< 0,6 m) ou 22 m (< 1,6 m) (`_small`, `set_quality`),
  modèles simplifiés plus tôt (`mesh_lod_threshold` 5), néons éteints au-delà de 28 m, filtrage 2×, synchro adaptative
  (BASSE, MOYENNE), image 0,7 en PC léger ; ambiance 0,23 et exposition ×1,42 en PC léger (0,08 et ×1,1 en BASSE).
  Mesure : `--only=bench` (3 endroits, ms par image, appels de dessin, triangles) ; PC léger 1080p ici (processeur
  seul) : sas 445 → 248 ms, labo 375 → 254, salle du plan 392 → 270 ; appels du sas 1 871 → 852, triangles 748 k → 206 k.
- Fichiers : `scripts/level.gd` (le complexe), `player.gd`, `weapons.gd` (armes en main, sur leur propre calque 2 avec
  leurs lumières `vm_key` / `vm_rim`), `zombie.gd`, `director.gd` (menace), `shop.gd`, `quest.gd`, `mystery.gd`,
  `hud.gd` (HUD et menus), `sfx.gd` (sons : bus, réverbération, occlusion derrière les murs), `fx.gd`.
- **Rendu « studio »** (demande du propriétaire du 14 décembre 2026) : ACES, SSAO 1,8, reflets SSR (HAUTE, ULTRA),
  brouillard 0,017, halo doux (niveaux larges), étalonnage par table 3D `grade_lut()` (ombres bleutées, hautes lumières
  chaudes), reflets de la photo HDRI `debris_basement_corridor` (Poly Haven, seulement pour les reflets), anticrénelage :
  FSR 2 (HAUTE), image pleine + FSR 2 + MSAA 4× (ULTRA), limiteur de rugosité (`project.godot`).
- **Murs, sols, plafonds** : `shaders/surface.gdshader` (2 lectures décalées mélangées par un bruit : plus de motif qui se
  répète ; variations de teinte à grande échelle ; crasse au pied des murs). Échelle réelle de chaque texture dans `SHELL`
  (`level.gd` : mètres de la photo). Textures 4K en HAUTE et ULTRA (`set_quality`).
  L'installateur (≈ 620 Mo) est trop gros pour être envoyé dans la conversation : il passe par GitHub (`telechargement/`, voir plus haut).
- **Néons** : un sur deux presque éteint (`dim`), un néon par pièce qui grésille (`buzz`), ombres sur les plus proches.
  Une sonde de reflets par grande pièce (`build_probes`, HAUTE et ULTRA ; refaite quand le courant revient).
- **Décalcomanies** (`build_decals`, `decal()`) : humidité sous le plafond, fissures (avec relief), saleté au pied des
  murs, rouille, sang, rapiéçages ; zombies sur le calque 3 pour qu'elles ne les touchent pas.
- **Le sas habillé à la main** (`build_sas`) : barrières en béton devant la sortie condamnée, projecteur de chantier
  (vraie lumière avec ombres), sacs de ciment, chariot, poubelle, jerricanes, pneus, caméra, extincteur, gaine
  d'aération et câbles (pièces des kits Poly Haven : `kit_mesh`, `kit_at`, `kit_group`). `block()` marque les cases
  occupées (collisions et trajets des zombies).
- **Arme en main** : acier brossé et bois verni (vernis + reflets étirés), peau des mains avec diffusion sous la surface,
  étincelles au bout du canon, ombres de l'éclair du tir (HAUTE, ULTRA).
- **Zombies en vrai modèle 3D animé** (demande du propriétaire du 14 décembre 2026, version n° 4) : `MODELS` de
  `scripts/zombie.gd`, fichiers `assets/zombies3d/` (versionné ; images tirées à l'import non versionnées) (Sketchfab, CC BY 4.0, crédits dans `CREDITS.md` et en bas de
  l'écran titre). **B = « soldat »** (Peter_D : marche, course, coup, mort) à la place de l'ancien soldat ; **C =
  « hazmat »**, combinaison jaune (LxNazarov : marche, repos, morsure ; pas d'animation de mort : il bascule d'un bloc)
  à la place du « tactique » : lent (`slow` : ne court jamais), PV ×1,6, coups ×1,2. Animations jouées à la main
  (`_animate_model`, `ap.advance`) à la vitesse de ses pas (`walk_v` / `run_v`), marche du hazmat remise sur place
  (dérive du bassin retirée, `_model_info`), coup à 0,6 s (`ATK_AT`), tête = prolongement du cou (`head_pos`), tête
  arrachée = os de la tête à l'échelle 0. BASSE : animation 1 image sur 2 au-delà de 14 m. Essai : `--only=z3d`.
  Clé Sketchfab : secret « Clé API Sketchfab » de l'environnement (mot `Token` devant la clé).
- Mode Démo, triches et raccourcis : comme la version web (carte MODE DÉMO, touche 3). F3 = images par seconde.
- **Partage** : envoyer `ZMBLAND-demo-installation.exe` au propriétaire ; il le met sur Google Drive (« toute personne
  disposant du lien »). Windows SmartScreen prévient (fichier non signé) : « Informations complémentaires » → « Exécuter
  quand même ».

- **Acte 2 : salle des machines et la ville** (demandes du propriétaire du 14 décembre 2026, version n° 5) :
  `godot/scripts/act2.gd` (tout l'acte : `extend_data` ajoute zones, salle, portail, obstacles, brèches, postes PPSh
  2 000 / MG 42 3 000 avant `Grid.build()` ; `stamp_city` met la ville dans la grille ; `build` construit le reste).
  Porte `l1` du sas = **SECTEUR TECHNIQUE** (2 000, `needs_power` : seulement avec le courant). **Salle des machines**
  `ROOM` [19,-3,37,16] (plafond 7,5 m, néons suspendus) : turbine + volant, 3 vannes rouges (`VALVES`, volant qui
  tourne, vapeur), manomètres, gyrophares, monte-charge « hors service ». 3 vannes → **tenir 60 s** (`HOLD`, pic de
  menace toutes les 12 s) → **grand portail** (porte `portail`, 6 m, `hmax` 5 m, s'ouvre en 6 s `t_open`).
  **La ville** = le GLB du propriétaire (`assets/ville/ville.glb`, « Low Poly City v2 », Riyan, CC BY) ×20, posée au
  nord du complexe (`S`, `OXC`, `OZC`), coupée en 16 morceaux, `shaders/city.gdshader` (hauteurs tassées comme
  `tools/ville.py`, pelouses mortes, murs salis, sol mouillé, flaques ; les ondes de gouttes sont coupées, `rain` = 0 : pas de pluie, décision du propriétaire). Grille de la ville :
  `python3 tools/ville.py` (trimesh) → `data/ville.json` (hauteur de chaque case, en base64 : les maisons sont des
  obstacles hauts, on tire par-dessus les voitures). Partie jouable `PLAY`, bouclée par un grillage (« ZONE INTERDITE ·
  QUARANTAINE ») et 9 barrages. Épaves et débris Sketchfab (`assets/ville/*.glb`, allégés par gltf-transform, CC BY :
  `CREDITS.md`) ; Poly Haven : lampadaires, bidons qui brûlent, barrières, plaques d'égout (brèches `MANHOLES`).
  Ambiance du dehors (`_ambience`, mélange dedans / dehors) : ciel `shaders/sky_out.gdshader` (HDRI `beach_parking`,
  heure bleue), lune (`sun`, calque 1024 = dehors), brume (pas de pluie : retirée, le propriétaire n'en veut pas),
  feux (`shaders/fire.gdshader` + fumée), fusées rouges, lampadaires et projecteurs qui
  s'allument quand le portail s'ouvre. **3 charges de démolition** tirées au hasard parmi 6 épaves (`CHARGE_SPOTS`),
  on porte les 3, puis retour à la salle des machines. La suite (Brèche, Colosse, détonateur, extraction) = acte 2
  partie 2.
- **Radio parlée et objectifs** (même demande : « qu'on entende la petite voix à la radio, en français ») :
  `godot/scripts/radio.gd` (les étapes `_steps()`, objectif, cible pour la mini-carte, rappels `RAPPEL_1` /
  `RAPPEL_N`, file de messages, bus audio « Radio » qui baisse le reste) ; phrases : `python3 godot/tools/radio.py`
  (voix Piper « pierre », fr_FR-upmc-medium, CC BY-SA, + filtre radio ffmpeg) → `assets/radio/*.ogg` +
  `data/radio.json`. HUD : **mini-carte ronde** en haut à gauche (`shaders/minimap.gdshader`, `refresh_map`), objectif
  dessous (distance en m), sous-titres « ROUSSEL · RADIO » ; pause : liste **OBJECTIFS** (`paint_objectives`) +
  « Réécouter la radio ». Démo : raccourcis acte 2 (salle des machines, lancer la turbine, aller dans la ville,
  donner les 3 charges). Essais : `--only=machines,ville` (`--vues=ville_portail,…` = seulement ces vues : le rendu
  logiciel d'ici manque de mémoire après 3 vues en HAUTE). **Vérification sans image** : `godot --headless --path . --
  --check` (`_check` de `main.gd`) : cases atteintes à pied depuis le départ, distance de chaque charge, plaque d'égout
  et vanne à la case libre la plus proche (doit rester < 1,5 m). Épaves, sacs, gravats, barrages, bidons, lampadaires
  bloquent le passage (`BLOCK` + `_solid` d'`act2.gd` : emprise tournée de l'objet dans la grille), contreforts du mur
  aussi. PC léger dehors : ciel plus calme, lumière d'ambiance de couleur fixe, bitume sombre et mat
  (`#if CURRENT_RENDERER == RENDERER_COMPATIBILITY` dans `city.gdshader` : sans reflets d'écran le sol ressemblait à de
  la neige). Mémoire vidéo dans la ville : ≈ 3,1 Go en HAUTE, ≈ 1 Go en PC léger.
- **Chemin des zombies** avec la ville (≈ 55 000 cases) : `grid.gd` calcule le champ petit à petit (`BUDGET` cases par
  image, jusqu'à `MAXD` = 65 m, double tableau échangé à la fin) ; au-delà, ils marchent droit vers le joueur.

- **Tout en 2026** (demande du propriétaire du 15 décembre 2026 : « ce sera pas en 1944… mais en 2026, tout sera
  récent », puis « repousse tes limites à fond », version n° 6) :
  - **Armes** : `data/armes.json` remplace les armes de `data/game.json` (`g.gd`) : Springfield XD au départ ; au mur
    fusil de précision 400, MPA 30 SST 1 000, SPAS-12 1 500, M4A1 1 800, AK-74M 2 500, puis CZ Scorpion 2 000 et
    minigun M134 3 000 (salle des machines) ; caisse : Desert Eagle, Saiga-9, Le Fulgurant, Le Souffleur… Bras, armes et
    animations Sketchfab (CC BY), `tools/sketchfab/armes.mjs` → `assets/armes/`.
  - **Labo** : plâtre blanc, carrelage, faux plafond, inox, réglettes LED, mobilier récent (`tools/sketchfab/decor.mjs`
    → `assets/labo/`, panneaux traduits par `tools/labo_textures.py` → `assets/labo_fr/`).
  - **Ville** : voitures de 2026 (`decor.mjs` → `assets/ville/` ; chaque modèle est tourné dans son fichier : `VEH_YAW`
    d'`act2.gd`), inscriptions en français (`tools/ville_textures.py` → `assets/ville_fr/` : URGENCE 17, SAPEURS-POMPIERS
    18, bus HOPITAL NORD ; `L._retex`), gyrophares qui clignotent et éclairent (`GYRO`, `_gyro`), lampadaires LED et
    sodium, **fenêtres des maisons allumées** (`fenetres.png` : vitres de l'atlas de la ville, trouvées par
    `ville_textures.py` avec la carte des murs de `tools/ville_murs.gd` ; `city.gdshader`, `lights_on` monte quand les
    lampadaires s'allument), **tours de bureaux au loin** (`TOWERS`, `_skyline`, `shaders/tower.gdshader` : façades
    ambientCG, fenêtres allumées au hasard, brume sombre à elles), caméra jusqu'à 380 m dehors.
  - **Histoire et textes** : quête du secteur C = fusible haute tension, carte de commande, batterie de secours (modèles
    faits en code, `item_model` de `quest.gd` ; nom court du HUD `short`) ; mur du plan = panneau « plan
    d'intervention » plastifié (`_draw_plan`) ; convoi d'évacuation (police, ambulance, pompiers) au lieu du convoi du
    génie ; radio numérique (double bip, grain numérique : `radio()` de `tools/radio.py`) ; écran titre « · 2026 ».
  - Mesure : `--only=bench` a aussi 2 endroits de la ville (ville, carrefour).

- **Graphismes « vrai jeu »** (demande du propriétaire du 15 décembre 2026, d'après une photo de jeu : soleil bas, brume,
  montagnes, forêts de sapins, bois usé, rouille, une horde immense ; « améliore-moi ça à fond… Tout » ; la ville
  « en plein jour comme sur l'image ») ; version n° 7 en cours, faite par étapes avec photos avant / après :
  - **Zombies en vrais modèles 3D** : civil, femme, blouse (scientifique) et brute = modèles Sketchfab sans squelette
    (CC BY, `CREDITS.md`), recalés sur le squelette du soldat et animés avec ses animations par
    `tools/blender/zombies/faire.sh` (Blender en module Python : `python3 -m venv bl && bl/bin/pip install bpy==5.3.1` ;
    `donneur.py` → `squelette.py` → `export.py`, `peau.py` = peau grise de la brute après chaque import, `controle.py`
    = images de contrôle).
  - **Acte 2 en plein jour** (`scripts/nature.gd`) : la ville au fond d'une vallée (terrain en tuiles,
    `shaders/terrain.gdshader`), forêts de sapins (vrais modèles près de la zone de jeu, images au loin), herbes hautes,
    fougères, branches, souches, buissons (Poly Haven CC0, `tools/blender/nature/`), soleil bas doré (`SUN_DIR`), ciel
    « Kiara 7 late afternoon », brume chaude, plus de pluie. Carte des pelouses `assets/nature/pelouse.png`
    (Rect2(-145,-85,352,352) : R = herbe, G = (hauteur + 1) × 50).
  - **Ville de près** (`city.gdshader`) : bitume fissuré, béton, bardage de planches usé, toits en bardeaux.
  - **La horde derrière le grillage** (`scripts/horde.gd`, `shaders/horde.gdshader`) : 60 / 140 / 240 / 340 zombies
    selon la qualité (`COUNT`) marchent sur la grande pelouse autour de la ville (`RING`), s'amassent contre le
    grillage des 9 barrages (`FENCE_CAP` par rue, places en colonnes devant les barrières) quand le joueur approche ou
    tire (`_heat`, `G.shot_t`), secouent les grilles. Animations figées dans des textures (« VAT ») :
    `BL=bl/bin/python $BL tools/blender/zombies/horde.py -- assets/zombies3d/<id>.glb <id> <hauteur> <dossier> 3200`
    (modèle allégé à 3 200 triangles, position de chaque sommet à chaque image de marche / course / attente / coups),
    puis `godot --headless --path . --script tools/horde_res.gd -- <dossier>` → `assets/horde/` (puis l'import, et
    `peau.py` sur `assets/horde/brute_male_zbrush_baseColor.webp`, `peau.py … vert` sur
    `assets/horde/policier_PackedMaterial0_diffuse.webp`). Une commande de dessin par type (MultiMesh).
    **On tire à travers le grillage** (`Grid.ray_t(…, thru_fence)`, `Grid.fence`, `horde.ray_hit` / `damage`) : le
    zombie tombe pour de vrai (un `Zombie` « corpse » joue sa mort), sans points ; il revient sur la pelouse plus tard.
    **Piège** : seul le soleil éclaire la foule (calque 8192, `shield_lights` retire ce calque de `light_cull_mask`
    **et** de `shadow_caster_mask` des autres lampes) : sinon chaque lampe à ombres du complexe la redessinait
    (30 millions de triangles par image au lieu de 5). Essais : `--nohorde`, `--debug-horde`, `--debug-shoot`,
    `--only=bench_ville --bench-horde`, vues `--vues=ville_horde,ville_horde_n`.
  - **Captures** : PC léger ≈ 3 à 5 min (`--rendering-method gl_compatibility --resolution 1280x720 -- --tour=… --only=ville
    --vues=… --quality=2`) ; Forward+ ≈ 12 à 14 Go de mémoire ici : jamais deux Godot en même temps.
  - **Vidéo de présentation** (16 décembre 2026, 1 min 42) : plans en pilote automatique de `scripts/film.gd`
    (`--film=<plan>` : titre, sas, labo, plan, forte, bricole, machines, ville, maison, colosse). Rendu :
    `sh tools/bande.sh <dossier> "sas labo …" 1 1920x1080` (Movie Maker 30 i/s, OpenGL MOYENNE ≈ 1,7 s par image ici,
    puis un MP4 par plan), puis `python3 tools/bande_montage.py <dossier> [police.ttf]` → `ZMBLAND-gameplay.mp4`
    (avec textes) et `ZMBLAND-gameplay-sans-texte.mp4`. Coupes et textes : liste `CLIPS` de `bande_montage.py`.
    En mode film, les sous-titres radio, le bloc menace et la sauvegarde sont cachés ; `quiet` cache aussi les bandeaux.
  - **Les 8 quêtes** (étape 14 bis f, 17 décembre 2026) : `scripts/quetes.gd` (G.quetes : pharmacien et clé,
    stabilisant, machine du labo, plan et clé de la plaque, survivant et code 4071, jerrican et projecteurs ;
    `state()` / `restore()` pour la sauvegarde, `give()` pour la démo), étapes dans `_steps()` de `radio.gd`. Essai
    pas à pas : `--only=quetes` (sans image : `--headless … "--only=quetes,vues:aucune"`, lire les lignes `QUETES`) ;
    `--check` donne aussi les trajets du chemin principal et vérifie que chaque objet se rejoint à pied.
  - **Le bruit compte** (étape 20, 18 décembre 2026) : `G.noise(pos, portée, sorte)` dans `scripts/g.gd`, le son
    le long des couloirs `Grid.sound_field` / `Grid.field_step` (`grid.gd`), portée de chaque arme « bruit » dans
    `data/armes.json`. Zombies qui errent : état « erre » de `zombie.gd` (`_erre_setup`, `_erre_tick`, `_sees`,
    `hear`, `spot`, poses « mur » / « corps »), groupes de `batiments.gd` (GROUPS, POSES_DEDANS / POSES_RUE).
    Objets à lancer et alarmes de voiture : `scripts/bruit.gd` (G.bruit ; voitures dans `act2.alarm_cars`). Sons :
    `python3 tools/sfx.py bruit`. Essai : `--headless … "--only=bruit,sansvue"` (lignes `BRUIT`) ; vues :
    `--only=bruit,seulvues --quality=0 --resolution 1024x576` (plus haut, le rendu logiciel d'ici manque de mémoire).

  - **La fouille** (étape 21, 18 décembre 2026) : `scripts/fouille.gd` (G.fouille). Points placés à la main dans SPOTS
    (`[id, sorte, x, hauteur du repère, z, orientation]`, 8 à 9 par quête), sortes et temps dans KINDS, butin dans LOOT
    (munitions × `loot.hunger()`). Casiers, trousses murales, classeurs, chevet, commode faits ici ; bureaux, armoires,
    caisses du décor fouillables tels quels ; corps couchés par `Zombie.corpse()`. On maintient utiliser
    (`inp.use_h`, `player.hold_tick`, barre `hold_back` du HUD) ; `interact()` renvoie « hold ». Fouillés gardés dans
    la sauvegarde (« fouille »). Sons : `python3 tools/sfx.py fouille`. Essai : `--headless … "--only=fouille,sansvue"`
    (lignes `FOUILLE` ; chaque point doit se fouiller depuis une case libre) ; outil `--only=carte` : plan des cases
    autour de quelques lieux pour placer à la main.
  - **Les documents et les scènes** (étape 22, 18 décembre 2026) : textes, places et écritures dans
    `tools/documents.py` (liste DOCS : `at=[x, z, orientation, 'sur'|'sol'|'mur']`, `fouille=` pour un document rangé
    dans un meuble) ; `python3 tools/documents.py` refait `data/documents.json`, les papiers `assets/docs/` et les voix
    des dictaphones `assets/dicta/` (`textures` : sans les voix). `scripts/documents.gd` (G.docs) : pose sur la vraie
    surface (`top_at`, rayon contre les meshes proches), lecture (`read`, mode « lire »), dictaphones dans
    `G.radio.lines` (qui « DICTA:Nom »), liste de la pause (`open_list`), sauvegarde « documents ».
    `scripts/recit.gd` (G.recit) : les 6 scènes figées. Essai : `--headless … "--only=documents,sansvue"` (lignes
    `DOCUMENTS`) ; captures `--only=documents,doclire`, `documents,docscenes`, `documents,docville`.
  - **Endurance et souffle** (étape 23, 18 décembre 2026) : `player.gd` (`_stamina_tick`, `aim_sway`, `shake_lamp`,
    `enclosed`) : constantes STAM_RUN, STAM_BACK, HOLD_MAX ; voile `puff` dans `shaders/hud_fx.gdshader` ; touche
    « secouer » (T) dans `G.KEYS`, `inp.shake_p`, `inp.hold_pad`. Sons : `python3 tools/sfx.py souffle`. Essai :
    `--headless … "--only=souffle,sansvue"` (lignes `SOUFFLE`).
  - **Ville vivante** (étape 24, 18 décembre 2026) : `scripts/vivant.gd` (G.vivant, fait après G.recit) : volées de
    corbeaux (`flocks`, places sur les épaves par `G.docs.top_at`, sur les faîtages par la formule du toit de
    `maisons.gd`), papiers et feuilles (`bits`, `wind_at`), hélicoptère lointain (une 2e instance d'`extraction.gd`
    qui ne sert qu'au modèle, `heli_pass`), bruits lointains (`far_sound`), haut-parleurs (`hp_say`, `subtitle`,
    affiché par `hud.gd`). Sons : `python3 tools/sfx.py vivant` ; message : `python3 tools/vivant.py` (Piper) ;
    feuilles : `python3 tools/feuilles.py`. Essai : `--headless … "--only=ville,sansvue" --vues=aucune` (lignes
    `VILLE`) ; captures `--only=ville --vues=aucune` (`--vues=aucune` saute les 21 vues de la ville).
  - **Mémoire des captures** : le rendu logiciel (llvmpipe) monte à 12-13 Go dans la ville, la limite est 14,3 Go ;
    lancer les captures avec `LP_NUM_THREADS=2` devant et `--audio-driver Dummy` (avant `--`), un lieu à la fois.
    Après avoir ajouté des images ou des sons : `godot --headless --import && python3 tools/imports.py && godot
    --headless --import` (sinon `load()` renvoie null : textures blanches, sons muets).

## Architecture (R1 de la refonte « 100 % réaliste », 17 décembre 2026)
- **Catalogue des modèles** `data/assets.json` (fait par `tools/catalogue.py` : fichier, source, licence, auteur,
  taille mesurée, triangles, LOD, collision, qualité min). Les scripts chargent par id avec `Cat` (`scripts/cat.gd`) :
  `Cat.inst("ville/taxi")`, `Cat.scene("zombies3d/civil")`, `Cat.path("hdri/…")`. Plus aucun chemin de modèle en dur.
- **Bibliothèque des matières** `data/materiaux.json` → `assets/materiaux/<nom>.tres` (par `tools/materiaux.gd`) ;
  les scripts prennent `Mat.of("batiments_pharma_ext")` (`scripts/mat.gd`). Coques du complexe : entrées `coque_…`
  (shader `surface.gdshader`, textures 4K posées par level.gd selon la qualité). Une nouvelle surface = une entrée
  JSON + relancer l'outil. Les couleurs unies qui restent (`_plain`, `_mat`) sont à remplacer d'ici R5.
- **Kit modulaire** `assets/kit/` (Blender, `tools/blender/kit/kit.py`, vraies mesures) : plinthe, gorge, chambranle,
  corniche, appui, profilés de fenêtre et de vitrine, rail de faux plafond, barreau, rideau de fer, quai, porte,
  béquille, butoir, escalier. `Kit.run/place/put` (`scripts/kit.gd`) ; `Kit.Batch` fusionne les pièces fixes d'un
  bâtiment en un maillage par matière (batiments.gd : `_kit(nœud)`, `_kit_commit()`).
- **Animations** : `Anim` (`scripts/anim.gd`), un AnimationTree à machine à états (fondus, morceaux, vitesse par état,
  avancé à la main) pour les zombies, le Colosse (`zombie.gd`) et les armes en main (`weapons.gd`).
- **Audit** `godot --headless --path . -- --audit` (ou `--only=audit` dans une visite) : maillages, modèles, pavés et
  couleurs unies par partie du jeu → `user://audit.json`. But : 0 pavé et 0 couleur unie visibles à la fin de R5.
- **Ménage** : plus de zombies « marionnettes » ni de caisses `p_*.glb` du jeu web ; les anciennes armes du jeu web
  (`assets/game/models/gun_*.glb`, `arms.glb`) servent encore à 10 armes : elles partent en R3.

## Ensuite (à faire, après accord du propriétaire)
L'histoire jusqu'à la fin, étape par étape, est proposée dans `HISTOIRE.md` (radio, feuillets, secteur technique et
turbine, la ville, confinement et le Colosse, détonateur, extraction). Faits : radio, turbine, la ville (version 5).
Prochaine étape proposée : la descente vers la Brèche (confinement, Colosse, détonateur). Attendre sa validation avant
de construire.
Zombies : tous en vrais modèles 3D animés (soldat, hazmat, civil, femme, blouse, brute, et depuis le 15 décembre 2026
costume, ouvrier, policier, employée : `MODELS` de `zombie.gd`, `ZTYPES` de `data/game.json`, `TYPES` de `horde.gd`).
Essai : `--only=zoo` (tous en rang, puis les 4 derniers de près).

## Règles du propriétaire
Tout en français. Tout original (noms, carte, sons ; jamais de noms ou objets d'un autre jeu). **Le jeu se passe en
2026** (demande du 15 décembre 2026 : plus de 1944) : armes récentes réelles, labo, ville, voitures et objets d'aujourd'hui.
Il joue sur un PC portable sans carte graphique : garder le jeu léger. Avancer étape par étape et attendre sa
validation.
