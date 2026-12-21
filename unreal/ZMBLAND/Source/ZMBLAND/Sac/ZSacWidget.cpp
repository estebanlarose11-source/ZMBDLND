#include "Sac/ZSacWidget.h"
#include "Engine/World.h"
#include "Interface/ZMenuWidget.h"
#include "Interface/ZCarte.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Progression/ZSaveSubsystem.h"
#include "Core/ZPartieSubsystem.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZRefuge.h"
#include "Monde/ZSecours.h"
#include "ZRelais.h"
#include "Monde/ZInterphone.h"
#include "Core/ZCoord.h"
#include "Sac/ZInventoryComponent.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Blessures/ZWoundsComponent.h"
#include "Armes/ZWeaponTypes.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Blueprint/WidgetTree.h"
#include "Components/BackgroundBlur.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Fonts/FontMeasure.h"
#include "Framework/Application/SlateApplication.h"
#include "Rendering/DrawElements.h"
#include "Styling/CoreStyle.h"
#include "Engine/Texture2D.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"

namespace
{
	const FVector2D ReferenceSac(1920.f, 1080.f);
	constexpr float Cell = 143.f;
	constexpr float Gap = 9.f;
	const FVector2D Grid0(427.f, 290.f);
	struct FTab { const TCHAR* Id; const TCHAR* Nom; float X; float W; };
	const FTab Tabs[] = {{TEXT("inv"), TEXT("INVENTAIRE"), 428.f, 290.f}, {TEXT("carte"), TEXT("CARTE"), 726.f, 198.f},
		{TEXT("quetes"), TEXT("QUÊTES"), 932.f, 220.f}, {TEXT("groupe"), TEXT("GROUPE"),1160.f,226.f},
		{TEXT("params"), TEXT("PARAMÈTRES"),1394.f,360.f}};
	const TCHAR* OrdreLibelle(int32 V)
	{
		switch(V)
		{
			case 1: return TEXT("Attendre");
			case 2: return TEXT("Discrétion");
			case 3: return TEXT("Défendre");
			default: return TEXT("Suivre");
		}
	}

	FLinearColor Hex(const TCHAR* H, float A = 1.f) { FLinearColor C(FColor::FromHex(H)); C.A = A; return C; }
	const FLinearColor Sand = Hex(TEXT("d8ccb0"));
	const FLinearColor Pale = Hex(TEXT("c9c2b4"));
	const FLinearColor Dim = Hex(TEXT("77716a"));
	const FLinearColor CellFill(0.035f, 0.033f, 0.03f, 0.72f);
	const FLinearColor CellEdge(0.33f, 0.32f, 0.3f, 0.85f);
	const FLinearColor Gold = Hex(TEXT("e8c46a"));
	const FLinearColor Light = Hex(TEXT("e8e2d6"));

	FString Kg(float V, int32 Dec) { return FString::Printf(TEXT("%.*f"), Dec, V).Replace(TEXT("."), TEXT(",")); }
	FLinearColor WearCol(float K) { return K > 0.6f ? Hex(TEXT("7fae5a")) : (K > 0.3f ? Hex(TEXT("d6a12c")) : Hex(TEXT("c42a24"))); }
	bool In(const FBox2D& B, const FVector2D& P) { return P.X >= B.Min.X && P.X < B.Max.X && P.Y >= B.Min.Y && P.Y < B.Max.Y; }
}

/** Ce qu'il faut pour dessiner : géométrie, liste, couche, origine et échelle de la mise en page 1920 × 1080. */
struct UZSacWidget::FCtx
{
	const FGeometry& G;
	FSlateWindowElementList& L;
	int32 Layer;
	FVector2D O;
	float S;
	FVector2D P(float X, float Y) const { return O + FVector2D(X, Y) * S; }
};

// ------------------------------------------------------------------------------------------------ ouverture
void UZSacWidget::NativeOnInitialized()
{
	Super::NativeOnInitialized();
	SetIsFocusable(true);
}

TSharedRef<SWidget> UZSacWidget::RebuildWidget()
{
	// le jeu flouté derrière (image de référence)
	if (WidgetTree && !WidgetTree->RootWidget)
	{
		UBackgroundBlur* Blur = WidgetTree->ConstructWidget<UBackgroundBlur>(UBackgroundBlur::StaticClass(), TEXT("Flou"));
		Blur->SetBlurStrength(9.f);
		WidgetTree->RootWidget = Blur;
	}
	return Super::RebuildWidget();
}

void UZSacWidget::Open(AZPlayerCharacter* InPlayer)
{
	Player = InPlayer;
	Tab = "inv";
	Drag.Reset();
	CheckSel();
	APlayerController* PC = GetOwningPlayer();
	if (!PC)
	{
		return;
	}
	AddToViewport(10);
	FInputModeUIOnly Mode;
	Mode.SetWidgetToFocus(TakeWidget());
	Mode.SetLockMouseToViewportBehavior(EMouseLockMode::LockAlways);
	PC->SetInputMode(Mode);
	PC->bShowMouseCursor = true;
	if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()==NM_Standalone) UGameplayStatics::SetGamePaused(this, true);
	Snd(TEXT("ui_ok"), -10.f);
}

void UZSacWidget::Close()
{
	Drag.Reset();
	RemoveFromParent();
	if (APlayerController* PC = GetOwningPlayer())
	{
		PC->SetInputMode(FInputModeGameOnly());
		PC->bShowMouseCursor = false;
	}
	if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()==NM_Standalone) UGameplayStatics::SetGamePaused(this, false);
}

void UZSacWidget::NativeTick(const FGeometry& MyGeometry, float Dt)
{
	Super::NativeTick(MyGeometry, Dt);
	MsgT = FMath::Max(0.f, MsgT - Dt);
}

UZInventoryComponent* UZSacWidget::Inv() const { return Player ? Player->Sac.Get() : nullptr; }
UZWeaponComponent* UZSacWidget::Wpn() const { return Player ? Player->Weapons.Get() : nullptr; }

void UZSacWidget::Snd(FName Name, float Db, float Pitch) const
{
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(Player))
	{
		A->Play(Name, Db, Pitch);
	}
}

// ------------------------------------------------------------------------------------------------ mise en page
FVector2D UZSacWidget::ToRef(const FGeometry& G, const FVector2D& Screen) const
{
	const FVector2D Size = G.GetLocalSize();
	const float S = FMath::Min(Size.X / ReferenceSac.X, Size.Y / ReferenceSac.Y);
	const FVector2D O = (Size - ReferenceSac * S) * 0.5f;
	return (G.AbsoluteToLocal(Screen) - O) / S;
}

FBox2D UZSacWidget::CellRect(int32 X, int32 Y, int32 W, int32 H) const
{
	const FVector2D P = Grid0 + FVector2D(X, Y) * (Cell + Gap);
	return FBox2D(P, P + FVector2D(W * Cell + (W - 1) * Gap, H * Cell + (H - 1) * Gap));
}

FIntPoint UZSacWidget::CellUnder(const FVector2D& P) const
{
	const FVector2D Q = (P - Grid0) / (Cell + Gap);
	const FIntPoint C(FMath::FloorToInt(Q.X), FMath::FloorToInt(Q.Y));
	if (C.X < 0 || C.Y < 0 || C.X >= UZInventoryComponent::W || C.Y >= UZInventoryComponent::H)
	{
		return FIntPoint(-1, -1);
	}
	return C;
}

const FZSacSlot* UZSacWidget::ItemAt(const TArray<FZSacSlot>& Lay, const FIntPoint& C) const
{
	return Lay.FindByPredicate([&C](const FZSacSlot& E) { return C.X >= E.X && C.X < E.X + E.W && C.Y >= E.Y && C.Y < E.Y + E.H; });
}

int32 UZSacWidget::SlotGun(int32 S) const
{
	const UZWeaponComponent* W = Wpn();
	if (!W)
	{
		return -1;
	}
	TArray<int32> Longs;
	int32 Pist = -1;
	for (int32 i = 0; i < W->Guns.Num(); ++i)
	{
		const FZWeaponDef* D = W->Def(W->Guns[i].Id);
		if (D && D->bPistol)
		{
			Pist = i;
		}
		else
		{
			Longs.Add(i);
		}
	}
	if (S == 2)
	{
		return Pist;
	}
	return Longs.IsValidIndex(S) ? Longs[S] : -1;
}

// ------------------------------------------------------------------------------------------------ choix et actions
void UZSacWidget::SelectCursor()
{
	if (Cursor.Y >= 4)
	{
		Cursor.X = FMath::Clamp(Cursor.X, 0, 2);
		const int32 I = SlotGun(Cursor.X);
		Sel = I >= 0 ? FSel{ESel::Gun, FString(), NAME_None, I} : FSel();
		return;
	}
	UZInventoryComponent* S = Inv();
	if (!S)
	{
		return;
	}
	const TArray<FZSacSlot> Lay = S->Layout();
	const FZSacSlot* E = ItemAt(Lay, Cursor);
	Sel = E ? FSel{ESel::Item, E->Key, E->Id, -1} : FSel();
}

void UZSacWidget::CheckSel()
{
	if (Sel.K == ESel::Gun)
	{
		if (!Wpn() || !Wpn()->Guns.IsValidIndex(Sel.Gun))
		{
			Sel = FSel();
		}
		return;
	}
	if (Sel.K != ESel::Item || !Inv())
	{
		return;
	}
	const TArray<FZSacSlot> Lay = Inv()->Layout();
	if (Lay.ContainsByPredicate([this](const FZSacSlot& E) { return E.Key == Sel.Key; }))
	{
		return;
	}
	// l'objet n'existe plus (utilisé, jeté) : un autre de la même sorte, sinon rien
	const FZSacSlot* Same = Lay.FindByPredicate([this](const FZSacSlot& E) { return E.Id == Sel.Id; });
	Sel = Same ? FSel{ESel::Item, Same->Key, Same->Id, -1} : FSel();
}

