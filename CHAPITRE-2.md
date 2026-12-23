# Chapitre 2 · « Le Pont aérien »

Suite directe du chapitre 1. Nouvelle carte (un grand aéroport), nouvelle ambiance. À la fin, on décolle : départ du chapitre 3.

**État (23 décembre 2026)** : **dans le jeu depuis la version 19**, à la demande du propriétaire : ligne « Chapitre 2 : Le Pont aérien » du menu,
raccourci « The Last Breath (chapitre 2) », ou bouton à la fin du chapitre 1. Dans le projet : `godot --path godot -- --chapitre=2`.
Les voix n'existent pas encore (sous-titres seulement).

Plan demandé le 22 décembre : **plus de camp de quarantaine** (remplacé par le dépôt des voiturettes électriques) ; **crash de
l'hélicoptère à l'autre bout du site** ; **Satellite** avec butin, petite boîte mystère et courte scène ; **hôtel des survivants
au-dessus du Terminal 2**.

## Le chemin

```
 CRASH DE L'HÉLICO ──► FRET ──► ZONE DES VOITURETTES ──► ROUTE VERTE SUR LE TARMAC ──► SATELLITE ──► TERMINAL 2
 (nord-ouest)          arme     clé, voiturette          1,3 km en voiture              butin, scène    pharmacie
                                                                                                          │
 DÉCOLLAGE ◄── HANGAR 3 ◄── CARBURANT ◄── TOUR (VIGIE) ◄── SOUS-SOLS DU TERMINAL 1 ◄── HÔTEL AU-DESSUS ◄──┘
 (piste nord)  petit avion   60 s de siège  radio            courant, laboratoire         du terminal 2
```

| Étape | Objectif | Lieu | Heure |
|---|---|---|---|
| 1 | Aider Élise, trouver une arme au fret | crash, fret A | 18 h 20, coucher du soleil |
| 2 | Rejoindre le dépôt, prendre une clé, monter dans une voiturette, suivre la route verte | dépôt, tarmac | 18 h 40 |
| 3 | Traverser le Satellite | Satellite | 20 h, la nuit tombe |
| 4 | Rejoindre le Terminal 2, soigner Élise à la pharmacie | Terminal 2 | 20 h 40 |
| 5 | Prendre l'ascenseur de l'hôtel, parler au chef des survivants | hôtel Le Zénith | 21 h |
| 6 | Remettre le courant, trouver le dossier d'Élise | sous-sols du Terminal 1 | minuit |
| 7 | Rallumer la radio de la tour | vigie, 70 m de haut | 2 h |
| 8 | Remplir les jerricans, les porter au petit avion, décoller | carburant, hangar 3, piste | aube |

## L'histoire

- L'hélicoptère de l'extraction arrive au-dessus de l'aéroport ; **la pilote a été mordue avant de décoller** et ne l'a pas dit.
  Il s'écrase au bout de la piste nord. **Camille et Marc meurent.** Élise a la cuisse ouverte par la tôle. Roussel n'y est pour rien.
- **Au Satellite**, Élise voit de la lumière à toutes les fenêtres au-dessus du Terminal 2 : des vivants.
- **À l'hôtel**, une quarantaine de survivants menés par **Yves Kerven**, ancien contrôleur aérien. Il laisse entrer Julien,
  pas Élise : elle saigne. Il propose un marché : le dossier médical d'Élise contre un petit avion qui vole encore.
- **Au laboratoire** : exposée trois fois, jamais infectée. **Élise est immunisée** ; le vaccin de la mallette vient de son sang.
- **Kerven** s'excuse, reste à la tour avec les siens pour allumer la piste et parle à Julien et Élise jusqu'au décollage, à l'aube.

## Les lieux, le butin

Tout se visite : 98 avions posés comme sur le plan (3 cabines ouvertes : portes B2, D2 et S04), 2 terminaux, 5 jetées, 2 sous-sols,
hôtel sur 3 niveaux, tour. Environ 3 200 vitres cassables. « Fouilles » = valises, comptoirs, casiers, distributeurs.

