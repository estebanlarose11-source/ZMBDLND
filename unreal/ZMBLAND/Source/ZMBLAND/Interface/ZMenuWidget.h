#pragma once

#include "CoreMinimal.h"
#include "Blueprint/UserWidget.h"
#include "Core/ZPartieSubsystem.h"
#include "ZMenuWidget.generated.h"

UENUM()
enum class EZEcran : uint8
{
	Titre,
	Pause,
	Options,
	Touches,
	Fin
};

/**
 * Les écrans du jeu (lot U10, hud.gd et main.gd), dessinés en code comme l'écran du sac (mise en page 1920 × 1080,
 * mise à l'échelle et centrée), le jeu flouté et arrêté derrière :
 *  - titre : CONTINUER (ce que contient la sauvegarde), NORMAL, COMPLIQUÉ (et leur record), options, quitter ;
 *  - pause (Échap, P, Start) : la quête en cours et ses étapes, reprendre, options, reprendre au dernier refuge,
 *    recommencer, écran titre, quitter ;
 *  - options : sensibilités, axe inversé, champ de vision, luminosité, volumes (général, ambiances, voix),
 *    sous-titres, qualité, plein écran, et la page des touches du clavier (lot U10d : on choisit une action, on
 *    appuie sur la nouvelle touche ; une touche déjà prise est échangée ; Échap, P et ² ne se changent pas) ;
 *  - fin : TU ES MORT ou VICTOIRE, le bilan, le score et le record du mode.
 * Souris (survol, clic, glisser sur un curseur), clavier (flèches, ZQSD, Entrée, Échap), manette (croix, A, B).
 */
UCLASS()
class ZMBLAND_API UZMenuWidget : public UUserWidget
{
	GENERATED_BODY()

public:
	/** Ouvre un écran (le widget est gardé par le joueur local : un seul à la fois). */
	static UZMenuWidget* Show(APlayerController* PC, EZEcran Screen, bool bWin = false);
	static bool IsOpen(const APlayerController* PC);
	void Close();
	/** Passe à la page des options (retour : l'écran d'où l'on vient). */
	void ShowOptions() { Do(TEXT("options")); }
	/** Tour de captures : la page des touches du clavier (depuis les options). */
	void ShowKeys() { Do(TEXT("keys")); }

protected:
	virtual void NativeOnInitialized() override;
	virtual TSharedRef<SWidget> RebuildWidget() override;
	virtual void NativeTick(const FGeometry& G, float Dt) override;
	virtual int32 NativePaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect,
		FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const override;
	virtual FReply NativeOnKeyDown(const FGeometry& G, const FKeyEvent& E) override;
	virtual FReply NativeOnMouseButtonDown(const FGeometry& G, const FPointerEvent& E) override;
	virtual FReply NativeOnMouseButtonUp(const FGeometry& G, const FPointerEvent& E) override;
	virtual FReply NativeOnMouseMove(const FGeometry& G, const FPointerEvent& E) override;

private:
	enum class EK : uint8 { Carte, Bouton, Curseur, Case, Choix, Touche };
	struct FItem
	{
		EK K = EK::Bouton;
		FName Act;
		FString Label;
		FString Desc;              // carte : texte ; curseur : unité (« x », « ° », « % »)
		FString Note;              // carte : record
		bool bOn = true;           // faux : grisé, ne fait rien
		FLinearColor Col = FLinearColor::White;
		float* Val = nullptr;      // curseur
		float Lo = 0.f, Hi = 1.f, Step = 0.05f;
		bool* Flag = nullptr;      // case
		int32* Choice = nullptr;   // choix
		TArray<FString> Choices;
		FBox2D Box;                // place (repère 1920 × 1080)
		FBox2D Track;              // curseur : la glissière
		int32 Column = 0, Row = 0; // touche : sa place dans les deux colonnes
	};

	void Open(EZEcran InScreen, bool bWin);
	void Build();
	void Move(int32 Dir);
	void Side(int32 Dir);
	void Activate(int32 I);
	void Do(FName Act);
	void Back();
	void SetFromMouse(int32 I, float LocalX);
	/** Page des touches : donne la touche K à l'action qu'on change. */
	void BindKey(const FKey& K);
	void KeysChanged();
	void Changed(bool bSave);
	void Snd(FName Name, float Db = -8.f) const;
	FVector2D ToRef(const FGeometry& G, const FVector2D& Screen) const;
	int32 ItemAt(const FVector2D& P) const;

	EZEcran Screen = EZEcran::Titre;
	EZEcran BackTo = EZEcran::Pause;
	bool bWinScreen = false;
	TArray<FItem> Items;
	int32 Sel = 0;
	int32 DragI = -1;
	float OpenT = 0.f;
	bool bWarm = false;
	float ReadyTime = 0.f;
	uint32 WarmLeft = 0;
	uint32 WarmPeak = 0;
	FZFin Fin;
	TArray<TPair<FString, FString>> Rows;     // fin : le bilan
	FString Summary;                          // titre : ce que contient la sauvegarde
	int32 WaitI = -1;                         // touches : l'action qui attend sa nouvelle touche
	float WaitT = 0.f;
	FString KeyMsg;                           // touches : « Maj était pris par Courir… »
	float KeyMsgT = 0.f;
	// options qui ne sont pas dans FZReglages : elles vivent dans les réglages du moteur (GameUserSettings)
	int32 Quality = 2;
	bool bFullscreen = false;
};
