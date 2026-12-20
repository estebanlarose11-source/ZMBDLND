# Sas 01 • complément de décor

SM_Sas_Accueil.glb est un seul maillage de 11 831 triangles et neuf matériaux simples sans texture ni lumière supplémentaire. Coordonnées globales en mètres dans le repère du layout. Conserver le pivot à l’origine du monde. Aucun changement de la position de départ (9,5 et 11,5), de la porte, du document d01 ou du technicien (13,5 et 8). Les éléments sont décoratifs. La caisse ne contient pas de butin.

## Pour Claude

Copier zmb_sas.py et le GLB côte à côte dans unreal/ZMBLAND/Content/Python. Après zmb_import_carte.py, ouvrir L_LaBreche et exécuter zmb_sas.py. Le script réutilise le calibrage et les fonctions de la branche ue5. Il évite les doublons, désactive les collisions du complément et laisse la carte ouverte sans sauvegarde automatique. Pour retirer ce lot, supprimer uniquement l’acteur Sas_Accueil_V1. Ne pas importer le PNG dans le jeu.

Contrôler le raccord des panneaux sur le comptoir et l’écran mural, la stabilité des marquages au sol, la lecture de la note et le ramassage du badge. Réimport GLB et aperçu réalisés sous Blender. Syntaxe Python contrôlée, exécution Unreal et performances sur GTX 1050 Ti à vérifier. Apercu_Blender.png illustre le décor avec une approximation de la porte et de l’éclairage, sans HUD ni acteurs dynamiques.

## Crédits

Décor additionnel original ZMBLAND avec assistance ChatGPT, proposé sous CC0 1.0 dans la mesure des droits disponibles. https://creativecommons.org/publicdomain/zero/1.0/
https://github.com/estebanlarose11-source/ZMBDLND/tree/graphics-v3/Sas

Signalétique composée en DejaVu Sans Bold et convertie en géométrie, sans distribution du fichier de police. Aperçu de travail basé sur le décor et les objets de la branche ue5, conserver les crédits du CREDITS.md du jeu pour ces ressources préexistantes.
