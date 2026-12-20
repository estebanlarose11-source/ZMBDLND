#pragma once

#include "CoreMinimal.h"
#include "GameFramework/SaveGame.h"
#include "ZSaveGame.generated.h"

/** Les propriétés SaveGame d'un objet (sous-système, composant du joueur), écrites telles quelles. */
USTRUCT()
struct FZSaveBlob
{
	GENERATED_BODY()

	UPROPERTY() TArray<uint8> Bytes;
};

/**
 * La partie écrite à un refuge (lot U9, sauvegarde.gd) : le joueur (où il est, sa vie, sa lampe) et, pour chaque
 * objet qui tient l'état de la partie, ses propriétés marquées SaveGame (UZSaveSubsystem::Store).
 * Clés des blocs : monde, progression, population, armes, sac, blessures.
 */
UCLASS()
class ZMBLAND_API UZSaveGame : public USaveGame
{
	GENERATED_BODY()

public:
	static constexpr int32 CurrentVersion = 1;

	UPROPERTY() int32 Version = CurrentVersion;
	/** Pourquoi elle a été écrite : « refuge forte », « console »… */
	UPROPERTY() FString Why;
	UPROPERTY() FDateTime Date;
	/** Temps de jeu (s), pauses non comprises. */
	UPROPERTY() float PlayTime = 0.f;
	/** Le refuge où l'on a dormi (on y reprend à la mort). */
	UPROPERTY() FName Refuge;
	/** Le titre de la quête en cours (bouton « Continuer »). */
	UPROPERTY() FString Quest;
	/** Le mode de la partie (normal, hard). */
	UPROPERTY() FName Diff = TEXT("normal");

	// --- le joueur
	UPROPERTY() FVector Where = FVector::ZeroVector;    // position Unreal de l'acteur (centre de la capsule)
	UPROPERTY() float Yaw = 0.f;                        // vers où il regarde (degrés Unreal)
	UPROPERTY() float Health = 100.f;
	UPROPERTY() float Battery = 1.f;
    UPROPERTY() float GuestHealth = 100.f;
    UPROPERTY() float GuestBattery = 1.f;

	UPROPERTY() TMap<FName, FZSaveBlob> Blobs;
};
