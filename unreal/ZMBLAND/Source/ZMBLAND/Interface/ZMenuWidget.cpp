#include "Interface/ZMenuWidget.h"
#include "Engine/World.h"
#include "PipelineStateCache.h"
#include "Core/ZPlayerController.h"
#include "Progression/ZSaveSubsystem.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Monde/ZMondeSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Audio/ZAudioSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Blueprint/WidgetTree.h"
#include "Components/BackgroundBlur.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Fonts/FontMeasure.h"
#include "Framework/Application/SlateApplication.h"
#include "Rendering/DrawElements.h"
#include "Styling/CoreStyle.h"
#include "GameFramework/GameUserSettings.h"
#include "GameFramework/HUD.h"
#include "Kismet/GameplayStatics.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Engine/Engine.h"

namespace
{
	const FVector2D Ref(1920.f, 1080.f);
	const FLinearColor Gold(FColor(239, 185, 104));
	const FLinearColor Cream(FColor(243, 234, 210));
	const FLinearColor Sand(FColor(207, 197, 174));
	const FLinearColor Dim(FColor(143, 134, 112));
	const FLinearColor Blood(FColor(177, 13, 10));
	const FLinearColor Green(FColor(140, 255, 92));
	const FLinearColor HardRed(FColor(255, 90, 64));

	/** Le repère de dessin : la page 1920 × 1080 mise à l'échelle et centrée dans le widget. */
	struct FCtx
	{
		FSlateWindowElementList& L;
		const FGeometry& G;
		FVector2D O;
		float S;
		int32 Layer;
		FVector2D P(float X, float Y) const { return O + FVector2D(X, Y) * S; }
	};

	FSlateFontInfo Font(float Size, bool bBold, float S)
	{
		return FCoreStyle::GetDefaultFontStyle(bBold ? "Bold" : "Regular", FMath::Max(1, FMath::RoundToInt(Size * 0.75f * S)));
	}

	void Box(const FCtx& C, const FBox2D& B, const FLinearColor& Fill, const FLinearColor& Edge = FLinearColor::Transparent, float Bw = 0.f, float Rad = 8.f)
	{
		const FSlateRoundedBoxBrush Brush(FLinearColor::White, Rad * C.S, Edge, Bw * C.S);
		FSlateDrawElement::MakeBox(C.L, C.Layer, C.G.ToPaintGeometry(B.GetSize() * C.S, FSlateLayoutTransform(C.P(B.Min.X, B.Min.Y))), &Brush, ESlateDrawEffect::None, Fill);
	}

	/** Texte ; Baseline : ligne de base ; Align 0 gauche, 1 centré, 2 droite (dans la largeur W). */
	void Txt(const FCtx& C, const FString& S, float X, float Baseline, float Size, const FLinearColor& Col, int32 Align = 0, float W = 0.f, bool bBold = false)
	{
		const FSlateFontInfo F = Font(Size, bBold, C.S);
		const TSharedRef<FSlateFontMeasure> M = FSlateApplication::Get().GetRenderer()->GetFontMeasureService();
		const FVector2D Sz = M->Measure(S, F);
		float Px = C.P(X, 0.f).X;
		if (Align != 0)
		{
			const float Wl = W * C.S;
			Px += Align == 1 ? (Wl - Sz.X) * 0.5f : (Wl - Sz.X);
		}
		const float Py = C.P(0.f, Baseline).Y - Sz.Y * 0.8f;
		const float Sh = FMath::Max(1.f, Size / 18.f) * C.S;
		FSlateDrawElement::MakeText(C.L, C.Layer, C.G.ToPaintGeometry(Sz, FSlateLayoutTransform(FVector2D(Px + Sh, Py + Sh))), S, F,
			ESlateDrawEffect::None, FLinearColor(0.f, 0.f, 0.f, 0.7f * Col.A));
		FSlateDrawElement::MakeText(C.L, C.Layer, C.G.ToPaintGeometry(Sz, FSlateLayoutTransform(FVector2D(Px, Py))), S, F, ESlateDrawEffect::None, Col);
	}

	/** Texte coupé en lignes de largeur W ; Y : haut de la première ligne ; renvoie la hauteur écrite. */
	float Wrap(const FCtx& C, const FString& S, float X, float Y, float Size, const FLinearColor& Col, float W, bool bBold = false)
	{
		const FSlateFontInfo F = Font(Size, bBold, C.S);
		const TSharedRef<FSlateFontMeasure> M = FSlateApplication::Get().GetRenderer()->GetFontMeasureService();
		TArray<FString> Words;
		S.ParseIntoArray(Words, TEXT(" "));
		FString Ln;
		float Yy = Y;
		const float Lh = Size * 1.3f;
		auto Flush = [&]()
		{
			if (!Ln.IsEmpty())
			{
				Txt(C, Ln, X, Yy + Size, Size, Col, 0, 0.f, bBold);
				Yy += Lh;
				Ln.Reset();
			}
		};
		for (const FString& Wd : Words)
		{
			const FString Try = Ln.IsEmpty() ? Wd : Ln + TEXT(" ") + Wd;
			if (M->Measure(Try, F).X > W * C.S && !Ln.IsEmpty())
			{
				Flush();
				Ln = Wd;
			}
			else
			{
				Ln = Try;
			}
		}
		Flush();
		return Yy - Y;
	}

	FBox2D R(float X, float Y, float W, float H) { return FBox2D(FVector2D(X, Y), FVector2D(X + W, Y + H)); }

	const TCHAR* QualityNames[] = {TEXT("Basse · PC portable"), TEXT("Moyenne"), TEXT("Haute · carte graphique"), TEXT("Ultra · grosse carte graphique")};
}

// ------------------------------------------------------------------------------------------------ ouverture

UZMenuWidget* UZMenuWidget::Show(APlayerController* PC, EZEcran InScreen, bool bWin)
{
	AZPlayerController* Zpc = Cast<AZPlayerController>(PC);
	if (!Zpc)
	{
		return nullptr;
	}
	if (!Zpc->Menu)
	{
		Zpc->Menu = CreateWidget<UZMenuWidget>(Zpc, UZMenuWidget::StaticClass());
	}
	if (Zpc->Menu)
	{
		Zpc->Menu->Open(InScreen, bWin);
	}
	return Zpc->Menu;
}

bool UZMenuWidget::IsOpen(const APlayerController* PC)
{
	const AZPlayerController* Zpc = Cast<AZPlayerController>(PC);
	return Zpc && Zpc->Menu && Zpc->Menu->IsInViewport();
}

void UZMenuWidget::NativeOnInitialized()
{
	Super::NativeOnInitialized();
	SetIsFocusable(true);
}

TSharedRef<SWidget> UZMenuWidget::RebuildWidget()
{
	if (WidgetTree && !WidgetTree->RootWidget)
	{
		UBackgroundBlur* Blur = WidgetTree->ConstructWidget<UBackgroundBlur>(UBackgroundBlur::StaticClass(), TEXT("Flou"));
		Blur->SetBlurStrength(0.f);
		Blur->SetVisibility(ESlateVisibility::HitTestInvisible);
		WidgetTree->RootWidget = Blur;
	}
	return Super::RebuildWidget();
}

