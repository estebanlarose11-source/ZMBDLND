#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "ZGameMode.generated.h"

/**
 * Le mode de jeu : pose le joueur au départ de la campagne (game.json -> START, dans le sas d'entrée),
 * même sans PlayerStart dans la carte. Port de main.gd (start_game) ; le reste de main.gd est réparti
 * dans les sous-systèmes (voir MIGRATION.md).
 */
UCLASS()
class ZMBLAND_API AZGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	AZGameMode();

	virtual void RestartPlayer(AController* NewPlayer) override;

	/** Point de départ lu dans game.json (coordonnées Godot : x, z en mètres, yaw en radians). */
	bool StartPoint(double& X, double& Z, double& Yaw) const;
};
