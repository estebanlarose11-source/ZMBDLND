# ZMBLAND · La Brèche — version Unreal Engine 5 (branche `ue5`)

Le jeu est 100 % Unreal Engine 5. Architecture : `MIGRATION.md`. Modèles et direction artistique : `ASSETS-UE5.md`,
`ASSETS-LISTE.csv` et ce qui manque encore : `MANQUANTS.md`. Ce qui reste à faire : `../A-FAIRE.md`.

**Plantage pendant l'import (textures WebP, « Texture not valid! UE-23902! ») : corrigé le 20 décembre 2026, voir
`Outils/IMPORT-UE5.md`** (recompiler, puis `Content/Python/ZMB_TOUT_IMPORTER.py`).

## Essai du chapitre 1 (branche ue5)

PC déjà importé : `Content/Python/zmb_import_accueil.py` suffit, ne pas relancer l’import intégral (8 Go de mémoire).
Reprise, tests et création de l’EXE : [CHAPITRE-1.md](ZMBLAND/CHAPITRE-1.md).

Pour ce test, utiliser le [parcours de vérification du sas](ESSAI-SAS.md). Le dépôt complet est nécessaire.
Les étapes par lot ci-dessous restent disponibles pour diagnostiquer un problème.

## Premier lancement (lot U0)

1. Installer **Unreal Engine 5.6** (ou plus récent) depuis le launcher Epic, et **Visual Studio 2022** avec
   « Développement Desktop en C++ » et « Développement de jeux en C++ ».
2. Récupérer la branche : `git fetch origin ue5` puis `git checkout ue5` (ou télécharger la branche en ZIP sur GitHub).
3. Double-cliquer sur `unreal/ZMBLAND/ZMBLAND.uproject`.
   - Si Unreal propose de **reconstruire les modules** (« ZMBLAND could not be compiled… rebuild now? ») : **Oui**.
     La première compilation prend plusieurs minutes.
   - Si la compilation échoue : clic droit sur `ZMBLAND.uproject` → *Generate Visual Studio project files*, ouvrir
     `ZMBLAND.sln`, choisir **Development Editor** / **Win64**, menu *Générer > Générer la solution*, puis envoyer
     à Claude le contenu de la fenêtre « Liste d'erreurs » (ou de la fenêtre « Sortie »).
   - Si une version plus récente d'Unreal est installée : clic droit sur `ZMBLAND.uproject` →
     *Switch Unreal Engine version*.
4. Hors partie, enregistrer les niveaux puis choisir **Outils > Exécuter un script Python…**
   et sélectionner **Content/Python/ZMB_TOUT_IMPORTER.py**. Garder le dépôt complet, y compris unreal/Import.
   Le script de démarrage zmb_setup_projet.py seul crée une maquette grise.
5. Lire Saved/ZMB_IMPORT.txt et vérifier le bilan des erreurs, les zombies et les 17 modèles de ramassage.
   Vérifier aussi les avertissements concernant les matériaux et Poly Haven.
6. Ouvrir /Game/ZMB/Cartes/L_LaBreche puis Jouer. Tester le sas, une cache, un échange d’arme et les
   trois butins (piles, soins, munitions) avec inventaire plein puis disponible. Vérifier la pose au sol,
   les textures et les quantités avant et après rechargement. Comparer les captures à éclairage identique.

## Anciennes étapes par lot pour diagnostic uniquement

## La carte (lot U1)