void UZMenuWidget::Open(EZEcran InScreen, bool bWin)
{
	APlayerController* PC = GetOwningPlayer();
	if (!PC)
	{
		return;
	}
	Screen = InScreen;
	bWinScreen = bWin;
	OpenT = 0.f;
	DragI = -1;
	WaitI = -1;
	if (Screen == EZEcran::Fin)
	{
		// le bilan, une fois (le record s'écrit ici)
		UZPartieSubsystem* Pa = UZPartieSubsystem::Get(PC);
		const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(PC);
		const UZMondeSubsystem* Mo = UZMondeSubsystem::Get(PC);
		const UZSaveSubsystem* Save = UZSaveSubsystem::Get(PC);
		Fin = Pa ? Pa->End(PC, bWin) : FZFin();
		Rows.Reset();
		if (const auto* Story = UZProgressionSubsystem::Get(PC); bWin && Story)
  {
   Rows.Emplace(TEXT("Extraction"), FString::Printf(TEXT("%d · Julien, Élise%s%s%s"), Story->EvacCount(), Story->EvacCount()>2+int32(Story->bCamille)+int32(Story->bMarc) ? TEXT(", coéquipier") : TEXT(""),
    Story->bCamille ? TEXT(", Camille") : TEXT(""), Story->bMarc ? TEXT(", Marc") : TEXT("")));
   Rows.Emplace(TEXT("Opération Cendres"), Story->bEvidence ? TEXT("Preuves transmises") : TEXT("Roussel en fuite"));
  }
  else Rows.Emplace(TEXT("Mode"), Pa ? Pa->Mode(PC).Name : FString());
		Rows.Emplace(bWin ? TEXT("Temps de jeu") : TEXT("Temps survécu"), UZPartieSubsystem::FmtTime(Save ? Save->PlayTime(PC->GetWorld()) : 0.f));
		Rows.Emplace(TEXT("Zombies éliminés"), Pop ? FString::Printf(TEXT("%d  (%d à la tête)"), Pop->Kills, Pop->Heads) : FString(TEXT("0")));
		if (Mo)
		{
			Rows.Emplace(TEXT("Documents trouvés"), FString::Printf(TEXT("%d / %d"), Mo->FoundDocs.Num(), Mo->DocCount()));
			Rows.Emplace(TEXT("Trocs faits"), FString::FromInt(Mo->Trocs));
		}
		Rows.Emplace(TEXT("Score"), UZPartieSubsystem::Thousands(Fin.Score) + (Fin.bNewScore ? TEXT("   NOUVEAU RECORD !") : TEXT("")));
		if (Fin.bOk && Pa)
		{
			if (const FZRecord* Rc = Pa->Record(Pa->Diff))
			{
				Rows.Emplace(TEXT("Record du mode"), UZPartieSubsystem::Thousands(Rc->Score));
				if (Rc->Time > 0.f)
				{
					Rows.Emplace(TEXT("Meilleur temps (victoire)"), UZPartieSubsystem::FmtTime(Rc->Time) + (Fin.bNewTime ? TEXT("   NOUVEAU RECORD !") : TEXT("")));
				}
			}
		}
		else
		{
			Rows.Emplace(TEXT("Record"), TEXT("pas de record avec une triche (zmb.dieu, zmb.sanszombies)"));
		}
	}
	if (const UGameUserSettings* Us = GEngine ? GEngine->GetGameUserSettings() : nullptr)
	{
		Quality = FMath::Clamp(Us->GetOverallScalabilityLevel(), 0, 3);
		bFullscreen = Us->GetFullscreenMode() != EWindowMode::Windowed;
	}
	Build();
	SetVisibility(ESlateVisibility::Visible);
	if (!IsInViewport())
	{
		AddToViewport(30);
	}
	FInputModeUIOnly Mode;
	Mode.SetWidgetToFocus(TakeWidget());
	Mode.SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock);
	PC->SetInputMode(Mode);
	PC->bShowMouseCursor = true;
	SetUserFocus(PC);
	SetKeyboardFocus();
	if (AHUD* Hud = PC->GetHUD())
	{
		Hud->bShowHUD = Screen != EZEcran::Titre;
	}
	if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()==NM_Standalone) UGameplayStatics::SetGamePaused(this, true);
}

void UZMenuWidget::Close()
{
	RemoveFromParent();
	if (APlayerController* PC = GetOwningPlayer())
	{
		PC->SetInputMode(FInputModeGameOnly());
		PC->bShowMouseCursor = false;
		if (AHUD* Hud = PC->GetHUD())
		{
			Hud->bShowHUD = true;
		}
	}
	if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()==NM_Standalone) UGameplayStatics::SetGamePaused(this, false);
}

void UZMenuWidget::Snd(FName Name, float Db) const
{
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(GetOwningPlayer()))
	{
		A->Play(Name, Db);
	}
}

// ------------------------------------------------------------------------------------------------ les écrans

