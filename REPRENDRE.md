# Reprendre le travail (pour Claude, dans une nouvelle conversation)

1. Lire **`A-FAIRE.md`** (les lots, dans l'ordre ; [~] = écrit, en attente d'essai chez le propriétaire), puis
   `unreal/MIGRATION.md` (architecture) et `unreal/README.md` (étapes d'essai du propriétaire).
2. Travailler sur la branche **`ue5`**, pousser avec `git push -q origin ue5` après chaque étape qui marche.
3. Le jeu est **100 % Unreal Engine 5**. Claude ne peut pas lancer Unreal : écrire le C++ et les scripts Python,
   relire soigneusement (compilation impossible ici), pousser ; le propriétaire compile sur son PC et renvoie les
   erreurs, le journal et des captures.
4. Pour un système pas encore porté, la référence est dans `unreal/A-PORTER/scripts/` (l'ancien code) ; le supprimer
   une fois le lot fait. Pour une donnée ou un fichier de l'ancienne version qui manquerait :
   `historique/godot-fichiers.csv`, puis `git show 3dad0f1:<chemin>`.
5. Données : `unreal/ZMBLAND/Content/Data/*.json` (mètres, repère carte : passer par `ZCoord`) ; registre des
   modèles `assets_ue.json` (`python3 unreal/Outils/registre_assets.py` le complète et refait `ASSETS-LISTE.csv`).
6. Assets fournis par le propriétaire et ChatGPT : les ranger selon `unreal/ASSETS-UE5.md`, les créditer dans
   `CREDITS.md` (CC0 / CC BY seulement), tenir `unreal/MANQUANTS.md` à jour.

Règles du propriétaire : voir le haut de `A-FAIRE.md`.
