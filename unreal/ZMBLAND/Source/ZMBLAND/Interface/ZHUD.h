#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "ZHUD.generated.h"

/**
 * HUD provisoire dessiné directement (lots U2–U3), pour essayer le jeu tout de suite : vie, souffle, lampe, arme et
 * munitions, ligne d'état de l'arme, point de visée, messages. Le vrai HUD (UMG, style de l'écran du sac) : lot U10.
 */
UCLASS()
class ZMBLAND_API AZHUD : public AHUD
{
	GENERATED_BODY()

public:
	virtual void DrawHUD() override;

	UFUNCTION()
	void Say(const FString& Text, FLinearColor Color);

private:
	void Bar(float X, float Y, float W, float H, float K, const FLinearColor& C, const FString& Label);

	FString Msg;
	FLinearColor MsgColor = FLinearColor::White;
	float MsgUntil = 0.f;
};