bool UZSacWidget::CanUse() const
{
	if (Sel.K == ESel::Gun)
	{
		return Inv() && Inv()->Count(TEXT("entretien")) > 0 && Wpn() && Wpn()->Guns.IsValidIndex(Sel.Gun) && Wpn()->Guns[Sel.Gun].Wear >= 0.05f;
	}
	if (Sel.K != ESel::Item)
	{
		return false;
	}
	if (Sel.Id == "bandage" || Sel.Id == "attelle" || Sel.Id == "dose")
	{
		return Player->Wounds && Player->Wounds->Useful(Sel.Id);
	}
	return Sel.Id == "trousse" || Sel.Id == "entretien";
}

bool UZSacWidget::CanDrop() const
{
	return Sel.K == ESel::Item || (Sel.K == ESel::Gun && Wpn() && Wpn()->Guns.Num() > 1);
}

bool UZSacWidget::CanEquip() const
{
	if (Sel.K == ESel::Gun)
	{
		return Wpn() && Sel.Gun != Wpn()->Cur;
	}
	return Sel.K == ESel::Item && (Sel.Id == "bouteille" || Sel.Id == "brique");
}

void UZSacWidget::Use()
{
    if (Player && !Player->HasAuthority())
    {
        if (Sel.K!=ESel::None) Player->ServerBag(0,Sel.Id,Sel.K==ESel::Gun ? Sel.Gun : -1,Sel.Key);
        Sel=FSel();
        return;
    }
	UZInventoryComponent* S = Inv();
	UZWeaponComponent* W = Wpn();
	if (!S || !W || Sel.K == ESel::None)
	{
		return;
	}
	if (Sel.K == ESel::Gun)
	{
		if (S->Count(TEXT("entretien")) > 0 && W->Maintain(Sel.Gun))
		{
			S->Remove(TEXT("entretien"));
			Say(TEXT("ARME ENTRETENUE"));
		}
		else
		{
			Say(S->Count(TEXT("entretien")) > 0 ? TEXT("CETTE ARME N'EN A PAS BESOIN") : TEXT("IL FAUT UN KIT D'ENTRETIEN"));
		}
	}
	else if (Sel.Id == "trousse")
	{
		Say(Player->UseMed() ? TEXT("SOINS EN COURS") : TEXT("PAS BESOIN DE SOINS"));
	}
	else if (Sel.Id == "bandage" || Sel.Id == "attelle" || Sel.Id == "dose")
	{
		if (!Player->Wounds->Use(Sel.Id))
		{
			Say(Sel.Id == "bandage" ? TEXT("AUCUNE PLAIE À BANDER") : (Sel.Id == "attelle" ? TEXT("LA JAMBE VA BIEN") : TEXT("PAS DE MORSURE À SOIGNER")));
		}
	}
	else if (Sel.Id == "entretien")
	{
		int32 Best = -1;
		for (int32 i = 0; i < W->Guns.Num(); ++i)
		{
			if (Best < 0 || W->Guns[i].Wear > W->Guns[Best].Wear)
			{
				Best = i;
			}
		}
		if (Best >= 0 && W->Maintain(Best))
		{
			S->Remove(TEXT("entretien"));
			const FZWeaponDef* D = W->Def(W->Guns[Best].Id);
			Say(FString::Printf(TEXT("%s ENTRETENU"), D ? *D->Name.ToUpper() : TEXT("ARME")));
		}
		else
		{
			Say(TEXT("AUCUNE ARME À ENTRETENIR"));
		}
	}
	else if (Sel.Id == "bouteille" || Sel.Id == "brique")
	{
		Say(TEXT("À LANCER EN JEU"));
	}
	else if (Sel.Id.ToString().StartsWith(TEXT("mun_")))
	{
		Say(TEXT("EN JEU : R TENU POUR GARNIR LES CHARGEURS"));
	}
	else
	{
		Say(TEXT("À TROQUER AVEC LES SURVIVANTS"));
	}
	CheckSel();
}

void UZSacWidget::Drop()
{
    if (Player && !Player->HasAuthority())
    {
        if (Sel.K!=ESel::None) Player->ServerBag(1,Sel.Id,Sel.K==ESel::Gun ? Sel.Gun : -1,Sel.Key);
        Sel=FSel();
        return;
    }
	if (!CanDrop())
	{
		return;
	}
	if (Sel.K == ESel::Gun)
	{
		// l'arme posée par terre, à reprendre : lot U7 (caches)
		if (Wpn()->DropGun(Sel.Gun))
		{
			Say(TEXT("ARME POSÉE"));
			Sel = FSel();
		}
		return;
	}
	const FString S = Sel.Id.ToString();
	if (S.StartsWith(TEXT("mun_")))
	{
		// une boîte de cartouches : on jette celle-ci
		const FName Cal(*S.Mid(4));
		const int32 N = Inv()->BoxCount(Cal, Sel.Key);
		Wpn()->Ammo.Add(Cal, FMath::Max(0, Wpn()->Loose(Cal) - N));
	}
	else
	{
		Inv()->Remove(Sel.Id);
	}
	Snd(TEXT("thud"), -14.f);
	Say(TEXT("JETÉ"));
	CheckSel();
}

void UZSacWidget::Equip()
{
    if (Player && !Player->HasAuthority())
    {
        if (Sel.K!=ESel::None) Player->ServerBag(2,Sel.Id,Sel.K==ESel::Gun ? Sel.Gun : -1,Sel.Key);
        Sel=FSel();
        return;
    }
	if (Sel.K == ESel::Gun && Wpn() && Sel.Gun != Wpn()->Cur)
	{
		Wpn()->SelectSlot(Sel.Gun);
		const FZWeaponDef* D = Wpn()->Def(Wpn()->Guns[Sel.Gun].Id);
		Say(FString::Printf(TEXT("EN MAIN : %s"), D ? *D->Name.ToUpper() : TEXT("")));
	}
	else if (Sel.K == ESel::Item && (Sel.Id == "bouteille" || Sel.Id == "brique"))
	{
		Say(TEXT("PRÊTE À LANCER"));       // les objets à lancer : lot U11
	}
}

void UZSacWidget::SetTab(FName T)
{
	if (T == "params")
	{
		// les réglages : l'écran des options (lot U10), par la pause
		APlayerController* PC = GetOwningPlayer();
		Close();
		if (UZMenuWidget* M = UZMenuWidget::Show(PC, EZEcran::Pause))
		{
			M->ShowOptions();
		}
		return;
	}
	Drag.Reset();
	ColGroupe = LigneGroupe = 0;
	MsgT = 0.f;
	Tab = T;
	Snd(TEXT("ui_move"), -8.f);
}

// ------------------------------------------------------------------------------------------------ souris, clavier, manette
FReply UZSacWidget::NativeOnMouseMove(const FGeometry& G, const FPointerEvent& E)
{
	Mouse = ToRef(G, E.GetScreenSpacePosition());
	if (Drag.IsSet() && !Drag->bOn && FVector2D::Distance(Mouse, Drag->Start) > 8.f)
	{
		Drag->bOn = true;
	}
	return FReply::Handled();
}

FReply UZSacWidget::NativeOnMouseButtonDown(const FGeometry& G, const FPointerEvent& E)
{
	if (E.GetEffectingButton() == EKeys::LeftMouseButton)
	{
		Mouse = ToRef(G, E.GetScreenSpacePosition());
		Press(Mouse);
	}
	return FReply::Handled();
}

FReply UZSacWidget::NativeOnMouseButtonUp(const FGeometry& G, const FPointerEvent& E)
{
	if (E.GetEffectingButton() == EKeys::LeftMouseButton)
	{
		Mouse = ToRef(G, E.GetScreenSpacePosition());
		Release(Mouse);
	}
	return FReply::Handled();
}

void UZSacWidget::Press(const FVector2D& P)
{
	if (Tab=="quetes" && In(R(1370,190,500,75),P))
	{
		TournerPage(P.X<1620 ? -1 : 1);
		return;
	}
	if (Tab=="groupe" && In(R(430,312,1425,480),P))
	{
		const int32 Col = int32((P.X-430.)/475.);
		const int32 L = (Col==ColGroupe ? ZRelais::Debut(LigneGroupe) : 0)+int32((P.Y-312.)/60.);
		if (ListeGroupe(Col).IsValidIndex(L))
		{
			ColGroupe=Col;
			LigneGroupe=L;
			ChoisirGroupe();
		}
		return;
	}
	if (Tab=="groupe" && In(R(430,812,1425,50),P))
	{
		const int32 Col = int32((P.X-430.)/475.);
		const int32 Total=ListeGroupe(Col).Num();
		const int32 Page=Col==ColGroupe ? ZRelais::Debut(LigneGroupe) : 0;
		ColGroupe=Col;
		LigneGroupe=Page+8<Total ? Page+8 : 0;
		return;
	}
	for (const FTab& T : Tabs)
	{
		if (In(R(T.X, 49.f, T.W, 89.f), P))
		{
			SetTab(FName(T.Id));
			return;
		}
	}
	if (In(R(1805.f, 49.f, 92.f, 89.f), P))
	{
		Close();
		return;
	}
	if (Tab != "inv")
	{
		return;
	}
	if (In(R(525.f, 955.f, 200.f, 57.f), P)) { Use(); return; }
	if (In(R(760.f, 955.f, 170.f, 57.f), P)) { Drop(); return; }
	if (In(R(965.f, 955.f, 200.f, 57.f), P)) { Equip(); return; }
	for (int32 s = 0; s < 3; ++s)
	{
		if (In(SlotRect(s), P))
		{
			Cursor = FIntPoint(s, 4);
			SelectCursor();
			Snd(TEXT("ui_move"), -10.f);
			return;
		}
	}
	const FIntPoint C = CellUnder(P);
	if (C.X < 0 || !Inv())
	{
		return;
	}
	Cursor = C;
	SelectCursor();
	const TArray<FZSacSlot> Lay = Inv()->Layout();
	if (const FZSacSlot* It = ItemAt(Lay, C))
	{
		Snd(TEXT("ui_move"), -10.f);
		FDrag D;
		D.Key = It->Key;
		D.Id = It->Id;
		D.W = It->W;
		D.H = It->H;
		D.Grab = C - FIntPoint(It->X, It->Y);
		D.Start = P;
		Drag = D;
	}
}

