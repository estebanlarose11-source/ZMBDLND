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
- **Zombies = les 5 images du propriétaire** (`art/zombies/src/`) : détourées (`art/zombies/pose.py`, rembg + mediapipe),
  transformées en marionnettes (`art/zombies/make.py` → `assets/zombies/*.webp` + `src/game/zgen.js`), animées par
  `src/game/puppet.js` (marche, course, bras levés, attaque, chute, tête qui saute). Types dans `ZTYPES` (la brute
  arrive quand la menace ≥ 2).
- **Téléphone** : `src/core/touch.js` (stick gauche, glisser pour viser, boutons). Version en ligne privée publiée
  depuis `dist/web/` (les .glb sont rangés dans `models.js`).

- **Mode test** (demande du propriétaire du 14 décembre 2026 : « argent presque illimité sur le lien de test, ouvrir les
  portes sans jouer, je me balade ») : dans la pause, cases **Points illimités** (1 000 000, remis à 1 000 000 dès qu'un
  achat ferait passer sous 100 000 : `TEST_PTS` / `TEST_LOW`), **Invincible** (le coup se voit, la santé ne baisse pas),
  **Sans zombies (balade)** ; rappel vert sur l'écran titre. Par défaut : points illimités + invincible (`settings.js`).
  Seulement dans la version de test : `tools/build.py` pose `ZMB_TEST` ; **`python3 tools/build.py --release`** = sans
  le mode test (pour une version publique un jour).
- **Lien de test** = l'artifact privé « ZMBLAND · La Brèche » (claude.ai), mis à jour depuis `dist/web/` (seul
  `index.html` change d'habitude ; `models.js` et `assets/` restent).

## Étape 2 (à faire, après accord du propriétaire)
Ouvrir les secteurs verrouillés (technique, extérieur, confinement), boîte mystère difficile d'accès (arme
puissante au hasard), objectif au fond du complexe (pic de menace), zone d'extraction + victoire.

## Règles du propriétaire
Tout en français. Tout original (noms, carte, sons ; jamais de noms ou objets d'un autre jeu). Armes 1940 réelles.
Il joue sur un PC portable sans carte graphique : garder le jeu léger. Avancer étape par étape et attendre sa
validation.
