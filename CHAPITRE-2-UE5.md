# Chapitre 2 · L'aéroport — notes d'intégration Unreal Engine 5 / C++

Ce document dit comment monter l'aéroport dans Unreal Engine 5 (5.6 ou plus récent) : géométrie, collisions, voiturette à deux
places, volumes de déclenchement, passages d'une zone à l'autre. Les noms de classes suivent ceux du module `ZMBLAND` (préfixe `Z`).
Les points d'intérêt et leurs positions sont dans `CHAPITRE-2.md`.

## 1. Repère, échelle, découpage

- Les positions de `CHAPITRE-2.md` sont en mètres `(x, z)`, hauteur `y`. Passage vers Unreal par `ZCoord::ToUE` :
  `(x, y, z)` → `(100·x, 100·z, 100·y)` cm. Regard : `ZCoord::FacingYaw`.
- Site : 2 640 × 1 730 m. Une seule carte `L_Aeroport`, en **World Partition** (cellules de 128 m, portée de chargement 256 m).
- Une **Data Layer** par étage : `DL_Exterieur`, `DL_Sous1`, `DL_Sous2`, `DL_Hotel`, `DL_Chambres`, `DL_Terrasse`, `DL_Vigie`,
  `DL_CabineB2`, `DL_CabineD2`, `DL_CabineS04`. L'extérieur reste chargé ; les autres s'activent par les passages (§ 6).
- **HLOD** pour les terminaux, le Satellite, la tour et les avions : on les voit à plus d'un kilomètre.
- Avions, sièges, bagages, voitures : `UHierarchicalInstancedStaticMeshComponent`, un par modèle et par cellule. Nanite pour les
  bâtiments et les fuselages ; **pas** pour les vitres (translucides), qui restent des maillages simples.

| Étage | Sol (m) | Où |
|---|---|---|
| Extérieur, dépôt, hangars, sous-sols | 0 | tout le site |
| Halls T1 / T2, jetées, Satellite | 5,2 | intérieur |
| Cabines d'avion | 2,95 | vols B2, D2, S04 |
| Hôtel : hall, restaurant | 24,0 | au-dessus du T2 |
| Hôtel : chambres | 28,4 | au-dessus du T2 |
| Hôtel : terrasse | 32,8 | au-dessus du T2 |
| Vigie de la tour | 70,5 | centre |

## 2. Collisions

Canaux à déclarer dans `DefaultEngine.ini` : `ZTrace_Interact` (trace), `ZObj_Cart` (objet), `ZObj_Trigger` (objet).

| Profil | Type | Joueur | Voiturette | Infecté | Balles | Remarque |
|---|---|---|---|---|---|---|
| `ZDecor` | WorldStatic | bloque | bloque | bloque | bloque | murs, piliers, comptoirs |
| `ZMobilier` | WorldStatic | bloque | bloque | bloque | bloque | boîtes simples, jamais le maillage détaillé |
| `ZVitre` | WorldDynamic | bloque | bloque | bloque | bloque puis casse | au 1er impact : collision coupée, éclats |
| `ZPetit` | WorldStatic | ignore | ignore | ignore | ignore | papiers, produits, débris < 25 cm |
| `ZVoiturette` | `ZObj_Cart` | bloque | bloque | chevauche | bloque | l'infecté est renversé par code |
| `ZMurVoiturette` | WorldStatic | ignore | **bloque** | ignore | ignore | ferme les bâtiments aux voiturettes |
| `ZDeclencheur` | `ZObj_Trigger` | chevauche | chevauche | ignore | ignore | `QueryOnly` |

- Collisions simples (boîtes, convexes) partout ; `Use Complex As Simple` seulement pour les rampes et l'anneau du Satellite.
- Marches ≤ 35 cm : `MaxStepHeight = 45`. Escaliers et escalators : une rampe invisible par-dessus les marches.
- `ZMurVoiturette` devant chaque porte large : halls T1 et T2, jetées, Satellite, sous-sols, tour. Le joueur à pied ne le sent pas.
- Maillage de navigation : agent `Humanoide` (rayon 35, hauteur 180, marche 45). La zone de la route verte est un
  `UNavArea` à coût 0,5 pour que le compagnon la choisisse à pied.

