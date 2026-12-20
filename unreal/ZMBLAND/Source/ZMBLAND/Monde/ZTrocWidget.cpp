#include "Monde/ZTrocWidget.h"
#include "Monde/ZMondeSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Sac/ZInventoryComponent.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZDataSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Fonts/FontMeasure.h"
#include "Framework/Application/SlateApplication.h"
#include "Rendering/DrawElements.h"
#include "Styling/CoreStyle.h"
#include "Styling/SlateBrush.h"
#include "Engine/Texture2D.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"

namespace
{
	const FVector2D Ref(1920.f, 1080.f);
	// les offres, à droite : une ligne de 76 px à partir de RowY
	constexpr float RowX = 760.f, RowW = 980.f, RowY = 300.f, RowH = 76.f;

	FSlateFontInfo Font(float Size, float S, bool bBold)
	{
		return FCoreStyle::GetDefaultFontStyle(bBold ? "Bold" : "Regular", FMath::Max(1, FMath::RoundToInt(Size * 0.75f * S)));
	}

	TSharedPtr<FJsonObject> TrocJson(const UObject* Ctx)
	{
		UZDataSubsystem* D = UZDataSubsystem::Get(Ctx);
		return D ? D->File(TEXT("troc")) : nullptr;
	}
}

FString UZTrocWidget::BienName(const UObject* Ctx, FName Id, int32 N)
{
	const TSharedPtr<FJsonObject> J = TrocJson(Ctx);
	const TSharedPtr<FJsonObject>* B = nullptr;
	const TArray<TSharedPtr<FJsonValue>>* L = nullptr;
	if (J.IsValid() && J->TryGetObjectField(TEXT("BIENS"), B) && (*B)->TryGetArrayField(Id.ToString(), L) && L->Num() >= 2)
	{
		return (*L)[N <= 1 ? 0 : 1]->AsString();
	}
	return Id.ToString();
}

FString UZTrocWidget::RecoitName(FName Id)
{
	static const TMap<FName, FString> T = {
		{"munitions", TEXT("une boîte de munitions")}, {"piles", TEXT("des piles neuves")},
		{"trousse", TEXT("une trousse de soin")}, {"bouteille", TEXT("une bouteille vide (à lancer)")},
		{"brique", TEXT("une brique (à lancer)")}, {"entretien", TEXT("un kit d'entretien (armes)")},
		{"bandage", TEXT("un bandage")}, {"attelle", TEXT("une attelle")}, {"dose", TEXT("une dose d'inhibiteur")}};
	const FString* S = T.Find(Id);
	return S ? *S : Id.ToString();
}

void UZTrocWidget::NativeOnInitialized()
{
	Super::NativeOnInitialized();
	SetIsFocusable(true);
}

void UZTrocWidget::Prepare(AZPlayerCharacter* P, FName Marchand)
{
	Player = P;
	Offres.Reset();
	Biens.Reset();
	const TSharedPtr<FJsonObject> J = TrocJson(P);
	const TSharedPtr<FJsonObject>* B = nullptr;
	if (J.IsValid() && J->TryGetObjectField(TEXT("BIENS"), B))
	{
		for (const auto& KV : (*B)->Values)
		{
			Biens.Add(FName(KV.Key));
		}
	}
	const TSharedPtr<FJsonObject>* Ms = nullptr;
	const TSharedPtr<FJsonObject>* M = nullptr;
	if (J.IsValid() && J->TryGetObjectField(TEXT("MARCHANDS"), Ms) && (*Ms)->TryGetObjectField(Marchand.ToString(), M))
	{
		(*M)->TryGetStringField(TEXT("nom"), Nom);
		(*M)->TryGetStringField(TEXT("dit"), Dit);
		const TArray<TSharedPtr<FJsonValue>>* Arr = nullptr;
		if ((*M)->TryGetArrayField(TEXT("offres"), Arr))
		{
			for (const TSharedPtr<FJsonValue>& V : *Arr)
			{
				const TSharedPtr<FJsonObject> O = V->AsObject();
				const TSharedPtr<FJsonObject>* Dn = nullptr;
				if (!O.IsValid() || !O->TryGetObjectField(TEXT("donne"), Dn))
				{
					continue;
				}
				FZTrocOffre Of;
				for (const auto& KV : (*Dn)->Values)
				{
					Of.Donne.Add(TPair<FName, int32>(FName(KV.Key), int32(KV.Value->AsNumber())));
				}
				Of.Recoit = FName(O->GetStringField(TEXT("recoit")));
				Offres.Add(Of);
			}
		}
	}
}

