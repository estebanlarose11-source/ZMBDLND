# Architecture Unreal Engine 5 — ZMBLAND · La Brèche

Le jeu est **100 % Unreal Engine 5** (passage décidé le 19 décembre 2026, ancienne version retirée du projet le même
jour ; trace complète dans `historique/`). On a gardé le scénario, le gameplay, les mécaniques, les coordonnées de la
carte et la progression. La direction artistique et les modèles 3D sont faits à part (ChatGPT, côté propriétaire)
et intégrés au fur et à mesure (voir `ASSETS-UE5.md` et `MANQUANTS.md`).

- **Branche `ue5`**. Le projet est dans `unreal/ZMBLAND/`.
- Les systèmes pas encore écrits en C++ ont leur **référence** dans `unreal/A-PORTER/scripts/` (l'ancien code, rangé
  là, que rien n'appelle) ; chacun est retiré quand son lot est fait (tableau plus bas).
- Langage : **C++** pour tout le jeu. Les Blueprints, cartes et matériaux sont des fichiers binaires qu'on ne peut pas
  écrire à la main : ce qui doit en être est fabriqué par les **scripts Python de l'éditeur** (`Content/Python/`).
  Les Blueprints restent possibles côté direction artistique (enfants des classes C++, pour régler un modèle ou une
  animation sans toucher au code).

## Comment on travaille

1. Claude écrit le C++ et les scripts Python et les pousse sur la branche `ue5` (il ne peut pas lancer Unreal).
2. Le propriétaire récupère la branche, compile, lance l'éditeur et joue.
3. Il renvoie : les erreurs de compilation (fenêtre « Liste d'erreurs » de Visual Studio ou journal d'Unreal),
   le journal du jeu (`Saved/Logs/ZMBLAND.log`, lignes `LogZMB`) et des captures.
4. Claude corrige et repousse. Un lot n'est coché dans `A-FAIRE.md` qu'après un essai réussi sur le PC.

## Règles d'architecture

| Ancienne version | Unreal |
|---|---|
| Singletons `G.*` (g.gd) | Sous-systèmes : `UGameInstanceSubsystem` (données, registre, sauvegarde) et `UWorldSubsystem` (partie en cours : quêtes, refuges, population…) |
| `data/*.json` | `Content/Data/*.json`, **mêmes fichiers**, lus par `UZDataSubsystem` (emportés dans le jeu, `DefaultGame.ini`) |
| Coordonnées en mètres, Y en haut (« repère carte ») | `ZCoord` (`Source/ZMBLAND/Core/ZCoord.h`) : (x, y, z) carte → (100 x, 100 z, 100 y) Unreal. Les données restent en mètres, repère carte ; on ne convertit qu'à la pose |
| `Cat.scene("camp/lit_camp")` (cat.gd + assets.json) | `UZAssetsSubsystem::Mesh("camp/lit_camp")`, chemins dans `Content/Data/assets_ue.json` (repli si vide) |
| Grille de 1 m (grid.gd) : collisions, trajets | Collisions physiques d'Unreal + **NavMesh** (Recast) pour les zombies ; la grille n'est gardée que là où le jeu la lit (champ de bruit, cases de refuge) |
| `MeshInstance3D` + matériaux PBR | `UStaticMeshComponent` / **Nanite** + matériaux maîtres et instances |
| `SpotLight3D`, `OmniLight3D`, lumière précalculée | Lumières dynamiques + **Lumen** (aucun précalcul) |
| Particules maison (fx.gd) | **Niagara** (`/Game/ZMB/VFX`), avec repli simple tant que les systèmes n'existent pas |
| Squelettes + AnimationTree (anim.gd) | `USkeletalMeshComponent` + Anim Blueprint (fait dans l'éditeur, par l'équipe artistique) ; le C++ ne donne que des variables (vitesse, état, coup) |
| Poupée Verlet (poupee.gd) | Ragdoll physique (Physics Asset du squelette) |
| HUD et écrans (hud.gd, sac_ecran.gd) | **UMG** construit en C++ (`UUserWidget` dont l'arbre est fait dans le code), style repris de l'image de référence du sac |
| `user://sauvegarde.json` | `USaveGame` (`UGameplayStatics::SaveGameToSlot`), même contenu, version 2 (refuges) |
| `--check` (vérifications automatiques) | Tests d'automatisation Unreal (`Outils > Session Frontend > Automation`, groupe `ZMB.`) |

## Correspondance des systèmes (ancienne version → C++)

Les scripts des lots U0 à U7a ont été retirés (portés) ; ceux des lots suivants sont dans `unreal/A-PORTER/scripts/`.

| Lot | Ancien script (référence) | Unreal |
|---|---|---|
| U0 | g.gd, main.gd (départ), player.gd (déplacement, endurance, lampe), inp.gd, cat.gd | `UZDataSubsystem`, `UZAssetsSubsystem`, `AZGameMode`, `AZPlayerController`, `AZPlayerCharacter` |
| U1 | level.gd, act2.gd, batiments.gd, maisons.gd, jardins.gd, rues.gd, souterrain.gd, valcourt.gd, kit.gd, bloc.gd, emballage.gd, mobilier.gd, nature.gd, mat.gd | La carte déjà exportée (`unreal/Import/Carte`) → `Content/Python/zmb_import_carte.py` qui la pose dans `L_LaBreche` (mêmes coordonnées) |
| U2 | player.gd (santé, endurance, souffle retenu, lampe qu'on secoue, pas qui s'entendent), sfx.gd | `AZPlayerCharacter`, `UZAudioSubsystem`, `AZHUD` (provisoire) |
| U3 | weapons.gd, armes.json | `UZWeaponComponent` : chargeurs, calibres, usure, enrayement, rechargements réalistes, tir à balles qui traversent |
| U4 | zombie.gd, director.gd (population fixe, H8), anim.gd, poupee.gd | `AZZombie` (vue, ouïe, erre / va voir / chasse / endormi, titube, boite, ragdoll), `UZPopulationSubsystem` (population.json, bruit), `UZEditorOutils` (volume de navigation) |
| U5 | sac.gd, sac_ecran.gd | `UZInventoryComponent` (grille 6 × 4, sac.json) + `UZSacWidget` (écran dessiné en code, flou, glisser-déposer, clavier et manette) |
| U6 | blessures.gd | `UZWoundsComponent` (plaies, jambe, morsure ; soins du sac ; HUD et silhouette du sac) |
| U7a | acces.gd, caches.gd, fouille.gd, documents.gd | `UZMondeSubsystem` (jeu.json, état de la partie), `AZDoor`, `AZSearchSpot`, `AZCorpse`, `AZGunPickup`, `AZDocument`, `UZDocWidget`, interface `IZInteractable` ; E / X du joueur, ligne d'aide du HUD |
| U7b | troc.gd, shop.gd, loot.gd, recit.gd | troc, butin des zombies, dictaphones, scènes figées |
| U8 | radio.gd, interphones.gd, quest.gd, quetes.gd, campagne.gd | progression : étapes de radio.json, quêtes, campagne |
| U9 | refuges.gd, sauvegarde.gd | refuges, `USaveGame` |
| U10 | hud.gd, main.gd (titre, options, score) | HUD, titre, pause, mort, carte |
| U11 | bruit.gd, peur.gd, vivant.gd, horde.gd, rayons.gd, fx.gd, speciaux.gd | bruit, peur, ville vivante, horde, rayons, effets (Niagara) |
| U12 | craft.gd, bricole.gd | établi et armes bricolées (sans les irréalistes) |
| U13 | extraction.gd, boss (campagne.gd) | Colosse, extraction, fins |
| — | film.gd, audit_murs.gd, occlusion.gd, precharge.gd, pbr.gd, paint.gd, miroir.gd | Pas portés : Unreal le fait déjà (Nanite, occlusion, streaming, Sequencer pour la bande-annonce) ou c'était un outil propre à l'ancien moteur |

La refonte « survival-horror réaliste » continue dans Unreal : **H8 à H17** (population fixe, IA, démembrement,
horde errante, barricades, histoire, PNJ, fins multiples, audio) sont faits directement en C++.

## Ce qu'il faut sur le PC

- **Unreal Engine 5.6 ou plus récent** (launcher Epic, gratuit). Si une version plus récente est installée :
  clic droit sur `ZMBLAND.uproject` → *Switch Unreal Engine version*.
- **Visual Studio 2022** (Community suffit), charges de travail « Développement Desktop en C++ » et
  « Développement de jeux en C++ » (avec le SDK Windows 10/11 coché).
- ~150 Go libres (moteur + projet + caches). Carte graphique : la GTX 1050 Ti (4 Go) fait tourner l'éditeur, mais
  Lumen et Nanite y seront lents ; régler l'éditeur en qualité « Moyenne » (menu du viewport > Scalabilité).
