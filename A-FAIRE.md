# Ce qui reste à faire — The Last Breath (avant : ZMBLAND) · chapitre 1, La Brèche (Godot 4.8)

**Décision du propriétaire du 21 décembre 2026 : le jeu se fait dans Godot** (dossier `godot/`). La version
Unreal a été retirée du dépôt le 23 décembre 2026, à sa demande (elle reste dans l'historique git, commit `d05192a`).

Règles du propriétaire (toujours valables) : 100 % réaliste ; tout en français et original (pas de marque, pas de
nom d'un autre jeu, pas de personne réelle ; vrais noms d'armes permis, l'action se passe en 2026) ; pas de pluie ni de
neige en ville ; modèles CC BY, CC0 ou MIT seulement, crédités dans `CREDITS.md`, pas de low-poly ; le Dr Henri Valcourt
est un homme ; pas d'arme à impulsion, à acide ni de lance-scie (la tronçonneuse, oui) ; la caméra ne tremble jamais : seuls le recul et la
chute à la mort la font bouger ; la vue reste nette et dégagée quand on tire ; pas de quadrillage sur la carte ;
personnages aux vrais visages ; plusieurs voix, et la voix de Julien quand il réagit.
**À chaque mise à jour, refaire l'optimisation en même temps** (26 décembre 2026) : chargement rapide, aucun gel, aucun petit bug. Donc avant
de publier : `-- --gels` dans les deux chapitres et dans les deux modes, temps de chargement comparé, et tous les essais.

## Chapitre 1

- [x] Histoire complète : complexe, bourg, survivants, Élise, le piège de Roussel, le Colosse, l'extraction,
  Opération Cendres, l'épilogue (`cendres.gd`, `extraction.gd`, `cine.gd`, `cabine.gd`)
- [x] Six quartiers, 45 bâtiments, 180 fouilles, bijouterie, mini-golf à trois trous (`quartiers.gd`)
- [x] Compagnons : Camille, Marc, Inès, Sami, Hubert (`equipe.gd`) ; 19 infectés réalistes (`tools/infectes.py`)
- [x] Survie : barricades, refuges aménagés, coffre partagé, patrouilles, leurres, blessures, troc, établi
- [x] Mains visibles : fouiller, clouer, se soigner (`mains.gd`)
- [x] Corps à corps : douze armes à trouver, membres et têtes arrachés, tronçonneuse dans le coffre du bijoutier
  (`melee.gd`, `chaine.gd` ; essai `-- --club --armes`)
- [x] Clubhouse du mini-golf : butin, Hubert le golfeur, son salon fermé (`club.gd` ; essai `-- --club --lieu`)
- [x] Obstacles à leur vraie taille : `tools/serres.gd` (`-- --serres --quality=0`, avec le rendu) refait
  `data/serres.json` ; à relancer dès qu'on déplace un mur, un meuble ou une épave
- [x] À deux : même réseau, ou chacun chez soi avec un code (`reseau.gd`, `internet.gd` ; essai `-- --net=hote|invite`)
- [x] Voix : 587 répliques (`Doublage/produire.py`, puis `godot/tools/voix.py`) ; on peut parler aux survivants
- [x] Version 15 : plus de 60 vrais modèles Sketchfab à la place des objets faits par le code (`tools/sketchfab/objets.mjs`,
  `modeles.gd` ; liste dans `OBJETS-SANS-SKETCHFAB.md`)
- [x] Version 16 : chargement rapide et jeu fluide pour son PC (**GTX 1050 Ti, disque dur, pas de SSD**) ; « PC léger » vise une
- [x] Version 17 (22 décembre 2026, ses essais : « ça bug quand je tire, sprinte, donne un coup de couteau ») : voix de Julien, morceaux d'infectés, armes blanches et butin lus d'avance ou sur un fil à part (gels de 0,2 à 0,6 s) ; textures limitées à 1 024 points en BASSE et MOYENNE et créées sur le fil de lecture (`flux.gd`) ; calculs allégés (chemins, fouille, infectés lointains) ; F3 donne les temps (carte, image, pire) ; boutons du côté de la souris acceptés comme touches (`G.SOURIS`)
  GTX 960 ; voix de Ferrand et du pilote rendues plus graves (elles ressemblaient à d'autres). Voir `REPRENDRE.md`, 7.
- [x] Version 18 (22 décembre 2026, sa liste après l'essai du chapitre 1) : murs et ordre des portes (`grid.gd` secteurs,
  `data/bouche.json`, essais `-- --traverse`, `--fuites`, `--fonce`), difficulté, munitions et butin, moins d'infectés, visée en
  sortant du sprint, torche, passage d'un lieu à l'autre préparé au chargement, coéquipier à terre, cinématiques à deux, **vitres qui
  cassent** (`vitres.gd`, `data/vitres.json`, essai `-- --casse`), **vraies maisons photographiées dans le bourg** (`bourg.gd`), façades
  vieillies et en relief, bennes / palettes / gravats dans les rues (`encombre.gd`). Tous les nombres : `data/reglages.json`.
- [ ] Essai du propriétaire sur son PC (GTX 1050 Ti, disque dur) : fluidité, difficulté, défauts à l'image

## Ensuite

- [x] Version 19 (23 décembre 2026) : le chapitre 2 est dans le jeu (menu, raccourci, suite du chapitre 1) ; fichiers Unreal supprimés
- [x] Version 20 (24 décembre 2026), à sa demande : dix quêtes au chapitre 2, journal (J) et repères à l'écran, voiturette près du crash,
  défense de l'hôtel, camion de pompiers, piste à dégager et à rallumer ; rayonnages du fret et bornes du dépôt en vrais modèles
- [x] Version 22 (25 décembre 2026) : l'arrêt du chargement à 47 % et les gels (arme, première porte, laboratoire)
- [x] Version 23 (26 décembre 2026), à sa demande : flou de mouvement (`mouvement.gd`, réglable), vue libre derrière la voiturette et le
  camion, l'arme vit quand on vise ou qu'on tourne (`_tenir` de `weapons.gd`, réglable), et l'optimisation refaite
- [ ] Chapitre 2 (`CHAPITRE-2.md`) : ses retours, les voix, la vitesse sur sa GTX 1050 Ti. À l'origine : le crash à l'aéroport