7. Toujours dans l'éditeur : **Outils > Exécuter un script Python…** → `Content/Python/zmb_import_carte.py`.
   La première fois, c'est long (des centaines de fichiers : 89 morceaux de décor, 166 modèles, des groupes
   d'instances, 186 textures) : une barre de progression s'affiche, on peut annuler et relancer (ce qui est déjà
   importé ne l'est pas deux fois). La maquette grise est remplacée par la vraie carte, aux mêmes coordonnées.
8. Jouer : on doit être dans le vrai sas d'entrée. Envoyer à Claude des captures (sas, galeries, la ville) et le
   fichier `unreal/ZMBLAND/Saved/zmb_import_carte.txt` (le journal de l'import, avec le calibrage des axes).

Ce que lit l'import : `unreal/Import/Carte` (décor en glTF, modèles, instances, lumières, `layout_ue.json`),
`unreal/Import/Textures`, `unreal/Import/Documents` et le pack de textures `GraphicsV3/`. Tout est déjà dans le dépôt.

## Le joueur, les armes et les sons (lots U2–U3)

9. Recompiler (Unreal le propose à l'ouverture, ou *Générer la solution* dans Visual Studio).
10. **Outils > Exécuter un script Python…** → `Content/Python/zmb_import_sons.py` (262 sons, déjà prêts
    dans `unreal/Import/Sons`).
11. Jouer. Touches : clic gauche tirer, clic droit viser, **R** recharger (maintenu : garnir les chargeurs une
    cartouche à la fois avec les cartouches en vrac), molette ou **1 / 2 / 3** (« & é " » en AZERTY) changer d'arme,
    **T** secouer la lampe, **Maj** en visée à la lunette : retenir son souffle. Manette : RT / LT, X, Y, croix.
    On commence avec le Springfield XD (16 + un chargeur de rechange, 18 cartouches en vrac). En bas à gauche :
    vie, souffle, lampe ; en bas à droite : l'arme, les munitions et son état (usée, enrayée…).
12. À vérifier et envoyer à Claude : le tir (son, recul qui revient seul, balle qui s'arrête sur les murs), le
    rechargement (son placé dans le geste ; un chargeur entamé « tombe »), courir jusqu'à l'essoufflement (souffles),
    la lampe qui baisse, le journal `Saved/Logs/ZMBLAND.log` (lignes `LogZMB` : « Armes : 10 armes lues »,
    « Sons : … groupes trouvés »).

## Les zombies (lot U4)

13. Recompiler, puis **Outils > Exécuter un script Python…** → `Content/Python/zmb_navigation.py` : il pose le
    volume de navigation autour de la carte (touche **P** dans la vue : le sol où les zombies marchent devient vert).
    `zmb_import_carte.py` le fait aussi tout seul désormais.
14. Jouer. 89 zombies sont posés une fois pour toutes (population fixe : plus de vagues), surtout dans la ville ;
    aucun près du sas de départ ni des refuges. Tant que leurs modèles n'existent pas, ce sont des colonnes grises
    de leur taille. Ils errent, certains face à un mur, d'autres dorment debout ; ils vous voient devant eux
    (plus loin si la lampe est allumée), entendent les tirs et les pas de course, et viennent voir.
    Pour visiter sans zombies : console (touche ²) `zmb.sanszombies 1` puis relancer.
15. À envoyer à Claude : le journal (`Population : 89 zombies posés`, `Navigation : volume de …`), une capture d'un
    zombie qui vient vers vous, et ce qui cloche (zombie qui traverse un mur, qui reste bloqué, coups qui ne portent pas).

## Le sac (lot U5)

16. Recompiler et jouer. **Tab** ou **I** (manette : bouton Vue) ouvre le sac ; le jeu se met en pause derrière un flou.
    Grille 6 × 4 à gauche, détail de l'objet à droite, équipement (2 armes longues + 1 de poing) et ceinture.
    Souris : cliquer pour choisir, glisser pour ranger ailleurs (cadre vert : ça rentre, rouge : non).
    Clavier : flèches ou ZQSD, **E** utiliser, **R** jeter, **F** équiper, **1** à **4** les onglets, Échap / Tab / I fermer.
    Manette : croix, A utiliser, X jeter, Y équiper, LB / RB onglets, B fermer. On part avec une trousse de soins.
17. À envoyer à Claude : une capture du sac ouvert (en 1920 × 1080 si possible), et ce qui cloche (textes qui
    débordent, objet qui ne se pose pas, touche sans effet).

## Les blessures (lot U6)

19. Recompiler et jouer. La vie ne remonte plus seule. Un coup de zombie peut ouvrir une plaie (elle saigne : la vie
    baisse), mordre (l'infection monte en 12 min jusqu'à la mort) ou toucher la jambe (on boite, pas de course) ;
    une chute de plus de 6 m aussi. **H** (manette : croix bas) bande une plaie, sinon prend la trousse ; dans le sac,
    E sur un bandage, une attelle ou une dose. L'état s'affiche au-dessus de la vie et sur la silhouette du sac.
    Pour visiter sans mourir : console `zmb.dieu 1`. À envoyer à Claude : une capture du sac avec une blessure.

## Les textures de la direction artistique (pack V4)

18. Après `zmb_import_carte.py` (ou à tout moment) : **Outils > Exécuter un script Python…** →
    `Content/Python/zmb_textures_v4.py`. Il importe les surfaces de `GraphicsV3/ZMBLAND/textures` et les pose sur
    78 matières de la carte (béton, carrelage, brique, tôle, planches, skaï), à leur taille réelle. Le maître
    `M_ZMB_Surface` est refait une fois (paramètre EchelleUV). L'import de la carte le relance tout seul à la fin.
    À envoyer à Claude : `Saved/zmb_textures_v4.txt` et des captures du sas, d'une galerie, d'une maison en brique.
19. Les 29 icônes du sac (`unreal/Import/Icones`) : `zmb_import_carte.py` les importe aussi (ou seul :
    `Content/Python/zmb_import_icones.py`) dans `/Game/ZMB/UI/icones`. Ouvrir le sac (Tab) : chaque objet montre son
    dessin au lieu de son initiale.

## Portes, fouille, armes des caches, documents (lot U7)

20. Recompiler, puis **relancer `Content/Python/zmb_import_carte.py`** : les portes, les corps et les armes des caches
    ont été retirés du décor importé (ce sont maintenant des acteurs C++ posés au lancement de la partie, à partir
    de `Content/Data/jeu.json`) et les images des documents sont importées dans `/Game/ZMB/Documents`.
21. Jouer. Devant une chose utilisable, une ligne d'aide apparaît en bas : **E** (manette : **X** ; X recharge quand
    il n'y a rien devant soi). Fouiller un meuble ou un corps : maintenir E (une barre avance). Portes : badge
    (trouvé sur le technicien du sas), digicode (le code change à chaque partie, il est écrit dans un document),
    pied-de-biche (maintenir 2,6 s, ça fait du bruit), pince coupante (chaînes, cadenas des caisses de l'armée).
    Les armes posées près des soldats morts et dans les caisses se prennent avec E (l'ancienne est posée par terre
    si sa place est prise). Les documents se lisent en grand (le jeu s'arrête ; E, Échap ou A pour refermer).
    De petits points pâles signalent, de près seulement, ce qu'on peut fouiller ou lire.
22. À envoyer à Claude : le journal (`Monde : 10 portes, 79 points de fouille, 3 corps, 12 armes, 18 documents`),
    des captures d'une porte, d'une fouille, d'un document ouvert, et ce qui cloche.

## Les zombies animés

23. Recompiler, puis **Outils > Exécuter un script Python… → `Content/Python/zmb_import_zombies.py`** (l'import de la
    carte le lance aussi). Il importe les 11 zombies de `unreal/Import/Sources/zombies3d` (squelette, physics asset,
    repos, marche, course, attaque, mort) dans `/Game/ZMB/Personnages/Zombies/<Type>`, puis les 5 animations de
    `unreal/Import/Animations` sur chaque squelette (coup reçu, saisie, chute, ramper, dévorer), et remplit
    `Content/Data/assets_ue.json`. Compter 5 à 10 minutes la première fois.
24. Jouer : les zombies ont leur vrai modèle. Un gros impact les fait reculer ; certains agrippent au lieu de frapper ;
    les jambes brisées (tirer bas, longtemps), ils s'effondrent et rampent ; près des corps, certains sont penchés à
    manger et remarquent moins le joueur. Les brutes et le Colosse ne rampent pas.
25. À envoyer à Claude : `Saved/zmb_import_zombies.txt` (une ligne par zombie, avec ses animations ; les lignes
    ATTENTION surtout), des captures d'un zombie debout, d'un zombie qui rampe, d'un zombie penché sur un corps, et
    si un modèle est couché, tourné de travers ou trop petit.

## Les objets Poly Haven en pleine qualité

26. **Outils > Exécuter un script Python… → `Content/Python/zmb_import_polyhaven.py`** (connexion Internet : environ
    900 Mo la première fois, 20 à 40 minutes). Il télécharge les 119 objets Poly Haven du jeu (caisses, bidons,
    lampes, barrières, mobilier…) et les 2 ciels HDRI dans `unreal/Import/PolyHaven` (hors Git), les importe dans
    `/Game/ZMB/Environnement/PolyHaven` (Nanite pour les opaques) et les inscrit dans le registre à la place des
    versions allégées. S'il est interrompu, le relancer : il reprend où il en était.
27. Puis **relancer `zmb_import_carte.py`** : les objets sont reposés aux mêmes places, en textures 2K.
28. À envoyer à Claude : `Saved/zmb_import_polyhaven.txt` (les lignes ATTENTION surtout) et des captures de près
    (une caisse, un bureau métallique, un lampadaire).

## Troc, butin des zombies, dictaphones

29. Recompiler, puis **relancer `Content/Python/zmb_import_sons.py`** (5 nouveaux sons : les quatre dictaphones
    `dicta_d03`, `dicta_d05`, `dicta_d14`, `dicta_d18` et la voix du survivant `radio_survivant`).
30. Jouer :
    - **le gymnase** (au nord-est de la rue) : E devant la porte pour frapper ; le survivant répond à travers la porte
      (sous-titré) et donne le code de l'armurerie, 4071. Ensuite, E ouvre le troc : ses offres à droite, ce qu'on a à
      gauche ; ↑ ↓ ou la souris pour choisir, E / Entrée / clic pour échanger, Échap pour partir ;
    - **les zombies abattus** lâchent parfois une boîte de munitions (plus souvent quand on en manque), des piles
      (quand la lampe faiblit) ou une trousse : on marche dessus ou on appuie sur E. Elle disparaît au bout de 50 s ;
    - **les dictaphones** se jouent sans arrêter le jeu, sous-titrés en bas de l'écran.
31. À envoyer à Claude : une capture de l'écran de troc, une d'une boîte au sol, une d'un sous-titre, et les erreurs
    de compilation s'il y en a.

## Progression : étapes, radio, interphones

32. Recompiler, puis **relancer `Content/Python/zmb_import_sons.py`** : les 65 voix radio (`radio_<id>`, dont la
    réponse du survivant). Puis relancer le jeu.
33. Jouer : en haut à gauche, la quête et l'objectif en cours (ils clignotent à chaque nouvelle étape, avec
    « NOUVEAU MESSAGE À L'INTERPHONE »). Les 18 bornes d'interphone ont un voyant orange qui clignote tant que le
    message n'a pas été écouté : E devant la borne → la voix de Roussel (sous-titrée) et, à droite, le plan de la zone
    (la borne en vert, l'objectif en losange doré, vous en flèche blanche) tant que vous restez à côté.
34. À envoyer à Claude : `Saved/Logs/ZMBLAND.log` (lignes « Progression : 65 messages radio », « Monde : 18 bornes
    d'interphone », « Progression : étape … »), une capture d'une borne avec son plan, une de l'objectif.

## Le courant du secteur C

35. Recompiler, puis **relancer `Content/Python/zmb_import_carte.py`** : les trois pièces de quête que l'export avait
    figées dans le décor en sont retirées (`unreal/Outils/retirer_pieces_carte.py`, déjà passé) ; ce sont maintenant des
    objets du jeu, à une place tirée au hasard à chaque partie.
36. Jouer : trouver le fusible haute tension, la carte de commande et la batterie de secours (petite lueur chaude,
    elles tournent sur elles-mêmes), puis E devant le plan de la salle du plan pour les poser. Les trois posées : les
    néons du secteur C hésitent puis s'allument, « COURANT RÉTABLI », et le pan de mur descend sur la salle forte.
37. À envoyer à Claude : la ligne « Courant : … néons du secteur C, … veilleuses » du journal, une capture du mur du plan
    avec les pièces posées, une du couloir rallumé.

## La salle des machines

38. Recompiler, puis **relancer `Content/Python/zmb_import_carte.py`** : les volants des vannes, le volant d'inertie et
    les aiguilles des manomètres sont retirés du décor figé (`unreal/Outils/retirer_mobiles_carte.py`, déjà passé) et
    refaits en pièces qui bougent.
39. Jouer : dans la salle des machines, E devant chaque vanne rouge (le volant fait deux tours, la lampe passe au
    vert). Les trois ouvertes : la turbine démarre, gyrophares rouges, volant de plus en plus rapide, aiguilles qui
    montent ; son bruit attire les infectés pendant 60 s. Puis le grand portail s'ouvre sur la ville.
40. À envoyer à Claude : une capture d'une vanne de près, une de la turbine en marche, et la ligne « Salle des
    machines : … » du journal.

## Les quêtes de la ville

41. Recompiler, puis **relancer `Content/Python/zmb_import_carte.py`** : la glacière, le stabilisant, le plan des égouts,
    le jerrican, les voyants de la machine et de la trappe, les battants des portes de la réserve et de l'armurerie sont
    retirés du décor figé (`unreal/Outils/retirer_quetes_carte.py`, déjà passé) et refaits en acteurs C++.
42. Jouer (la console `zmb.dieu 1` aide) : entrer dans la maison du Dr Henri Valcourt (deux habitants sortent du bureau
    du fond), prendre la première dose dans la glacière (le couvercle se lève). Le pharmacien en blouse blanche erre
    alors dans le quartier de la pharmacie : l'abattre, ramasser la clé, ouvrir la réserve (les deux battants
    tournent), prendre le stabilisant. À l'hôpital (quai de livraison), lancer la machine de synthèse et tenir 90 s
    (des renforts arrivent), prendre le vaccin fini. Au commissariat, prendre le plan des égouts ; après avoir frappé
    au gymnase, taper le code de l'armurerie. Le jerrican de la station rallume les projecteurs du camp ; le vaccin se
    dépose dans le sas du module blanc.
43. À envoyer à Claude : une capture de la glacière ouverte, une de la porte de la réserve ouverte, une de l'écran de
    la machine pendant la synthèse, et les lignes « Quêtes de la ville » et « Quêtes : le pharmacien erre… » du
    journal.

## Le souterrain : égouts et métro

44. Recompiler, puis **relancer `Content/Python/zmb_import_carte.py`**. Il importe deux nouveaux morceaux,
    `sous_egouts.glb` et `sous_metro.glb` : la coque et le décor fixe, faits par `unreal/Outils/construire_souterrain.py`
    (déjà passé). Il importe aussi la rame, les bancs et le tourniquet, préparés par
    `unreal/Outils/preparer_modeles_souterrain.py`, et les inscrit au registre. Le souterrain est **40 m sous la
    ville** (`unreal/Outils/decaler_souterrain.py`), avec ses caches, ses corps et ses zombies. L'import refait le
    volume de navigation : il couvre aussi le souterrain.
45. Jouer (la console `zmb.dieu 1` aide) :
    - Avec le plan du commissariat, E sur la plaque d'égout de la rue (-5,5 ; 84,5). Fondu au noir, on arrive au pied
      de l'échelle du regard. Sans le plan : « Plaque scellée par la police ».
    - Suivre le collecteur voûté (passerelle sur la cunette), la galerie, la chambre des vannes (caillebotis sur le
      bassin, lueur verte) et le mur cassé jusqu'au quai de la station Bellevigne.
    - On passe d'un quai à l'autre par les portes arrachées de la rame. On ne descend ni dans la cunette ni sur les
      voies (murs bas invisibles).
    - Au pied de l'escalier, E : « Monter vers la rue ». On ressort par la bouche de métro, derrière le barrage.
    - Les deux autres sorties de la station sont condamnées.
    - Pendant qu'on est dessous, le soleil, le ciel et la brume de la ville sont baissés.
    - Le journal donne « Souterrain : N lumières… ».
46. À envoyer à Claude :
    - une capture du collecteur ;
    - une de la chambre des vannes ;
    - une du quai avec la rame ;
    - une de l'escalier ;
    - les erreurs de compilation ou d'import s'il y en a.

    Dans le collecteur, regarde si la voûte et les murs ont des trous et si les textures ont la bonne taille.

## Refuges et sauvegarde

47. Recompiler (rien à réimporter). On ne sauvegarde **qu'aux refuges** : le lit de camp de la salle forte, celui de la
    maison du Dr Henri Valcourt, le lit de la salle de soins de l'hôpital et la radio du camp médical.
48. Jouer :
    - Devant un lit, E « Dormir · sauvegarder ». L'écran s'éteint un instant, l'endurance revient, et on lit
      « PARTIE SAUVEGARDÉE · … ». Avec un zombie vivant à moins de 14 m : « Trop dangereux · des zombies rôdent ».
    - Ouvrir une porte, prendre une arme, tuer quelques zombies, puis se laisser mourir (ou taper `zmb.charger` dans la
      console). Quelques secondes après la chute, on reprend au dernier refuge : « PARTIE REPRISE ». Les portes ouvertes,
      les armes, le sac, les blessures et les quêtes sont comme à la sauvegarde. Les zombies tués ne reviennent pas.
    - Sans sauvegarde, la mort relance une partie neuve.
    - Pour les essais, `zmb.sauver` écrit la partie là où l'on est.
    - Si un lit manque, le journal dit « Refuge … : pas la place pour le lit de camp ».
49. À envoyer à Claude :
    - une capture du lit de la salle forte et une de la radio du camp ;
    - les lignes « Sauvegarde : … » du journal après une reprise ;
    - ce qui n'est pas revenu comme avant (porte refermée, objet disparu…), s'il y en a ;
    - les erreurs de compilation s'il y en a.

## Titre, pause, options, fin de partie

50. Recompiler (rien à réimporter). Le jeu s'ouvre sur l'**écran titre**, la carte arrêtée et floutée derrière :
    CONTINUER (si une partie est sauvegardée), NORMAL, COMPLIQUÉ (avec leur record), Options, Quitter. Souris,
    flèches et Entrée, ou manette (croix et A). Touches C, 1 et 2.
51. Jouer :
    - **P** (ou Start) ouvre la **pause**. Échap aussi, en jeu lancé hors de l'éditeur : dans l'éditeur, Échap arrête
      la partie. La pause montre la quête en cours et ses étapes, et propose : reprendre, options, reprendre au
      dernier refuge, recommencer, écran titre, quitter.
    - Les **options** sont : sensibilités, axe inversé, champ de vision, luminosité, volume, taille des sous-titres,
      qualité, plein écran. Elles sont gardées d'une partie à l'autre. L'onglet Paramètres du sac y mène aussi.
    - En **Compliqué**, les zombies sont plus coriaces, plus rapides et frappent plus fort.
    - À la **mort**, l'écran « TU ES MORT » donne le bilan (temps, zombies, documents, trocs), le score et le record du
      mode. Il propose : reprendre au dernier refuge, nouvelle partie, écran titre. Pas de record avec `zmb.dieu` ou
      `zmb.sanszombies`.
52. À envoyer à Claude :
    - une capture de l'écran titre, une de la pause et une des options ;
    - une capture de l'écran de fin ;
    - les erreurs de compilation s'il y en a.

## La carte et les quêtes du sac

53. Recompiler. Dans le sac (Tab), l'onglet **Carte** montre le plan de la ville et du complexe vu de dessus (fait
    au lancement à partir des données, sans asset). On y voit : toi (la flèche), l'objectif (losange doré), les
    refuges (le dernier où tu as dormi en vert vif), les bornes d'interphone et le nom des lieux. Le plan des bornes
    d'interphone montre aussi les bâtiments. L'onglet **Quêtes** liste les quêtes faites, les étapes de la quête en
    cours et les suivantes. À envoyer à Claude : une capture de chaque onglet.

## Le HUD

54. Recompiler. Le HUD a le style de l'écran du sac : en bas à gauche, la vie (avec les chiffres), le souffle, la
    lampe et les soins (trousses, bandages, et la touche H quand il faut se soigner) ; en bas à droite, l'arme, ses
    emplacements 1 2 3, le chargeur en grand (rouge sous le quart) et la réserve ; en haut à gauche, la quête et
    l'objectif ; en haut à droite, la **mini-carte** (46 m autour de toi en ville, 28 m dans le complexe, l'objectif
    au bord quand il est loin, le nom du lieu dessous). À côté d'une borne d'interphone, le grand plan remplace la
    mini-carte. À la mort, le HUD disparaît (plus de « VOUS ÊTES MORT » : l'écran de fin suffit). À envoyer à
    Claude : une capture en ville et une dans le complexe.

## Les touches et les volumes

55. Recompiler (rien à réimporter). Options (écran titre, pause ou onglet Paramètres du sac) :
    - **Volume des ambiances** (l'eau des égouts, le tunnel du métro, les gouttes) et **volume des voix** (radio,
      interphones, dictaphones), en plus du volume général ;
    - **Touches du clavier** : choisir une action (flèches et Entrée, ou clic), puis appuyer sur la nouvelle touche
      ou un bouton de la souris (Échap annule). Si la touche servait déjà, l'autre action prend l'ancienne touche
      (le message en bas le dit). « Touches d'origine » remet tout. Échap et P (pause), ² (console), la molette et
      la manette ne se changent pas.
    - En jeu, les nouvelles touches marchent tout de suite, et la ligne d'aide (« E Ouvrir la porte »), le HUD
      (lampe, soins) et l'aide de l'écran titre écrivent la touche choisie. Elles restent après avoir quitté le jeu.
56. À envoyer à Claude : une capture des options et une de la page des touches, ce qui ne répond pas (une touche
    changée qui ne marche pas, un nom de touche bizarre), le journal (ligne « Touches : refaites… ») et les erreurs
    de compilation s'il y en a.

## Mini-carte du souterrain, discrétion et poursuite des zombies

57. Recompiler (rien à réimporter). À essayer :
    - **mini-carte** : sous terre, les salles des égouts en vert grisé, le métro en ocre, les remontées en carrés
      verts creux, « ÉGOUTS » ou « MÉTRO » dessous. Un objectif lointain en diagonale : le losange reste sur le bord,
      dans la bonne direction ;
    - **la lampe** : un zombie calme de face à 18 m ne te voit que si le faisceau est sur lui ; éclairé de dos à 12 m,
      il se retourne et vient voir avant de te repérer ;
    - **la poursuite** : poursuivi, tourne à un coin et éloigne-toi sans bruit : il va là où il t'a vu en dernier, puis
      cherche. Un bruit ailleurs (bouteille, tir) déplace sa recherche. Une cloison arrête ses coups.
58. À envoyer à Claude : une capture de la mini-carte dans les égouts, ce qui cloche avec les zombies (ils te voient à
    travers un mur, ils abandonnent trop vite ou jamais), et les images par seconde avec plusieurs poursuivants.

## Captures pour Claude (tour automatique)

59. Recompiler. Pour que Claude voie le vrai jeu, deux façons, au choix :
    - **dans l'éditeur** : Jouer, puis la console (touche ², au-dessus de Tab) : `zmb.captures` ;
    - **jeu Windows** (après `Duo/CREER-LE-JEU.bat`) : double-cliquer `CAPTURES.bat` dans le dossier Windows. Le jeu
      se lance en 1920 × 1080 avec l'option `-zmbcaptures` et se ferme tout seul à la fin.

    Pendant 2 à 3 minutes, sans toucher à la souris ni au clavier, le joueur est posé à 21 endroits : 12 rues et lieux de
    la ville, 5 salles du complexe, les égouts, la chambre des vannes, le quai et la rame du métro. Puis il se met devant
    un zombie, et le tour passe par les écrans : titre, pause, options, touches, et les onglets inventaire, carte et quêtes
    du sac. Une image par arrêt (29 en tout), HUD compris. Rien ne blesse pendant le tour (`zmb.dieu` est remis comme
    avant à la fin). Les images vont dans `Saved/Screenshots/…/ZMB_Captures/` (`01_rue_nord.png`…). À envoyer à Claude :
    le dossier entier (ou le mettre sur GitHub dans `unreal/Captures/`). Une image dans un mur ou mal cadrée : dire son
    numéro, Claude corrige le point de vue.

## Dossiers

    unreal/ZMBLAND/
      ZMBLAND.uproject
      Config/                 réglages (Lumen, Nanite, ombres virtuelles, entrées, données à emporter)
      Source/ZMBLAND/
        Core/                 mode de jeu, contrôleur, ZCoord (repère des données de la carte -> Unreal)
        Donnees/              lecture des JSON, registre des modèles
        Joueur/               le joueur (endurance, souffle, lampe, pas)
        Armes/                les armes (chargeurs, calibres, usure, enrayement, tir)
        Audio/                les sons (groupes de versions, rechargements placés, atténuation, murs)
        Interface/            le HUD (provisoire jusqu'au lot U10)
        Zombies/              les zombies et leur population fixe
        Outils/               fonctions pour les scripts de l'éditeur (volume de navigation)
        Monde/                portes, points de fouille, corps, armes des caches, documents, écran de lecture
      Content/
        Data/                 les données du jeu en JSON (armes, sac, documents, jeu.json, population, assets_ue.json…)
        Python/               scripts de l'éditeur (préparation, import des modèles, construction de la carte)
        ZMB/                  les assets Unreal (créés par l'éditeur : à ne pas écrire à la main)
    unreal/Import/            ce que les scripts importent : Carte (glTF + layout_ue.json), Textures, Sons, Documents,
                              Sources (modèles animés, armes à la 1re personne, voix… pas encore importés)
    unreal/A-PORTER/          référence des systèmes pas encore écrits en C++ (rien ne l'appelle)
    unreal/Outils/            registre_assets.py (registre des modèles et ASSETS-LISTE.csv), hors d'Unreal
