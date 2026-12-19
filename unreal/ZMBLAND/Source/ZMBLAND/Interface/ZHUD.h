#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "ZHUD.generated.h"

/**
 * Le HUD du jeu (lot U10c, dans le style de l'écran du sac : panneaux sombres bordés, texte net en police Slate) :
 * en bas à gauche vie, souffle, lampe et soins ; en bas à droite l'arme et ses munitions ; en haut à gauche la quête
 * et l'objectif ; en haut à droite la mini-carte (nord en haut, l'objectif au bord s'il est loin) ; au milieu la
 * ligne d'aide, les messages et les sous-titres. Rien ne bouge avec la caméra. À la mort, seul le voile rouge reste
 * (l'écran de fin, UZMenuWidget, prend la suite).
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
	/** Une nouvelle étape : l'objectif (haut gauche) ressort quelques secondes. */
	void NewObjective();

private:
	/** Texte net (police Slate) : Size en pixels de l'image de référence 1080 p ; Align 0 gauche, 1 centre, 2 droite. */
	FVector2D Txt(const FString& Str, float X, float Y, float Size, const FLinearColor& Col, int32 Align = 0, bool bBold = false);
	FVector2D Measure(const FString& Str, float Size, bool bBold = false) const;
	/** La touche du clavier d'une action, telle que réglée dans les Options (« E », « Maj »…). */
	FString KeyOf(FName Id) const;
	/** Un panneau du sac : fond sombre, bord fin, trait d'accent à gauche (si Accent.A > 0). */
	void Panel(float X, float Y, float W, float H, const FLinearColor& Accent = FLinearColor::Transparent);
	void Bar(float X, float Y, float W, float H, float K, const FLinearColor& C);
	void Diamond(const FVector2D& Q, float R, const FLinearColor& C);

	void DrawVitals(class AZPlayerCharacter* P, float W, float H);
	void DrawWeapon(class AZPlayerCharacter* P, float W, float H);
	void DrawPrompt(class AZPlayerCharacter* P, float W, float H);
	/** Lot U10c : la mini-carte (ZCarte), 46 m autour du joueur en ville, 28 m dans le complexe. */
	void DrawMiniMap(float W, float H);

	void DrawSubtitle(float W, float H);
	/** Lot U8 : la quête et l'objectif en haut à gauche (UZProgressionSubsystem). */
	void DrawObjective(float W, float H);
	/** Lot U8 : le plan de la zone à côté d'une borne d'interphone (la borne, le joueur, l'objectif). */
	void DrawZonePlan(float W, float H);

	/** Échelle de l'image de référence (hauteur / 1080). */
	float S = 1.f;
	float ObjFlashUntil = 0.f;
	float MiniR = 46.f;
	/** Les panneaux s'effacent quand rien ne change (vie pleine, lampe chargée…). */
	float VitalsA = 1.f;

	FString SubWho;
	TArray<FString> SubParts;
	TArray<float> SubEnds;
	FString Msg;
	FLinearColor MsgColor = FLinearColor::White;
	float MsgUntil = 0.f;
};
