#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "ZGameMode.generated.h"

/**
 * Le mode de jeu : pose le joueur au départ de la campagne (game.json -> START, dans le sas d'entrée),
 * même sans PlayerStart dans la carte. Le reste du déroulé de la partie est réparti
 * dans les sous-systèmes (voir MIGRATION.md).
 */
UCLASS()
class ZMBLAND_API AZGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	AZGameMode();
    virtual void InitGame(const FString& MapName, const FString& Options, FString& ErrorMessage) override;
    virtual void Logout(AController* Exiting) override;
    virtual void PreLogin(const FString& Options, const FString& Address, const FUniqueNetIdRepl& UniqueId, FString& ErrorMessage) override;
    virtual void PostLogin(APlayerController* NewPlayer) override;

	virtual void RestartPlayer(AController* NewPlayer) override;

	/** Point de départ lu dans game.json (repère carte : x, z en mètres, yaw en radians). */
	bool StartPoint(double& X, double& Z, double& Yaw) const;
};
