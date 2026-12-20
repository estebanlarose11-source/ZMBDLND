# Ce qui reste à faire — ZMBLAND · La Brèche (Unreal Engine 5)

Le jeu est désormais **100 % Unreal Engine 5** (décision du propriétaire du 19 décembre 2026), branche **`ue5`**.
L'ancienne version et tout son historique de travail sont rangés dans **`historique/`** (rien n'est perdu :
voir `historique/GODOT-AVANT.md`). Plan technique : `unreal/MIGRATION.md` ; modèles et textures :
`unreal/ASSETS-UE5.md`, `unreal/ASSETS-LISTE.csv` ; ce que la direction artistique doit fournir :
**`unreal/MANQUANTS.md`**.

Méthode : Claude écrit le C++ et les scripts Python sans pouvoir lancer Unreal ; le propriétaire compile et joue
sur son PC (GTX 1050 Ti), renvoie erreurs, journal (`unreal/ZMBLAND/Saved/Logs/ZMBLAND.log`) et captures. La
direction artistique (modèles, textures, animations, effets) est faite par le propriétaire avec ChatGPT.
Un lot n'est coché qu'après un essai réussi chez le propriétaire ([~] = écrit et poussé, en attente d'essai).

Règles du propriétaire (toujours valables) : 100 % réaliste ; tout en français et original (pas de marque, pas de
nom d'un autre jeu, pas de personne réelle ; vrais noms d'armes permis, l'action se passe en 2026) ; pas de pluie en
ville ; modèles CC BY ou CC0 seulement, crédités dans `CREDITS.md`, pas de low-poly ; le Dr Henri Valcourt est un
homme ; pas d'arme à impulsion, à acide ni de lance-scie ; la caméra ne tremble jamais (ni secousse, ni balancement,
ni respiration) : seuls le recul et la chute à la mort la font bouger.

## Les lots Unreal

- [~] **U0. Socle** : projet `unreal/ZMBLAND` (module C++, Lumen, Nanite, ombres virtuelles, Enhanced Input créé dans
  le code), `ZCoord` (repère des données de la carte → Unreal), données JSON (`UZDataSubsystem`), registre des modèles
  par identifiant avec repli (`UZAssetsSubsystem`, `assets_ue.json`, 314 identifiants), mode de jeu qui pose le joueur
  au départ du sas (game.json START), joueur (marche 4,2 m/s, sprint 6,4 m/s, endurance 8 s / 7 s, saut, lampe à piles
  6 min), script `zmb_setup_projet.py` (dossiers, carte `L_LaBreche`, éclairage dynamique).
- [~] **U1. La carte** : `unreal/Import/Carte` (89 morceaux de décor en glTF, 166 modèles, 1 107 poses, groupes
  d'instances, lumières, `layout_ue.json`) et `unreal/Import/Textures` (186 textures) ; `zmb_import_carte.py` crée
  `M_ZMB_Surface` et une instance par matière, importe, active Nanite, pose tout, puis applique les textures PBR du
  pack V4 (`zmb_textures_v4.py`) et importe les documents (`zmb_import_documents.py`). Les portes, les corps et les
  armes des caches ne sont plus dans le décor : ce sont des acteurs C++ (lot U7). **Relancer l'import de la carte.**
- [~] **U2. Le joueur complet** : santé, endurance, souffle retenu à la lunette, lampe qu'on secoue (T), pas qui
  s'entendent, cœur sous 50, chute de la vue à la mort ; sons `UZAudioSubsystem` (262 sons dans `unreal/Import/Sons`,
  import `zmb_import_sons.py`) ; HUD provisoire `AZHUD`.
- [~] **U3. Les armes** : `UZWeaponComponent` (calibres, chargeurs comptés, garnir, fusil à pompe cartouche par
  cartouche, usure et enrayement, balles qui traversent, 2 armes longues + 1 de poing). Reste : armes et bras animés
  (assets), impacts et douilles en Niagara (U11).
- [~] **U4. Les zombies** : `AZZombie` (vue, ouïe, erre / va voir / chasse au navmesh, frappe, titube, ragdoll) ;
  population fixe (H8) : `population.json`, `UZPopulationSubsystem`. Reste : zombies spéciaux (U11), Anim Blueprints
  quand les modèles animés arrivent.
- [~] **U5. Le sac** : `UZInventoryComponent` (grille 6 × 4, `sac.json`) et `UZSacWidget` (écran dessiné en code,
  flou, glisser-déposer, clavier et manette). Onglets Carte et Quêtes : U10b. Reste : icônes dessinées (assets).
- [~] **U6. Les blessures** (H6) : `UZWoundsComponent` (plaies, jambe, morsure et infection ; bandage, attelle, dose ;
  H / croix bas) ; console `zmb.dieu 1`.
- [~] **U7a. Portes, fouille, caches, documents** : `UZMondeSubsystem` lit `Content/Data/jeu.json` (10 portes,
  79 points de fouille, 3 corps posés, 12 armes, 18 documents) et pose les acteurs : `AZDoor` (badge, digicode avec le
  code tiré à chaque partie et écrit dans un document, pied-de-biche 2,6 s bruyant, pince 1,8 s, portes secrètes),
  `AZSearchSpot` (fouille maintenue, cadenas à couper, tables de butin, objets d'accès, documents rangés),
  `AZCorpse`, `AZGunPickup` (armes sur les morts et dans les caisses, échange d'arme), `AZDocument` et l'écran de
  lecture `UZDocWidget` ; E / X de la manette (X recharge quand il n'y a rien devant soi), ligne d'aide, barre de
  maintien, petits repères pâles de près. À essayer sur le PC.
- [x] **U7b. Troc, butin des zombies, dictaphones** : fait en C++, à essayer sur le PC (README, étapes 29 à 31) :
  `AZTroc` (porte du gymnase : frapper, le code 4071, puis troquer) et l'écran `UZTrocWidget` (troc.json),
  `AZLootDrop` et `UZMondeSubsystem::ZombieKilled` (munitions, piles, trousse), dictaphones joués et sous-titrés
  (`AZHUD::Subtitle`). Les scènes figées du récit (`recit.gd` : campement du sas, barricade, bureau évacué, traînée
  de sang, dernier carré du métro, porte défoncée) sont déjà dans la carte exportée (groupe « recit » de
  `layout_ue.json`) ; les trois soldats du dernier carré sont les corps de `jeu.json` (`AZCorpse`).
- [ ] **U8. Progression** (`radio.gd`, `interphones.gd`, `quest.gd`, `act2.gd`, `quetes.gd`, `campagne.gd`) :
  - [x] **U8a.** `UZProgressionSubsystem` : les 28 étapes des 8 quêtes, l'état des quêtes (SaveGame), les 65 voix
    radio (`radio_<id>`, sous-titrées), l'objectif et son repère ; `AZInterphone` (18 bornes relevées par
    `unreal/Outils/interphones_jeu.py`, voyant, message, plan de la zone dans le HUD). À essayer (README 32 à 34).
  - [x] **U8b.** `AZPiece` (les 3 pièces, place tirée au hasard et sauvegardée), `AZArmoire` (mur du plan,
    emplacements, courant qui revient : néons du secteur C, veilleuses rouges éteintes, porte secrète « s1 »), pièces
    retirées du décor exporté (`unreal/Outils/retirer_pieces_carte.py`). Les distributeurs de sérums de l'ancienne
    boutique ne sont pas portés (plus d'argent depuis H2). À essayer (README 35 à 37).
  - [x] **U8c.** `AZSalleMachines` et `AZVanne` : 3 vannes (volant qui tourne, témoin vert), turbine (60 s, volant
    d'inertie, manomètres, gyrophares, son qui monte, bruit qui attire), grand portail, première sortie en ville.
    Pièces mobiles retirées du décor exporté (`unreal/Outils/retirer_mobiles_carte.py`). Restent pour U11 : les
    lampadaires et fenêtres de la ville qui s'allument quand le portail s'ouvre, les feux et gyrophares des véhicules.
    À essayer (README 38 à 40).
  - [x] **U8d.** `Monde/ZQuetesVille` : maison du Dr Henri Valcourt (deux habitants dans le bureau du fond, glacière
    du vaccin), pharmacien en blouse blanche qui erre avec la clé (abattu, il la lâche), portes de la réserve et de
    l'armurerie (deux battants qui tournent ; clé, code du survivant), stabilisant, machine de synthèse (90 s, vague de
    renfort, écran, voyant, flacon), plan des égouts, jerrican et groupe électrogène (3 projecteurs du camp), sas de
    dépôt. Renforts posés en cours de partie (`UZPopulationSubsystem::SpawnExtra`, `PickSpawn`). Objets retirés du
    décor exporté (`unreal/Outils/retirer_quetes_carte.py`). À essayer (README 41 à 43).
  - [x] **U8e.** Le souterrain (`souterrain.gd`), posé 40 m sous la ville (`unreal/Outils/decaler_souterrain.py` : caches,
    corps, armes, interphones, zombies descendus avec lui). Coque et décor fixe en morceaux de carte
    (`unreal/Outils/construire_souterrain.py` : collecteur et galeries voûtés, chambre des vannes, quais, voies,
    escalier, tuyaux, caillebotis, vanne, traverses, néons morts, plaques et affiches). La rame (portes arrachées,
    affiches remplacées), les bancs et le tourniquet (`preparer_modeles_souterrain.py`), 47 objets posés. En C++
    (`AZSouterrain`) :
    - les lumières, fixes ou qui grésillent ;
    - les néons allumés, l'eau et les inscriptions ;
    - les murs bas invisibles ;
    - les 4 passages avec fondu au noir (plaque scellée sans le plan) et les 2 sorties condamnées ;
    - l'état `Sous`, l'ambiance et les gouttes ;
    - le soleil, le ciel et la brume baissés dessous.

    À essayer (README 44 à 46). Manquent : la brume verte du bassin (effet), 7 modèles d'objets (voir
    A-ENVOYER-CHATGPT).
- [x] **U9. Refuges et sauvegarde** (H7) : `AZRefuge` (lits de camp de la salle forte et de la maison Valcourt,
  posés s'ils tiennent ; lit de la salle de soins ; radio du camp ; pas avec des zombies à moins de 14 m ; fondu au
  noir, endurance rendue). `UZSaveGame` et `UZSaveSubsystem` : les propriétés SaveGame du monde, de la progression, de
  la population (zombies tués, score), des armes, du sac et des blessures, plus la place, la vie et la pile du joueur.
  Reprise : la carte est rouverte et tout est remis en place avant le départ des acteurs. Les portes ouvertes se
  rouvrent. À la mort, on reprend au dernier refuge, ou on recommence sans sauvegarde. Console : `zmb.charger`,
  `zmb.sauver`. À essayer (README 47 à 49). L'écran de mort, le bouton « Continuer » (`Summary()`) et l'effacement à la
  victoire viennent avec U10 et U13.
- [ ] **U10. HUD, titre, pause, mort, carte, options, score** (`hud.gd`, `main.gd`).
  - [x] **U10a.** `UZMenuWidget` (dessiné en code, jeu flouté et arrêté derrière) :
    - écran titre (Continuer et ce que contient la sauvegarde, Normal, Compliqué, records) ;
    - pause (Échap, P, Start) : la quête en cours et ses étapes, reprendre au dernier refuge, recommencer, titre ;
    - options : sensibilités, axe inversé, champ de vision, luminosité, volume, sous-titres, qualité, plein écran ;
    - écran de fin : bilan, score, record du mode.

    `UZPartieSubsystem` : mode de jeu (zombies plus coriaces, rapides et forts en Compliqué, d'après game.json
    MODES), réglages et records gardés dans leur fichier, score. À essayer (README 50 à 52).
  - [x] **U10b.** Onglets Carte et Quêtes du sac. La carte vue de dessus est faite au lancement à partir des données
    (`Interface/ZCarte` : grille des bâtiments de ville.json, rues, salles du complexe), sans asset. Elle montre le
    joueur, l'objectif, les refuges (le dernier en vert vif), les bornes et les lieux. Elle sert aussi au plan des
    bornes d'interphone. L'onglet Quêtes liste les quêtes faites, les étapes de la quête en cours et les titres des
    suivantes. À essayer (README 53).
  - [x] **U10c+.** Mini-carte sous terre (correctif `MiniCarte/mini-carte.patch` de graphics-v3, intégré) : salles
    des égouts (vert grisé) et du métro (ocre), remontées en carrés verts, nom ÉGOUTS / MÉTRO dessous ; le losange de
    l'objectif hors cadre garde le bon cap (bord du cadre sur la droite joueur-objectif). À essayer (README 57).
  - [x] **U10c.** Le HUD au propre (`AZHUD`, style de l'écran du sac, texte net en police Slate) : vie, souffle,
    lampe et soins en bas à gauche, arme en bas à droite, objectif en haut à gauche, mini-carte en haut à droite
    (ZCarte). L'ancien « VOUS ÊTES MORT » est retiré. À essayer (README 54).
  - [x] **U10d.** Options > **Touches du clavier** : 17 actions (déplacements, courir, sauter, tirer, viser,
    recharger, utiliser, lampe, secouer, soigner, sac, armes 1 à 3), on choisit l'action puis on appuie sur la
    nouvelle touche ou un bouton de la souris ; une touche déjà prise est échangée ; « Touches d'origine ». Échap, P,
    ², la molette et la manette ne changent pas. Les touches sont gardées avec les réglages et refaites tout de
    suite (`AZPlayerCharacter::RebuildKeys`) ; le HUD, l'aide de l'écran titre et les messages les écrivent.
    Volumes **des ambiances** (égouts, métro, gouttes ; `UZAudioSubsystem::Ambiance`, `PlayAmbAt`) et **des voix**
    (radio, interphones, dictaphones). À essayer (README 55).
- [ ] **U11. Bruit, peur, ville vivante, horde, rayons, effets Niagara, zombies spéciaux, objets à lancer**
  (`bruit.gd`, `peur.gd`, `vivant.gd`, `horde.gd`, `rayons.gd`, `fx.gd`, `speciaux.gd`).
- [ ] **U12. Établi et armes bricolées** (sans impulsion, acide ni lance-scie) (`craft.gd`, `bricole.gd`).
- [ ] **U13. Colosse, extraction, fins** (`extraction.gd`, `campagne.gd`).

Les scripts cités sont la **référence** de l'ancienne version pour les systèmes pas encore écrits en C++ (rangés
dans `unreal/A-PORTER/scripts/`, rien ne les appelle) ; chacun sera supprimé quand son lot sera porté.

### Reprise après U10d (codex/reprise-ue5, fusionnée dans ue5 le 20 décembre 2026)
Intégré : survie (barricades des portes), entraide (refuges aménagés : chargeur, poste de soins), alliés, coffre,
enquête, six quartiers, mini-golf, leurres (touche B), patrouille et rôles de zombies (rampant, hurleur, gonflé),
impacts localisés (bras arraché, jambes brisées), établi (5 recettes, 16 lieux). Les lots ci-dessus restent ouverts
tant que le jeu n’a pas été essayé.
**Écarté** : le départ en autocar avec cinq dénouements (`ZDepart`, `ZCombatFinal`, `ZFinale.h`). Il contredisait la
fin validée du chapitre 1 (Opération Cendres : piège de Roussel, Colosse, extraction par les airs) et le début du
chapitre 2 (crash de l’avion sanitaire, voir `CHAPITRE-2.md`). Il reste lisible dans l’historique (commit 68cea66).

## Ensuite : la refonte survival-horror (en C++)

- [ ] **H9. IA zombie** : attirés par la lampe, repas sur les corps (on peut les contourner), pistage sonore de loin.
  - [x] Discrétion et poursuite (correctif `Furtivite/h9.patch` de graphics-v3, intégré et relu) : seul le faisceau
    de la lampe dirigé sur un zombie allonge sa vue (13 → 22 m) ; éclairé de dos, il se tourne et vient voir ;
    en poursuite, il va à la dernière place où il a vu le joueur (contrôle de vue toutes les 0,18 à 0,28 s), cherche
    après 2,5 s sans le voir, et un bruit déplace sa recherche ; durée de recherche selon la distance du bruit ;
    coups arrêtés par une cloison (canal Visibility) ; repas seulement sur un corps au même étage. Ajout de Claude :
    touché sans le voir (balle à travers un mur), il va d'abord là où était le joueur. `Zombies/ZFurtivite.h`
    (tests hors moteur passés). À essayer (README 57).
  - Décision du propriétaire, aucun faux mort.
- [ ] **H10. Démembrement fonctionnel** : jambes → rampe, bras → ne saisit plus (os `thigh`, `calf`, `upperarm`,
  `lowerarm`, `head` dans les squelettes).
- [ ] **H11. Horde errante** : un groupe de vrais zombies qui parcourt les rues, attiré par le bruit, qu'on contourne.
- [ ] **H12. Barricades** : fermer une porte et la bloquer avec un meuble ; les coups la cassent peu à peu.
- [ ] **H13. Histoire** : Julien Mercier, qui cherche sa sœur Élise (laborantine de Valcourt) ; Roussel ambigu ;
  Dr Henri Valcourt (dictaphones redits) ; `HISTOIRE.md` réécrite.
- [ ] **H14. PNJ et choix** : Marc Delacroix (pharmacien, troc), Camille Moreau (blessée : la soigner, l'emmener ou
  non), les pillards de Benoît « le Borgne » Vance (réagissent au bruit et à la vue, tirent, parlent).
- [ ] **H15. Fins multiples** : extraction seul, avec un survivant, sacrifice, révélation de la vérité.
- [ ] **H16. Son et mise en scène** : souffle lié au stress, musique seulement en
  danger critique, coupure de courant à l'hôpital, zombie contre une vitre, scènes courtes (Sequencer : début,
  arrivée au camp, fin), voix distinctes.
- [ ] **H17. Temps de chargement** (à la fin, quand tout est en place) : mesurer sur le PC du propriétaire, cache de
  shaders (PSO), chargement en fond (World Partition / streaming).
- [ ] **H18. Animaux infectés** (fiche `GraphicsV3/ANIMAUX_INFECTES.md`) : rares (un à la fois, environ un pour vingt
  infectés), deux fois plus résistants. D'abord un chien de garde infecté dans le périmètre militaire (griffes sur le
  béton avant de le voir, plaques osseuses à l'épaule, il gronde avant de bondir, esquive de côté). Plus tard :
  sanglier cuirassé, cerf muté. Jamais près d'un refuge. Il faut des modèles et animations de quadrupèdes réalistes.

## Essais chez le propriétaire

Les étapes pour compiler et essayer sont dans `unreal/README.md`. Retours attendus : erreurs de compilation
(fenêtre « Liste d'erreurs » de Visual Studio), `Saved/Logs/ZMBLAND.log`, captures.
