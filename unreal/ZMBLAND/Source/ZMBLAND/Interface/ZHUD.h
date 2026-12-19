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
	/** Sous-titres d'une voix (dictaphone, radio) : qui parle, puis le texte phrase par phrase sur Dur secondes. */
	void Subtitle(const FString& Who, const FString& Text, float Dur);
	/** Les sous-titres sont-ils encore affichés ? */
	bool SubtitleOn() const;

private:
	void Bar(float X, float Y, float W, float H, float K, const FLinearColor& C, const FString& Label);

	void DrawSubtitle(float W, float H, float S, class UFont* F);

	FString SubWho;
	TArray<FString> SubParts;
	TArray<float> SubEnds;
	FString Msg;
	FLinearColor MsgColor = FLinearColor::White;
	float MsgUntil = 0.f;
};