void UZMenuWidget::Build()
{
	Items.Reset();
	APlayerController* PC = GetOwningPlayer();
	UZPartieSubsystem* Pa = UZPartieSubsystem::Get(PC);
	UZSaveSubsystem* Save = UZSaveSubsystem::Get(PC);
	const bool bSave = Save && Save->Exists();
	auto Button = [this](FName Act, const FString& Label, const FBox2D& B, bool bOn = true)
	{
		FItem I;
		I.K = EK::Bouton;
		I.Act = Act;
		I.Label = Label;
		I.Box = B;
		I.bOn = bOn;
		Items.Add(I);
	};
	switch (Screen)
	{
	case EZEcran::Titre:
	{
		Summary = bSave && Save ? Save->Summary() : FString();
		const FName Ids[] = {TEXT("cont"), TEXT("normal"), TEXT("hard")};
		for (int32 i = 0; i < 3; ++i)
		{
			FItem I;
			I.K = EK::Carte;
			I.Act = Ids[i];
			I.Box = R(330.f + i * 430.f, 420.f, 400.f, 250.f);
			if (i == 0)
			{
				I.Label = TEXT("CONTINUER");
				I.Desc = bSave ? FString::Printf(TEXT("Reprendre au dernier refuge. %s"), *Summary) : FString(TEXT("Pas encore de partie sauvegardée : on sauvegarde en dormant à un refuge."));
				I.bOn = bSave;
				I.Col = Gold;
			}
			else if (Pa)
			{
				const FZMode M = Pa->Mode(PC, Ids[i]);
				I.Label = M.Name;
				I.Desc = M.Desc;
				I.Col = i == 2 ? HardRed : Cream;
				const FZRecord* Rc = Pa->Record(Ids[i]);
				I.Note = Rc && Rc->Score > 0
					? FString::Printf(TEXT("Record : %s points%s"), *UZPartieSubsystem::Thousands(Rc->Score), Rc->Time > 0.f ? *FString::Printf(TEXT(" · victoire en %s"), *UZPartieSubsystem::FmtTime(Rc->Time)) : TEXT(""))
					: FString(TEXT("Pas encore de record"));
			}
			Items.Add(I);
		}
		Button(TEXT("options"), TEXT("Options"), R(690.f, 720.f, 260.f, 58.f));
		Button(TEXT("quit"), TEXT("Quitter le jeu"), R(970.f, 720.f, 260.f, 58.f));
		Sel = bSave ? 0 : 1;
		break;
	}
	case EZEcran::Pause:
	{
		const float X = 1060.f, W = 520.f;
		float Y = 250.f;
		Button(TEXT("resume"), TEXT("Reprendre"), R(X, Y, W, 58.f)); Y += 70.f;
		Button(TEXT("options"), TEXT("Options"), R(X, Y, W, 58.f)); Y += 70.f;
		Button(TEXT("refuge"), TEXT("Reprendre au dernier refuge"), R(X, Y, W, 58.f), bSave); Y += 70.f;
		Button(TEXT("restart"), TEXT("Recommencer (nouvelle partie)"), R(X, Y, W, 58.f)); Y += 70.f;
		Button(TEXT("title"), TEXT("Écran titre"), R(X, Y, W, 58.f)); Y += 70.f;
		Button(TEXT("quit"), TEXT("Quitter le jeu"), R(X, Y, W, 58.f));
		Sel = 0;
		break;
	}
	case EZEcran::Options:
	{
		FZReglages* Rg = Pa ? &Pa->R : nullptr;
		const float X = 460.f, W = 1000.f;
		float Y = 196.f;
		auto Slider = [&](const FString& Label, float* V, float Lo, float Hi, float St, const FString& Unit)
		{
			FItem I;
			I.K = EK::Curseur;
			I.Label = Label;
			I.Val = V;
			I.Lo = Lo;
			I.Hi = Hi;
			I.Step = St;
			I.Desc = Unit;
			I.Box = R(X, Y, W, 50.f);
			I.Track = R(X + 420.f, Y + 18.f, 420.f, 14.f);
			I.bOn = V != nullptr;
			Items.Add(I);
			Y += 56.f;
		};
		auto Check = [&](FName Act, const FString& Label, bool* F)
		{
			FItem I;
			I.K = EK::Case;
			I.Act = Act;
			I.Label = Label;
			I.Flag = F;
			I.Box = R(X, Y, W, 50.f);
			I.bOn = F != nullptr;
			Items.Add(I);
			Y += 56.f;
		};
		Slider(TEXT("Sensibilité souris"), Rg ? &Rg->SensMouse : nullptr, 0.2f, 3.f, 0.05f, TEXT("x"));
		Slider(TEXT("Sensibilité manette"), Rg ? &Rg->SensPad : nullptr, 0.3f, 2.5f, 0.05f, TEXT("x"));
		Check(TEXT("invert"), TEXT("Inverser l'axe vertical"), Rg ? &Rg->bInvert : nullptr);
		Slider(TEXT("Champ de vision"), Rg ? &Rg->Fov : nullptr, 60.f, 100.f, 1.f, TEXT("°"));
		Slider(TEXT("Luminosité"), Rg ? &Rg->Bright : nullptr, 0.6f, 1.8f, 0.05f, TEXT("%"));
		Slider(TEXT("Volume général"), Rg ? &Rg->Vol : nullptr, 0.f, 1.f, 0.05f, TEXT("%"));
		Slider(TEXT("Volume des ambiances"), Rg ? &Rg->Amb : nullptr, 0.f, 1.f, 0.05f, TEXT("%"));
		Slider(TEXT("Volume des voix"), Rg ? &Rg->Voix : nullptr, 0.f, 1.f, 0.05f, TEXT("%"));
		Slider(TEXT("Taille des sous-titres"), Rg ? &Rg->Subs : nullptr, 0.8f, 1.6f, 0.05f, TEXT("x"));
		{
			FItem I;
			I.K = EK::Choix;
			I.Act = TEXT("quality");
			I.Label = TEXT("Qualité graphique");
			I.Choice = &Quality;
			for (const TCHAR* Q : QualityNames) I.Choices.Add(Q);
			I.Box = R(X, Y, W, 50.f);
			Items.Add(I);
			Y += 56.f;
		}
		Check(TEXT("fullscreen"), TEXT("Plein écran"), &bFullscreen);
		Y += 18.f;
		Button(TEXT("keys"), TEXT("Touches du clavier"), R(660.f, Y, 320.f, 58.f));
		Button(TEXT("back"), TEXT("Retour"), R(1000.f, Y, 260.f, 58.f));
		Sel = 0;
		break;
	}
	case EZEcran::Touches:
	{
		// deux colonnes : déplacements et armes à gauche, le reste à droite
		const TArray<FZAction>& As = UZPartieSubsystem::Actions();
		const int32 Half = (As.Num() + 1) / 2;
		for (int32 i = 0; i < As.Num(); ++i)
		{
			FItem I;
			I.K = EK::Touche;
			I.Act = As[i].Id;
			I.Label = As[i].Label;
			I.Column = i < Half ? 0 : 1;
			I.Row = i < Half ? i : i - Half;
			I.Box = R(I.Column == 0 ? 190.f : 990.f, 210.f + I.Row * 58.f, 740.f, 52.f);
			Items.Add(I);
		}
		const float Yb = 210.f + Half * 58.f + 24.f;
		Button(TEXT("resetkeys"), TEXT("Touches d'origine"), R(640.f, Yb, 340.f, 58.f));
		Button(TEXT("back"), TEXT("Retour"), R(1000.f, Yb, 280.f, 58.f));
		Sel = 0;
		break;
	}
	case EZEcran::Fin:
	{
		const bool bRefuge = !bWinScreen && bSave;
		TArray<TPair<FName, FString>> Bs;
		if (bRefuge) Bs.Emplace(TEXT("refuge"), TEXT("Reprendre au dernier refuge"));
		Bs.Emplace(TEXT("restart"), TEXT("Nouvelle partie"));
		Bs.Emplace(TEXT("title"), TEXT("Écran titre"));
		const float W = 380.f, Gap = 24.f;
		float X = (1920.f - (Bs.Num() * W + (Bs.Num() - 1) * Gap)) * 0.5f;
		for (const TPair<FName, FString>& B : Bs)
		{
			Button(B.Key, B.Value, R(X, 860.f, W, 62.f));
			X += W + Gap;
		}
		Sel = 0;
		break;
	}
	}
	Sel = FMath::Clamp(Sel, 0, FMath::Max(0, Items.Num() - 1));
	if (Items.IsValidIndex(Sel) && !Items[Sel].bOn)
	{
		Move(1);
	}
}

// ------------------------------------------------------------------------------------------------ choix

void UZMenuWidget::Move(int32 Dir)
{
	if (Items.Num() == 0)
	{
		return;
	}
	for (int32 n = 0; n < Items.Num(); ++n)
	{
		Sel = (Sel + Dir + Items.Num()) % Items.Num();
		if (Items[Sel].bOn)
		{
			break;
		}
	}
	Snd(TEXT("ui_move"), -12.f);
}

