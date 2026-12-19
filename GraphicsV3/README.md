# ZMBLAND · Ressources pour la branche ue5

Les fichiers de cette branche sont rangés sous GraphicsV3 pour éviter toute interférence avec le projet C++. La branche est issue de main. Ne pas fusionner main dans ue5 pour récupérer cet art.

## Récupération du dossier depuis la branche de travail

Depuis la racine du dépôt, après avoir sauvegardé toute modification locale du dossier GraphicsV3, exécuter les deux commandes suivantes.

```sh
git fetch origin graphics-v3
git restore --source=origin/graphics-v3 -- GraphicsV3
```

Le dossier importé reste à ajouter au prochain commit de la branche de travail si souhaité. Conserver les chemins relatifs. Les textures et les maillages sont des sources, pas des .uasset déjà reliés au projet.

## Ordre conseillé pour Claude

1. Commencer par ZMBLAND/textures. Chaque dossier contient Diffuse en sRGB, arm en Masks linéaire (R occlusion, G rugosité, B métal) et nor_dx en Normalmap DirectX. Ne pas inverser le vert des nor_dx. Les normales nor_gl servent au glTF. Dans V3/Metal4K la normale est OpenGL, inverser le vert pour un import manuel dans UE. Voir Sources.csv pour le détail des ressources Poly Haven CC0.
2. Sur une copie de la carte 5.6 déjà générée avec le maître M_ZMB_Surface, sélectionner les acteurs statiques souhaités. Lancer ZMBLAND/V4/UE5/Previsualiser.py depuis l’éditeur Unreal. Le script crée les textures sous /Game/ZMB/Textures/V4 et les instances sous /Game/ZMB/Materiaux/Instances/V4, puis prévisualise sur les composants sélectionnés portant des slots ZM_. Il ne remplace ni les fichiers C++ ni le registre. Il conserve les paramètres non redéfinis du parent, y compris les émissions. Vérifier les teintes et UV manuellement. Il ne sauvegarde pas le niveau. Les assets créés sont sauvegardés séparément. Les instances déjà présentes sont conservées. Pour appliquer durablement, adapter l’importeur de la branche ue5 après revue. Relancer l’importeur d’origine peut annuler les changements de niveau.
3. Relire Correspondances.json et Inventaire.csv. Les 139 matières nommées ont une proposition de nouvelle surface, ce qui ne couvre pas automatiquement les matières anonymes ni les matériaux incorporés aux objets. L’inventaire contient les 314 identifiants lus dans assets_ue.json à la révision 7059d3e. Les mentions de réemploi identifient les ressources à différencier de l’ancien jeu. Le champ « à produire » signifie qu’un remplacement final distinct n’est pas validé.
4. V4/Faune contient deux prototypes animés. Veille, Trot, Menace, Assaut et Impact sont des mouvements sur place. Prévoir un squelette et un Physics Asset propres aux quadrupèdes, ajuster les contacts des pattes et les durées. Voir ANIMAUX_INFECTES.md. La rareté et la résistance demandées restent à implémenter par Claude. Ne pas déduire les dégâts de la longueur d’un clip.
5. Pour V4/Ville, utiliser les glTF avec leur .bin et les cartes partagées. Les 14 véhicules et les 4 modules de façade sont des propositions statiques. Conserver les volumes de collision et les ouvertures du niveau. Vérifier l’axe avant, les dimensions et le pivot contre l’original avant d’inscrire un chemin dans assets_ue.json. Certains modèles de référence regroupent plusieurs éléments et ne sont pas substituables un pour un. Les façades ne contiennent pas l’intérieur complet des maisons.
6. Tester la cohérence de la lumière, les matériaux et le coût mémoire sur une zone témoin avant d’étendre le remplacement. Les nouveaux modèles ont été réimportés dans Blender. La compilation et le rendu UE5 restent à valider. Les proportions, l’usure et les articulations des prototypes demandent encore une passe artistique.

Seuls les éléments graphiques et la documentation sont livrés. Les branches de travail du jeu, le scénario, le code C++ et les sauvegardes n’ont pas été modifiés par ces commits.
