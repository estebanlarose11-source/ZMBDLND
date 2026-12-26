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
6. Personnages : `tools/humains.py`, `tools/infectes.py` (Microsoft Rocketbox, MIT). Quartiers : fabriqués par un outil retiré avec la
   version Unreal (résultat dans `assets/quartiers` et `data/quartiers.json` ; outil et sources : commit `d05192a`).
   Voix : `Doublage/textes.py` → `Doublage/produire.py` → `tools/voix.py`.
7. Vitesse (version 16, PC visé : GTX 1050 Ti 4 Go, disque dur) :
   - **À-coups en jeu** : `sh tools/fluide.sh main.gd:_process melee.gd:tick …` joue calme / sprint / tir / couteau / combat et dit les pires lignes (chronomètres posés sur une copie). Règle : **jamais de `load()` pendant la partie** (disque dur) ; `ResourceLoader.load_threaded_request` ou préparé au menu
   - `tools/fluide.py` (après l'export) : textures de 256 points dans le .pck, le reste dans `TheLastBreath-hd1.bin` / `-hd2.bin`, lu
     pendant la partie par `flux.gd` (le plus près d'abord, place limitée par qualité). Le .pck est rangé dans l'ordre du lancement
     (`tools/ordre.sh` → `tools/ordre.txt`, à refaire quand on ajoute des objets) et `precharge.gd` le lit d'un trait.
   - `garde.gd` : les longs calculs du chargement, faits par `windows.sh` (`--garde`) → `data/garde/` (pas dans le dépôt).
   - Shaders compilés à l'export (xvfb + mesa-vulkan-drivers). Ceux des matières faites par le code : `ZB_MATIERES=1` pendant les
     essais les note dans `data/matieres/` ; le reste : `tools/shaders.sh` puis copie dans `tools/shaders/`. À refaire si on en ajoute.
   - Ne pas libérer une matière remplacée pendant le chargement : `Mat.retenir` (sinon le jeu attend toute la carte graphique).
   - Qualité choisie d'après la carte (`g.gd` : `qualite_conseillee`), finesse de l'image ajustée en jouant (`main.gd` : `_fluidite`).
   - Essais et photos sur le jeu exporté : `tools/essais_pck.gd`, puis `ZB_ESSAIS=…/essais.pck` et `--hd=<dossier>` ; `ZB_FLUX=1` : bilan.
   - Voix : Ferrand × 0,89 et Pilote × 0,92 en hauteur (ffmpeg, sur les .ogg) ; à refaire si `tools/voix.py` les refabrique.
8. Version 18 :
   - **Réglages** : `data/reglages.json` (`G.reg(famille, nom)`), avec une aide par famille. Un `reglages.json` posé à côté de l'exe passe
     devant ; l'installateur y met `reglages-exemple.json` à renommer.
   - **Murs** : après un changement de décor, `-- --traverse --quality=0 --part=0..3` (avec le rendu, 4 fois 20 s ; doit dire 0 ou presque ; `--ecrire`
     complète `data/bouche.json`), `-- --traverse --fuites` et `-- --traverse --fonce` (sans écran ; 0 sorti dans le complexe).
   - **Vitres** : `-- --vitres` (avec le rendu) refait `data/vitres.json` ; `-- --casse` tire dans toutes.
   - **Maisons du bourg** : `assets/bourg` (Lost Gecko, CC BY) ; `python3 tools/bourg.py` → `data/bourg.json` ; `--ancien-bourg` : les anciennes.
   - **Tas dans les rues** : `encombre.gd`, quantité `ville.encombre` ; `-- --tas` donne leur place.
   - Photos `--vite` : les lampes sont éteintes ; pour juger la torche, sans `--vite` (4 min).
   - `compte:Batiments` et `mesure:0` dans `--vues` : ce qui coûte à dessiner.
9. Chapitre 2 (construit la nuit du 23 décembre 2026, **dans le menu et l'installateur depuis la version 19**, à sa demande) :
   - Lancer : `godot --path godot res://scenes/aero.tscn` (`-- --quality=2`). Code : `scripts/aero/` (`lieux/` = les bâtiments, `histoire.gd` = les
     17 étapes, `scenes.gd` = les cinématiques, `voiturette.gd`, `reseau_aero.gd` = à deux, `sauvegarde_aero.gd` = son propre fichier).
   - Essais sans écran : `res://scenes/aero.tscn -- --essai=histoire` (36), `portes` (30), `butin` (58), `route` (16), `sauve` (21) ; à deux :
     `--essai=duo_hote` et `--essai=duo_invite` en même temps avec `ZMB_DUO=<dossier vide>` (35 et 33). `--essai=carte` refait la petite carte.
   - Images : `-- --photos=<liste.json>` (`tools/aero/photos_jeu.gd`). Une seule image à la fois (10 Go de mémoire en rendu logiciel).
   - Changer de chapitre = relancer le jeu (`G.ouvrir_chapitre(n)`, `--chapitre=2` ; un chapitre à la fois en mémoire). Le dernier chapitre
     ouvert est retenu (`user://chapitre.txt`, `G.chapitre_voulu()`) ; raccourci « The Last Breath (chapitre 2) ». Écran titre : `chapitre`
     dans `hud.gd` / `hud_aero.gd`. Fin du chapitre 1 gagnée : bouton « Continuer : chapitre 2 ». Records et sauvegardes séparés. À deux, il
     faut être dans le même chapitre (`reseau.version()`). Essai : `--essai=chapitre` (5).
   - Export : `tools/ordre_aero.txt` (ordre de lecture, fait par `tools/ordre.sh`), morceaux `suite` de `data/hd.json` lus au lancement
     (`Precharge.start(2)`), matières par `ZB_MATIERES=1` pendant un essai. **Limite : l'installateur doit rester sous 2 147 483 648 octets**.
   - Reste : les voix (sous-titres seulement), l'essai de vitesse sur la GTX 1050 Ti (3 000 à 4 500 dessins par image à l'hôtel et au
     terminal 1).

10. Version 20 : `final.gd` (vagues de l'hôtel, épaves, balisage), `missions_aero.gd` (dix quêtes), `suiveur.gd` (Lina, Rex), `camion.gd`,
   `epave.gd`, `lieux/quetes.gd` (décor ajouté, bâti en dernier : ne pas changer les tirages `M.alea` des autres lieux). Les sauvegardes de la
   version 19 sont converties (`sauvegarde_aero.gd`, `v: 2`). Essais : `--essai=quetes`, `boum`, `passage`, `histoire`.

11. Version 21 : arrêt du chargement à 47 % (des textures de Lina n'étaient pas dans le paquet). `tools/presets.py` fait maintenant la liste
   complète, et `tools/windows.sh` essaie le paquet exporté **depuis un dossier vide**, pour les deux chapitres.
12. Version 22, les gels (« ça bloque quand on change d'arme, à la première porte, au laboratoire ») :
   - Cause : la carte graphique préparait ses programmes au premier affichage de chaque matière et à chaque nouveau mélange de lumières.
     `scripts/chauffe.gd` les fait tous préparer derrière l'écran de chargement, puis `veilleuses()` / `_veilleuse_loin()` gardent toujours le même
     mélange de lumières. **Ne jamais cacher le soleil** (`visible = false`) : énergie à 0 et aucun calque (`act2.gd`, `aero/ciel.gd`).
     Une nouvelle matière, arme ou créature apparue seulement pendant la partie doit être montrée dans `_tout_pret` (`main.gd`).
   - Le ciel ne lit plus la lumière du soleil (`sky_out.gdshader` : `soleil`, `soleil_c`) et le soleil est en `SKY_MODE_LIGHT_ONLY` : sinon tous les
     reflets sont recalculés à chaque changement.
   - Fluidité automatique (`_fluidite`) : ne baisse qu'après deux mesures lentes, remonte rarement, et garde la taille trouvée (`G.settings.cran`).
   - `flux.gd` : pendant la partie, une grande texture toutes les deux images au plus.
   - Mesure : `-- --gels` (et `--chapitre=2`) fait le tour des armes et des lieux et compte les préparations (`tools/essai_gels.gd`).
     PC léger : 372 → 8 au chapitre 1, 5 au chapitre 2. Mode normal : il ne reste que des versions refaites en arrière-plan, sans arrêter l'image.
13. Version 23, le mouvement :
   - `scripts/mouvement.gd` + `shaders/flou_mvt.gdshader` : flou de mouvement en un passage sur l'image finie (jeu normal et PC léger), caché
     quand on ne bouge pas (aucun coût), peu en visant, jamais à cause du recul ; l'arme ou le véhicule vu de derrière reste net.
   - `weapons.gd` `_tenir` : un ressort entraîne l'arme derrière le regard, le pas et le souffle. **La caméra, elle, ne tremble toujours pas.** En
     visant, tout tourne autour de l'œil (les mires restent alignées) et la balle part là où elles pointent (`decalage`, `aim_basis`).
   - `voiturette.gd` `camera` / `main_aero.gd` `_regard` : vue libre derrière le véhicule, elle revient derrière après 1,6 s en roulant ; touche du
     couteau (RB) : passer sur le siège. Julien au volant : `_faire_pilote`, préparé au chargement.
   - Réglages dans les options : « Flou de mouvement », « Mouvement de l'arme en visant ». Essais : `-- --mouvement` et `--essai=mouvement` ;
     images : `-- --mvt` et `--essai=vues`.
   - Optimisation de cette version : (1) la grille des chemins des infectés est préparée au chargement et refaite **case par case**
     (`Grid._build_mask`, `_touche`) : 1 100 ms → 43 ms à la première image du chapitre 1, et plus d'arrêt à la porte du bowling ; ne plus
     appeler `Grid._prev.clear()` pendant la partie. (2) les versions simplifiées des maillages se calculent sur d'autres fils
     (`Occ.alleger`) : avant, 0,2 à 0,7 s d'arrêt quand on quittait vite le menu. `ZB_QUI=1` avec `-- --gels` dit quel script est lent.

**À chaque version (demandé par le propriétaire) : refaire l'optimisation.** `-- --gels` dans les deux chapitres et les deux modes, temps de
chargement comparé à la version d'avant, tous les essais, puis seulement publier.

## Les deux branches (23 décembre 2026, à sa demande)

- `claude/cool-allen-rdsu7i` : **le jeu entier** (code, modèles, documents). C'est ici qu'on travaille. **Ne jamais la supprimer.**
- `main` : seulement de quoi installer (`telechargement/TheLastBreath-installation.exe`, `version.json`, README, crédits). À chaque nouvelle
  version, y remplacer l'installateur et monter `build` et `date` dans `telechargement/version.json` : les jeux déjà installés
  l'annoncent dans leur menu.
- Son jeu de braquage est ailleurs : dépôt `bling-casino`, branche `claude/pensive-allen-k9sq45`. Ne pas y toucher.