| Lieu | À voir | Fouilles | Armes et objets | Infectés |
|---|---|---|---|---|
| Crash de l'hélico | épave, feux, traînée de terre | 2 | trousse, munitions | 5 au loin |
| Fret A et B | rayonnages de 8 m, conteneurs | 4 | SPAS-12 (fret A) | 16 |
| Dépôt des voiturettes | 3 rangs d'auvents, bornes, atelier, bureau | 6 | pied-de-biche, clé des navettes | 14 |
| Tarmac | avions, camions, bagages, route verte | 68 | munitions dans les valises | 161 |
| **Satellite** | jardin intérieur, kiosques, salles d'attente | 39 (25 valises) | **Scorpion, Desert Eagle**, batte, machette, **petite boîte mystère** | 38 |
| Terminal 2 | hall ouvert au ciel, pharmacie, boutiques | 58 | soins | 36 |
| Terminal 1 | comptoirs, tableau des départs, boutiques | 49 | munitions | 38 |
| 5 jetées (A à E) | salles d'embarquement, passerelles | 20 chacune | munitions, soins | 20 chacune |
| Sous-sol 1 | bagages, vestiaires, sûreté, laboratoire, archives | 27 | AK-74 | 54 |
| Sous-sol 2 | bagages, sûreté, réserve effondrée | 23 | M4 | 54 |
| Hôtel Le Zénith | hall, restaurant, dortoir, infirmerie, 28 chambres, terrasse potager | 20 | club de golf | aucun (refuge) |
| Tour | hall, vigie | 2 | fusil de précision | 5 |
| Pompiers | caserne, camions | 1 | Saïga, hache | 4 |
| Hangars 1 à 3 | avions en réparation | 12 | clé anglaise | 20 |
| Gare, parking, bureaux | navette, voitures | 8 | | 33 |

Fouiller donne : bandages, munitions, piles, bouteilles, objets à troquer, comme au chapitre 1.

## La scène du Satellite

Déclencheur : cercle de 9 m devant les baies vitrées de l'est (repère `vue_t2` : x −370,7 · z 70,9 · étage 5,2 m), à l'étape 3, une seule
fois, dès qu'aucun infecté n'est au contact. La scène dure une vingtaine de secondes : Élise appelle Julien, il éteint sa lampe, plan long sur
les fenêtres éclairées au-dessus du Terminal 2, « Des survivants ! ». Les infectés attendent. Ensuite : objectif **Terminal 2**.

## Les voiturettes

- Conducteur + 1 passager (deuxième joueur en duo, ou Élise). 34 km/h au plus, marche arrière 11 km/h.
- 5 au dépôt, dont 3 chargées (voyant vert) ; d'autres au Satellite, à la tour (2), au carburant et au hangar 2.
- **Route verte** : 1,3 km, du dépôt au Satellite puis à la tour ; 9 m de large, sans obstacle, plots lumineux tous les 25 m.
- Passage minimum 1,6 m ; marche de 40 cm au plus ; **interdites dans les bâtiments** (terminaux, Satellite, hôtel, tour, cabines).
- À plus de 11 km/h, elles renversent les infectés ; le bruit en attire d'autres.
- À deux : l'un conduit, l'autre monte à côté (il peut regarder autour et tirer) ; Élise passe à l'arrière.

## Idées écartées par le propriétaire (ne pas reproposer)

Centre de tri dans une vallée thermale avec barrage ; port en quarantaine avec marées et Roussel qui enlève Élise ;
préquelle « La Nuit zéro » ; « Contaminé » ; « La Route » ; campagne en canicule (champs de maïs, ferme, village en
fête) ; Roussel allié ou Roussel cause de l'accident.

## Où c'est dans le projet

`godot/scenes/aero.tscn` · `scripts/aero/` : `monde.gd` (construction), `lieux/` (un fichier par lieu), `meubles.gd` (rayons, affiches, grandes
salles garnies), `histoire.gd` (étapes), `scenes.gd` (cinématiques), `voiturette.gd`, `envol.gd` (décollage), `ciel.gd` (heure et lumière).
Répliques : `data/aero.json`. Essais : `-- --essai=histoire|portes|route|butin|carte|liste|objets`. Photos : `-- --photos=<liste.json>`.
Maquette 3D du plan : `maquettes/aeroport/`.