void UZMenuWidget::Side(int32 Dir)
{
	if (!Items.IsValidIndex(Sel))
	{
		return;
	}
	FItem& I = Items[Sel];
	if (I.K == EK::Curseur && I.Val)
	{
		*I.Val = FMath::Clamp(FMath::GridSnap(*I.Val + Dir * I.Step, I.Step), I.Lo, I.Hi);
		Changed(true);
		Snd(TEXT("ui_move"), -14.f);
	}
	else if (I.K == EK::Choix && I.Choice)
	{
		*I.Choice = FMath::Clamp(*I.Choice + Dir, 0, I.Choices.Num() - 1);
		Do(I.Act);
		Snd(TEXT("ui_move"), -14.f);
	}
	else if (I.K == EK::Case)
	{
		Activate(Sel);
	}
	else if (I.K == EK::Touche)
	{
		// la même ligne dans l'autre colonne (ou la dernière de cette colonne)
		const int32 Want = 1 - I.Column;
		int32 Best = -1;
		for (int32 i = 0; i < Items.Num(); ++i)
		{
			if (Items[i].K == EK::Touche && Items[i].Column == Want && Items[i].Row <= I.Row)
			{
				Best = i;
			}
		}
		if (Best >= 0)
		{
			Sel = Best;
			Snd(TEXT("ui_move"), -12.f);
		}
	}
	else
	{
		// les cartes du titre et les boutons de la fin sont côte à côte
		Move(Dir);
	}
}

void UZMenuWidget::Activate(int32 I)
{
	if (Screen == EZEcran::Titre && !bWarm) return;
	if (!Items.IsValidIndex(I))
	{
		return;
	}
	FItem& It = Items[I];
	if (!It.bOn)
	{
		Snd(TEXT("deny"), -10.f);
		return;
	}
	if (It.K == EK::Case && It.Flag)
	{
		*It.Flag = !*It.Flag;
		Snd(TEXT("ui_ok"), -8.f);
		Do(It.Act);
		return;
	}
	if (It.K == EK::Touche)
	{
		WaitI = I;
		WaitT = 0.f;
		KeyMsg.Reset();
		Snd(TEXT("ui_ok"), -8.f);
		return;
	}
	if (It.K == EK::Curseur || It.K == EK::Choix)
	{
		Side(1);
		return;
	}
	Snd(TEXT("ui_ok"), -6.f);
	Do(It.Act);
}

void UZMenuWidget::Changed(bool bSave)
{
	if (UZPartieSubsystem* Pa = UZPartieSubsystem::Get(GetOwningPlayer()))
	{
		Pa->Apply(GetOwningPlayer());
		if (bSave)
		{
			Pa->SaveReglages();
		}
	}
}

void UZMenuWidget::Do(FName Act)
{
    if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()!=NM_Standalone &&
        (Act=="restart" || Act=="refuge" || Act=="title" || Act=="cont"))
    {
        GetOwningPlayer()->ClientMessage(TEXT("Duo · Alt+F4 puis JOUER.bat pour relancer ou reprendre"));
        return;
    }
	APlayerController* PC = GetOwningPlayer();
	UZPartieSubsystem* Pa = UZPartieSubsystem::Get(PC);
	UZSaveSubsystem* Save = UZSaveSubsystem::Get(PC);
	if (Act == "normal" || Act == "hard")
	{
		if (!Pa) return;
		Pa->Diff = Act;
		Pa->bStartChapter = true;
		Pa->bTitle = false;
		if (Pa->SpawnedDiff == Act)
		{
			// la carte est neuve (l'écran titre n'est montré qu'au départ d'une partie) : on y va
			Close();
			if (AZPlayerCharacter* P = Cast<AZPlayerCharacter>(PC ? PC->GetPawn() : nullptr))
			{
				P->Say(FString::Printf(TEXT("MODE %s"), *Pa->Mode(PC).Name), Sand);
			}
		}
		else if (Save)
		{
			Save->NewGame(PC);      // les zombies sont posés avec le mode : on rouvre la carte
		}
	}
	else if (Act == "cont" || Act == "refuge")
	{
		if (Pa) Pa->bTitle = false;
		if (Save && !Save->LoadAndRestart(PC))
		{
			Snd(TEXT("deny"), -8.f);
		}
	}
	else if (Act == "restart")
	{
		if (Pa) { Pa->bTitle = false; Pa->bStartChapter = true; }
		if (Save) Save->NewGame(PC);
	}
	else if (Act == "title")
	{
		if (Pa) Pa->bTitle = true;
		if (Save) Save->NewGame(PC);
	}
	else if (Act == "options")
	{
		BackTo = Screen;
		Screen = EZEcran::Options;
		Build();
	}
	else if (Act == "back")
	{
		Back();
	}
	else if (Act == "keys")
	{
		Screen = EZEcran::Touches;
		WaitI = -1;
		KeyMsg.Reset();
		Build();
	}
	else if (Act == "resetkeys")
	{
		if (Pa)
		{
			Pa->ResetKeys();
			KeysChanged();
			KeyMsg = TEXT("Toutes les touches sont revenues comme à l'origine.");
			KeyMsgT = 4.f;
		}
	}
	else if (Act == "resume")
	{
		Close();
	}
	else if (Act == "quit")
	{
		UKismetSystemLibrary::QuitGame(this, PC, EQuitPreference::Quit, false);
	}
	else if (Act == "quality" || Act == "fullscreen")
	{
		if (UGameUserSettings* Us = GEngine ? GEngine->GetGameUserSettings() : nullptr)
		{
			Us->SetOverallScalabilityLevel(Quality);
			Us->SetFullscreenMode(bFullscreen ? EWindowMode::WindowedFullscreen : EWindowMode::Windowed);
			Us->ApplySettings(false);
		}
	}
	else if (Act == "invert")
	{
		Changed(true);
	}
}

void UZMenuWidget::Back()
{
	if (Screen == EZEcran::Touches)
	{
		if (WaitI >= 0)
		{
			WaitI = -1;                 // on n'a pas changé la touche
			Snd(TEXT("ui_move"), -10.f);
			return;
		}
		Screen = EZEcran::Options;
		Build();
		for (int32 i = 0; i < Items.Num(); ++i)
		{
			if (Items[i].Act == "keys") Sel = i;
		}
		Snd(TEXT("ui_move"), -10.f);
		return;
	}
	if (Screen == EZEcran::Options)
	{
		Screen = BackTo;
		Build();
		for (int32 i = 0; i < Items.Num(); ++i)
		{
			if (Items[i].Act == "options") Sel = i;
		}
		Snd(TEXT("ui_move"), -10.f);
	}
	else if (Screen == EZEcran::Pause)
	{
		Snd(TEXT("ui_move"), -10.f);
		Close();
	}
}

// ------------------------------------------------------------------------------------------------ touches (U10d)