void UZTrocWidget::TradeRemote(AZPlayerCharacter* Customer, FName Merchant, int32 Index)
{
    if (!Customer || !Customer->HasAuthority()) return;
    UZTrocWidget* Model=NewObject<UZTrocWidget>(Customer);
    Model->Prepare(Customer,Merchant);
    Model->Trade(Index);
    if (!Model->Info.IsEmpty()) Customer->Say(Model->Info,Model->InfoCol);
}

void UZTrocWidget::Open(AZPlayerCharacter* P, FName Marchand)
{
    Prepare(P,Marchand);
    Sel = 0;
	OpenT = 0.f;
	Info.Reset();
	APlayerController* PC = GetOwningPlayer();
	if (!PC)
	{
		return;
	}
	AddToViewport(20);
	FInputModeUIOnly Mode;
	Mode.SetWidgetToFocus(TakeWidget());
	PC->SetInputMode(Mode);
	PC->SetShowMouseCursor(true);
	if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()==NM_Standalone) UGameplayStatics::SetGamePaused(this, true);
}

void UZTrocWidget::Close()
{
	RemoveFromParent();
	if (APlayerController* PC = GetOwningPlayer())
	{
		PC->SetInputMode(FInputModeGameOnly());
		PC->SetShowMouseCursor(false);
	}
	if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()==NM_Standalone) UGameplayStatics::SetGamePaused(this, false);
}

void UZTrocWidget::NativeTick(const FGeometry& G, float Dt)
{
	Super::NativeTick(G, Dt);
	OpenT += Dt;
	InfoT = FMath::Max(0.f, InfoT - Dt);
}

bool UZTrocWidget::Can(const FZTrocOffre& O) const
{
	if (!Player || !Player->Sac)
	{
		return false;
	}
	for (const TPair<FName, int32>& D : O.Donne)
	{
		if (Player->Sac->Count(D.Key) < D.Value)
		{
			return false;
		}
	}
	return true;
}

void UZTrocWidget::Trade(int32 I)
{
    if (Player && !Player->HasAuthority()) { Player->ServerTrade(I); return; }
	if (!Offres.IsValidIndex(I) || !Player)
	{
		return;
	}
	const FZTrocOffre& O = Offres[I];
	UZAudioSubsystem* Au = UZAudioSubsystem::Get(Player);
	if (!Can(O))
	{
		TArray<FString> Manque;
		for (const TPair<FName, int32>& D : O.Donne)
		{
			const int32 N = D.Value - Player->Sac->Count(D.Key);
			if (N > 0)
			{
				Manque.Add(FString::Printf(TEXT("%d %s"), N, *BienName(Player, D.Key, N)));
			}
		}
		Info = TEXT("Il manque ") + FString::Join(Manque, TEXT(" et "));
		InfoCol = FLinearColor(0.9f, 0.55f, 0.45f);
		InfoT = 3.f;
		if (Au) Au->Play(TEXT("deny"), -6.f);
		return;
	}
	// d'abord ce qu'il donne : s'il n'y a pas la place, personne ne donne rien
	FString Msg;
	if (!Player->GiveLoot(O.Recoit, Msg))
	{
		Info = Msg;
		InfoCol = FLinearColor(0.9f, 0.55f, 0.45f);
		InfoT = 3.f;
		if (Au) Au->Play(TEXT("deny"), -6.f);
		return;
	}
	for (const TPair<FName, int32>& D : O.Donne)
	{
		Player->Sac->Remove(D.Key, D.Value);
	}
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(Player))
	{
		++M->Trocs;
	}
	Info = Msg;                          // GiveLoot a déjà joué le bruit de ce qu'on reçoit
	InfoCol = FLinearColor(FColor(126, 224, 138));
	InfoT = 3.f;
}

int32 UZTrocWidget::RowAt(const FGeometry& G, const FVector2D& Screen) const
{
	const FVector2D Size = G.GetLocalSize();
	const float S = FMath::Min(Size.X / Ref.X, Size.Y / Ref.Y);
	const FVector2D O = (Size - Ref * S) * 0.5f;
	const FVector2D P = (G.AbsoluteToLocal(Screen) - O) / S;
	if (P.X < RowX || P.X > RowX + RowW || P.Y < RowY)
	{
		return INDEX_NONE;
	}
	const int32 I = FMath::FloorToInt((P.Y - RowY) / RowH);
	return Offres.IsValidIndex(I) ? I : INDEX_NONE;
}

