# ZMBLAND · La Brèche : l'histoire, étape par étape

## La carte agrandie (étape 14 bis) : proposée le 16 décembre 2026, validée, construite (morceaux a à f, 17 décembre 2026)

C'est l'histoire que le jeu suit aujourd'hui (`godot/scripts/radio.gd`, `quetes.gd`). Le plan vu de dessus est dans
**`HISTOIRE-carte-14bis.png`** (nord en haut, refait par `godot/tools/plan_carte.py`).

![Plan de la carte agrandie](HISTOIRE-carte-14bis.png)

### Le but
Une partie de **60 à 75 minutes** en Normal (aujourd'hui 30 à 45), sans agrandir la ville : on remplit celle qui existe
avec des **bâtiments où l'on entre**, un **souterrain**, **8 quêtes** au lieu de 5 et des **chemins plus durs**.
Enseignes sans marque (« PHARMACIE », « SUPERMARCHÉ »…), un seul niveau par bâtiment, intérieurs dessinés seulement quand
on est près.

### Ce qui change dans l'histoire
Le jeu d'aujourd'hui : on sort du complexe, on prend le vaccin chez la docteure Valcourt, on le livre au camp médical,
le Colosse sort des égouts, l'hélicoptère nous récupère. Avec la carte agrandie :
- **le vaccin n'est pas fini** : dans la glacière, Valcourt n'a laissé qu'une première dose. Il lui manque un
  **stabilisant** (à la pharmacie) et il faut finir la préparation au **labo de recherche de l'hôpital**, où elle
  travaillait avant l'évacuation ;
- **l'armée a fermé la ville en deux** : un **barrage** (béton, sacs de sable, barbelés) coupe toutes les rues devant
  le camp médical. Les soldats ont ordre de tirer sur tout ce qui approche, et **la horde** s'est entassée contre lui ;
- **la seule route vers le camp passe sous la ville** : les égouts, puis une station de métro fermée, qui ressort
  derrière le barrage. On y découvre d'où viennent les zombies des bouches d'égout (la brume de la Brèche coule dans
  les égouts), et c'est par là que le Colosse arrivera.

### Les 8 quêtes
| | Quête | Ce qu'on fait | Durée visée |
|---|---|---|---|
| 1 | **Sortir du confinement** | inchangée (sas, galeries, labo 1) | 5 à 7 min |
| 2 | **La purge du réacteur** | inchangée (couloirs, 3 pièces, salle des machines, vannes, 60 s) | 10 à 12 min |
| 3 | **La maison de la docteure** | la rue directe est bloquée (épaves en feu, bus couché) : le **grand tour** par l'ouest, ou le **raccourci dangereux** à travers l'école. Dans la glacière, une seule dose et ses notes : « il manque le stabilisant ». | 5 à 6 min |
| 4 | **La pharmacie** | comptoir, rayons renversés ; le stabilisant est dans la **réserve fermée à clé**. La clé est sur **le pharmacien** (un zombie en blouse blanche qui erre dans le quartier). | 6 à 8 min |
| 5 | **L'hôpital** | l'entrée des urgences est condamnée par l'armée : passer par **l'arrière, le quai de livraison**, tout près du barrage et de la horde. Urgences, couloirs, chambres, bloc, puis le **labo de recherche** : lancer la machine qui finit le vaccin et **tenir 90 s** pendant qu'elle tourne. | 10 à 12 min |
| 6 | **Le commissariat** | accueil, bureaux, cellules. Le **plan des égouts** et la **clé de la plaque d'égout** scellée par la police. L'**armurerie** (armes au mur) est fermée par un code : la récompense de ceux qui le trouvent. | 6 à 8 min |
| 7 | **Le souterrain** | la plaque devant le commissariat → **les égouts** (galeries basses, eau au sol, noir, la lampe compte, coupures et apparitions) → un mur cassé → **la station de métro** (quai, rame arrêtée qu'on traverse, 3 escaliers dont un seul ouvert) → on ressort **derrière le barrage**, près du camp. | 8 à 10 min |
| 8 | **Livrer le vaccin, le Colosse** | le sas de dépôt du camp (comme aujourd'hui), puis le Colosse sort des égouts avec la dernière vague. | 6 à 8 min |
| F | **L'hélicoptère** | l'extraction de l'étape 13 ; la zone d'atterrissage passe **côté camp** (cercle vert « H » du plan), puisque le reste de la ville est derrière le barrage. | 3 à 4 min |

Total du chemin principal : **environ 60 à 75 minutes**.

### À côté, au choix du joueur (pas obligatoires)
- **Le supermarché et sa station-service** : grand plateau sombre, rayons hauts qui cachent la vue, caisses, réserve.
  À la station, un **jerrican de carburant** : porté jusqu'au camp, il allume les **projecteurs** du combat contre le
  Colosse (on y voit beaucoup mieux).
- **L'école** : couloir, classes, cantine, et le **gymnase barricadé** où se cache **un survivant**. Il ne sort pas : à
  travers la porte, il donne le **code de l'armurerie** du commissariat (4071).

### Les chemins plus durs
- **Rues bloquées** (rouge sur le plan) : épaves en feu dans l'avenue nord, un bus couché dans la rue est, l'entrée des
  urgences condamnée : il faut faire des détours.
- **Le barrage de l'armée** coupe la ville en deux : on ne le passe pas, on passe dessous.
- **La horde** (violet) : entassée contre le barrage, entre le supermarché et l'hôpital. Elle dort tant qu'on ne fait
  pas de bruit (l'étape 20 lui donnera toute sa force ; d'ici là, elle se réveille si on tire tout près).
- **Le raccourci dangereux** (orange) : à travers l'école, pleine de zombies qui errent.
- Toujours un repère clair : la radio et l'objectif à l'écran, comme aujourd'hui.

### Questions au propriétaire (réponses : oui aux trois, 16–17 décembre 2026)
1. Les 8 quêtes et l'ordre te vont ? (3 maison → 4 pharmacie → 5 hôpital → 6 commissariat → 7 souterrain → 8 camp)
2. La zone d'atterrissage de l'hélicoptère passe côté camp (en haut à gauche du plan) : d'accord ?
3. Le supermarché et l'école en quêtes au choix (pas obligatoires) : d'accord, ou tu les veux dans le chemin principal ?

### Comment c'est construit, par morceaux (tous faits)
a. les rues bloquées et le barrage ; b. la pharmacie et le commissariat ; c. l'hôpital ; d. le supermarché et l'école ;
e. les égouts et le métro ; f. les 8 quêtes, la radio, la sauvegarde et la durée d'une partie. Captures et validation à
chaque morceau.

---

## L'histoire de départ (proposition du 14 décembre 2026)

Gardée pour mémoire. Le jeu d'aujourd'hui suit les 5 quêtes de `A-FAIRE.md` (étape 2) et la fin en hélicoptère
(étape 13).

Proposition du 14 décembre 2026, **à valider par le propriétaire** avant d'être construite. Les étapes 1 à 7 sont déjà
dans le jeu ; les étapes 8 à 14 sont à construire, une à la fois.

## Le contexte

Hiver 2026 (le jeu se passe aujourd'hui : demande du propriétaire du 15 décembre 2026, plus de 1944). Sous la cote 412,
une colline perdue dans la forêt, un ancien abri de l'armée est devenu un centre de recherche secret : le **complexe de
confinement**. En creusant un nouveau puits, les foreurs ont ouvert par accident une faille dans la roche, **la Brèche**.
Il en monte une brume froide qui relève les morts. Le Laboratoire 1, dirigé par la **docteure Irène Valcourt**, a voulu l'étudier
(les sérums des distributeurs viennent de là). Il y a trois jours, le complexe s'est tu.

Toi, tu es un éclaireur des forces spéciales envoyé seul pour savoir ce qui s'est passé. À la radio numérique, depuis
le poste de commandement en surface : le **lieutenant Roussel**. Les zombies sortent des grilles au sol, reliées par les gaines d'aération jusqu'à la Brèche.

## Acte 1 : la descente (déjà dans le jeu)

1. **Le sas d'entrée** (secteur A). Le monte-charge t'a déposé ; derrière toi, la sortie s'effondre : SORTIE
   CONDAMNÉE, barrières en béton. Roussel : « La seule autre issue, c'est le monte-charge de secours, tout au fond. »
   Tu n'as que ton pistolet Springfield XD. Tu tues les premiers zombies (ils sortent des 4 grilles) pour gagner des
   points ; armes au mur : fusil de précision (400) et pistolet-mitrailleur MPA 30 SST (1 000). La porte SECTEUR TECHNIQUE, à droite, est fermée : pas de courant.
2. **Les galeries de service** : porte GALERIES DE SERVICE (750 points). Au mur : fusil à pompe SPAS-12 (1 500) et
   fusil d'assaut M4A1 (1 800).
3. **Le laboratoire 1** (secteur B), un labo d'aujourd'hui (plâtre blanc, carrelage, réglettes LED, baies de serveurs,
   écrans) : porte LABORATOIRE 1 (1 250 points). Au mur : l'AK-74M (2 500).
4. **Les 4 couloirs** (secteur C) : au nord du labo, COULOIR A, B, C, D (1 000 points chacun). Seul le **C** mène plus
   loin ; A, B et D finissent sur des éboulements. Dans les couloirs : les 4 distributeurs de sérums (Vital,
   Célérité, Dextérité, Frénésie), **éteints** : le secteur C n'a plus de courant (veilleuses rouges).
5. **Les 3 pièces** : le fusible haute tension, la carte de commande et la batterie de secours sont cachés quelque part (une place tirée au hasard à
   chaque partie, parfois au fond d'un cul-de-sac). Inventaire en haut à droite.
6. **La salle du plan** : brancher les 3 pièces sur le panneau « plan d'intervention » (l'armoire électrique du secteur C). **Le courant revient** : les néons se
   rallument, les sérums s'allument, et un pan de mur descend : une porte secrète.
7. **La salle forte** : la caisse mystère (950 points) donne une arme au hasard, parfois **Le Souffleur**.

## Acte 2 : le fond du complexe (étapes 8 à 10 dans le jeu depuis la version 5)

8. **Le plan s'allume et montre la suite.** Roussel : « Le courant est revenu partout. La porte du secteur technique,
   dans le sas, doit s'ouvrir maintenant. » Retour vers le sas, menace qui monte d'un cran (les zombies affluent
   vers la lumière). Porte **SECTEUR TECHNIQUE** (2 000 points).
9. **La salle des machines** (secteur D, technique). Turbines, générateur, tuyaux. Le monte-charge de secours n'a plus
   de force : il faut relancer la **grande turbine** en ouvrant 3 vannes dans la salle, puis **tenir 60 secondes**
   pendant qu'elle monte en pression (pic de menace, gyrophares, aiguilles des manomètres qui montent). Au mur : le
   CZ Scorpion (2 000) et la minigun M134 (3 000). La turbine
   tourne : le **grand portail** (au nord de la salle) s'ouvre, les lampadaires et les projecteurs de la ville
   s'allument.
10. **La ville** (dehors, demande du propriétaire : sa ville en 3D à la place de la carrière enneigée). Première fois
    dehors : une petite ville d'aujourd'hui abandonnée au fond d'une vallée, au pied du complexe, en fin d'après-midi
    (soleil bas et brume dorée, forêts de sapins sur les collines, montagnes au loin, tours de bureaux qui brûlent encore,
    grandes fumées d'incendies, bidons qui brûlent, fusées rouges, voitures abandonnées ou brûlées, barrages de sacs
    de sable). L'armée l'a bouclée (grillage
    « ZONE INTERDITE · QUARANTAINE ») ; les zombies sortent des bouches d'égout. Le **convoi d'évacuation** (police,
    ambulance, pompiers, gyrophares qui tournent encore) a été attaqué dans la grande rue ; les démineurs de l'armée y
    avaient mis **3 charges de démolition** : les trouver dans les véhicules (la place des 3 charges change à chaque
    partie, parmi 6 : voiture de police, ambulance, carcasses du carrefour, coupé, SUV, camion de pompiers ; une petite
    lampe rouge clignote dessus). On porte les 3 à la fois. Puis **revenir à la salle des
    machines** par le grand portail.
11. **Le secteur de confinement** (secteur F). Une longue rampe descend vers **la Brèche** : une faille immense dans la
    roche, la brume qui brille, des cages vides, le bureau de la docteure Valcourt. Poser les 3 charges autour de la
    faille (rester 4 secondes sur chaque place). À la 3e : **menace CRITIQUE** et **le Colosse** sort de la Brèche (un
    zombie géant, le premier patient du laboratoire ; il encaisse énormément, il faut viser sa tête).
12. **Le détonateur**, sur la plateforme du monte-charge : on l'enclenche, la Brèche s'effondre (grosse explosion,
    poussière, tremblement). Plus de nouvelles grilles qui s'ouvrent, mais tous les zombies encore debout foncent sur
    toi.
13. **L'extraction** : on appelle le monte-charge, il met **90 secondes** à descendre (compte à rebours à l'écran).
    Tenir sur la plateforme jusqu'à son arrivée, puis monter dedans.
14. **Fin** : la cabine remonte, les zombies restent en bas. Écran **EXTRACTION RÉUSSIE** avec le temps, les zombies
    tués, les points, les feuillets trouvés. Dernier message de Roussel, puis la dernière page de la docteure
    Valcourt : « La Brèche n'était pas la seule. »

## Ce qui rendrait l'histoire plus vivante (proposé)

- **La radio** (dans le jeu depuis la version 5) : à chaque étape, le lieutenant Roussel le dit **à voix haute, en
  français** (voix de radio numérique avec son double bip, sous-titres en bas), l'objectif change en haut à gauche sous la
  **mini-carte** (repère de l'endroit où aller, distance en mètres) ; si on traîne, il le rappelle. En **pause**, la
  liste de **tous les objectifs** (faits, en cours, à venir) et un bouton « Réécouter la radio ».
- **Les feuillets de la docteure Valcourt** : 8 pages de son journal, une par grand lieu (sas, galeries, labo,
  couloirs, salle du plan, salle des machines, la ville, confinement). On les lit en les ramassant ; elles racontent
  comment la Brèche a été ouverte. Les 8 trouvés : une récompense (par exemple 5 000 points).
- **Le Colosse** n'apparaît qu'une fois, à l'étape 11 ; en mode Compliqué il revient une 2e fois pendant
  l'extraction.
- Durée visée d'une partie complète : 30 à 45 minutes en Normal.

## Ordre de construction proposé

Une étape à la fois, chacune montrée au propriétaire avant la suivante : la radio et les feuillets (étapes 1 à 7
déjà jouables) → secteur technique et turbine (8, 9) → la ville (10) (faits : version 5) → confinement, Colosse et
détonateur (11, 12)
→ extraction et fin (13, 14).