## 3. La voiturette : `AZVoiturette`

Premier véhicule pilotable. Conduite simple et fiable (pas de roues simulées) : un `APawn` avec son propre composant de mouvement.

```cpp
UCLASS()
class ZMBLAND_API AZVoiturette : public APawn, public IZInteractable
{
	GENERATED_BODY()
public:
	AZVoiturette();

	UPROPERTY(VisibleAnywhere) TObjectPtr<UBoxComponent> Coque;          // racine, demi-taille 125 × 62 × 45, profil ZVoiturette
	UPROPERTY(VisibleAnywhere) TObjectPtr<UStaticMeshComponent> Caisse;
	UPROPERTY(VisibleAnywhere) TObjectPtr<UZVoituretteMovement> Conduite;
	UPROPERTY(VisibleAnywhere) TObjectPtr<USceneComponent> SiegeConducteur;   // gauche
	UPROPERTY(VisibleAnywhere) TObjectPtr<USceneComponent> SiegePassager;     // droite
	UPROPERTY(VisibleAnywhere) TObjectPtr<USceneComponent> SiegeArriere;      // compagnon, quand les deux sièges sont pris
	UPROPERTY(VisibleAnywhere) TObjectPtr<USceneComponent> SortieGauche;
	UPROPERTY(VisibleAnywhere) TObjectPtr<USceneComponent> SortieDroite;
	UPROPERTY(VisibleAnywhere) TArray<TObjectPtr<USpotLightComponent>> Phares;
	UPROPERTY(VisibleAnywhere) TObjectPtr<UAudioComponent> Moteur;

	UPROPERTY(ReplicatedUsing = OnRep_Sieges) TObjectPtr<APawn> Conducteur;
	UPROPERTY(ReplicatedUsing = OnRep_Sieges) TObjectPtr<APawn> Passager;
	UPROPERTY(EditAnywhere, Replicated) bool bBatterie = true;           // voyant vert / rouge
	UPROPERTY(EditAnywhere) FName Cle = "cle_voiturette";                // objet demandé la première fois

	UFUNCTION(Server, Reliable) void ServerMonter(APawn* Qui, EZSiege Siege);
	UFUNCTION(Server, Reliable) void ServerDescendre(APawn* Qui);

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
protected:
	UFUNCTION() void OnRep_Sieges();
	bool PlaceLibre(const USceneComponent* Sortie, FVector& Ou) const;   // balayage de capsule avant de descendre
};
```

### Réglages (`UPROPERTY(EditAnywhere, Category = "Conduite")` de `UZVoituretteMovement`)

| Réglage | Valeur | Rôle |
|---|---|---|
| `VitesseMax` | 940 cm/s (34 km/h) | marche avant |
| `VitesseArriere` | 300 cm/s | marche arrière |
| `Acceleration` | 290 cm/s² | démarrage doux |
| `Freinage` / `FreinMoteur` | 800 / 750 cm/s² | gaz inverse / gaz relâché |
| `Empattement` | 162 cm | rayon de braquage (modèle bicyclette) |
| `MarcheMax` | 42 cm | hauteur franchissable |
| `RayonAvantArriere` | 68 cm | deux sphères à ± 78 cm du centre |
| `VitesseRenverse` | 320 cm/s | au-delà, un infecté touché tombe |

### Déplacement (dans `TickComponent`, 60 Hz)

1. Vitesse : `FInterpConstantTo` vers `Gaz × VitesseMax`. Cap : `v / Empattement × tan(angle du volant)`, angle réduit avec la vitesse.
2. `SafeMoveUpdatedComponent` avec balayage. Sur un choc : `SlideAlongSurface`, vitesse × 0,35, bruit de tôle si > 250 cm/s.
3. Sol : deux traces vers le bas (avant, arrière). Écart > `MarcheMax` = refus d'avancer. Le tangage vient des deux hauteurs.
4. Infectés : `OverlapMultiByObjectType` sur la coque. Au-dessus de `VitesseRenverse` : dégâts + projection, vitesse × 0,8.
5. Bruit : `UAISense_Hearing::ReportNoiseEvent`, portée 9 m à l'arrêt, 28 m à fond.