void UZMenuWidget::BindKey(const FKey& K)
{
	UZPartieSubsystem* Pa = UZPartieSubsystem::Get(GetOwningPlayer());
	if (!Pa || !Items.IsValidIndex(WaitI))
	{
		WaitI = -1;
		return;
	}
	const FName Act = Items[WaitI].Act;
	const FString Label = Items[WaitI].Label;
	const FName Gave = Pa->Bind(Act, K);
	WaitI = -1;
	if (Gave.IsNone())
	{
		KeyMsg = FString::Printf(TEXT("%s : %s"), *Label, *UZPartieSubsystem::KeyName(K));
	}
	else
	{
		const FZAction* G = UZPartieSubsystem::FindAction(Gave);
		const TArray<FKey> Now = Pa->KeysFor(Gave);
		KeyMsg = FString::Printf(TEXT("%s était pris par « %s » : cette action passe sur %s."), *UZPartieSubsystem::KeyName(K),
			G ? G->Label : TEXT("?"), Now.Num() > 0 ? *UZPartieSubsystem::KeyName(Now[0]) : TEXT("rien"));
	}
	KeyMsgT = 5.f;
	KeysChanged();
	Snd(TEXT("ui_ok"), -6.f);
}

void UZMenuWidget::KeysChanged()
{
	APlayerController* PC = GetOwningPlayer();
	if (UZPartieSubsystem* Pa = UZPartieSubsystem::Get(PC))
	{
		Pa->SaveReglages();
	}
	if (AZPlayerCharacter* P = Cast<AZPlayerCharacter>(PC ? PC->GetPawn() : nullptr))
	{
		P->RebuildKeys();
	}
}

// ------------------------------------------------------------------------------------------------ entrées

void UZMenuWidget::NativeTick(const FGeometry& G, float Dt)
{
	Super::NativeTick(G, Dt);
	OpenT += Dt;
	if (Screen == EZEcran::Titre && !bWarm)
	{
		const uint32 Left = PipelineStateCache::NumActivePrecacheRequests();
		WarmPeak = FMath::Max(WarmPeak, Left);
		WarmLeft = Left;
		ReadyTime = Left ? 0.f : ReadyTime + Dt;
		bWarm = ReadyTime > .4f || OpenT > 150.f;
	}
	WaitT += Dt;
	KeyMsgT = FMath::Max(0.f, KeyMsgT - Dt);
}

FVector2D UZMenuWidget::ToRef(const FGeometry& G, const FVector2D& Screen2) const
{
	const FVector2D Local = G.AbsoluteToLocal(Screen2);
	const FVector2D Size = G.GetLocalSize();
	const float S = FMath::Min(Size.X / Ref.X, Size.Y / Ref.Y);
	const FVector2D O = (Size - Ref * S) * 0.5f;
	return (Local - O) / FMath::Max(S, 0.01f);
}

int32 UZMenuWidget::ItemAt(const FVector2D& P) const
{
	for (int32 i = 0; i < Items.Num(); ++i)
	{
		if (Items[i].Box.IsInside(P)) return i;
	}
	return -1;
}

void UZMenuWidget::SetFromMouse(int32 I, float RefX)
{
	FItem& It = Items[I];
	if (It.K != EK::Curseur || !It.Val)
	{
		return;
	}
	const float K = FMath::Clamp((RefX - It.Track.Min.X) / FMath::Max(1.f, It.Track.GetSize().X), 0.f, 1.f);
	*It.Val = FMath::Clamp(FMath::GridSnap(FMath::Lerp(It.Lo, It.Hi, K), It.Step), It.Lo, It.Hi);
	Changed(false);
}

FReply UZMenuWidget::NativeOnKeyDown(const FGeometry& G, const FKeyEvent& E)
{
	const FKey K = E.GetKey();
	if (Screen != EZEcran::Titre && OpenT < 0.2f)
	{
		return FReply::Handled();       // la touche qui a ouvert l'écran ne le referme pas
	}
	if (WaitI >= 0)
	{
		// la page des touches attend la nouvelle touche : Échap (ou B) annule ; la manette ne se change pas
		if (E.IsRepeat())
		{
			return FReply::Handled();
		}
		if (K == EKeys::Escape || K == EKeys::Gamepad_FaceButton_Right)
		{
			Back();
		}
		else if (UZPartieSubsystem::Bindable(K))
		{
			BindKey(K);
		}
		else
		{
			KeyMsg = K.IsGamepadKey() ? FString(TEXT("Seules les touches du clavier et de la souris se changent."))
				: FString::Printf(TEXT("%s ne se change pas (pause, console)."), *UZPartieSubsystem::KeyName(K));
			KeyMsgT = 4.f;
			Snd(TEXT("deny"), -10.f);
		}
		return FReply::Handled();
	}
	// des boutons côte à côte : gauche et droite passent de l'un à l'autre (titre, fin, bas des options)
	const bool bRow = Screen == EZEcran::Titre || Screen == EZEcran::Fin
		|| (Screen != EZEcran::Pause && Items.IsValidIndex(Sel) && Items[Sel].K == EK::Bouton);
	if (K == EKeys::Up || K == EKeys::Z || K == EKeys::W || K == EKeys::Gamepad_DPad_Up || K == EKeys::Gamepad_LeftStick_Up)
	{
		if (Screen == EZEcran::Titre && Sel >= 3) Sel = 1; else Move(-1);
	}
	else if (K == EKeys::Down || K == EKeys::S || K == EKeys::Gamepad_DPad_Down || K == EKeys::Gamepad_LeftStick_Down)
	{
		if (Screen == EZEcran::Titre && Sel < 3) { Sel = 3; Snd(TEXT("ui_move"), -12.f); } else Move(1);
	}
	else if (K == EKeys::Left || K == EKeys::Q || K == EKeys::A || K == EKeys::Gamepad_DPad_Left || K == EKeys::Gamepad_LeftStick_Left)
	{
		if (bRow) Move(-1); else Side(-1);
	}
	else if (K == EKeys::Right || K == EKeys::D || K == EKeys::Gamepad_DPad_Right || K == EKeys::Gamepad_LeftStick_Right)
	{
		if (bRow) Move(1); else Side(1);
	}
	else if (K == EKeys::Enter || K == EKeys::SpaceBar || K == EKeys::E || K == EKeys::Gamepad_FaceButton_Bottom)
	{
		Activate(Sel);
	}
	else if (K == EKeys::Escape || K == EKeys::P || K == EKeys::BackSpace || K == EKeys::Gamepad_FaceButton_Right || K == EKeys::Gamepad_Special_Right)
	{
		Back();
	}
	else if (Screen == EZEcran::Titre && (K == EKeys::C || K == EKeys::One || K == EKeys::Two || K == EKeys::Ampersand || K == EKeys::E_AccentAigu))
	{
		// raccourcis de l'ancien écran titre : C continuer, 1 normal, 2 compliqué
		Activate(K == EKeys::C ? 0 : (K == EKeys::One || K == EKeys::Ampersand) ? 1 : 2);
	}
	else
	{
		return FReply::Unhandled();
	}
	if (Screen == EZEcran::Options)
	{
		Changed(true);
	}
	return FReply::Handled();
}

