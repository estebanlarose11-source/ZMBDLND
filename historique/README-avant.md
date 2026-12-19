# ZMBLAND · La Brèche

FPS solo de survie zombies, **sans manches** : un complexe scientifique et militaire en brèche, une menace qui monte
en continu (temps + éliminations), et un but clair : descendre au fond du complexe, récupérer l'objectif et tenir
jusqu'à l'extraction. PC, manette Xbox ou clavier + souris. Projet à part du casino SpinBet.

## Stack

Three.js r160 (WebGL), modules ES assemblés par esbuild en un seul fichier `dist/zmbland.html` (modèles et textures
en base64 dedans : s'ouvre en double-clic, sans serveur). Modèles faits dans Blender (`art/`), textures Poly Haven (CC0).

    npm i
    python3 tools/build.py          # → dist/zmbland.html
    python3 tools/build.py --dev    # sans minification

## Les modules (`src/`)

| Dossier | Fichier | Rôle |
|---|---|---|
| `core/` | `engine.js` | rendu, qualité BASSE / MOYENNE / HAUTE, résolution automatique, post-traitement |
| | `assets.js` | liste des modèles et textures, chargement |
| | `input.js` | clavier, souris, manette → un seul état `I` |
| | `audio.js` | sons fabriqués (tirs, zombies, ambiance, alarmes) |
| | `events.js` | bus d'événements (`kill`, `hit`, `spike`, `zoneOpened`…) : les modules ne se connaissent pas |
| | `settings.js`, `util.js` | réglages gardés, petits outils |
| `world/` | `layout.js` | **la carte en données** : salles, zones, portes, obstacles, postes d'armes, bouches de sortie |
| | `grid.js` | grille de 1 m : collisions, tirs (DDA), champ de flux pour les zombies |
| | `map.js` | construit la 3D à partir de `layout.js` (éclairage précalculé, lampes, portes) |
| `game/` | `config.js` | **tous les réglages** : modes, courbes de menace, points, armes |
| | `director.js` | le directeur de menace (pas de manches) |
| | `zombies.js` | IA : sortie des grilles, champ de flux, séparation douce, anti-blocage |
| | `weapons.js` | tir (cadence planifiée, dispersion en disque, recul qui revient), rechargement, couteau |
| | `player.js`, `shop.js`, `state.js` | joueur, points / portes / postes d'armes, état de la partie |
| | `quest.js` | les 3 pièces cachées, l'inventaire, le mur du plan, le courant, les distributeurs de sérums |
| | `mystery.js` | la caisse mystère de la salle forte et Le Souffleur |
| `ui/` | `hud.js` | HUD, menus, écran de fin |
| `fx/` | `particles.js` | étincelles, fumée, sang, impacts |

Ajouter une salle, une porte ou un poste d'arme = une ligne dans `world/layout.js`. Changer la difficulté = `game/config.js`.

## La menace

`niveau = minutes × perMin + éliminations × perKill + pic`. Le niveau donne le nombre maximum de zombies en même temps,
le délai de réapparition (qui baisse sans passer sous un plancher), leurs PV et la part de zombies qui trottinent ou
courent (chacun un peu différent). Les pics (porte ouverte, plus tard boîte mystère, objectif, extraction) s'ajoutent
puis retombent. Les zombies sortent loin du joueur (13 à 48 m de marche), de préférence hors de sa vue.

## Essais

`?debug` (images/s, menace, `window.__z` : `startGame`, `startDemo`, `openAll`, `giveItems`, `powerNow`, `openSecretNow`,
`goTo('labo' | 'plan' | 'forte')`, `use`, `fire`, `spawn`, `die`, `bot`…), `?nomsaa`.
`node tools/play.js <sortie> start wait:5000 shot:nom …` (Playwright, voir l'en-tête du script).
L.ancienne version (campagne de nuit) est gardée dans `legacy/` pour mémoire (son code seulement : ses modèles et textures ont été retirés pour alléger le projet).
