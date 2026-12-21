# ZMBLAND · Chapitre 1 · La Brèche

## Jouer sous Windows

Ouvrir **Documents\ZMBLAND-Chapitre1\Windows\ZMBLAND.exe**. Garder les dossiers Engine et ZMBLAND à côté du lanceur. Attendre la préparation du décor, puis choisir **Normal** pour commencer. Pour reprendre une partie enregistrée au refuge, utiliser **Continuer**.

La première consigne arrive par radio. Dans le sas, approcher du technicien et maintenir E jusqu’à la fin de la fouille. Présenter le badge au lecteur des galeries de service.

| Action | Commande par défaut |
| --- | --- |
| Marcher, courir | ZQSD ou WASD, Maj gauche |
| Viser, tirer | Clic droit, clic gauche |
| Recharger, garnir les chargeurs | R, maintien de R |
| Interagir, fouiller | E, maintien de E |
| Lampe, secouer la lampe | F, T |
| Sac, carte et quêtes | Tab ou I |
| Soins | H |
| Pause et réglages | Échap |
| Passer l’introduction | Espace |

## Modifier ou reconstruire

1. Sur un autre PC, récupérer la branche ue5 avec Git LFS et exécuter `git lfs pull`. Vérifier que la carte, les modèles et les sons sont présents dans Content\ZMB. Sur le PC de Kevin, ils sont déjà importés. Éviter de relancer l’import intégral qui peut épuiser les 8 Go de mémoire.
2. Après la récupération d’une nouvelle version de ue5 sur un PC déjà importé, lancer RECOMPILER.bat, puis dans Unreal **Outils → Exécuter un script Python → Content/Python/zmb_import_accueil.py**. Ce script léger ajoute les sons, le butin et le décor du sas sans refaire la carte. Résultat dans Saved\ZMB_ACCUEIL.txt.
3. Pour modifier le jeu, ouvrir **unreal\ZMBLAND\ZMBLAND.uproject** avec Unreal Engine 5.6.1. La carte est **/Game/ZMB/Cartes/L_LaBreche**. La logique C++ se trouve dans Source\ZMBLAND.
4. Enregistrer et fermer Unreal ainsi que le jeu avant la compilation. Double-cliquer sur **unreal\ZMBLAND\CREER-EXE.bat**. Ce script utilise le compilateur C++ de Visual Studio, compile l’éditeur et la version Windows Shipping, prépare les ressources et assemble le dossier Windows. Il remplace la version précédente dans Documents\ZMBLAND-Chapitre1. Conserver une copie à part si nécessaire.
5. Attendre le message de réussite et ouvrir le lanceur. Le dossier Windows entier est nécessaire pour jouer. Les sauvegardes du jeu installé sont dans %LOCALAPPDATA%\ZMBLAND\Saved\SaveGames.

## Reprise du développement

Les tests de capture s’exécutent en solo avec un personnage invulnérable. Ils modifient la position et certains drapeaux narratifs dans la session de test. Lancer l’EXE sans argument pour jouer normalement.

| Arguments de lancement | Vérification |
| --- | --- |
| `-zmbcaptures -zmbchapitre` | Prologue, retour au joueur, visée, tir, recharge, fouille annulée puis terminée, badge, porte, casier et quatre survivants |
| `-zmbcaptures -zmbfinale` | Combat du Colosse avec dégâts simulés, défense de la piste, embarquement et bilan |
| `-zmbcaptures` | 29 vues des lieux, du titre, du sac et des réglages |

Les captures Windows sont dans %LOCALAPPDATA%\ZMBLAND\Saved\Screenshots\Windows\ZMB_Captures. Les journaux de développement se trouvent dans Saved\Logs sous le projet. Les tests de parcours ciblés ne vérifient pas les huit quêtes en continu, la sauvegarde suivie du rechargement ni la coopération.

Les outils de préparation des modèles utilisent Python 3 et NumPy. Le script unreal/Outils/preparer_vues.py accepte --gestes ou --corps. Les scripts d’import correspondants sont dans Content/Python. Les personnages sont issus des fichiers Portraits et Equipe. Conserver les crédits lors de la redistribution.
