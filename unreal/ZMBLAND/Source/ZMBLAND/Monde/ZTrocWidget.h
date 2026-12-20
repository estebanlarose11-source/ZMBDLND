#pragma once

#include "CoreMinimal.h"
#include "Blueprint/UserWidget.h"
#include "Styling/SlateBrush.h"
#include "ZTrocWidget.generated.h"

class AZPlayerCharacter;

/** Une offre d'un survivant : ce qu'il veut (bien -> nombre) et ce qu'il donne (munitions, piles, trousse…). */
struct FZTrocOffre
{
	TArray<TPair<FName, int32>> Donne;
	FName Recoit;
};

/**
 * Le troc (refonte H2 : pas d'argent) : ce qui a de la valeur, c'est ce qu'on trouve en fouillant (conserves,
 * cigarettes, alcool, café, antibiotiques, kits d'entretien) et qu'on échange contre ce qui manque, auprès de ceux qui
 * ont survécu (Content/Data/troc.json : BIENS, MARCHANDS). Le jeu s'arrête pendant l'échange.
 * À gauche ce qu'on a ; à droite ses offres, en clair (« 2 boîtes de conserve → une boîte de munitions »), grisées
 * quand il manque quelque chose. Haut / Bas (molette, croix, souris) pour choisir, E / Entrée / A / clic pour échanger,
 * Échap / Tab / B pour partir. S'il n'y a pas la place (sac plein, lampe chargée), rien n'est pris de part et d'autre.
 */
UCLASS()
class ZMBLAND_API UZTrocWidget : public UUserWidget
{
	GENERATED_BODY()

public:
	void Open(AZPlayerCharacter* P, FName Marchand);
	void Close();
    static void TradeRemote(AZPlayerCharacter* Customer, FName Merchant, int32 Index);
    void Prepare(AZPlayerCharacter* P, FName Marchand);

	/** Nom d'un bien (troc.json BIENS) : singulier ou pluriel. */
	static FString BienName(const UObject* Ctx, FName Id, int32 N);
	/** Ce qu'une offre donne, dans une phrase (« une boîte de munitions »). */
	static FString RecoitName(FName Id);

protected:
	virtual void NativeOnInitialized() override;
	virtual void NativeTick(const FGeometry& G, float Dt) override;
	virtual int32 NativePaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect,
		FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const override;
	virtual FReply NativeOnKeyDown(const FGeometry& G, const FKeyEvent& E) override;
	virtual FReply NativeOnMouseButtonDown(const FGeometry& G, const FPointerEvent& E) override;
	virtual FReply NativeOnMouseMove(const FGeometry& G, const FPointerEvent& E) override;
	virtual FReply NativeOnMouseWheel(const FGeometry& G, const FPointerEvent& E) override;

private:
	bool Can(const FZTrocOffre& O) const;
	void Trade(int32 I);
	int32 RowAt(const FGeometry& G, const FVector2D& Screen) const;

	UPROPERTY(Transient) TObjectPtr<AZPlayerCharacter> Player;
	FString Nom;
	FString Dit;
	TArray<FZTrocOffre> Offres;
	TArray<FName> Biens;                 // dans l'ordre de troc.json
	int32 Sel = 0;
	float OpenT = 0.f;
	FString Info;                        // dernier échange, ou ce qui manque
	FLinearColor InfoCol = FLinearColor::White;
	float InfoT = 0.f;
	mutable TMap<FName, TSharedPtr<FSlateBrush>> Icons;
};