FReply UZTrocWidget::NativeOnKeyDown(const FGeometry& G, const FKeyEvent& E)
{
	const FKey K = E.GetKey();
	if (OpenT < 0.2f)
	{
		return FReply::Handled();
	}
	if (K == EKeys::Escape || K == EKeys::Tab || K == EKeys::Gamepad_FaceButton_Right || K == EKeys::Gamepad_Special_Right)
	{
		Close();
	}
	else if (K == EKeys::Up || K == EKeys::W || K == EKeys::Z || K == EKeys::Gamepad_DPad_Up || K == EKeys::Gamepad_LeftStick_Up)
	{
		Sel = (Sel + Offres.Num() - 1) % FMath::Max(1, Offres.Num());
	}
	else if (K == EKeys::Down || K == EKeys::S || K == EKeys::Gamepad_DPad_Down || K == EKeys::Gamepad_LeftStick_Down)
	{
		Sel = (Sel + 1) % FMath::Max(1, Offres.Num());
	}
	else if (K == EKeys::E || K == EKeys::Enter || K == EKeys::SpaceBar || K == EKeys::Gamepad_FaceButton_Bottom)
	{
		Trade(Sel);
	}
	return FReply::Handled();
}

FReply UZTrocWidget::NativeOnMouseMove(const FGeometry& G, const FPointerEvent& E)
{
	const int32 I = RowAt(G, E.GetScreenSpacePosition());
	if (I != INDEX_NONE)
	{
		Sel = I;
	}
	return FReply::Handled();
}

FReply UZTrocWidget::NativeOnMouseWheel(const FGeometry& G, const FPointerEvent& E)
{
	const int32 N = FMath::Max(1, Offres.Num());
	Sel = (Sel + (E.GetWheelDelta() < 0.f ? 1 : N - 1)) % N;
	return FReply::Handled();
}

FReply UZTrocWidget::NativeOnMouseButtonDown(const FGeometry& G, const FPointerEvent& E)
{
	if (OpenT < 0.2f)
	{
		return FReply::Handled();
	}
	if (E.GetEffectingButton() == EKeys::RightMouseButton)
	{
		Close();
		return FReply::Handled();
	}
	const int32 I = RowAt(G, E.GetScreenSpacePosition());
	if (I != INDEX_NONE)
	{
		Sel = I;
		Trade(I);
	}
	return FReply::Handled();
}