void UZSacWidget::Release(const FVector2D& P)
{
	if (!Drag.IsSet())
	{
		return;
	}
	const FDrag D = Drag.GetValue();
	Drag.Reset();
	if (!D.bOn)
	{
		return;
	}
	const FIntPoint C = CellUnder(P);
	if (C.X < 0)
	{
		return;
	}
	const FIntPoint At = C - D.Grab;
	if (Inv()->Move(D.Key, At.X, At.Y))
	{
		Snd(TEXT("pickup"), -12.f, 1.2f);
		Cursor = At;
		Sel = FSel{ESel::Item, D.Key, D.Id, -1};
	}
	else
	{
		Snd(TEXT("deny"), -8.f);
	}
}

void UZSacWidget::MoveCursor(const FIntPoint& Mv)
{
	const int32 Gw = UZInventoryComponent::W;
	const int32 Gh = UZInventoryComponent::H;
	if (Cursor.Y >= 4)
	{
		if (Mv.Y < 0)
		{
			Cursor = FIntPoint(FMath::Min(Cursor.X * 2, Gw - 1), Gh - 1);
		}
		else
		{
			Cursor.X = FMath::Clamp(Cursor.X + Mv.X, 0, 2);
		}
	}
	else
	{
		const TArray<FZSacSlot> Lay = Inv()->Layout();
		if (const FZSacSlot* E = ItemAt(Lay, Cursor))
		{
			// sauter par-dessus l'objet sous le curseur
			if (Mv.X > 0) Cursor.X = E->X + E->W - 1;
			if (Mv.Y > 0) Cursor.Y = E->Y + E->H - 1;
			if (Mv.X < 0) Cursor.X = E->X;
			if (Mv.Y < 0) Cursor.Y = E->Y;
		}
		Cursor += Mv;
		if (Cursor.Y >= Gh)
		{
			Cursor = FIntPoint(FMath::Clamp(Cursor.X / 2, 0, 2), 4);
		}
		Cursor.X = FMath::Clamp(Cursor.X, 0, Gw - 1);
		Cursor.Y = FMath::Clamp(Cursor.Y, 0, 4);
	}
	SelectCursor();
	Snd(TEXT("ui_move"), -12.f);
}

FReply UZSacWidget::NativeOnKeyDown(const FGeometry& G, const FKeyEvent& E)
{
	const FKey K = E.GetKey();
	const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(GetOwningPlayer());
	const bool bSacKey = Pa ? Pa->KeysFor(TEXT("sac")).Contains(K) : (K == EKeys::Tab || K == EKeys::I);   // la touche du sac (Options)
	if (K == EKeys::Escape || bSacKey || K == EKeys::B || K == EKeys::Gamepad_FaceButton_Right || K == EKeys::Gamepad_Special_Left)
	{
		Close();
		return FReply::Handled();
	}
	FIntPoint Mv(0, 0);
	if (K == EKeys::Left || K == EKeys::Q || K == EKeys::A || K == EKeys::Gamepad_DPad_Left) Mv.X = -1;
	else if (K == EKeys::Right || K == EKeys::D || K == EKeys::Gamepad_DPad_Right) Mv.X = 1;
	else if (K == EKeys::Up || K == EKeys::Z || K == EKeys::W || K == EKeys::Gamepad_DPad_Up) Mv.Y = -1;
	else if (K == EKeys::Down || K == EKeys::S || K == EKeys::Gamepad_DPad_Down) Mv.Y = 1;
	else if (K == EKeys::One || K == EKeys::Ampersand) SetTab("inv");
	else if (K == EKeys::Two || K == EKeys::E_AccentAigu) SetTab("carte");
	else if (K == EKeys::Three || K == EKeys::Quote) SetTab("quetes");
	else if (K == EKeys::Five || K == EKeys::G) SetTab("groupe");
	else if (K == EKeys::Four || K == EKeys::Apostrophe) SetTab("params");
	else if (K == EKeys::Gamepad_LeftShoulder || K == EKeys::Gamepad_RightShoulder)
	{
		int32 I = 0;
		for (int32 i = 0; i < 5; ++i) { if (Tab == Tabs[i].Id) I = i; }
		I = (I + (K == EKeys::Gamepad_LeftShoulder ? 4 : 1)) % 5;
		SetTab(FName(Tabs[I].Id));
	}
	else if (Tab=="groupe" && (K==EKeys::E || K==EKeys::Enter || K==EKeys::Gamepad_FaceButton_Bottom))
	{
		if (!E.IsRepeat()) ChoisirGroupe();
	}
	else if (Tab == "inv" && (K == EKeys::E || K == EKeys::Gamepad_FaceButton_Bottom)) Use();
	else if (Tab == "inv" && (K == EKeys::R || K == EKeys::Gamepad_FaceButton_Left)) Drop();
	else if (Tab == "inv" && (K == EKeys::F || K == EKeys::Gamepad_FaceButton_Top)) Equip();
	else
	{
		return FReply::Unhandled();
	}
	if (Tab=="quetes" && Mv.X) TournerPage(Mv.X);
	if (Tab=="groupe" && Mv!=FIntPoint(0,0))
	{
		if (Mv.X) { ColGroupe=(ColGroupe+Mv.X+3)%3; LigneGroupe=0; }
		const int32 N=ListeGroupe(ColGroupe).Num();
		LigneGroupe=N ? (LigneGroupe+Mv.Y+N)%N : 0;
	}
	if (Mv != FIntPoint(0, 0) && Tab == "inv" && Inv())
	{
		MoveCursor(Mv);
	}
	return FReply::Handled();
}

// ------------------------------------------------------------------------------------------------ dessin
void UZSacWidget::Box(const FCtx& C, const FBox2D& B, const FLinearColor& Fill, const FLinearColor& Edge, float Bw, float Rad) const
{
	const FSlateRoundedBoxBrush Brush(Fill, Rad * C.S, Edge, Bw * C.S);
	FSlateDrawElement::MakeBox(C.L, C.Layer, C.G.ToPaintGeometry(B.GetSize() * C.S, FSlateLayoutTransform(C.P(B.Min.X, B.Min.Y))), &Brush);
}

void UZSacWidget::Line(const FCtx& C, const FVector2D& A, const FVector2D& B, const FLinearColor& Col, float W) const
{
	TArray<FVector2f> Pts = {FVector2f(C.P(A.X, A.Y)), FVector2f(C.P(B.X, B.Y))};
	FSlateDrawElement::MakeLines(C.L, C.Layer, C.G.ToPaintGeometry(), Pts, ESlateDrawEffect::None, Col, true, W * C.S);
}

void UZSacWidget::Txt(const FCtx& C, const FString& S, float X, float Baseline, float Size, const FLinearColor& Col, int32 Align, float W, bool bBold) const
{
	// tailles en pixels de l'image de référence ; Slate compte en points (96 ppp) ; y : ligne de base
	const FSlateFontInfo Font = FCoreStyle::GetDefaultFontStyle(bBold ? "Bold" : "Regular", FMath::Max(1, FMath::RoundToInt(Size * 0.75f * C.S)));
	const TSharedRef<FSlateFontMeasure> M = FSlateApplication::Get().GetRenderer()->GetFontMeasureService();
	const FVector2D Sz = M->Measure(S, Font);
	float Px = C.P(X, 0.f).X;
	if (Align != 0 && W > 0.f)
	{
		const float Wl = W * C.S;
		Px += Align == 1 ? (Wl - Sz.X) * 0.5f : (Wl - Sz.X);
	}
	const float Py = C.P(0.f, Baseline).Y - Sz.Y * 0.8f;
	FSlateDrawElement::MakeText(C.L, C.Layer, C.G.ToPaintGeometry(Sz, FSlateLayoutTransform(FVector2D(Px + 2.f * C.S, Py + 2.f * C.S))), S, Font,
		ESlateDrawEffect::None, FLinearColor(0.f, 0.f, 0.f, 0.7f * Col.A));
	FSlateDrawElement::MakeText(C.L, C.Layer, C.G.ToPaintGeometry(Sz, FSlateLayoutTransform(FVector2D(Px, Py))), S, Font, ESlateDrawEffect::None, Col);
}

