#pragma once

#include "CoreMinimal.h"
#include "Blueprint/UserWidget.h"
#include "Monde/ZMondeSubsystem.h"
#include "ZDocWidget.generated.h"

/**
 * Le document en grand (port de documents.gd) : la feuille au milieu de l'écran, l'en-tête, le titre, le texte ; une
 * photo : l'image et sa légende ; un dictaphone : ce qu'on entend. Le jeu s'arrête pendant qu'on lit.
 * E, Échap, Espace, clic ou A / B de la manette : refermer.
 */
UCLASS()
class ZMBLAND_API UZDocWidget : public UUserWidget
{
	GENERATED_BODY()

public:
	void Open(const FZDocText& Doc, const FString& Entete, const FString& Texte);
	void Close();

protected:
	virtual void NativeOnInitialized() override;
	virtual void NativeTick(const FGeometry& G, float Dt) override;
	virtual int32 NativePaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect,
		FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const override;
	virtual FReply NativeOnKeyDown(const FGeometry& G, const FKeyEvent& E) override;
	virtual FReply NativeOnMouseButtonDown(const FGeometry& G, const FPointerEvent& E) override;

private:
	FZDocText D;
	FString Head;
	FString Body;
	float OpenT = 0.f;
	UPROPERTY(Transient) TObjectPtr<class UTexture2D> Photo;
	mutable TSharedPtr<struct FSlateBrush> PhotoBrush;
};