int32 UZTrocWidget::NativePaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect,
	FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const
{
	LayerId = Super::NativePaint(Args, AllottedGeometry, MyCullingRect, OutDrawElements, LayerId, InWidgetStyle, bParentEnabled);
	const FVector2D Size = AllottedGeometry.GetLocalSize();
	const float S = FMath::Min(Size.X / Ref.X, Size.Y / Ref.Y);
	const FVector2D O = (Size - Ref * S) * 0.5f;
	const int32 L = LayerId + 1;
	const TSharedRef<FSlateFontMeasure> Me = FSlateApplication::Get().GetRenderer()->GetFontMeasureService();
	auto Box = [&](const FVector2D& P, const FVector2D& Sz, const FLinearColor& Fill, float Rad, int32 Layer)
	{
		const FSlateRoundedBoxBrush B(Fill, Rad * S);
		FSlateDrawElement::MakeBox(OutDrawElements, Layer, AllottedGeometry.ToPaintGeometry(Sz * S, FSlateLayoutTransform(O + P * S)), &B);
	};
	auto Txt = [&](const FString& T, const FVector2D& P, float Sz, const FLinearColor& Col, bool bBold, float Align = 0.f)
	{
		const FSlateFontInfo F = Font(Sz, S, bBold);
		const FVector2D M = Me->Measure(T, F);
		FSlateDrawElement::MakeText(OutDrawElements, L + 1, AllottedGeometry.ToPaintGeometry(M, FSlateLayoutTransform(O + P * S - FVector2D(M.X * Align, 0.f))),
			T, F, ESlateDrawEffect::None, Col);
	};
	auto Icon = [&](FName Id, const FVector2D& P, float Sz, const FLinearColor& Col)
	{
		TSharedPtr<FSlateBrush>* Found = Icons.Find(Id);
		if (!Found)
		{
			TSharedPtr<FSlateBrush> Br;
			UZAssetsSubsystem* A = Player ? UZAssetsSubsystem::Get(Player) : nullptr;
			if (UTexture2D* T = A ? Cast<UTexture2D>(A->Asset(FName(*(TEXT("icones/") + Id.ToString())), UTexture2D::StaticClass())) : nullptr)
			{
				Br = MakeShared<FSlateBrush>();
				Br->SetResourceObject(T);
				Br->ImageSize = FVector2D(T->GetSizeX(), T->GetSizeY());
			}
			Found = &Icons.Add(Id, Br);
		}
		if (Found->IsValid())
		{
			FSlateDrawElement::MakeBox(OutDrawElements, L + 1, AllottedGeometry.ToPaintGeometry(FVector2D(Sz, Sz) * S, FSlateLayoutTransform(O + P * S)),
				Found->Get(), ESlateDrawEffect::None, Col);
		}
	};

	{
		const FSlateRoundedBoxBrush Veil(FLinearColor(0.f, 0.f, 0.f, 0.78f), 0.f);
		FSlateDrawElement::MakeBox(OutDrawElements, L, AllottedGeometry.ToPaintGeometry(), &Veil);
	}
	const FLinearColor Light(0.91f, 0.88f, 0.8f), Dim(0.55f, 0.53f, 0.49f), Amber(0.91f, 0.78f, 0.45f);
	Txt(Nom.IsEmpty() ? FString(TEXT("TROC")) : Nom, FVector2D(180.f, 90.f), 40.f, Amber, true);
	Txt(Dit, FVector2D(180.f, 150.f), 22.f, Light, false);
	Txt(TEXT("TROC · À TRAVERS LA PORTE"), FVector2D(180.f, 196.f), 15.f, Dim, true);

	// à gauche : ce qu'on a à échanger (les biens du sac)
	Box(FVector2D(180.f, 260.f), FVector2D(500.f, 600.f), FLinearColor(0.08f, 0.08f, 0.075f, 0.9f), 6.f, L);
	Txt(TEXT("DANS VOTRE SAC"), FVector2D(210.f, 280.f), 17.f, Dim, true);
	float Y = 330.f;
	for (const FName& Bn : Biens)
	{
		const int32 N = Player && Player->Sac ? Player->Sac->Count(Bn) : 0;
		const FLinearColor C = N > 0 ? Light : Dim;
		Icon(Bn, FVector2D(210.f, Y - 6.f), 44.f, C);
		Txt(FString::Printf(TEXT("%d"), N), FVector2D(300.f, Y), 26.f, C, true, 1.f);
		Txt(BienName(Player, Bn, N), FVector2D(320.f, Y + 4.f), 20.f, C, false);
		Y += 72.f;
	}

	// à droite : ses offres
	Txt(TEXT("CE QU'IL PROPOSE"), FVector2D(RowX, RowY - 40.f), 17.f, Dim, true);
	for (int32 i = 0; i < Offres.Num(); ++i)
	{
		const FZTrocOffre& Of = Offres[i];
		const bool bCan = Can(Of);
		const float Ry = RowY + i * RowH;
		if (i == Sel)
		{
			Box(FVector2D(RowX - 12.f, Ry - 6.f), FVector2D(RowW + 24.f, RowH - 8.f), FLinearColor(0.91f, 0.85f, 0.66f, 0.14f), 6.f, L);
		}
		TArray<FString> Parts;
		for (const TPair<FName, int32>& D : Of.Donne)
		{
			Parts.Add(FString::Printf(TEXT("%d %s"), D.Value, *BienName(Player, D.Key, D.Value)));
		}
		const FLinearColor C = bCan ? Light : Dim;
		Txt(FString::Join(Parts, TEXT(" + ")), FVector2D(RowX, Ry + 6.f), 21.f, C, false);
		Txt(TEXT("→  ") + RecoitName(Of.Recoit), FVector2D(RowX + RowW, Ry + 6.f), 21.f, bCan ? Amber : Dim, true, 1.f);
		const FName Ico = Of.Recoit == "munitions" ? FName("mun_9mm") : Of.Recoit == "piles" ? FName("pile") : Of.Recoit;
		Icon(Ico, FVector2D(RowX + RowW + 18.f, Ry - 2.f), 40.f, C);
	}
	if (InfoT > 0.f && !Info.IsEmpty())
	{
		Txt(Info, FVector2D(RowX, RowY + Offres.Num() * RowH + 24.f), 22.f, FLinearColor(InfoCol.R, InfoCol.G, InfoCol.B, FMath::Min(1.f, InfoT)), true);
	}
	Txt(TEXT("↑ ↓ : CHOISIR · E / ENTRÉE / CLIC : ÉCHANGER · ÉCHAP : PARTIR"), FVector2D(960.f, 1010.f), 16.f, Dim, true, 0.5f);
	return L + 2;
}
