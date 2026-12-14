# Reprendre le travail (pour Claude, dans une nouvelle conversation)

Projet : **ZMBLAND · La Brèche**, FPS solo zombies sans manches, avec un but (atteindre le fond du complexe,
prendre l'objectif, tenir jusqu'à l'extraction). Lire `README.md` (architecture), puis ce fichier.

## Installer et fabriquer
    npm i                              # three@0.160 + esbuild
    python3 tools/build.py             # → dist/zmbland.html (un fichier, PC) + dist/web/ (page + fichiers, téléphone)
    node tools/play.js /tmp/x start wait:5000 shot:a      # essai PC (Playwright)
    node tools/phone.js /tmp/x                            # essai téléphone simulé
Textures Poly Haven : `python3 art/fetch.py` (dans art/src/, non versionné) si `assets/tex` manque.

## Où on en est (décembre 2026)
- **Étape 1 faite et validée** : déplacements FPS, tir / rechargement / couteau, points, IA (champ de flux,
  séparation douce), menace continue temps + éliminations (Normal / Compliqué), carte : sas → galeries / dépôt →
  laboratoire 1, portes payantes, postes d'armes 1940 (Mosin 400, Thompson 1000, M97 1500, StG 44 1800, BAR 2500),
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
- **Quête des 3 pièces** (`src/game/quest.js`) : le fusible, la lampe à vide, la bobine, cachés dès le début, chacun à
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

## Ensuite (à faire, après accord du propriétaire)
Ouvrir les secteurs verrouillés (technique, extérieur, confinement), objectif au fond du complexe (pic de menace),
zone d'extraction + victoire.

## Règles du propriétaire
Tout en français. Tout original (noms, carte, sons ; jamais de noms ou objets d'un autre jeu). Armes 1940 réelles.
Il joue sur un PC portable sans carte graphique : garder le jeu léger. Avancer étape par étape et attendre sa
validation.