float UZSacWidget::Wrap(const FCtx& C, const FString& S, float X, float Y, float Size, const FLinearColor& Col, float W) const
{
	const FSlateFontInfo Font = FCoreStyle::GetDefaultFontStyle("Regular", FMath::Max(1, FMath::RoundToInt(Size * 0.75f * C.S)));
	const TSharedRef<FSlateFontMeasure> M = FSlateApplication::Get().GetRenderer()->GetFontMeasureService();
	TArray<FString> Words;
	S.ParseIntoArray(Words, TEXT(" "));
	FString LineS;
	float Yy = Y;
	const float Lh = Size * 1.3f;
	auto Flush = [&]()
	{
		if (!LineS.IsEmpty())
		{
			Txt(C, LineS, X, Yy + Size, Size, Col, 0, -1.f, false);
			Yy += Lh;
			LineS.Reset();
		}
	};
	for (const FString& Wd : Words)
	{
		const FString Try = LineS.IsEmpty() ? Wd : LineS + TEXT(" ") + Wd;
		if (M->Measure(Try, Font).X > W * C.S && !LineS.IsEmpty())
		{
			Flush();
			LineS = Wd;
		}
		else
		{
			LineS = Try;
		}
	}
	Flush();
	return Yy - Y;
}

void UZSacWidget::Icon(const FCtx& C, FName Id, const FBox2D& B, const FLinearColor& Col) const
{
	// l'icône du registre (« icones/<id> », texture) si elle existe ; sinon l'initiale, en grand
	TSharedPtr<FSlateBrush>* Found = IconBrushes.Find(Id);
	if (!Found)
	{
		TSharedPtr<FSlateBrush> Br;
		if (UZAssetsSubsystem* A = UZAssetsSubsystem::Get(Player))
		{
			if (UTexture2D* T = Cast<UTexture2D>(A->Asset(FName(*(TEXT("icones/") + Id.ToString())), UTexture2D::StaticClass())))
			{
				Br = MakeShared<FSlateBrush>();
				Br->SetResourceObject(T);
				Br->ImageSize = FVector2D(T->GetSizeX(), T->GetSizeY());
			}
		}
		Found = &IconBrushes.Add(Id, Br);
	}
	if (Found->IsValid())
	{
		FSlateDrawElement::MakeBox(C.L, C.Layer, C.G.ToPaintGeometry(B.GetSize() * C.S, FSlateLayoutTransform(C.P(B.Min.X, B.Min.Y))), Found->Get(),
			ESlateDrawEffect::None, Col);
		return;
	}
	FString S = Id.ToString();
	if (S.StartsWith(TEXT("mun_"))) S = TEXT("•••");
	else if (S == "fusil") S = TEXT("▬═");
	else if (S == "pistolet") S = TEXT("╤");
	else S = S.Left(1).ToUpper();
	const float H = B.GetSize().Y;
	Txt(C, S, B.Min.X, B.Min.Y + H * 0.72f, H * 0.6f, FLinearColor(Col.R, Col.G, Col.B, Col.A * 0.55f), 1, B.GetSize().X);
}

void UZSacWidget::DrawBars(const FCtx& C) const
{
	struct FRow { FName Ico; float K; FLinearColor Col; };
	const FRow Rows[] = {{"coeur", Player->Health / FMath::Max(1.f, Player->HealthMax), Hex(TEXT("c42a24"))},
		{"pile", Player->Battery, Hex(TEXT("d6a12c"))}, {"souffle", Player->Stamina, Hex(TEXT("2c8fd0"))}};
	for (int32 i = 0; i < 3; ++i)
	{
		const float Y = 98.f + i * 60.f;
		const float X = 40.f - C.O.X / C.S;   // collé au bord gauche de l'écran, pas de la mise en page
		Icon(C, Rows[i].Ico, R(X, Y - 4.f, 44.f, 44.f), Light);
		const FBox2D Br = R(X + 58.f, Y + 6.f, 232.f, 24.f);
		Rect(C, Br, FLinearColor(0.f, 0.f, 0.f, 0.6f));
		Rect(C, R(Br.Min.X + 3.f, Br.Min.Y + 3.f, (Br.GetSize().X - 6.f) * FMath::Clamp(Rows[i].K, 0.f, 1.f), Br.GetSize().Y - 6.f), Rows[i].Col);
		Box(C, Br, FLinearColor::Transparent, FLinearColor(0.5f, 0.47f, 0.42f, 0.5f), 1.5f, 0.f);
	}
}

void UZSacWidget::DrawBody(const FCtx& C) const
{
	// la silhouette (sous les jauges) : plaies, jambe, morsure (H6, lot U6)
	const float X = 70.f - C.O.X / C.S;
	const float Y = 300.f;
	const UZWoundsComponent* B = Player->Wounds;
	const FLinearColor Base(0.62f, 0.6f, 0.56f, 0.55f);
	const FLinearColor Hurt = Hex(TEXT("d0342a"));
	const FLinearColor LegC = B->Leg == 0 ? Base : (B->Leg == 1 ? Hex(TEXT("e08a2a")) : Hex(TEXT("d6c040")));
	Box(C, R(X + 80.f, Y + 2.f, 40.f, 40.f), Base, FLinearColor::Transparent, 0.f, 20.f);     // tête
	Box(C, R(X + 70.f, Y + 48.f, 60.f, 104.f), Base, FLinearColor::Transparent, 0.f, 14.f);   // torse
	Box(C, R(X + 46.f, Y + 52.f, 20.f, 92.f), Base, FLinearColor::Transparent, 0.f, 9.f);     // bras
	Box(C, R(X + 134.f, Y + 52.f, 20.f, 92.f), Base, FLinearColor::Transparent, 0.f, 9.f);
	Box(C, R(X + 72.f, Y + 156.f, 25.f, 118.f), Base, FLinearColor::Transparent, 0.f, 9.f);   // jambes
	Box(C, R(X + 103.f, Y + 156.f, 25.f, 118.f), LegC, FLinearColor::Transparent, 0.f, 9.f);
	if (B->Leg == 2)
	{
		for (int32 k = 0; k < 3; ++k)                                                          // les liens de l'attelle
		{
			Line(C, FVector2D(X + 100.f, Y + 180.f + k * 30.f), FVector2D(X + 131.f, Y + 180.f + k * 30.f), Hex(TEXT("3a3a3a")), 3.f);
		}
	}
	const FVector2D Plaies[] = {FVector2D(X + 56.f, Y + 96.f), FVector2D(X + 92.f, Y + 90.f), FVector2D(X + 144.f, Y + 110.f)};
	for (int32 k = 0; k < FMath::Min(B->Bleed, 3); ++k)
	{
		const FVector2D& Pp = Plaies[k];
		Box(C, FBox2D(Pp - FVector2D(9.f, 9.f), Pp + FVector2D(9.f, 9.f)), Hurt, FLinearColor::Transparent, 0.f, 9.f);
		Box(C, FBox2D(Pp + FVector2D(-3.f, -16.f), Pp + FVector2D(3.f, -4.f)), Hurt, FLinearColor::Transparent, 0.f, 3.f);   // la goutte
	}
	if (B->bBite)
	{
		// la morsure : deux arcs de dents à l'épaule
		const FVector2D Bp(X + 144.f, Y + 70.f);
		for (int32 Side = 0; Side < 2; ++Side)
		{
			const float A0 = UE_PI * (Side == 0 ? 0.1f : 1.1f);
			for (int32 i = 0; i < 6; ++i)
			{
				const float A1 = A0 + UE_PI * 0.8f * i / 6.f;
				const float A2 = A0 + UE_PI * 0.8f * (i + 1) / 6.f;
				Line(C, Bp + 11.f * FVector2D(FMath::Cos(A1), FMath::Sin(A1)), Bp + 11.f * FVector2D(FMath::Cos(A2), FMath::Sin(A2)), Hex(TEXT("a8d84a")), 3.f);
			}
		}
	}
	TArray<FString> L = B->Lines();
	const bool bNone = L.Num() == 0;
	if (bNone)
	{
		L.Add(TEXT("Aucune blessure"));
	}
	for (int32 i = 0; i < L.Num(); ++i)
	{
		Txt(C, L[i], X - 20.f, Y + 310.f + i * 24.f, 15.f, bNone ? Hex(TEXT("9c968a")) : Hex(TEXT("e0d6c4")));
	}
}

void UZSacWidget::DrawTabs(const FCtx& C) const
{
	static const TMap<FName, FName> Ic = {{"inv", "sac"}, {"carte", "repere"}, {"quetes", "alerte"}, {"groupe","repere"}, {"params", "rouage"}};
	Box(C, R(428.f, 49.f, 1326.f, 89.f), FLinearColor(0.05f, 0.045f, 0.04f, 0.88f), FLinearColor(0.4f, 0.38f, 0.35f, 0.6f));
	for (int32 i = 0; i < 5; ++i)
	{
		const FTab& T = Tabs[i];
		const bool bOn = Tab == T.Id;
		const FBox2D Tb = R(T.X, 49.f, T.W, 89.f);
		if (bOn)
		{
			Box(C, Tb, FLinearColor(0.5f, 0.07f, 0.06f, 0.96f), FLinearColor(0.86f, 0.35f, 0.3f, 0.7f));
		}
		const FLinearColor Col = bOn ? FLinearColor::White : (In(Tb, Mouse) ? Hex(TEXT("efe6d4")) : Pale);
		Icon(C, Ic.FindRef(FName(T.Id)), R(T.X + 14.f, 75.f, 34.f, 34.f), Col);
		Txt(C, T.Nom, T.X + 48.f, 104.f, 29.f, Col, 1, T.W - 52.f);
		if (i < 4 && !bOn && Tab != Tabs[i + 1].Id)
		{
			const float Sx = T.X + T.W + (Tabs[i + 1].X - T.X - T.W) * 0.5f;
			Line(C, FVector2D(Sx, 66.f), FVector2D(Sx, 122.f), FLinearColor(0.6f, 0.57f, 0.52f, 0.55f));
		}
	}
	// la croix
	const FBox2D Cr = R(1805.f, 49.f, 92.f, 89.f);
	Box(C, Cr, FLinearColor(0.05f, 0.04f, 0.04f, 0.9f), FLinearColor(0.75f, 0.13f, 0.1f, 0.95f));
	const FVector2D Cc = Cr.GetCenter();
	const FLinearColor Xc = In(Cr, Mouse) ? Hex(TEXT("e0332a")) : Hex(TEXT("c42a22"));
	Line(C, Cc + FVector2D(-22.f, -22.f), Cc + FVector2D(22.f, 22.f), Xc, 8.f);
	Line(C, Cc + FVector2D(22.f, -22.f), Cc + FVector2D(-22.f, 22.f), Xc, 8.f);
}