### Conducteur et passager

- **Conducteur** : `Possess(Voiturette)`, personnage attaché au siège (`SnapToTarget`), capsule en `NoCollision`, mouvement en
  `MOVE_None`, pose assise + mains sur le volant (IK sur deux repères du volant). Pas de tir au volant.
- **Passager joueur (duo)** : il **garde** son personnage et son contrôleur. Attaché au siège droit, regard libre limité à ± 130°,
  arme de poing et pistolet-mitrailleur autorisés. Rien n'est envoyé à la conduite.
- **Passager compagnon** : `UBTTask_MonterVoiturette` : quand le joueur est au volant et le siège libre, le compagnon marche vers
  `SortieDroite` (rayon 120 cm), puis s'attache. S'il est à plus de 25 m ou bloqué 6 s : replacé sur le siège hors de la vue.
- **À trois** (deux joueurs + le compagnon) : le compagnon laisse le siège droit et passe sur la plage arrière (`SiegeArriere`, dos à la route).
- **Descendre** : essayer le côté du siège, puis l'autre côté, puis l'arrière (balayage de capsule). Aucun côté libre : on reste assis
  avec le message « Pas la place de descendre ». Interdit au-dessus de 150 cm/s.
- **Réseau** : l'hôte fait foi. Mouvement simulé chez le conducteur et corrigé par l'hôte (`FSavedMove` maison : gaz, volant, dt).
  Sièges répliqués ; l'attache se fait dans `OnRep_Sieges` pour que les deux écrans soient identiques.

## 4. Volumes de déclenchement

Une classe de base, `AZDeclencheur` (`UBoxComponent`, profil `ZDeclencheur`) :

```cpp
UPROPERTY(EditAnywhere) FName Id;                 // « sat_lumiere »
UPROPERTY(EditAnywhere) int32 EtapeMin = 0;       // l'histoire doit en être là
UPROPERTY(EditAnywhere) int32 EtapeApres = -1;    // étape donnée après
UPROPERTY(EditAnywhere) bool bUneFois = true;
UPROPERTY(EditAnywhere) bool bAPiedSeulement = false;
UPROPERTY(EditAnywhere) bool bAttendreLeDuo = false;   // les deux joueurs à moins de 15 m
UPROPERTY(EditAnywhere) TSoftObjectPtr<ULevelSequence> Scene;
FZDeclenche OnDeclenche;                          // multicast
```

| Id | Centre (x, z), y | Demi-taille (m) | Étape | Effet |
|---|---|---|---|---|
| `depot_entree` | (−875, 335), 0 | 20 × 8 × 3 | 2 → 3 | objectif « Prends une clé au bureau d'accueil » |
| `sat_arrivee` | (−276, 0), 0 | 10 × 10 × 3 | 5 → 6 | fin de la route verte, objectif « Traverse le Satellite » |
| `sat_lumiere` | (−371, 71), 5,2 | 7 × 7 × 2,5 | 6 → 7 | **scène de la lumière**, objectif « Rejoins le terminal 2 » |
| `t2_entree` | (−10, 97), 0 | 10 × 9 × 4 | 7 | titre « TERMINAL 2 », sauvegarde |
| `t2_pharmacie` | (152, 199), 5,2 | 8 × 6 × 2,5 | 7 → 8 | objectif « Soigne la jambe d'Élise » |
| `hotel_hall` | (150, 168), 24 | 6 × 6 × 2 | 9 → 10 | titre « HÔTEL LE ZÉNITH », zone sûre |
| `carburant_bruit` | (935, 528), 0 | 30 × 30 × 6 | 14 | la pompe tourne : vagues d'infectés pendant 60 s |
| `piste_depart` | (1165, −690), 0 | 25 × 25 × 8 | 15 → 16 | prise de contrôle de l'avion, scène de fin |

### La scène de la lumière (`LS_Satellite_Lumiere`, 14 s)