FReply UZMenuWidget::NativeOnMouseButtonDown(const FGeometry& G, const FPointerEvent& E)
{
	if (WaitI >= 0)
	{
		// un bouton de la souris pour l'action qui attend (pas le clic qui vient de la choisir)
		if (WaitT > 0.2f && UZPartieSubsystem::Bindable(E.GetEffectingButton()))
		{
			BindKey(E.GetEffectingButton());
		}
		return FReply::Handled();
	}
	if ((Screen != EZEcran::Titre && OpenT < 0.2f) || E.GetEffectingButton() != EKeys::LeftMouseButton)
	{
		return FReply::Handled();
	}
	const FVector2D P = ToRef(G, E.GetScreenSpacePosition());
	const int32 I = ItemAt(P);
	if (I < 0)
	{
		return FReply::Handled();
	}
	Sel = I;
	if (Items[I].K == EK::Curseur)
	{
		DragI = I;
		SetFromMouse(I, P.X);
		return FReply::Handled().CaptureMouse(TakeWidget());
	}
	if (Items[I].K == EK::Choix && Items[I].Choice)
	{
		// clic à gauche du milieu : cran précédent, à droite : suivant
		Side(P.X < Items[I].Box.Min.X + 620.f ? -1 : 1);
		return FReply::Handled();
	}
	Activate(I);
	return FReply::Handled();
}

FReply UZMenuWidget::NativeOnMouseButtonUp(const FGeometry& G, const FPointerEvent& E)
{
	if (DragI >= 0)
	{
		DragI = -1;
		Changed(true);
		return FReply::Handled().ReleaseMouseCapture();
	}
	return FReply::Handled();
}

FReply UZMenuWidget::NativeOnMouseMove(const FGeometry& G, const FPointerEvent& E)
{
	const FVector2D P = ToRef(G, E.GetScreenSpacePosition());
	if (DragI >= 0 && Items.IsValidIndex(DragI))
	{
		SetFromMouse(DragI, P.X);
		return FReply::Handled();
	}
	const int32 I = ItemAt(P);
	if (WaitI < 0 && I >= 0 && I != Sel && Items[I].bOn)
	{
		Sel = I;
		Snd(TEXT("ui_move"), -16.f);
	}
	return FReply::Handled();
}

// ------------------------------------------------------------------------------------------------ dessin

