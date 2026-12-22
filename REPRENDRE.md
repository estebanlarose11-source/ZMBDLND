# Reprendre le travail (pour Claude, dans une nouvelle conversation)

1. Lire `A-FAIRE.md` (règles du propriétaire et suivi) et `HISTOIRE.md`. Le jeu est dans **`godot/`** (Godot 4.8, GDScript).
2. `godot/assets/ph` n'est pas dans le dépôt : `cd godot && python3 tools/fetch.py`, puis `godot --headless --import`,
   `python3 tools/imports.py`, encore `--import`, et `python3 tools/catalogue.py`. Images fabriquées, pas dans le dépôt non plus :
   `python3 tools/emballages.py`, `python3 tools/decals.py`, `python3 tools/sfx.py`.
3. Essais sans écran (à passer avant chaque envoi, aucun raté, aucune SCRIPT ERROR) :
   `godot --headless --path godot -- --check`, `-- --histoire` (le chapitre joué du début à la fin), `-- --quartiers`.
4. Vraies images du jeu : `tools/photos.gd` (`--photos=<préfixe> "--vues=nom:x,z,cap,site,morts,geste;…"`). Sans carte
   graphique, utiliser `--rendering-method gl_compatibility` (Forward+ dépasse 13 Go de mémoire en rendu logiciel).
5. Version Windows : `sh tools/windows.sh` (modèles d'export 4.8 et makensis). **Toujours relancer `--check` sur le .pck
   exporté** (`--main-pack`) : le dossier `tools/` n'y est pas, un `preload` vers lui empêche le jeu de démarrer.
6. Personnages : `tools/humains.py`, `tools/infectes.py` (Microsoft Rocketbox, MIT). Quartiers : `tools/quartiers.py`.
   Voix : `Doublage/textes.py` → `Doublage/produire.py` → `tools/voix.py`.
