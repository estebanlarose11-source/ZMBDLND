# ZMBLAND

Jeu de survie zombies en 3D à la 1re personne (manches, points, boîte mystère), pour PC avec manette Xbox ou clavier + souris.
Projet à part du casino SpinBet.

## Fabriquer le jeu

    npm i
    python3 tools/build.py          # → dist/zmbland.html (un seul fichier, s'ouvre en double-clic)
    python3 tools/build.py --dev    # sans minification

## La 3D (Blender 5.3, `pip install bpy`)

- `art/guns.py` : les armes modélisées (Thompson, M97, StG 44, BAR, MG42, double canon, PPSh-41, Le Fulgurant, couteau).
- `art/props.py` : modèles Poly Haven (CC0) → `assets/models/p_*.glb`, plus le Walther P38 et le Mosin-Nagant.
- `art/zombie.py` : le zombie (corps sculpté, squelette, 3 tenues, animations).
- `art/hands.py` : les bras du joueur. `art/env.py` : ferme, grange, cabane, puits, cimetière, arbres.
- `art/fetch.py` : télécharge les textures et modèles Poly Haven dans `art/src/` (non versionné).

## Essais

`?debug` (images/s + `window.__z`), `?nopost`, `?nobloom`, `?nomsaa`, `?lowgrass`, `?hd`.
Scripts Playwright dans `tools/` (`view.js`, `vm.js`, `zc.js`, `shot.js`, `eval.js`).