int32 UZMenuWidget::NativePaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect,
	FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const
{
	LayerId = Super::NativePaint(Args, AllottedGeometry, MyCullingRect, OutDrawElements, LayerId, InWidgetStyle, bParentEnabled);
	const FVector2D Size = AllottedGeometry.GetLocalSize();
	const float S = FMath::Min(Size.X / Ref.X, Size.Y / Ref.Y);
	const FCtx C{OutDrawElements, AllottedGeometry, (Size - Ref * S) * 0.5f, S, LayerId + 1};
	{
		const FLinearColor Fond = Screen == EZEcran::Titre
			? FLinearColor(0.004f, 0.012f, 0.015f, .83f)
			: FLinearColor(0.f, 0.f, 0.f, Screen == EZEcran::Fin ? 0.82f : 0.78f);
		const FSlateRoundedBoxBrush Veil(FLinearColor::White, 0.f);
		FSlateDrawElement::MakeBox(OutDrawElements, C.Layer, AllottedGeometry.ToPaintGeometry(), &Veil, ESlateDrawEffect::None, Fond);
	}
	const APlayerController* PC = GetOwningPlayer();
	const float Blink = 0.75f + 0.25f * FMath::Sin(OpenT * 5.f);

	if (Screen == EZEcran::Titre && !bWarm)
	{
		const float Progress = 1.f - float(WarmLeft) / float(FMath::Max(1u,WarmPeak));
		Txt(C, TEXT("LA BRÈCHE"), 0.f, 493.f, 74.f, Cream, 1, 1920.f, true);
		Txt(C, TEXT("CHAPITRE  01     /     PRÉPARATION DU DÉCOR"), 0.f, 554.f, 20.f, Gold, 1, 1920.f, true);
		Box(C, R(695.f,595.f,530.f,3.f), FLinearColor(.07f,.1f,.11f), FLinearColor::Transparent, 0.f, 0.f);
		Box(C, R(695.f,595.f,FMath::Max(2.f,530.f*Progress),3.f), Gold, FLinearColor::Transparent, 0.f, 0.f);
		Txt(C, TEXT("Le premier lancement peut prendre quelques minutes."), 0.f, 657.f, 19.f, Sand, 1, 1920.f);
		return C.Layer + 2;
	}

	// --- les en-têtes de chaque écran
	switch (Screen)
	{
	case EZEcran::Titre:
		Txt(C, TEXT("ZMBLAND"), 0.f, 287.f, 165.f, Cream, 1, 1920.f, true);
		Txt(C, TEXT("CHAPITRE  01     /     LA BRÈCHE     ·     2026"), 0.f, 362.f, 22.f, FLinearColor(FColor(216, 201, 168)), 1, 1920.f);
		Txt(C, TEXT("Flèches et Entrée pour choisir     /     C pour continuer     /     Croix et A à la manette"), 0.f, 840.f, 19.f, Sand, 1, 1920.f);
		if (const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(PC))
		{
			// la ligne d'aide suit les touches des Options
			auto L = [Pa](const TCHAR* Id) { return Pa->KeyLabel(Id); };
			const bool bMoveDef = !Pa->R.Keys.Contains("avancer") && !Pa->R.Keys.Contains("reculer") && !Pa->R.Keys.Contains("gauche") && !Pa->R.Keys.Contains("droite");
			const FString Mv = bMoveDef ? FString(TEXT("ZQSD / WASD"))
				: FString::Printf(TEXT("%s %s %s %s"), *L(TEXT("avancer")), *L(TEXT("gauche")), *L(TEXT("reculer")), *L(TEXT("droite")));
			const FString Help = FString::Printf(TEXT("%s bouger · %s courir · %s sauter · %s tirer · %s viser · %s recharger · %s utiliser · %s lampe · %s soigner · %s sac · Échap ou P pause"),
				*Mv, *L(TEXT("courir")), *L(TEXT("sauter")), *L(TEXT("tirer")).ToLower(), *L(TEXT("viser")).ToLower(), *L(TEXT("recharger")),
				*L(TEXT("utiliser")), *L(TEXT("lampe")), *L(TEXT("soigner")), *L(TEXT("sac")));
			Txt(C, Help, 0.f, 880.f, 16.f, Dim, 1, 1920.f);
		}
		Txt(C, TEXT("Modèles 3D, textures, sons et voix : leurs auteurs sont nommés dans CREDITS.md (CC BY 4.0, CC BY-SA 4.0, CC0)"),
			0.f, 1040.f, 13.f, FLinearColor(0.85f, 0.8f, 0.7f, 0.4f), 1, 1920.f);
		break;
	case EZEcran::Pause:
	{
		Txt(C, TEXT("PAUSE"), 0.f, 170.f, 96.f, Cream, 1, 1920.f, true);
		// à gauche : la quête en cours et ses étapes
		const FBox2D P = R(340.f, 250.f, 640.f, 620.f);
		Box(C, P, FLinearColor(0.f, 0.f, 0.f, 0.5f), FLinearColor(0.95f, 0.75f, 0.3f, 0.3f), 1.f, 10.f);
		const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(PC);
		float Y = P.Min.Y + 24.f;
		Txt(C, TEXT("OBJECTIFS"), P.Min.X + 26.f, Y + 34.f, 40.f, FLinearColor(FColor(240, 176, 64)), 0, 0.f, true);
		Y += 58.f;
		if (Pr && Pr->StepCount() > 0)
		{
			const int32 Cur = Pr->Cur();
			const int32 Act = Pr->Step(Cur).Act;
			int32 DoneActs = 0;
			for (int32 a = 1; a < Act; ++a) ++DoneActs;
			if (DoneActs > 0)
			{
				Txt(C, FString::Printf(TEXT("%d quête%s terminée%s"), DoneActs, DoneActs > 1 ? TEXT("s") : TEXT(""), DoneActs > 1 ? TEXT("s") : TEXT("")),
					P.Min.X + 26.f, Y + 18.f, 16.f, FLinearColor(FColor(143, 209, 111)));
				Y += 30.f;
			}
			Txt(C, UZProgressionSubsystem::QuestName(Act), P.Min.X + 26.f, Y + 18.f, 17.f, FLinearColor(FColor(191, 180, 154)), 0, 0.f, true);
			Y += 32.f;
			for (int32 i = 0; i < Pr->StepCount() && Y < P.Max.Y - 70.f; ++i)
			{
				const FZStep& St = Pr->Step(i);
				if (St.Act != Act) continue;
				const int32 K = Pr->StepState(i);
				const FLinearColor Col = K == 2 ? FLinearColor(FColor(143, 209, 111)) : (K == 1 ? FLinearColor(FColor(255, 216, 74)) : FLinearColor(FColor(162, 156, 140)));
				// la puce : faite (pleine), en cours (anneau), à venir (petit point)
				const FVector2D Dot(P.Min.X + 36.f, Y + 12.f);
				const float Rr = K == 0 ? 3.f : 7.f;
				Box(C, FBox2D(Dot - FVector2D(Rr, Rr), Dot + FVector2D(Rr, Rr)), K == 1 ? FLinearColor::Transparent : Col, Col, K == 1 ? 2.f : 0.f, Rr);
				const FString T = K == 1 && St.Obj ? St.Obj() : St.T;
				Y += Wrap(C, T, P.Min.X + 58.f, Y, K == 1 ? 18.f : 16.f, Col, P.GetSize().X - 90.f, K == 1) + 6.f;
			}
		}
		Wrap(C, TEXT("Le message de l'étape et le plan de la zone : aux bornes d'interphone."), P.Min.X + 26.f, P.Max.Y - 52.f, 15.f, FLinearColor(FColor(168, 160, 144)), P.GetSize().X - 52.f);
		// sous les boutons : la partie en cours
		const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(PC);
		const UZSaveSubsystem* Save = UZSaveSubsystem::Get(PC);
		const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(PC);
		const FString Info = FString::Printf(TEXT("%s · %s · %d zombies éliminés"),
			Pa ? *const_cast<UZPartieSubsystem*>(Pa)->Mode(PC).Name : TEXT(""), *UZPartieSubsystem::FmtTime(Save ? Save->PlayTime(PC ? PC->GetWorld() : nullptr) : 0.f), Pop ? Pop->Kills : 0);
		Txt(C, Info, 1060.f, 700.f, 17.f, Sand, 1, 520.f);
		if (Save && !Save->LastRefuge().IsNone())
		{
			Txt(C, TEXT("On sauvegarde en dormant à un refuge (lit de camp, radio du camp)."), 1060.f, 730.f, 15.f, Dim, 1, 520.f);
		}
		else
		{
			Txt(C, TEXT("Pas encore de sauvegarde dans cette partie : dors à un refuge (lit de camp, radio du camp)."), 1060.f, 730.f, 15.f, Dim, 1, 520.f);
		}
		break;
	}
	case EZEcran::Options:
		Txt(C, TEXT("OPTIONS"), 0.f, 150.f, 80.f, Cream, 1, 1920.f, true);
		Txt(C, TEXT("Flèches ou croix : choisir et régler · souris : glisser · Échap ou B : retour"), 0.f, 1030.f, 16.f, Dim, 1, 1920.f);
		break;
	case EZEcran::Touches:
	{
		Txt(C, TEXT("TOUCHES DU CLAVIER"), 0.f, 150.f, 72.f, Cream, 1, 1920.f, true);
		const float Yh = 210.f + ((UZPartieSubsystem::Actions().Num() + 1) / 2) * 58.f + 130.f;
		Txt(C, TEXT("Entrée ou clic sur une action, puis appuie sur la nouvelle touche (ou un bouton de la souris) · Échap : annuler"),
			0.f, Yh, 18.f, Sand, 1, 1920.f);
		Txt(C, TEXT("Une touche déjà prise passe à l'autre action. Échap et P (pause), ² (console), la molette et la manette ne changent pas."),
			0.f, Yh + 32.f, 16.f, Dim, 1, 1920.f);
		if (KeyMsgT > 0.f && !KeyMsg.IsEmpty())
		{
			Txt(C, KeyMsg, 0.f, Yh + 80.f, 20.f, FLinearColor(Gold.R, Gold.G, Gold.B, FMath::Min(1.f, KeyMsgT)), 1, 1920.f, true);
		}
		break;
	}
	case EZEcran::Fin:
	{
		Txt(C, bWinScreen ? TEXT("ZONE LIBÉRÉE · VICTOIRE") : TEXT("TU ES MORT"), 0.f, 220.f, 110.f, bWinScreen ? FLinearColor(FColor(127, 211, 106)) : Blood, 1, 1920.f, true);
		float Y = 330.f;
		for (const TPair<FString, FString>& Rw : Rows)
		{
			const bool bRec = Rw.Value.Contains(TEXT("RECORD"));
			Txt(C, Rw.Key, 560.f, Y, 22.f, FLinearColor(FColor(168, 158, 136)), 2, 380.f);
			Txt(C, Rw.Value, 980.f, Y, 22.f, bRec ? Gold * FLinearColor(1.f, 1.f, 1.f, Blink) : FLinearColor(FColor(232, 220, 192)), 0, 0.f, true);
			Y += 46.f;
		}
		break;
	}
	}

	// --- les choses qu'on choisit
	for (int32 i = 0; i < Items.Num(); ++i)
	{
		const FItem& I = Items[i];
		const bool bSel = i == Sel;
		const float A = I.bOn ? 1.f : 0.4f;
		switch (I.K)
		{
		case EK::Carte:
		{
			Box(C, I.Box, bSel ? FLinearColor(0.07f, 0.07f, 0.06f, 0.9f) : FLinearColor(0.04f, 0.047f, 0.055f, 0.78f),
				bSel ? Gold : FLinearColor(1.f, 1.f, 1.f, 0.15f), 2.f, 9.f);
			FLinearColor Ct = I.Col;
			Ct.A = A;
			Txt(C, I.Label, I.Box.Min.X + 24.f, I.Box.Min.Y + 62.f, 46.f, Ct, 0, 0.f, true);
			Wrap(C, I.Desc, I.Box.Min.X + 24.f, I.Box.Min.Y + 82.f, 16.f, FLinearColor(0.79f, 0.76f, 0.69f, A), I.Box.GetSize().X - 48.f);
			if (!I.Note.IsEmpty())
			{
				Txt(C, I.Note, I.Box.Min.X + 24.f, I.Box.Max.Y - 42.f, 14.f, Gold, 0, 0.f, true);
			}
			const TCHAR* Key = I.Act == "cont" ? TEXT("Touche C") : (I.Act == "normal" ? TEXT("Touche 1") : TEXT("Touche 2"));
			Txt(C, Key, I.Box.Min.X + 24.f, I.Box.Max.Y - 16.f, 14.f, FLinearColor(Dim.R, Dim.G, Dim.B, A), 0, 0.f, true);
			break;
		}
		case EK::Bouton:
		{
			Box(C, I.Box, bSel ? FLinearColor(0.09f, 0.085f, 0.07f, 0.92f) : FLinearColor(0.03f, 0.035f, 0.04f, 0.75f),
				bSel ? Gold : FLinearColor(1.f, 1.f, 1.f, 0.14f), bSel ? 2.f : 1.f, 7.f);
			const FLinearColor Ct = bSel ? FLinearColor(1.f, 0.93f, 0.75f, A) : FLinearColor(Cream.R, Cream.G, Cream.B, A);
			Txt(C, I.Label, I.Box.Min.X, I.Box.Min.Y + I.Box.GetSize().Y * 0.5f + 9.f, 24.f, Ct, 1, I.Box.GetSize().X, true);
			break;
		}
		case EK::Touche:
		{
			const bool bWait = i == WaitI;
			Box(C, I.Box, bSel ? FLinearColor(1.f, 0.85f, 0.4f, 0.08f) : FLinearColor(0.f, 0.f, 0.f, 0.35f),
				bSel ? FLinearColor(Gold.R, Gold.G, Gold.B, 0.6f) : FLinearColor(1.f, 1.f, 1.f, 0.08f), 1.f, 6.f);
			const float Mid = I.Box.Min.Y + I.Box.GetSize().Y * 0.5f + 8.f;
			Txt(C, I.Label, I.Box.Min.X + 22.f, Mid, 20.f, FLinearColor(0.87f, 0.87f, 0.87f, A));
			const FBox2D Kb = R(I.Box.Min.X + 400.f, I.Box.Min.Y + 8.f, I.Box.GetSize().X - 416.f, I.Box.GetSize().Y - 16.f);
			const FLinearColor Wc(Gold.R, Gold.G, Gold.B, Blink);
			Box(C, Kb, FLinearColor(0.02f, 0.02f, 0.02f, 0.6f), bWait ? Wc : FLinearColor(1.f, 1.f, 1.f, 0.25f), bWait ? 2.f : 1.f, 5.f);
			FString Ks;
			if (bWait)
			{
				Ks = TEXT("appuie sur une touche…");
			}
			else if (const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(PC))
			{
				for (const FKey& K : Pa->KeysFor(I.Act))
				{
					Ks += (Ks.IsEmpty() ? FString() : FString(TEXT("  /  "))) + UZPartieSubsystem::KeyName(K);
				}
			}
			Txt(C, Ks, Kb.Min.X, Mid, 19.f, bWait ? Wc : Sand, 1, Kb.GetSize().X, true);
			break;
		}
		case EK::Curseur:
		case EK::Case:
		case EK::Choix:
		{
			if (bSel)
			{
				Box(C, I.Box, FLinearColor(1.f, 0.85f, 0.4f, 0.08f), FLinearColor(Gold.R, Gold.G, Gold.B, 0.6f), 1.f, 6.f);
			}
			const float Mid = I.Box.Min.Y + I.Box.GetSize().Y * 0.5f + 8.f;
			Txt(C, I.Label, I.Box.Min.X + 24.f, Mid, 21.f, FLinearColor(0.87f, 0.87f, 0.87f, A));
			if (I.K == EK::Curseur && I.Val)
			{
				const float K = (*I.Val - I.Lo) / FMath::Max(0.0001f, I.Hi - I.Lo);
				Box(C, I.Track, FLinearColor(1.f, 1.f, 1.f, 0.12f), FLinearColor::Transparent, 0.f, 7.f);
				Box(C, R(I.Track.Min.X, I.Track.Min.Y, I.Track.GetSize().X * K, I.Track.GetSize().Y), bSel ? Gold : FLinearColor(0.75f, 0.68f, 0.5f), FLinearColor::Transparent, 0.f, 7.f);
				const FVector2D Kn(I.Track.Min.X + I.Track.GetSize().X * K, I.Track.GetCenter().Y);
				Box(C, FBox2D(Kn - FVector2D(11.f, 11.f), Kn + FVector2D(11.f, 11.f)), Cream, FLinearColor(0.f, 0.f, 0.f, 0.5f), 1.f, 11.f);
				const FString V = I.Desc == TEXT("%") ? FString::Printf(TEXT("%d %%"), FMath::RoundToInt(*I.Val * 100.f))
					: (I.Desc == TEXT("°") ? FString::Printf(TEXT("%d°"), FMath::RoundToInt(*I.Val)) : FString::Printf(TEXT("%.2f x"), *I.Val));
				Txt(C, V, I.Track.Max.X + 24.f, Mid, 20.f, Sand, 0, 0.f, true);
			}
			else if (I.K == EK::Case && I.Flag)
			{
				const FBox2D Bx = R(I.Box.Min.X + 420.f, I.Box.Min.Y + 13.f, 28.f, 28.f);
				Box(C, Bx, FLinearColor(0.f, 0.f, 0.f, 0.4f), FLinearColor(1.f, 1.f, 1.f, 0.5f), 1.5f, 5.f);
				if (*I.Flag)
				{
					Box(C, FBox2D(Bx.Min + FVector2D(6.f, 6.f), Bx.Max - FVector2D(6.f, 6.f)), Green, FLinearColor::Transparent, 0.f, 3.f);
				}
				Txt(C, *I.Flag ? TEXT("Oui") : TEXT("Non"), Bx.Max.X + 18.f, Mid, 20.f, Sand, 0, 0.f, true);
			}
			else if (I.K == EK::Choix && I.Choice)
			{
				const float X = I.Box.Min.X + 420.f;
				Txt(C, TEXT("‹"), X, Mid, 20.f, *I.Choice > 0 ? Cream : Dim);
				Txt(C, I.Choices.IsValidIndex(*I.Choice) ? I.Choices[*I.Choice] : FString(), X + 30.f, Mid, 20.f, Sand, 1, 360.f, true);
				Txt(C, TEXT("›"), X + 400.f, Mid, 20.f, *I.Choice < I.Choices.Num() - 1 ? Cream : Dim);
			}
			break;
		}
		}
	}
	return C.Layer + 1;
}
