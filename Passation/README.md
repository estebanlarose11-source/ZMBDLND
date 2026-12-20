# ZMBLAND • reprise dans Unreal 5.6

Les dossiers ci-dessous se trouvent sur graphics-v3. Copier les lots utiles séparément dans le projet ue5 et garder leurs crédits. Éviter la fusion globale des branches, qui ramènerait les anciennes sources du jeu. Avant de copier, lancer `python Passation/verifier.py` dans une copie de graphics-v3. Le contrôle compare les fichiers au moment de la livraison. Une différence peut aussi signaler une évolution volontaire.

## Premier essai dans le sas

1. Ouvrir une copie de L_LaBreche après génération de la carte. Suivre [Sas](../Sas/CREDITS.md). Contrôler le pivot et le passage de la caméra avant de sauvegarder. [Voir le cadrage Blender](../Sas/Apercu_Blender.png).
2. Depuis le départ, vérifier que le technicien reste visible, que le document d01 est accessible et que la caisse décorative ne propose aucune interaction. Essayer la porte sans badge puis fouiller le technicien et réessayer.
3. Raccorder [SonSas](../SonSas/CREDITS.md) à la ventilation, au lecteur et au rail. Vérifier la lisibilité de l’introduction radio et le retour au sas sans deuxième boucle sonore.
4. Capturer la première image en jeu et mesurer le temps GPU avec et sans décor, à résolution identique sur la GTX 1050 Ti. Contrôler les ombres et la mémoire vidéo avant de décider des distances de transition.

## Versions à privilégier

| Besoin | Sources | Point à vérifier |
|---|---|---|
| Quatre PNJ parlants | [Expressions](../Expressions/CREDITS.md) | Utiliser _L1 au loin. Les anciens Portraits et Distances sont des variantes. |
| Trois pillards | [Equipe](../Equipe/CREDITS.md), fichiers SK_Vance_* | Garder les versions masquées des autres PNJ dans un dossier distinct. |
| Animaux | [Faune](../Faune/CREDITS.md) | Remplace Bestiaire pour cet essai. Éviter de doubler le mouvement du bond par celui de l’IA. |
| Véhicules | [Convoi](../Convoi/CREDITS.md) de près et [Parc](../Parc/CREDITS.md) au loin | Vérifier les couleurs de sommets, les pivots et la transition. |
| Armes, Hazmat, façades, effets, douilles, décalcomanies et icônes | [SuiteUE5](../SuiteUE5/LISEZ-MOI.md) | Suivre les consignes par type, vérifier les unités et les licences. |
| Dialogues | [Doublage](../Doublage/README.md) puis [Synchro](../Synchro/README.md) | Préparer 71 nouvelles voix autorisées avant de calculer les courbes. |

Les maillages sont des prototypes à valider artistiquement. Aucun niveau de détail automatique, événement audio ou lecteur de courbes n’est installé par cette livraison. L’import, le rendu et le fonctionnement en jeu restent à vérifier.