1. `sat_lumiere` : le joueur est **à pied**, étape 6, aucun infecté à moins de 12 m (sinon attendre qu'ils tombent, 20 s au plus).
2. Fondu de 0,4 s, commandes coupées, `ULevelSequencePlayer`, personnages repris par la séquence (`Possessable`).
3. Plan 1 : Élise s'arrête et tend le bras. Plan 2 : à travers la baie, la rangée de fenêtres allumées au-dessus du terminal 2.
   Plan 3 : les deux visages, la décision. Le duo voit la même scène (lancée par l'hôte, `Multicast` avec l'heure du serveur).
4. Fin : retour à la caméra du joueur, face à la baie ; `EtapeApres = 7` ; le repère de l'objectif passe sur le terminal 2.
5. Passable en maintenant une touche ; en duo, les deux doivent la tenir. L'effet (étape 7) est donné dans tous les cas.

L'avance : les fenêtres de l'hôtel (matière émissive) s'allument **avant** la scène, dès l'étape 6, pour qu'un joueur curieux puisse
les voir tout seul depuis le tarmac.

## 5. L'histoire et la sauvegarde

- `UZAeroportSubsystem : UGameInstanceSubsystem` : `int32 Etape`, `float Heure`, `TSet<FName> Vus`, délégué `OnEtape`.
  Les 17 étapes sont une `UDataTable` (`Objectif`, `Repere`, `Heure`), jamais écrites en dur.
- `Heure` règle le soleil, la lune, la brume et l'exposition par des `UCurveFloat` ; elle glisse vers l'heure de l'étape (jamais de saut).
- Sauvegarde à chaque étape et à chaque passage d'étage, dans `UZSaveGame` : étape, étage, position, voiturettes (position, batterie),
  fouilles faites, armes prises, boîte mystère.

## 6. Passer d'une zone à l'autre

`AZPassage` : un volume à chaque bout (escalier, escalator, ascenseur, porte d'avion), les deux Data Layers, le repère d'arrivée.

- **Sans coupure** (escaliers, escalators, portes d'avion) : l'étage voisin est **chargé caché** quand le joueur est à moins de 45 m
  (`EDataLayerRuntimeState::Loaded`), puis **activé** au premier volume. L'ancien est rendu au chargement 8 m après le second volume.
- **Ascenseur de l'hôtel** : portes fermées (1,2 s), activation de `DL_Hotel`, déplacement de la cabine, portes ouvertes quand
  `IsStreamingCompleted()` répond vrai. Pas d'écran de chargement.
- Le compagnon et l'autre joueur suivent : s'ils sont à moins de 6 m, ils passent ensemble ; sinon ils arrivent par le même passage.
- **Duo sur deux étages** : l'infecté mené par le joueur qui part est confié à l'autre s'il reste (`SetOwner`), sinon supprimé ; ceux d'un autre
  étage ne sont pas répliqués (`IsNetRelevantFor` compare l'étage). L'histoire (`Etape`) est commune, les scènes se lancent ensemble : le joueur
  resté ailleurs est amené sur place derrière le fondu.
- Les voiturettes ne passent jamais d'un étage à l'autre.
- Coupures utiles : au sous-sol, `DL_Hotel`, `DL_Chambres` et `DL_Terrasse` déchargés, soleil sans ombres ; à l'hôtel, sous-sols déchargés.

## 7. Contraintes à vérifier avant de fermer la carte

- La route verte (1,3 km) : 8 m de large au moins, aucun obstacle à moins de 1,5 m de l'axe, aucune marche > 10 cm, rayon des virages ≥ 6 m.
- Test automatique : une voiturette conduite par `UZTestRoute` fait dépôt → Satellite → terminal 2 en moins de 3 min 30 sans choc.
- Depuis chaque étage, chaque point de fouille et chaque arme est atteignable à pied (parcours du maillage de navigation).
- Chaque voiturette garée laisse au moins un côté libre pour descendre.
- Budget : 60 images/s en 1080p sur la carte visée, 2 000 appels de dessin et 2 millions de triangles au plus en intérieur, 3 h de jeu sans
  coupure de chargement.
