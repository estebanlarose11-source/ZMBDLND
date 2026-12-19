#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "GameFramework/SaveGame.h"
#include "ZPartieSubsystem.generated.h"

class AZPlayerCharacter;

/** Les réglages du joueur (lot U10, G.settings) : écrits dans leur propre fichier, gardés d'une partie à l'autre. */
USTRUCT()
struct FZReglages
{
	GENERATED_BODY()

	UPROPERTY() float SensMouse = 1.f;     // ×
	UPROPERTY() float SensPad = 1.f;       // ×
	UPROPERTY() bool bInvert = false;      // axe vertical inversé
	UPROPERTY() float Fov = 75.f;          // degrés
	UPROPERTY() float Bright = 1.f;        // luminosité (biais d'exposition, ×)
	UPROPERTY() float Vol = 0.85f;         // volume général
	UPROPERTY() float Subs = 1.f;          // taille des sous-titres (×)
};

/** Le meilleur score d'un mode, et le meilleur temps de victoire (0 : pas encore gagné). */
USTRUCT()
struct FZRecord
{
	GENERATED_BODY()

	UPROPERTY() int32 Score = 0;
	UPROPERTY() float Time = 0.f;
};

UCLASS()
class ZMBLAND_API UZReglagesSave : public USaveGame
{
	GENERATED_BODY()

public:
	UPROPERTY() FZReglages R;
	UPROPERTY() TMap<FName, FZRecord> Records;
};

/** Un mode de jeu (game.json MODES) ramené à des facteurs sur les zombies de population.json. */
struct FZMode
{
	FName Id;
	FString Name;
	FString Desc;
	float HpK = 1.f;
	float DmgK = 1.f;
	float SpeedK = 1.f;
};

/** Fin de partie : score, records battus, record possible (pas de triche). */
struct FZFin
{
	int32 Score = 0;
	bool bNewScore = false;
	bool bNewTime = false;
	bool bOk = true;
};

/**
 * La partie au-delà d'une carte (lot U10, g.gd et main.gd) : le mode choisi à l'écran titre (Normal, Compliqué),
 * l'écran titre à montrer au prochain départ, les réglages du joueur et les records de chaque mode.
 * Le score : 10 par zombie, 15 de plus par tête ; à la victoire, un bonus (plus fort en Compliqué) et un bonus de
 * rapidité. Pas de record si une triche a servi (zmb.dieu, zmb.sanszombies).
 */
UCLASS()
class ZMBLAND_API UZPartieSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	static UZPartieSubsystem* Get(const UObject* WorldContext);

	/** Le mode de la partie en cours. */
	FName Diff = TEXT("normal");
	/** Le mode avec lequel les zombies de cette carte ont été posés. */
	FName SpawnedDiff = TEXT("normal");
	/** Montrer l'écran titre au prochain départ d'une carte (vrai au lancement du jeu). */
	bool bTitle = true;

	FZMode Mode(const UObject* WorldContext, FName Id = NAME_None);
	TArray<FName> ModeIds() const { return {TEXT("normal"), TEXT("hard")}; }

	FZReglages R;
	void SaveReglages();
	/** Applique les réglages : volume (tout de suite), champ de vision, sensibilité et luminosité (joueur). */
	void Apply(const UObject* WorldContext);
	void ApplyToPlayer(AZPlayerCharacter* P) const;

	const FZRecord* Record(FName Id) const { return Records.Find(Id); }
	int32 Score(const UObject* WorldContext, bool bWin) const;
	bool Cheated() const;
	/** Fin de partie (mort ou victoire) : met à jour le record du mode. */
	FZFin End(const UObject* WorldContext, bool bWin);

	static FString FmtTime(float Seconds);
	static FString Thousands(int32 N);

	/** La carte vue de dessus (ZCarte), faite une fois. */
	UPROPERTY(Transient) TObjectPtr<class UTexture2D> Carte;

private:
	TMap<FName, FZRecord> Records;
	static const TCHAR* Slot;
};