void UZSacWidget::DrawInv(const FCtx& C, const TArray<FZSacSlot>& Lay) const
{
	UZInventoryComponent* S = Inv();
	Box(C, R(402.f, 177.f, 950.f, 737.f), FLinearColor(0.04f, 0.037f, 0.034f, 0.86f), FLinearColor(0.36f, 0.34f, 0.31f, 0.6f));
	Box(C, R(1383.f, 177.f, 514.f, 737.f), FLinearColor(0.04f, 0.037f, 0.034f, 0.86f), FLinearColor(0.36f, 0.34f, 0.31f, 0.6f));
	Icon(C, TEXT("sac"), R(428.f, 190.f, 60.f, 66.f), Light);
	Txt(C, TEXT("INVENTAIRE"), 512.f, 247.f, 54.f, Hex(TEXT("f3ece0")));
	Icon(C, TEXT("poids"), R(1000.f, 204.f, 40.f, 40.f), Light);
	Txt(C, FString::Printf(TEXT("%s KG · %d / 24 CASES"), *Kg(S->Weight(), 1), S->CellsUsed()), 1050.f, 240.f, 34.f, Hex(TEXT("f3ece0")));
	Line(C, FVector2D(404.f, 272.f), FVector2D(1350.f, 272.f), FLinearColor(0.6f, 0.57f, 0.52f, 0.35f));
	// les cases
	const FIntPoint Hover = CellUnder(Mouse);
	for (int32 y = 0; y < UZInventoryComponent::H; ++y)
	{
		for (int32 x = 0; x < UZInventoryComponent::W; ++x)
		{
			const FBox2D Rc = CellRect(x, y);
			const bool bHov = Hover == FIntPoint(x, y) && !Drag.IsSet();
			Box(C, Rc, CellFill, bHov ? FLinearColor(0.6f, 0.58f, 0.54f, 0.9f) : CellEdge);
			// petites marques aux coins, comme des rivets
			for (const FVector2D& K : {FVector2D(6.f, 6.f), FVector2D(Rc.GetSize().X - 6.f, 6.f), FVector2D(6.f, Rc.GetSize().Y - 6.f), Rc.GetSize() - FVector2D(6.f, 6.f)})
			{
				Box(C, FBox2D(Rc.Min + K - FVector2D(1.6f, 1.6f), Rc.Min + K + FVector2D(1.6f, 1.6f)), FLinearColor(0.55f, 0.53f, 0.5f, 0.6f), FLinearColor::Transparent, 0.f, 1.6f);
			}
		}
	}
	// les objets
	for (const FZSacSlot& It : Lay)
	{
		const FBox2D Rc = CellRect(It.X, It.Y, It.W, It.H).ExpandBy(-5.f);
		const bool bSel = Sel.K == ESel::Item && Sel.Key == It.Key;
		const bool bDragging = Drag.IsSet() && Drag->bOn && Drag->Key == It.Key;
		const FZItemInfo I = S->Info(It.Id);
		FLinearColor Fill = FMath::Lerp(FLinearColor(0.05f, 0.048f, 0.044f), I.Couleur, 0.32f);
		Fill.A = bDragging ? 0.35f : 0.95f;
		Box(C, Rc, Fill, FLinearColor(I.Couleur.R * 1.4f, I.Couleur.G * 1.4f, I.Couleur.B * 1.4f, 0.55f), 1.f, 7.f);
		const float Is = FMath::Min(Rc.GetSize().X, Rc.GetSize().Y - 26.f) * 0.78f;
		const FBox2D Ib(Rc.Min + FVector2D((Rc.GetSize().X - Is) * 0.5f, (Rc.GetSize().Y - 26.f - Is) * 0.5f + 4.f), Rc.Min + FVector2D((Rc.GetSize().X + Is) * 0.5f, (Rc.GetSize().Y - 26.f + Is) * 0.5f + 4.f));
		if (!bDragging)
		{
			Icon(C, It.Id, Ib, Hex(TEXT("ddd6c8")));
		}
		FString Nm = I.Nom.ToUpper();
		const FString Sid = It.Id.ToString();
		if (Sid.StartsWith(TEXT("mun_")))
		{
			const FName Cal(*Sid.Mid(4));
			Nm = ZCalibres::Nom(Cal).ToUpper();
			Txt(C, FString::FromInt(S->BoxCount(Cal, It.Key)), Rc.Min.X, Rc.Min.Y + 28.f, 28.f, Hex(TEXT("ffd84a")), 2, Rc.GetSize().X - 10.f);
		}
		Txt(C, Nm, Rc.Min.X + 10.f, Rc.Max.Y - 12.f, 13.f, Hex(TEXT("efe8da")));
		if (bSel)
		{
			Box(C, Rc.ExpandBy(3.f), FLinearColor::Transparent, Gold, 3.f);
		}
	}
	// curseur clavier / manette
	if (Cursor.Y < 4 && Sel.K != ESel::Item)
	{
		Box(C, CellRect(Cursor.X, Cursor.Y).ExpandBy(2.f), FLinearColor::Transparent, FLinearColor(0.9f, 0.85f, 0.7f, 0.5f));
	}
	// l'objet qu'on glisse
	if (Drag.IsSet() && Drag->bOn)
	{
		const FIntPoint Under = CellUnder(Mouse);
		if (Under.X >= 0)
		{
			const FIntPoint At = Under - Drag->Grab;
			const bool bOk = S->Fits(Drag->Key, Drag->Id, At.X, At.Y);
			Box(C, CellRect(At.X, At.Y, Drag->W, Drag->H), bOk ? FLinearColor(0.4f, 0.7f, 0.3f, 0.12f) : FLinearColor(0.8f, 0.2f, 0.15f, 0.15f),
				bOk ? Hex(TEXT("9be36a")) : Hex(TEXT("e0332a")));
		}
		const FVector2D Sz(Drag->W * Cell + (Drag->W - 1) * Gap, Drag->H * Cell + (Drag->H - 1) * Gap);
		const FVector2D P0 = Mouse - (FVector2D(Drag->Grab) + FVector2D(0.5f, 0.5f)) * (Cell + Gap);
		const FBox2D Gr = FBox2D(P0, P0 + Sz).ExpandBy(-5.f);
		Box(C, Gr, FLinearColor(0.12f, 0.11f, 0.1f, 0.8f), FLinearColor(0.85f, 0.8f, 0.7f, 0.8f), 2.f, 7.f);
		Icon(C, Drag->Id, Gr.ExpandBy(-20.f), Hex(TEXT("f0ead8")));
	}
}

