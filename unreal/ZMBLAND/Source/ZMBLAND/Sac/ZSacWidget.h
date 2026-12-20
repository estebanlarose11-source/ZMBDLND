#pragma once

#include "CoreMinimal.h"
#include "Blueprint/UserWidget.h"
#include "Sac/ZInventoryComponent.h"
#include "ZSacWidget.generated.h"

class AZPlayerCharacter;
class UZWeaponComponent;
struct FSlateBrush;

/**
 * L'écran du sac (d'après l'image de référence du propriétaire) : le jeu flouté
 * derrière, une barre d'onglets (Inventaire · Carte · Quêtes · Paramètres) et une croix rouge ; à gauche la grille
 * 6 × 4, à droite le détail de l'objet choisi, l'équipement (2 armes longues + 1 arme de poing) et la ceinture ; en bas
 * les touches (E utiliser, R jeter, F équiper, souris : glisser pour déplacer). En haut à gauche : vie, lampe, souffle,
 * et la silhouette des blessures. Tout est dessiné en code (mise en page 1920 × 1080, mise à l'échelle et centrée).
 * Clavier : flèches / ZQSD, 1 à 4 pour les onglets ; manette : croix, A utiliser, X jeter, Y équiper, LB / RB onglets.
 * Échap, Tab, I ou B ferment. Le jeu est en pause tant que l'écran est ouvert.
 */
UCLASS()
class ZMBLAND_API UZSacWidget : public UUserWidget
{
	GENERATED_BODY()

public:
	void Open(AZPlayerCharacter* InPlayer);
	void Close();
	/** Tour de captures (zmb.captures) : montrer un onglet (inv, carte, quetes, params). */
	void ShowTab(FName T) { SetTab(T); }

protected:
	virtual void NativeOnInitialized() override;
	virtual TSharedRef<SWidget> RebuildWidget() override;
	virtual void NativeTick(const FGeometry& MyGeometry, float InDeltaTime) override;
	virtual int32 NativePaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect,
		FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const override;
	virtual FReply NativeOnMouseButtonDown(const FGeometry& InGeometry, const FPointerEvent& InMouseEvent) override;
	virtual FReply NativeOnMouseButtonUp(const FGeometry& InGeometry, const FPointerEvent& InMouseEvent) override;
	virtual FReply NativeOnMouseMove(const FGeometry& InGeometry, const FPointerEvent& InMouseEvent) override;
	virtual FReply NativeOnKeyDown(const FGeometry& InGeometry, const FKeyEvent& InKeyEvent) override;

private:
	enum class ESel : uint8 { None, Item, Gun };
	struct FSel { ESel K = ESel::None; FString Key; FName Id; int32 Gun = -1; };
	struct FDrag { FString Key; FName Id; int32 W = 1; int32 H = 1; FIntPoint Grab; FVector2D Start; bool bOn = false; };

	// mise en page
	FVector2D ToRef(const FGeometry& G, const FVector2D& Screen) const;
	FBox2D R(float X, float Y, float W, float H) const { return FBox2D(FVector2D(X, Y), FVector2D(X + W, Y + H)); }
	FBox2D CellRect(int32 X, int32 Y, int32 W = 1, int32 H = 1) const;
	FBox2D SlotRect(int32 I) const { return R(1405.f + I * 160.f, 742.f, 150.f, 104.f); }
	FIntPoint CellUnder(const FVector2D& P) const;
	const FZSacSlot* ItemAt(const TArray<FZSacSlot>& Lay, const FIntPoint& C) const;
	int32 SlotGun(int32 S) const;

	// choix et actions
	void SelectCursor();
	void CheckSel();
	bool CanUse() const;
	bool CanDrop() const;
	bool CanEquip() const;
	void Use();
	void Drop();
	void Equip();
	void SetTab(FName T);
	void Say(const FString& T) { Msg = T; MsgT = 2.6f; }
	void Snd(FName Name, float Db, float Pitch = 1.f) const;
	void Press(const FVector2D& P);
	void Release(const FVector2D& P);
	void MoveCursor(const FIntPoint& Mv);

	// dessin
	struct FCtx;
	void Box(const FCtx& C, const FBox2D& B, const FLinearColor& Fill, const FLinearColor& Edge, float Bw = 2.f, float Rad = 9.f) const;
	void Rect(const FCtx& C, const FBox2D& B, const FLinearColor& Col) const { Box(C, B, Col, FLinearColor::Transparent, 0.f, 0.f); }
	void Line(const FCtx& C, const FVector2D& A, const FVector2D& B, const FLinearColor& Col, float W = 2.f) const;
	void Txt(const FCtx& C, const FString& S, float X, float Baseline, float Size, const FLinearColor& Col, int32 Align = 0, float W = -1.f, bool bBold = true) const;
	float Wrap(const FCtx& C, const FString& S, float X, float Y, float Size, const FLinearColor& Col, float W) const;
	void Icon(const FCtx& C, FName Id, const FBox2D& B, const FLinearColor& Col) const;
	void DrawBars(const FCtx& C) const;
	void DrawBody(const FCtx& C) const;
	void DrawTabs(const FCtx& C) const;
	void DrawInv(const FCtx& C, const TArray<FZSacSlot>& Lay) const;
	void DrawRight(const FCtx& C) const;
	void DrawKeys(const FCtx& C) const;
	/** Lot U10b : l'onglet Carte (vue de dessus, joueur, objectif, refuges, lieux) et l'onglet Quêtes. */
	void DrawMap(const FCtx& C) const;
	void DrawQuests(const FCtx& C) const;
	void DrawGroupe(const FCtx& C) const;
	void ChoisirGroupe();
	TArray<FName> ListeGroupe(int32 Colonne) const;
	bool PresDuCoffre() const;
	int32 PageIndices = 0;
	TArray<FName> IndicesLus() const;
	void TournerPage(int32 Sens);
	int32 ColGroupe = 0;
	int32 LigneGroupe = 0;

	UPROPERTY(Transient) TObjectPtr<AZPlayerCharacter> Player;
	UZInventoryComponent* Inv() const;
	UZWeaponComponent* Wpn() const;

	FName Tab = "inv";
	FSel Sel;
	FIntPoint Cursor = FIntPoint(0, 0);   // Y = 4 : la rangée des armes
	TOptional<FDrag> Drag;
	FVector2D Mouse = FVector2D(-1.f, -1.f);
	FString Msg;
	float MsgT = 0.f;

	mutable TMap<FName, TSharedPtr<FSlateBrush>> IconBrushes;
	mutable TSharedPtr<FSlateBrush> MapBrush;
};
