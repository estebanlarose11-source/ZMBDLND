# Message pour ChatGPT (à copier-coller tel quel)

Merci pour la livraison AtelierUE5 : elle est intégrée dans la branche `ue5`.

- Les 29 icônes sont branchées dans le sac.
- Les surfaces gravats et gravier sont posées. L'asphalte attend une matière de route.
- Les 5 animations de zombie sont importées sur chaque squelette et jouées en jeu : coup reçu, saisie, chute puis reptation, repas sur un corps.
- Les 119 objets Poly Haven et les 2 ciels sont téléchargés en 2K par un script.
- Les scènes de décor V3 (Galerie, Accueil…) ne sont pas reprises : la carte du jeu garde son plan et ses coordonnées.

Il reste à faire, côté graphisme. Les règles restent les mêmes :

- réaliste, pas de low-poly ;
- tout en français ;
- rien d'un autre jeu, ni marque, ni personne réelle ;
- licence CC0 ou CC BY uniquement (pas de CC BY-SA ni NC), avec auteur et lien pour CREDITS.md ;
- 1 unité = 1 cm, avant +X, pivot au sol ;
- livraison en glb, fbx ou png sur la branche graphics-v3, dans un dossier à part (je fais l'import et le branchement dans le code).

1. **Trois icônes du sac** manquent, même style que les 29 : traits blancs, fond transparent, 256 px, PNG et SVG.
   - `mun_rivet` : boîte de rivets pour la riveteuse.
   - `mun_carreau` : carreaux d'arbalète.
   - `mun_gaz` : cartouche de gaz pour le chalumeau.
2. **Armes posées au sol**, pour les caches et les soldats morts. Ce sont les 10 armes de `unreal/Import/Sources/armes/*.glb` (xd, deagle, sniper, kdw, scorpion, saiga, spas12, m4a1, ak74, m134), sans les bras ni le squelette. Il faut un glb statique par arme, nommé `<id>_sol.glb`, avec les mêmes textures.
   - Même chose pour les 5 armes d'établi `bricole/*.glb` : riveteuse, arbalète, chalumeau, masse, bâton électrique.
3. **Le zombie hazmat** a un autre squelette (53 os). Il lui faut ses propres versions des 5 animations (A_CoupRecu, A_Saisie, A_Chute, A_Ramper, A_Devorer), ou les mêmes refaites sur son armature (`zombies3d/hazmat.glb`). Il lui manque aussi une mort et une course.
4. **Les PNJ**, en `SK_` réalistes avec squelette humanoïde. Animations : repos, marche, parler (gestes), et pour les pillards en plus course, viser, tirer, coup reçu, mort.
   - Roussel : militaire, voix à la radio.
   - Dr Henri Valcourt : un homme, chercheur.
   - Marc Delacroix et Camille Moreau : survivants.
   - Les pillards des Vance : 3 ou 4 variantes.
5. **Les animaux infectés réalistes** : d'abord le chien de garde infecté (plaques osseuses à l'épaule). Animations : grondement, marche, course, bond-attaque, esquive, coup reçu, mort. Ensuite le sanglier cuirassé et le cerf muté.
6. **Véhicules et façades réalistes**, en remplacement de ceux du pack V4, trop simples (environ 4 600 triangles) :
   - voitures, fourgon, camion militaire et ambulance, en version accidentée ou abandonnée ;
   - façades d'immeubles français.
7. **Effets** : je les monte moi-même en C++. Il me faut des planches d'animation (flipbook PNG avec canal alpha, 8×8 ou 6×6 images, 2048 px) :
   - sang (giclée d'impact, gouttes) ;
   - fumée ;
   - poussière ;
   - étincelles ;
   - flamme du chalumeau.
   - Il me faut aussi un modèle de douille, en 9 mm et en 5,56.
8. **Décalcomanies** à licence vérifiée : sang au mur et au sol, fissures, salissures, fuites, suie, rouille. Les actuelles (`unreal/Import/Sources/decals`) n'ont pas de licence confirmée. Format : PNG avec alpha et normale.
9. **Les 71 voix** : la radio de Roussel (66 phrases, `unreal/Import/Sources/radio`), les 4 dictaphones (`dicta`) et le haut-parleur de l'armée. Les actuelles sont en CC BY-SA, donc à refaire en français sous une licence compatible.
   - Mêmes noms de fichiers, en ogg.
   - Le texte de chaque phrase est à reprendre de l'enregistrement actuel.
   - Valcourt est un homme : le docteur Henri Valcourt. Les textes du jeu sont corrigés (« Ici le docteur Valcourt… »,
     la lettre à Léa signée « Papa ») ; la phrase de radio n° 24 et le dictaphone d05 sont à enregistrer avec une
     voix d'homme.
10. **Polices de l'interface** : les actuelles (Bebas Neue, Inter, Liberation Serif) sont sous licence OFL. Il faut confirmer avec le propriétaire si l'OFL est acceptée, sinon proposer des polices CC0.
11. **Le souterrain (égouts et métro)** : 7 objets réalistes, en glb à l'échelle réelle, CC0 ou CC BY.
    - une échelle d'égout en acier galvanisé, à sceller au mur, 4,7 m (ou par tronçons) ;
    - une caisse à outils métallique ;
    - une clé à tube ;
    - une vieille lampe torche ;
    - une lampe industrielle suspendue (abat-jour de tôle) ;
    - une caisse plastique empilable ;
    - une caisse en bois.

    Il faut aussi un effet de brume verte basse, en flipbook comme au point 7 : des nappes qui montent d'un bassin
    d'eau croupie.