void UZSacWidget::DrawRight(const FCtx& C) const
{
	UZInventoryComponent* S = Inv();
	UZWeaponComponent* W = Wpn();
	const FBox2D Bx = R(1423.f, 205.f, 434.f, 220.f);
	if (Sel.K == ESel::None)
	{
		Icon(C, TEXT("sac"), R(1490.f, 230.f, 300.f, 330.f), FLinearColor(0.42f, 0.41f, 0.39f, 0.9f));
		Txt(C, TEXT("SÉLECTIONNEZ UN OBJET"), 1383.f, 612.f, 32.f, Hex(TEXT("9c968a")), 1, 514.f);
		Txt(C, TEXT("POUR AFFICHER SES DÉTAILS"), 1383.f, 648.f, 32.f, Hex(TEXT("9c968a")), 1, 514.f);
	}
	else if (Sel.K == ESel::Item)
	{
		const FZItemInfo I = S->Info(Sel.Id);
		Box(C, Bx, CellFill, CellEdge);
		Icon(C, Sel.Id, FBox2D(Bx.GetCenter() - FVector2D(95.f, 95.f), Bx.GetCenter() + FVector2D(95.f, 95.f)), Hex(TEXT("e4ddcf")));
		Txt(C, I.Nom.ToUpper(), 1423.f, 482.f, 46.f, Hex(TEXT("f3ece0")));
		FString L;
		const FString Sid = Sel.Id.ToString();
		if (Sid.StartsWith(TEXT("mun_")))
		{
			const FName Cal(*Sid.Mid(4));
			L = FString::Printf(TEXT("MUNITIONS · %d CARTOUCHES · %s KG"), W->Loose(Cal), *Kg(S->CalKg(Cal) * W->Loose(Cal), 2));
		}
		else
		{
			L = FString::Printf(TEXT("%s · %d DANS LE SAC · %s KG L'UNE"), *I.Cat, S->Count(Sel.Id), *Kg(I.Kg, 2));
		}
		Txt(C, L, 1423.f, 514.f, 14.f, Hex(TEXT("c9a56a")));
		Wrap(C, S->Describe(Sel.Id), 1423.f, 540.f, 18.f, Hex(TEXT("ddd5c4")), 434.f);
	}
	else if (W && W->Guns.IsValidIndex(Sel.Gun))
	{
		const FZGun& G = W->Guns[Sel.Gun];
		const FZWeaponDef* D = W->Def(G.Id);
		Box(C, Bx, CellFill, CellEdge);
		Icon(C, (D && D->bPistol) ? FName("pistolet") : FName("fusil"), Bx.ExpandBy(-40.f), Hex(TEXT("e4ddcf")));
		Txt(C, D ? D->Name.ToUpper() : G.Id.ToString(), 1423.f, 482.f, 46.f, Hex(TEXT("f3ece0")));
		FString Cat = (D && D->bPistol) ? TEXT("ARME DE POING") : TEXT("ARME LONGUE");
		if (Sel.Gun == W->Cur)
		{
			Cat += TEXT(" · EN MAIN");
		}
		Txt(C, Cat + TEXT(" · ") + Kg(S->GunKg(G.Id), 1) + TEXT(" KG"), 1423.f, 514.f, 14.f, Hex(TEXT("c9a56a")));
		FString T;
		if (D && D->Feed == "mag")
		{
			TArray<FString> Ms;
			for (int32 M : G.Mags) Ms.Add(FString::FromInt(M));
			T = FString::Printf(TEXT("Calibre %s. Dans l'arme : %d. Chargeurs de rechange : %s. En vrac dans le sac : %d."), *ZCalibres::Nom(D->Cal), G.Mag,
				Ms.Num() ? *FString::Join(Ms, TEXT(", ")) : TEXT("aucun"), W->Loose(D->Cal));
		}
		else if (D && D->Feed == "tube")
		{
			T = FString::Printf(TEXT("%s. Dans l'arme : %d. Dans le sac : %d (chargées une à une)."), *ZCalibres::Nom(D->Cal), G.Mag, W->Loose(D->Cal));
		}
		else
		{
			T = TEXT("Arme de corps à corps.");
		}
		const float Hy = Wrap(C, T, 1423.f, 540.f, 18.f, Hex(TEXT("ddd5c4")), 434.f);
		const float K = 1.f - G.Wear;
		const float Y = 560.f + Hy;
		Txt(C, G.bJam ? TEXT("ÉTAT · ENRAYÉE") : TEXT("ÉTAT"), 1423.f, Y + 14.f, 14.f, G.bJam ? Hex(TEXT("ff7a50")) : Hex(TEXT("c9a56a")));
		const FBox2D Br = R(1530.f, Y, 327.f, 18.f);
		Rect(C, Br, FLinearColor(0.f, 0.f, 0.f, 0.6f));
		Rect(C, R(1532.f, Y + 2.f, 323.f * K, 14.f), WearCol(K));
	}
	// l'équipement : 3 armes, la ceinture
	Line(C, FVector2D(1395.f, 700.f), FVector2D(1885.f, 700.f), FLinearColor(0.6f, 0.57f, 0.52f, 0.35f));
	Txt(C, TEXT("ÉQUIPEMENT"), 1405.f, 732.f, 26.f, Sand);
	for (int32 s = 0; s < 3; ++s)
	{
		const FBox2D Rs = SlotRect(s);
		const int32 I = SlotGun(s);
		const bool bOn = Sel.K == ESel::Gun && I >= 0 && Sel.Gun == I;
		const bool bCur = Cursor == FIntPoint(s, 4);
		Box(C, Rs, CellFill, bOn ? Gold : ((bCur || In(Rs, Mouse)) ? FLinearColor(0.9f, 0.85f, 0.7f, 0.6f) : CellEdge), bOn ? 3.f : 2.f);
		if (I < 0)
		{
			Txt(C, s == 2 ? TEXT("ARME DE POING") : TEXT("ARME LONGUE"), Rs.Min.X, Rs.Min.Y + 60.f, 12.f, Dim, 1, Rs.GetSize().X);
			continue;
		}
		const FZGun& G = W->Guns[I];
		const FZWeaponDef* D = W->Def(G.Id);
		Icon(C, s == 2 ? FName("pistolet") : FName("fusil"), R(Rs.Min.X + 18.f, Rs.Min.Y + 10.f, Rs.GetSize().X - 36.f, 56.f), Hex(TEXT("ddd6c8")));
		Txt(C, D ? D->Name.ToUpper() : G.Id.ToString(), Rs.Min.X, Rs.Min.Y + 84.f, 12.f, Hex(TEXT("efe8da")), 1, Rs.GetSize().X);
		const float K = 1.f - G.Wear;
		Rect(C, R(Rs.Min.X + 14.f, Rs.Min.Y + 92.f, (Rs.GetSize().X - 28.f) * K, 4.f), WearCol(K));
		if (I == W->Cur)
		{
			Txt(C, TEXT("EN MAIN"), Rs.Min.X, Rs.Min.Y + 18.f, 10.f, Hex(TEXT("ffd84a")), 2, Rs.GetSize().X - 8.f);
		}
	}
	TArray<FString> Bl;
	for (const FName& B : S->Belt) Bl.Add(B.ToString().ToLower());
	Txt(C, TEXT("CEINTURE : ") + (Bl.Num() ? FString::Join(Bl, TEXT(", ")) : FString(TEXT("rien"))), 1405.f, 880.f, 14.f, Hex(TEXT("bdb5a5")), 0, -1.f, false);
	if (MsgT > 0.f)
	{
		Txt(C, Msg, 402.f, 934.f, 16.f, FLinearColor(1.f, 0.85f, 0.42f, FMath::Min(1.f, MsgT)), 1, 950.f);
	}
}

void UZSacWidget::DrawKeys(const FCtx& C) const
{
	Box(C, R(505.f, 945.f, 960.f, 77.f), FLinearColor(0.04f, 0.037f, 0.034f, 0.86f), FLinearColor(0.36f, 0.34f, 0.31f, 0.6f));
	struct FK { const TCHAR* Cap; const TCHAR* Nom; bool bOn; };
	const FK Ks[] = {{TEXT("E"), TEXT("UTILISER"), CanUse()}, {TEXT("R"), TEXT("JETER"), CanDrop()}, {TEXT("F"), TEXT("ÉQUIPER"), CanEquip()}};
	float X = 528.f;
	for (const FK& K : Ks)
	{
		const FLinearColor Col = K.bOn ? Light : FLinearColor(0.5f, 0.48f, 0.45f, 0.8f);
		const FBox2D Cap = R(X, 962.f, 42.f, 44.f);
		Box(C, Cap, FLinearColor(0.1f, 0.1f, 0.09f, 0.9f), Col, 2.f, 6.f);
		Txt(C, K.Cap, Cap.Min.X, Cap.Min.Y + 33.f, 30.f, Col, 1, Cap.GetSize().X);
		Txt(C, K.Nom, X + 58.f, 998.f, 32.f, Col);
		X += 235.f;
	}
	Icon(C, TEXT("souris"), R(X + 4.f, 958.f, 34.f, 52.f), Light);
	Txt(C, TEXT("DÉPLACER"), X + 58.f, 998.f, 32.f, Light);
}

int32 UZSacWidget::NativePaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect,
	FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const
{
	LayerId = Super::NativePaint(Args, AllottedGeometry, MyCullingRect, OutDrawElements, LayerId, InWidgetStyle, bParentEnabled);
	if (!Player || !Inv() || !Wpn() || !Player->Wounds)
	{
		return LayerId;
	}
	const FVector2D Size = AllottedGeometry.GetLocalSize();
	const float S = FMath::Min(Size.X / ReferenceSac.X, Size.Y / ReferenceSac.Y);
	// voile sombre par-dessus le flou
	{
		const FSlateRoundedBoxBrush Veil(FLinearColor(0.f, 0.f, 0.f, 0.45f), 0.f);
		FSlateDrawElement::MakeBox(OutDrawElements, LayerId + 1, AllottedGeometry.ToPaintGeometry(), &Veil);
	}
	const FCtx C2{AllottedGeometry, OutDrawElements, LayerId + 2, (Size - ReferenceSac * S) * 0.5f, S};
	DrawBars(C2);
	DrawBody(C2);
	DrawTabs(C2);
	if (Tab == "inv")
	{
		const TArray<FZSacSlot> Lay = Inv()->Layout();
		DrawInv(C2, Lay);
		DrawRight(C2);
		DrawKeys(C2);
	}
	else
	{
		Box(C2, R(402.f, 177.f, 1495.f, 737.f), FLinearColor(0.04f, 0.037f, 0.034f, 0.86f), FLinearColor(0.36f, 0.34f, 0.31f, 0.6f));
		if (Tab=="groupe") DrawGroupe(C2);
		else if (Tab == "carte")
		{
			DrawMap(C2);
		}
		else
		{
			DrawQuests(C2);
		}
	}
	return LayerId + 4;
}

// ------------------------------------------------------------------------------------------------ carte et quêtes (U10b)

