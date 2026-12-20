#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "ZMondeSubsystem.generated.h"

class AZDoor;
class AZSearchSpot;
class AZGunPickup;
class AZDocument;
class AZPlayerCharacter;

/** Un document (documents.json) : ce qu'on lit. */
struct FZDocText
{
	FName Id;
	FString Kind;            // rapport, carnet, photo, affiche, dictaphone…
	FString Titre;
	FString Entete;
	FString Texte;
	int32 Quete = 0;
	float Dur = 0.f;         // dictaphone : durée de l'enregistrement (s)
};

/**
 * Le monde du jeu au-delà du décor (lot U7) : pose
 * les acteurs de Content/Data/jeu.json (relevé sur la carte d'origine, repère carte) : portes, points de fouille et corps, armes
 * au sol, documents. Tient l'état à sauvegarder (lot U9) : zones ouvertes, codes de la partie, documents trouvés,
 * meubles fouillés, cadenas coupés, armes prises. Et la liste des choses qu'on peut utiliser (IZInteractable).
 */
UCLASS()
class ZMBLAND_API UZMondeSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual bool ShouldCreateSubsystem(UObject* Outer) const override;
	virtual void OnWorldBeginPlay(UWorld& World) override;
	static UZMondeSubsystem* Get(const UObject* WorldContext);

	// --- ce qu'on peut utiliser
	void Register(AActor* A) { Items.AddUnique(A); }
	void Unregister(AActor* A) { Items.Remove(A); }
	const TArray<TWeakObjectPtr<AActor>>& Interactables() const { return Items; }

	// --- état de la partie (sauvegarde : lot U9)
	UPROPERTY(SaveGame) TSet<FName> OpenZones;
	UPROPERTY(SaveGame) TSet<FName> OpenDoors;
	UPROPERTY(SaveGame) TMap<FName, FString> Codes;     // code -> « 4071 », tiré à chaque partie
	UPROPERTY(SaveGame) TSet<FName> FoundDocs;
	UPROPERTY(SaveGame) TSet<FName> DoneSpots;
	UPROPERTY(SaveGame) TSet<FName> Fabriquees;
	UPROPERTY(SaveGame) TMap<FName, FString> ResteFouille;
	UPROPERTY(SaveGame) TMap<FName, FName> TiroirBas;
	UPROPERTY(SaveGame) TSet<FName> HautVide;
	UPROPERTY(SaveGame) TMap<FName, int32> NiveauAbri;
	UPROPERTY(SaveGame) TSet<FName> Secourus;
	UPROPERTY(SaveGame) TMap<FName,int32> CoffrePersonnel;
	UPROPERTY(SaveGame) TMap<FName,int32> OrdresAllies;
	UPROPERTY(SaveGame) TMap<FName,FVector> PostesAllies;
	UPROPERTY(SaveGame) TMap<FName,float> DelaisAllies;
	UPROPERTY(SaveGame) TSet<FName> CutLocks;
	UPROPERTY(SaveGame) TSet<FName> TakenGuns;
	/** Courant du complexe : 0 coupé, 1 revient, 2 rétabli (lot U8). */
	UPROPERTY(SaveGame) int32 Power = 0;
	/** Le survivant du gymnase : 0 caché, 1 il a répondu (code de l'armurerie donné, il troque). */
	UPROPERTY(SaveGame) int32 Survivant = 0;
	/** Échanges faits (fin de partie : bilan). */
	UPROPERTY(SaveGame) int32 Trocs = 0;

	bool PlayingRecorder(float Now) const { return Now < DictaUntil; }
	bool ZoneOpen(FName Z) const { return OpenZones.Contains(Z); }
	void OpenZone(FName Z);
	FString Code(FName Id) const { const FString* C = Codes.Find(Id); return C ? *C : FString(TEXT("0000")); }
	/** Le code est-il écrit sur un document déjà trouvé ? */
	bool KnowsCode(FName Id) const;
	/** Nom d'un objet d'accès : [0] en capitales (message), [1] dans une phrase (« un pied-de-biche »). */
	FString ToolName(FName Id, bool bSentence) const;
	const FZDocText* Doc(FName Id) const { return Docs.Find(Id); }
	/** Le texte d'un document avec les codes de cette partie. */
	FString Fill(const FString& T) const;
	int32 DocCount() const { return Docs.Num(); }

	AZDoor* FindDoor(FName Id) const;
	AZDocument* FindDocument(FName Id) const;
	/** Une caisse vient d'être fouillée : l'arme qu'elle cache apparaît dessus. */
	void RevealGun(FName SpotId);
	/** Table de fouille d'une sorte : poids de [rien, munitions, troc, objet à lancer, piles, soin]. */
	TArray<float> LootTable(FName Kind) const;
	/** Un bien à troquer qu'on trouve dans un meuble de cette sorte (troc.json BIENS : plutôt rangé là). */
	FName TrocFind(FName Kind) const;
	/** Le bruit (pas, porte forcée…) : les zombies l'entendent (UZPopulationSubsystem). */
	void Noise(const FVector& Where, float RangeM, FName Kind) const;

	/** Un zombie vient de tomber là (centre du corps) : parfois il lâche une boîte de munitions, des piles ou une
	 *  trousse (AZLootDrop). 16 % par zombie, jusqu'à 42 % quand le joueur manque de munitions, au plus tard une boîte
	 *  toutes les 9 éliminations ; piles plus probables quand la lampe faiblit ; trousse rare. 14 au sol au plus. */
	void ZombieKilled(const FVector& Where);

	/** Lit un document (pause, écran plein) ; le marque trouvé. Un dictaphone se joue sans pause, sous-titré. */
	void ReadDoc(FName Id, AZPlayerCharacter* P);

private:
	void SpawnAll();
	void LoadDocs();

	TArray<TWeakObjectPtr<AActor>> Items;
	UPROPERTY(Transient) TArray<TObjectPtr<AZDoor>> Doors;
	UPROPERTY(Transient) TArray<TObjectPtr<AZGunPickup>> Guns;
	UPROPERTY(Transient) TArray<TObjectPtr<AZDocument>> Documents;
	TMap<FName, FName> CodeDocs;                        // code -> document qui le donne
	TMap<FName, TArray<FString>> Tools;                 // objet d'accès -> [capitales, phrase]
	TMap<FName, TArray<float>> Loot;
	TMap<FName, FZDocText> Docs;
	TArray<TPair<FName, TArray<FName>>> Biens;          // bien -> sortes de meubles où on le trouve surtout
	float DictaUntil = -1.f;                            // un dictaphone joue jusqu'à ce moment (temps du monde)
	int32 SinceDrop = 0;                                // éliminations depuis la dernière boîte de munitions
	TArray<TWeakObjectPtr<AActor>> Drops;               // butin au sol, le plus ancien d'abord
};
