# La Brèche · Essai du chapitre 1 sur UE 5.6

## Préparer une partie d’essai

1. Dans GitHub Desktop, choisir le dépôt ZMBDLND, la branche **ue5**, puis Fetch origin et Pull. Les fichiers générés dans Content/ZMB restent sur le PC.
2. Fermer Unreal après sauvegarde. Dans unreal/ZMBLAND, lancer RECOMPILER.bat. Si la compilation échoue, relever le premier diagnostic C++ avec son fichier et sa ligne. Ne pas poursuivre avec les anciennes DLL.
3. Dans Unreal, hors partie, enregistrer les niveaux ouverts. Choisir **Outils → Exécuter un script Python** et ouvrir **Content/Python/zmb_import_accueil.py**. Il ajoute seulement les 8 sons, les documents d01 et d02, la trousse, les piles et le décor du sas, un fichier à la fois, après une copie de la carte dans Saved/ZMB_Backups. Ne pas lancer ZMB_TOUT_IMPORTER.py sur un PC déjà importé : l’import intégral peut épuiser 8 Go de mémoire et laisser une carte incomplète.
4. Lire **Saved/ZMB_ACCUEIL.txt**. La dernière ligne doit dire « Import léger terminé : 0 erreur(s) ». Si elle signale une carte incomplète, rien n’a été modifié : remettre une copie complète avant de continuer.
5. Ouvrir **/Game/ZMB/Cartes/L_LaBreche**, choisir Jouer puis lancer une nouvelle partie solo. Le niveau Entry sert au démarrage léger. Le script zmb_setup_projet.py seul ne produit que la maquette.

## Parcours à vérifier

| Point | Résultat attendu |
|---|---|
| Départ | Un seul accueil, « 9/9 surfaces PBR » dans le journal d’Unreal. Vérifier le sol, les panneaux, les câbles et la lumière sur le comptoir. Si le rapport indique Sas V1, le décor posé manuellement a été conservé. |
| Vue | Springfield XD et mains visibles. Contrôler le sens du canon, la position du guidon, les murs proches et le cadrage en visée. Tirer, recharger, changer d’arme. |
| Écoute | Ventilation plus discrète pendant les voix. Les gouttes varient et la ventilation s’efface à la sortie. Vérifier le volume des ambiances à zéro puis en position normale. |
| Accueil | Lire la note sur le comptoir. Essayer le lecteur avant de prendre le badge. Le refus doit être audible. Fouiller le technicien près du point lumineux chaud, puis attendre la fin de la voix. |
| Porte | Écouter les trois coups, passer le badge et vérifier le voyant, le rail et la collision pendant la montée. Attendre la fin de la radio dans le premier couloir pour entendre la réponse. Lire ensuite le carnet de Lemaire. Le signal est facultatif. |
| Butin | Vérifier le contact au sol, le son, le ramassage manuel et automatique, le sac plein, le retour après avoir libéré une place et l’absence de collecte au travers d’une porte. Comparer les quantités avant et après. |
| Suite | Contrôler le code du labo, le premier combat et la reprise au refuge. Vérifier en duo séparément. |

Pour reproduire un défaut, garder le rapport d’import, Saved/Logs/ZMBLAND.log et une capture. Dans une partie d’essai dédiée, la commande console zmb.captures déplace le joueur pour produire une série de vues sous Saved/Screenshots/ZMB_Captures. Relever aussi le temps de rendu avec stat unit sur le PC cible.

## Travail entre comptes

Conserver le point de départ, les identifiants de sauvegarde et les axes de calibrage. Ne pas remplacer le registre par celui généré sur un autre PC. Lancer les tests autonomes depuis la racine avant intégration. Les deux tests d’import utilisent Python 3 avec Pillow.

    python unreal/Tests/verifier_reprise.py
    python unreal/Tests/verifier_ouverture.py
    python unreal/Tests/verifier_ramassage.py
    python unreal/Tests/verifier_import_leger.py
    sh unreal/Tests/verifier.sh

Le dernier script utilise un compilateur C++17 et un shell POSIX. Aucun de ces tests ne lance le moteur. Marquer une étape comme validée en jeu seulement après compilation, import et essai sur la version concernée.

## Provenance

Le décor dérive de Sas/SM_Sas_Accueil.glb avec de nouvelles coordonnées UV et les matériaux du dépôt. Les sons du sas proviennent de SonSas et le signal sur la conduite est une synthèse originale. Les modèles statiques proviennent de SuiteUE5/Armes et Import/Sources/butin. Conserver les attributions de [Sas](../Sas/CREDITS.md), [SonSas](../SonSas/CREDITS.md), [SuiteUE5](../SuiteUE5/CREDITS.md) et les [crédits du projet](../CREDITS.md).
