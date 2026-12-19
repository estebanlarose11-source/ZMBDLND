# Trace de l'ancienne version (Godot 4) — ce qu'il y avait avant le passage 100 % Unreal

Le 19 décembre 2026, le propriétaire a décidé de passer le jeu **à 100 % sur Unreal Engine 5** et de retirer du
projet tout ce qui était propre à Godot. Rien n'est perdu :

- **Le dernier état complet** (Godot + Unreal ensemble) est le commit **`3dad0f1`** de la branche `ue5`
  (« Instantané avant le passage 100 % Unreal »). La branche **`main`** garde aussi la version Godot qui marchait.
- Pour revoir ou récupérer un fichier supprimé :

      git show 3dad0f1:godot/scripts/troc.gd            # lire un fichier
      git checkout 3dad0f1 -- godot/assets/rue/abribus.glb   # le remettre dans le dossier

- **La liste exacte, fichier par fichier**, de ce qui a été supprimé ou déplacé, avec la raison et l'endroit où il
  se trouve maintenant : **`historique/godot-fichiers.csv`** (1 713 lignes, s'ouvre dans un tableur, séparateur « ; »).
- Les anciens documents de travail sont gardés tels quels : `A-FAIRE-avant.md` (tout l'historique des demandes et
  des étapes faites, 1 563 lignes), `REPRENDRE-avant.md`, `README-avant.md`.

## Ce qu'il y avait

| Dossier | Contenu | Devenu |
|---|---|---|
| `godot/project.godot`, `main.tscn`, `export_presets.cfg`, `icon.png`, `.godot/` | le projet Godot 4.8 | supprimé |
| `godot/scripts/` (61 scripts `.gd`) | tout le jeu en GDScript | portés en C++ (lots U0 à U7a) → supprimés ; **24 pas encore portés → `unreal/A-PORTER/scripts/`** (troc, loot, recit, shop, radio, interphones, quest, quetes, campagne, refuges, sauvegarde, hud, main, g, bruit, peur, vivant, horde, rayons, fx, speciaux, craft, bricole, extraction) ; outils propres à Godot (film, occlusion, precharge, pbr, paint, miroir, audit_murs, grid) → supprimés |
| `godot/shaders/` (26 shaders) | ciel, eau, herbe, horde, flamme, lunette, HUD… | supprimés : à refaire en matériaux Unreal et Niagara (lots U10, U11) |
| `godot/tools/` (export vers Unreal, fabrication de sons, voix, documents, textures, scripts Blender et Sketchfab) | outils | supprimés : leurs résultats sont déjà dans `unreal/` (carte, sons, textures, documents, voix) |
| `godot/data/` (12 fichiers) | données du jeu | identiques dans `unreal/ZMBLAND/Content/Data/` ; `assets.json` (catalogue des modèles : source, auteur, licence) → `unreal/Import/Sources/catalogue.json` ; `precharge.json` supprimé |
| `godot/assets/` | modèles, textures, sons | modèles posés sur la carte → déjà dans `unreal/Import/Carte/modeles` (avec leurs textures) ; sons → `unreal/Import/Sons` ; textures → `unreal/Import/Textures` ; documents → `unreal/Import/Documents` ; **pas encore dans Unreal → `unreal/Import/Sources/`** (zombies animés, armes à la 1re personne animées, horde, corbeau, voix de la radio, dictaphones, polices, nature, kit, souterrain…) ; textures que Godot extrayait des `.glb` et fichiers `.import` → supprimés |
| `godot/installer/`, `telechargement/` | installateur Windows et paquet de textures de la version Godot | supprimés |
| `build/` (hors dépôt) | versions Windows exportées par Godot | supprimé |

Fichiers qui n'étaient **pas dans le dépôt** (téléchargés sur la machine de travail) et qui ont été effacés avec le
dossier : `godot/assets/ph/` (1,2 Go de modèles et textures Poly Haven en pleine résolution, CC0, retéléchargeables
sur polyhaven.com ; les versions utilisées sont déjà dans `unreal/Import/Carte` et `unreal/Import/Textures`),
`godot/assets/sfx/` (les sons d'origine, déjà convertis dans `unreal/Import/Sons`), les textures extraites par Godot.

Retirés aussi parce qu'interdits par le propriétaire : les modèles et les données du canon à impulsion, du pistolet
à acide et du lance-scie, et la caisse mystère (lot H3).

## La première version web (Three.js), retirée le même jour

Avant Godot, le jeu était une page web (Three.js, esbuild) : `src/` (le jeu en JavaScript), `legacy/`, `tools/`
(construction et essais Playwright), `art/` (scripts Blender et textures des zombies), `assets/` (modèles et
textures), `package.json`. Retirée à la demande du propriétaire (« supprime aussi »). Liste fichier par fichier :
**`historique/web-fichiers.csv`** (126 fichiers). Les 19 modèles de `assets/models/` (bras, anciennes armes,
caisses, barils) sont gardés à l'identique dans `unreal/Import/Sources/game/models/`. Le reste se récupère avec
`git show c6a89cc:<chemin>` (dernier commit qui les contient). La description de cette version est dans
`README-avant.md`.
