# Import dans Unreal 5.6 : ce qui faisait planter, et comment relancer

## La cause du plantage (corrigée le 20 décembre 2026)

1. **Textures WebP dans les .glb** : 85 modèles exportés de Godot (les 9 zombies texturés, le corbeau, les armes, les
   plantes, le butin, la rame, le banc et le portillon du métro…) avaient leurs images en WebP, marquées « obligatoires »
   (`EXT_texture_webp`) et sans image de secours. L'importeur glTF d'Unreal 5.6 ne lit pas le WebP : il crée des
   textures **vides**. Les matériaux d'Interchange (`M_Default`, `M_Transmission`) pointent sur elles, d'où
   « Texture not valid! UE-23902! Parameter (NormalTexture) » puis le plantage dans le rendu
   (`EXCEPTION_ACCESS_VIOLATION`, `UnrealEditor_RHI` / `SlateRHIRenderer` : l'éditeur dessine une texture qui n'existe pas).
   C'est aussi pour ça que **les zombies ne s'importaient pas correctement**.
   → Toutes les images WebP sont maintenant en JPEG (qualité 95) ou en PNG (images transparentes) :
   `python3 unreal/Outils/glb_sans_webp.py unreal/Import`.
2. **Deux morceaux de carte abîmés** (`acte2_0_-1.glb`, `acte2_0_0.glb`) : une primitive vide (0 triangle) dont le bloc de
   données était hors du fichier. Unreal lit alors en dehors du fichier et crée une section vide
   (« LogStaticMesh: Invalid material »). Les **zombies soldat et hazmat** avaient un champ interdit dans leurs
   animations. → `python3 unreal/Outils/glb_reparer.py unreal/Import`.
3. **Mémoire** : les 400 imports s'enchaînaient sans laisser Unreal finir ses compilations (textures, Nanite, shaders) ni
   libérer la mémoire. → nouvelle fonction C++ `UZEditorOutils::AttendreCompilation` (pause tous les 8 imports et après
   chaque zombie).

4. **Suite de la reprise (20 décembre 2026, soir)**, vérifiée hors Unreal :
   - **Zombie hazmat** : son modèle n'a que 4 animations (repérage, attaque, repos, marche), **ni course ni mort**.
     Le script lui réclamait les 5 : il le **réimportait à chaque lancement** (import « incomplet ») et finissait
     toujours en « Import incomplet » (2 erreurs). Il ne réclame plus que les animations présentes dans le .glb, et
     écrit une ligne ATTENTION pour hazmat. En jeu, rien ne change : il marche au lieu de courir, ragdoll à la mort.
   - **Arbalète** (`Sources/bricole/arbalete.glb`) : des poids d'os sans aucun squelette (avertissement Khronos
     `NODE_SKINNED_MESH_WITHOUT_SKIN`), ambigu pour l'importeur (maillage statique ou à squelette ?). Retirés par
     `glb_reparer.py` ; le fichier ayant changé, il est réimporté une fois, tout seul.
   - **Poly Haven** passe maintenant par le même importeur que la carte : reprise après plantage, textures vides
     refusées, pauses mémoire (avant, un dossier à moitié écrit par un plantage était réutilisé tel quel).

Vérification : les 402 .glb passent le validateur officiel de Khronos sans erreur (`npx gltf-validator`, ou le petit
script de `glb_reparer.py`) ; `ZMB_TOUT_IMPORTER.py` refuse maintenant tout .glb avec du WebP ou un bloc abîmé
**avant** de toucher à la carte.

## Relancer, sur chaque PC

1. Fermer Unreal. Récupérer la branche `ue5` (`git pull`).
2. Recompiler : double-clic sur `ZMBLAND.uproject` → « Oui » pour reconstruire (ou Visual Studio : Development Editor /
   Win64 → Générer la solution). **Obligatoire** : le script refuse de démarrer sans `AttendreCompilation`.
3. Ouvrir `L_LaBreche`, puis **Outils > Exécuter un script Python… → `Content/Python/ZMB_TOUT_IMPORTER.py`**.
   Les fichiers corrigés (liste : `unreal/Import/REIMPORTER.json`) sont réimportés **une seule fois**, tout seuls :
   les zombies déjà importés avec leurs textures vides sont refaits.
4. Envoyer à Claude : `Saved/ZMB_IMPORT.txt`, `Saved/zmb_import_carte.txt`, `Saved/zmb_import_zombies.txt` et
   `Saved/Logs/ZMBLAND.log`.

## Si Unreal plante quand même

Relancer simplement `ZMB_TOUT_IMPORTER.py` : rien n'est recommencé depuis le début.
- `Saved/ZMB_reprise.json` garde le fichier qui était en cours d'import. Au lancement suivant, son dossier (peut-être à
  moitié écrit) est effacé et refait ; ce qui est déjà importé n'est pas refait.
- Après **2 plantages sur le même fichier**, il est sauté (ligne ATTENTION dans le rapport), pour que le reste passe.
  Envoyer à Claude le nom du fichier (`Saved/ZMB_derniere_etape.txt`). Pour réessayer : effacer `Saved/ZMB_reprise.json`.
- Matériaux : tout paramètre de texture vide ou pointant sur une texture vide est remplacé (normale neutre du moteur
  pour le relief, blanc sinon), avec une ligne ATTENTION par matériau réparé. Rien n'est caché : chaque réparation est
  écrite dans le rapport.
