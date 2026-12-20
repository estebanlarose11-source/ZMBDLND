# ZMBLAND · intégration après U10d

Base vérifiée sur les sources concernées de ue5 à b92f69cdfd45a12adbc9aa94929ef7bb401737dd. Ce commit inclut MiniCarte et Furtivite. Travailler dans une copie propre séparée des modifications en cours. Ne pas fusionner toute la branche graphique. Ne pas cumuler les deux chemins ci-dessous.

## Chemin A · depuis ue5 à b92f69cd

Le correctif complet inclut Survie adapté à BuildMapping, Entraide, la génération des quartiers et du golf, le coffre, les ordres et les indices. Aucune autre génération d’Extension à lancer.

```sh
git fetch origin graphics-v3
git restore --source=origin/graphics-v3 --worktree -- Relais
git apply --check Relais/complet.patch
git apply --index Relais/complet.patch
git diff --cached --check
python Relais/verifier.py
```

Arrêter en cas de conflit. Si ue5 a avancé, comparer les changements de Claude avant intégration, spécialement U11, U13 et le HUD. Les sources générées incluent ZPlan.inl et ZRects.inl. Préserver les données de scénario en cas de nouvel export de jeu.json.

## Chemin B · si Survie, Entraide et Extension sont déjà tous intégrés

Utiliser seulement suite.patch à la place de complet.patch. Pour une intégration manuelle partielle, survie-u10d.patch remplace l’ancien Survie/survie.patch sur la base U10d uniquement. Ne pas le réappliquer après complet.patch.

## Contenu de cette passe

- Sac → Groupe, accessible avec G, 5, souris et manette. Flèches ou croix pour choisir, E ou bouton inférieur pour valider. Clic sur une ligne pour effectuer l’action. Clic sur le numéro de page pour avancer.
- Les deux personnes secourues suivent, attendent sur place, suivent en discrétion à vitesse réduite ou défendent une position. En discrétion, l’éclaireur cesse de repousser automatiquement. En garde, il peut repousser près de son poste. La secouriste peut soigner en garde. Attendre suspend les deux aides. Les ordres, positions fixes et délais sont sérialisés au repos.
- Le coffre personnel est commun aux refuges, limité à 48 objets, accessible en consultation à distance. Dépôt et retrait seulement à portée d’un refuge sans zombie à proximité. L’équipement, les munitions et les objets de progression restent hors du coffre.
- Sac → Quêtes, passer d’un indice découvert à l’autre avec gauche et droite ou les deux côtés du titre Indices. Huit écrits facultatifs sont cachés dans les fouilles. Ils s’appuient sur le sujet 01 pour le Colosse. Le sujet 04 reste distinct.
- Les objectifs et le message d’état-major d20 préparent une évacuation en autocar. Garder les identifiants historiques pour compatibilité. Les voix attendues portent le préfixe radio_car_ suivi de hopital, victoire, r_lz, lz, lz_dehors, lz_vague, helico_pose ou a_bord. En leur absence, les nouvelles lignes restent sous-titrées. Le véhicule jouable, les transitions finales et les cinq fins restent à construire avec U13.

## Recette Unreal Engine 5.6

1. Régénérer les fichiers de projet et compiler ZMBLANDEditor. Vérifier les assets des alliés et du sapin selon Entraide et Extension. Sur une copie du niveau, reconstruire la navigation après compilation avec zmb_navigation.py. Ce script sauvegarde le niveau courant.
2. Essayer à la souris, au clavier AZERTY et à la manette l’accès à tous les onglets et la fermeture du sac. Essayer une case vide, un sac plein et un coffre plein. Vérifier les transferts à distance, près d’un lit et avec un zombie à moins de 14 m. Sauvegarder au refuge, recharger et contrôler les quantités.
3. Vérifier les quatre ordres puis sauvegarder en garde et recharger. Tester le franchissement des portes et l’absence de regroupement automatique en attente. Les modèles et animations nécessitent un import Unreal.
4. Fouiller le tiroir du bas du bureau du sas, relire la note dans Quêtes, sauvegarder et reprendre. Vérifier le coffre de l’horlogerie avec la pince. Contrôler les durées des nouveaux sous-titres.
5. Contrôler les raccords du terrain et le barrage sur place, jouer les trois pistes et mesurer les performances sur GTX 1050 Ti. Les vérifications C++ autonomes et les contrôles de données ne valident ni la compilation Unreal ni le rendu.