void UZSacWidget::DrawMap(const FCtx& C) const
{
	UTexture2D* T = ZCarte::Texture(this);
	const FBox2D Wd = ZCarte::World();
	// la carte : 710 px de haut, la largeur suit (nord en haut)
	const float Mh = 710.f, Mw = Mh * float(Wd.GetSize().X / Wd.GetSize().Y);
	const FBox2D M = R(430.f, 192.f, Mw, Mh);
	Rect(C, FBox2D(M.Min - FVector2D(4.f, 4.f), M.Max + FVector2D(4.f, 4.f)), FLinearColor(0.f, 0.f, 0.f, 0.6f));
	if (T)
	{
		if (!MapBrush.IsValid() || MapBrush->GetResourceObject() != T)
		{
			MapBrush = MakeShared<FSlateBrush>();
			MapBrush->SetResourceObject(T);
			MapBrush->ImageSize = FVector2D(T->GetSizeX(), T->GetSizeY());
		}
		FSlateDrawElement::MakeBox(C.L, C.Layer, C.G.ToPaintGeometry(M.GetSize() * C.S, FSlateLayoutTransform(C.P(M.Min.X, M.Min.Y))), MapBrush.Get());
	}
	auto ToPx = [&](const FVector2D& Map) { const FVector2D Uv = ZCarte::ToUV(Map); return M.Min + Uv * M.GetSize(); };
	auto Inside = [&](const FVector2D& Map) { return Wd.IsInside(Map); };
	const float Now = GetWorld() ? GetWorld()->GetRealTimeSeconds() : 0.f;
	// les lieux
	for (const ZCarte::FLieu& L : ZCarte::Lieux())
	{
		const FVector2D P = ToPx(L.At);
		Txt(C, L.Name, P.X - 120.f, P.Y + 6.f, 15.f, Hex(TEXT("d8ccb0"), 0.85f), 1, 240.f);
	}
	// les bornes d'interphone et les refuges
	const UZMondeSubsystem* Mo = UZMondeSubsystem::Get(this);
	const UZSaveSubsystem* Save = UZSaveSubsystem::Get(this);
	TArray<const AZRefuge*> Refuges;
	if (Mo)
	{
		for (const TWeakObjectPtr<AActor>& Wa : Mo->Interactables())
		{
			const AActor* A = Wa.Get();
			if (!A) continue;
			const FVector Mp = ZCoord::ToMap(A->GetActorLocation());
			if (Mp.Y < -20.0 || !Inside(FVector2D(Mp.X, Mp.Z))) continue;     // le souterrain n'est pas sur ce plan
			const FVector2D P = ToPx(FVector2D(Mp.X, Mp.Z));
			if (Cast<AZInterphone>(A))
			{
				Rect(C, R(P.X - 3.f, P.Y - 3.f, 6.f, 6.f), Hex(TEXT("5fe07a"), 0.8f));
			}
			else if (const AZRefuge* Rf = Cast<AZRefuge>(A))
			{
				Refuges.Add(Rf);
				const bool bLast = Save && Save->LastRefuge() == Rf->Id;
				Box(C, R(P.X - 8.f, P.Y - 8.f, 16.f, 16.f), bLast ? Hex(TEXT("8cff5c")) : Hex(TEXT("2f6e3a")), Hex(TEXT("b8d8a8")), 2.f, 3.f);
			}
		}
	}
	// l'objectif : un losange doré qui bat (au bord de la carte s'il est dehors)
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	const TOptional<FVector2D> Tg = Pr ? Pr->Target() : TOptional<FVector2D>();
	if (Tg.IsSet())
	{
		FVector2D Q = ToPx(*Tg);
		Q.X = FMath::Clamp(Q.X, M.Min.X + 10.f, M.Max.X - 10.f);
		Q.Y = FMath::Clamp(Q.Y, M.Min.Y + 10.f, M.Max.Y - 10.f);
		const float Rr = 9.f + 2.5f * FMath::Sin(Now * 5.f);
		for (float k = -Rr; k <= Rr; k += 1.f)
		{
			const float Hw = Rr - FMath::Abs(k);
			Line(C, FVector2D(Q.X - Hw, Q.Y + k), FVector2D(Q.X + Hw, Q.Y + k), Gold, 1.2f);
		}
	}
	// le joueur : une flèche blanche vers où il regarde
	if (Player)
	{
		const FVector Mp = ZCoord::ToMap(Player->GetActorLocation());
		const FVector2D P = ToPx(FVector2D(Mp.X, Mp.Z));
		const FVector Fw3 = Player->GetControlRotation().Vector().GetSafeNormal2D();
		const FVector2D Fw(Fw3.X, Fw3.Y), Sd(-Fw3.Y, Fw3.X);
		const FVector2D T0 = P + Fw * 13.f, T1 = P - Fw * 8.f + Sd * 8.f, T2 = P - Fw * 8.f - Sd * 8.f;
		Line(C, T0, T1, Light, 3.f);
		Line(C, T1, T2, Light, 3.f);
		Line(C, T2, T0, Light, 3.f);
		if (Mp.Y < -20.0)
		{
			Txt(C, TEXT("SOUS TERRE"), P.X - 80.f, P.Y - 16.f, 14.f, Gold, 1, 160.f);
		}
	}
	Txt(C, TEXT("N"), M.Max.X - 28.f, M.Min.Y + 30.f, 22.f, Sand);

	// à droite : où l'on est, l'objectif, la légende, les refuges
	const float X = M.Max.X + 50.f, W = 1880.f - X;
	float Y = 240.f;
	Txt(C, TEXT("PLAN DE LA VILLE ET DU COMPLEXE"), X, Y, 26.f, Gold);
	Y += 46.f;
	if (Pr)
	{
		Txt(C, Pr->QuestTitle(), X, Y, 18.f, Sand);
		Y += 8.f;
		Y += Wrap(C, Pr->Objective(), X, Y, 19.f, Light, W) + 26.f;
	}
	auto Legend = [&](const FLinearColor& Col, const FLinearColor& Edge, const FString& Label, float Sz)
	{
		Box(C, R(X + 10.f - Sz * 0.5f, Y - 8.f - Sz * 0.5f, Sz, Sz), Col, Edge, Edge.A > 0.f ? 2.f : 0.f, 3.f);
		Txt(C, Label, X + 34.f, Y, 17.f, Pale, 0, -1.f, false);
		Y += 32.f;
	};
	Legend(Light, FLinearColor::Transparent, TEXT("Toi (la pointe : vers où tu regardes)"), 12.f);
	Legend(Gold, FLinearColor::Transparent, TEXT("L'objectif en cours"), 14.f);
	Legend(Hex(TEXT("2f6e3a")), Hex(TEXT("b8d8a8")), TEXT("Refuge : on y dort pour sauvegarder"), 16.f);
	Legend(Hex(TEXT("8cff5c")), Hex(TEXT("b8d8a8")), TEXT("Le dernier refuge où tu as dormi"), 16.f);
	Legend(Hex(TEXT("5fe07a"), 0.8f), FLinearColor::Transparent, TEXT("Borne d'interphone"), 6.f);
	Legend(Hex(TEXT("685f54")), FLinearColor::Transparent, TEXT("Bâtiments"), 14.f);
	Legend(Hex(TEXT("564f44")), FLinearColor::Transparent, TEXT("Salles du complexe"), 14.f);
	Y += 14.f;
	if (Refuges.Num() > 0)
	{
		Txt(C, TEXT("REFUGES"), X, Y, 20.f, Sand);
		Y += 30.f;
		for (const AZRefuge* Rf : Refuges)
		{
			const bool bLast = Save && Save->LastRefuge() == Rf->Id;
			Txt(C, Rf->Name + (bLast ? TEXT("  · dernier") : TEXT("")), X, Y, 16.f, bLast ? Hex(TEXT("8cff5c")) : Pale, 0, -1.f, false);
			Y += 26.f;
		}
	}
}

TArray<FName> UZSacWidget::IndicesLus() const
{
	TArray<FName> Resultat;
	if (const UZMondeSubsystem* Monde=UZMondeSubsystem::Get(this))
	{
		for (int32 I=1; I<=8; ++I)
		{
			const FName Id(*FString::Printf(TEXT("e%02d"),I));
			if (Monde->FoundDocs.Contains(Id) && Monde->Doc(Id)) Resultat.Add(Id);
		}
	}
	return Resultat;
}

void UZSacWidget::TournerPage(int32 Sens)
{
	const int32 N=IndicesLus().Num()+1;
	PageIndices=(PageIndices+N+Sens)%N;
	Snd(TEXT("ui_move"),-12.f);
}

void UZSacWidget::DrawQuests(const FCtx& C) const
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || Pr->StepCount() == 0)
	{
		Txt(C, TEXT("PAS D'OBJECTIF"), 402.f, 560.f, 40.f, Hex(TEXT("9c968a")), 1, 1495.f);
		return;
	}
	// les quêtes faites (repliées), celle en cours (ses étapes), les suivantes (le titre seulement)
	const int32 Cur = Pr->Cur();
	const int32 Act = Pr->Step(Cur).Act;
	const FLinearColor Done = Hex(TEXT("8fd16f")), Now = Hex(TEXT("ffd84a")), Later = Hex(TEXT("a29c8c"));
	float X = 450.f, Y = 230.f;
	Txt(C, TEXT("QUÊTES"), X, Y, 30.f, Gold);
	Y += 50.f;
	for (int32 a = 1; a <= UZProgressionSubsystem::LastAct; ++a)
	{
		const FString Title = UZProgressionSubsystem::QuestName(a);
		if (a < Act)
		{
			Txt(C, Title + TEXT("  · faite"), X, Y, 19.f, Done);
			Y += 34.f;
		}
		else if (a == Act)
		{
			Txt(C, Title, X, Y, 22.f, Now);
			Y += 12.f;
			for (int32 i = 0; i < Pr->StepCount(); ++i)
			{
				const FZStep& St = Pr->Step(i);
				if (St.Act != a) continue;
				const int32 K = Pr->StepState(i);
				const FLinearColor Col = K == 2 ? Done : (K == 1 ? Now : Later);
				const FVector2D Dot(X + 22.f, Y + 14.f);
				const float Rr = K == 0 ? 3.f : 7.f;
				Box(C, FBox2D(Dot - FVector2D(Rr, Rr), Dot + FVector2D(Rr, Rr)), K == 1 ? FLinearColor::Transparent : Col, Col, K == 1 ? 2.f : 0.f, Rr);
				const FString T = K == 1 && St.Obj ? St.Obj() : St.T;
				Y += Wrap(C, T, X + 44.f, Y, K == 1 ? 19.f : 17.f, Col, 820.f) + 8.f;
			}
			Y += 18.f;
		}
		else
		{
			Txt(C, Title, X, Y, 19.f, Hex(TEXT("6f6a60")));
			Y += 34.f;
		}
	}
	// à droite : où écouter les messages, la partie
	const float Rx = 1380.f;
	float Ry = 280.f;
	const TArray<FName> Indices=IndicesLus();
	Txt(C,FString::Printf(TEXT("<    INDICES  %d / 8    >"),Indices.Num()),Rx,235,23,Gold,1,470);
	if (Indices.IsValidIndex(PageIndices-1))
	{
		const UZMondeSubsystem* Monde=UZMondeSubsystem::Get(this);
		if (const FZDocText* D=Monde ? Monde->Doc(Indices[PageIndices-1]) : nullptr)
		{
			Ry+=Wrap(C,D->Titre,Rx,Ry,24,Gold,470)+15.f;
			Ry+=Wrap(C,D->Entete,Rx,Ry,16,Sand,470)+24.f;
			Wrap(C,D->Texte.Replace(TEXT("**"),TEXT("")).Replace(TEXT("\n"),TEXT(" ")),Rx,Ry,19,Light,470);
			Txt(C,FString::Printf(TEXT("Gauche / droite · page %d sur %d"),PageIndices,Indices.Num()),Rx,874,17,Pale);
			return;
		}
	}
	Ry+=Wrap(C,TEXT("Gauche / droite pour relire les indices découverts pendant la fouille."),Rx,Ry,18,Gold,470)+20.f;
	Ry += Wrap(C, TEXT("Le message de chaque étape s'écoute aux bornes d'interphone : une dans chaque lieu, leur voyant clignote en orange tant que le nouveau message n'a pas été écouté."), Rx, Ry, 17.f, Pale, 470.f) + 24.f;
	Ry += Wrap(C, TEXT("On sauvegarde en dormant à un refuge (lits de camp de la salle forte et de la maison Valcourt, lit de la salle de soins de l'hôpital, radio du camp médical), jamais avec des zombies tout près."), Rx, Ry, 17.f, Pale, 470.f) + 24.f;
	if (const UZSaveSubsystem* Save = UZSaveSubsystem::Get(this))
	{
		Wrap(C, FString::Printf(TEXT("Temps de jeu : %s"), *UZPartieSubsystem::FmtTime(Save->PlayTime(GetWorld()))), Rx, Ry, 17.f, Sand, 470.f);
	}
}

bool UZSacWidget::PresDuCoffre() const
{
	const UZMondeSubsystem* Monde=UZMondeSubsystem::Get(this);
	if (!Monde || !Player || !Player->IsAlive()) return false;
	for (const auto& Ref : Monde->Interactables())
	{
		const AZRefuge* Lit=Cast<AZRefuge>(Ref.Get());
		if (Lit && Lit->CoffreAccessible(Player.Get())) return true;
	}
	return false;
}

TArray<FName> UZSacWidget::ListeGroupe(int32 Colonne) const
{
	TArray<FName> Liste;
	const UZMondeSubsystem* Monde=UZMondeSubsystem::Get(this);
	if (!Monde || !Inv()) return Liste;
	if (Colonne==0)
	{
		for (FName Id : Monde->Secourus) Liste.Add(Id);
	}
	else
	{
		const TMap<FName,int32>& Stock=Colonne==1 ? Inv()->Items : Monde->CoffrePersonnel;
		for (const auto& E : Stock) if (E.Value>0) Liste.Add(E.Key);
	}
	Liste.Sort(FNameLexicalLess());
	return Liste;
}

void UZSacWidget::ChoisirGroupe()
{
	UZMondeSubsystem* Monde=UZMondeSubsystem::Get(this);
	const TArray<FName> Liste=ListeGroupe(ColGroupe);
	if (!Monde || !Inv() || !Liste.IsValidIndex(LigneGroupe)) return;
	const FName Id=Liste[LigneGroupe];
	if (!ColGroupe)
	{
		for (const auto& Ref : Monde->Interactables())
		{
			const AZSecours* Allie=Cast<AZSecours>(Ref.Get());
			if (!Allie || Allie->Identite()!=Id) continue;
			int32& Ordre=Monde->OrdresAllies.FindOrAdd(Id);
			Ordre=ZRelais::Suivant(Ordre);
			if (ZRelais::Mobile(Ordre)) Monde->PostesAllies.Remove(Id);
			else Monde->PostesAllies.Add(Id,Allie->GetActorLocation());
			Say(FString(TEXT("Ordre transmis · "))+OrdreLibelle(Ordre));
			Snd(TEXT("ui_ok"),-10.f);
			return;
		}
		Say(TEXT("Compagnon indisponible"));
		return;
	}
	if (!PresDuCoffre()) { Say(TEXT("Approchez d’un refuge sécurisé.")); return; }
	int32 Total=0;
	for (const auto& E : Monde->CoffrePersonnel) Total+=E.Value;
	const bool Retrait=ColGroupe==2;
	const int32 N=Retrait ? Monde->CoffrePersonnel.FindRef(Id) : Inv()->Count(Id);
	if (!ZRelais::Accepte(Total,N,Retrait,!Retrait || Inv()->Room(Id)))
	{
		Say(Retrait ? TEXT("Plus de place dans le sac") : TEXT("Coffre plein"));
		return;
	}
	if (Retrait)
	{
		if (!Inv()->Add(Id,1)) return;
		if (N==1) Monde->CoffrePersonnel.Remove(Id);
		else Monde->CoffrePersonnel.Add(Id,N-1);
	}
	else
	{
		if (!Inv()->Remove(Id,1)) return;
		++Monde->CoffrePersonnel.FindOrAdd(Id);
	}
	Say(Inv()->Info(Id).Nom+(Retrait ? TEXT(" · dans le sac") : TEXT(" · dans le coffre")));
	Snd(TEXT("pickup"),-9.f);
	CheckSel();
	LigneGroupe=FMath::Max(0,FMath::Min(LigneGroupe,ListeGroupe(ColGroupe).Num()-1));
}

void UZSacWidget::DrawGroupe(const FCtx& C) const
{
	const UZMondeSubsystem* Monde=UZMondeSubsystem::Get(this);
	if (!Monde || !Inv()) return;
	const bool Acces=PresDuCoffre();
	int32 Total=0;
	for (const auto& E : Monde->CoffrePersonnel) Total+=E.Value;
	Txt(C,Acces ? TEXT("REFUGE SÉCURISÉ") : TEXT("COFFRE À DISTANCE · CONSULTATION"),435,226,24,Acces ? Gold : Pale);
	Txt(C,TEXT("Sauvegardez au refuge pour conserver vos changements."),1080,225,18,Pale);
	const FString Titres[]={TEXT("COMPAGNONS"),TEXT("SAC · DÉPOSER"),FString::Printf(TEXT("COFFRE · RETIRER   %d/%d"),Total,ZRelais::Capacite)};
	for (int32 Col=0; Col<3; ++Col)
	{
		const float X=430.f+475.f*Col;
		const TArray<FName> Liste=ListeGroupe(Col);
		const int32 Offset=ColGroupe==Col ? ZRelais::Debut(LigneGroupe) : 0;
		Txt(C,Titres[Col],X+8,288,23,ColGroupe==Col ? Gold : Light);
		if (!Liste.Num()) Txt(C,Col ? TEXT("Vide") : TEXT("Aucun survivant secouru"),X+8,350,18,Pale);
		for (int32 I=0; I<8 && Liste.IsValidIndex(I+Offset); ++I)
		{
			const FName Id=Liste[I+Offset];
			const float Y=312.f+60.f*I;
			const FBox2D Cadre=R(X,Y,465,54);
			const bool Actif=ColGroupe==Col && LigneGroupe==Offset+I;
			Box(C,Cadre,Actif ? Hex(TEXT("592a22")) : Hex(TEXT("222322")),Actif || In(Cadre,Mouse) ? Gold : Hex(TEXT("4d4946")),1.f,4.f);
			const FString Nom=Col ? Inv()->Info(Id).Nom :
				(Id=="soins_hopital" ? FString(TEXT("Secouriste")) : FString(TEXT("Éclaireur")));
			const FString Valeur=Col ? FString::FromInt(Col==1 ? Inv()->Count(Id) : Monde->CoffrePersonnel.FindRef(Id)) :
				FString(OrdreLibelle(Monde->OrdresAllies.FindRef(Id)));
			Txt(C,Nom.Len()>28 ? Nom.Left(27)+TEXT("…") : Nom,X+14,Y+34,18,Light);
			Txt(C,Valeur,X+318,Y+34,17,Gold,2,132);
		}
		if (Liste.Num()>8) Txt(C,FString::Printf(TEXT("Page %d / %d · suivante"),1+Offset/8,(Liste.Num()+7)/8),X+15,844,18,Gold);
	}
	Txt(C,TEXT("Flèches · naviguer      E / A ou clic · changer l’ordre ou transférer un objet"),435,892,19,Sand);
	if (MsgT>0.f) Txt(C,Msg,435,971,22,Gold);
	else Txt(C,TEXT("Suivre   /   Attendre   /   Discrétion   /   Défendre     ·     Les outils, armes et munitions restent sur vous."),435,971,18,Pale);
}
