#include "Interface/ZHUD.h"
#include "Core/ZPartieSubsystem.h"
#include "Core/ZPlayerController.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Interface/ZCarte.h"
#include "Engine/Texture2D.h"
#include "Blessures/ZWoundsComponent.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZInteractable.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Core/ZCoord.h"
#include "Monde/ZInterphone.h"
#include "Monde/ZSouterrain.h"
#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "Engine/World.h"
#include "CanvasItem.h"
#include "Framework/Application/SlateApplication.h"
#include "Fonts/FontMeasure.h"
#include "Rendering/SlateRenderer.h"
#include "Styling/CoreStyle.h"
#include "Sac/ZInventoryComponent.h"

namespace
{
	// « rrggbb » (sRGB) -> couleur linéaire ; calcul direct, sans table (sûr à l'initialisation statique)
	FLinearColor Hx(const TCHAR* H, float A = 1.f)
	{
		const FColor C = FColor::FromHex(H);
		auto Lin = [](uint8 V) { const float F = V / 255.f; return F <= 0.04045f ? F / 12.92f : FMath::Pow((F + 0.055f) / 1.055f, 2.4f); };
		return FLinearColor(Lin(C.R), Lin(C.G), Lin(C.B), A);
	}
	// la palette de l'écran du sac
	const FLinearColor Sand = Hx(TEXT("d8ccb0"));
	const FLinearColor Pale = Hx(TEXT("c5dcd5"));
	const FLinearColor Dim = Hx(TEXT("aabbb5"));
	const FLinearColor Gold = Hx(TEXT("f2bd6d"));
	const FLinearColor Light = Hx(TEXT("f0f3ea"));
	const FLinearColor Fill = Hx(TEXT("0c191d"), .82f);
	const FLinearColor Mint = Hx(TEXT("99ebce"));
}

void AZHUD::Say(const FString& Text, FLinearColor Color)
{
	Msg = Text;
	MsgColor = Color;
	MsgUntil = GetWorld()->GetTimeSeconds() + 2.5f;
}

void AZHUD::Subtitle(const FString& Who, const FString& Text, float Dur)
{
	// une phrase à la fois, chacune affichée le temps de la dire (au prorata de sa longueur)
	SubWho = Who;
	SubParts.Reset();
	SubEnds.Reset();
	FString Cur;
	for (int32 i = 0; i < Text.Len(); ++i)
	{
		const TCHAR C = Text[i];
		Cur.AppendChar(C);
		if ((C == TEXT('.') || C == TEXT('!') || C == TEXT('?')) && (i + 1 >= Text.Len() || Text[i + 1] == TEXT(' ')))
		{
			Cur.TrimStartAndEndInline();
			if (!Cur.IsEmpty())
			{
				SubParts.Add(Cur);
			}
			Cur.Reset();
		}
	}
	Cur.TrimStartAndEndInline();
	if (!Cur.IsEmpty())
	{
		if (Cur.Len() <= 2 && SubParts.Num() > 0)
		{
			SubParts.Last() += TEXT(" ") + Cur;      // le « » » de fin reste avec la dernière phrase
		}
		else
		{
			SubParts.Add(Cur);
		}
	}
	int32 Total = 0;
	for (const FString& P : SubParts)
	{
		Total += P.Len();
	}
	const float T0 = GetWorld()->GetTimeSeconds();
	int32 Acc = 0;
	for (const FString& P : SubParts)
	{
		Acc += P.Len();
		SubEnds.Add(T0 + FMath::Max(Dur, 2.f) * float(Acc) / float(FMath::Max(1, Total)));
	}
}

bool AZHUD::SubtitleOn() const
{
	return SubEnds.Num() > 0 && GetWorld() && GetWorld()->GetTimeSeconds() < SubEnds.Last();
}

FString AZHUD::KeyOf(FName Id) const
{
	const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(this);
	return Pa ? Pa->KeyLabel(Id) : FString(TEXT("?"));
}

FVector2D AZHUD::Measure(const FString& Str, float Size, bool bBold) const
{
	if (!FSlateApplication::IsInitialized())
	{
		return FVector2D(Str.Len() * Size * 0.5f * S, Size * S);
	}
	const FSlateFontInfo Font = FCoreStyle::GetDefaultFontStyle(bBold ? "Bold" : "Regular", FMath::Max(1, FMath::RoundToInt(Size * 0.75f * S)));
	return FSlateApplication::Get().GetRenderer()->GetFontMeasureService()->Measure(Str, Font);
}

FVector2D AZHUD::Txt(const FString& Str, float X, float Y, float Size, const FLinearColor& Col, int32 Align, bool bBold)
{
	// tailles en pixels de l'image de référence (comme l'écran du sac) ; Slate compte en points (96 ppp) ; y : le haut
	if (!Canvas || Str.IsEmpty())
	{
		return FVector2D::ZeroVector;
	}
	const FSlateFontInfo Font = FCoreStyle::GetDefaultFontStyle(bBold ? "Bold" : "Regular", FMath::Max(1, FMath::RoundToInt(Size * 0.75f * S)));
	const FVector2D Sz = Measure(Str, Size, bBold);
	const float Px = Align == 1 ? X - Sz.X * 0.5f : (Align == 2 ? X - Sz.X : X);
	// UE 5.6 vérifie UFont avant de dessiner, même avec une police Slate composite.
	FCanvasTextItem It(FVector2D(Px, Y), FText::FromString(Str), GEngine->GetLargeFont(), Col);
	It.SlateFontInfo = Font;
	It.EnableShadow(FLinearColor(0.f, 0.f, 0.f, 0.7f * Col.A), FVector2D(2.f * S, 2.f * S));
	Canvas->DrawItem(It);
	return Sz;
}

void AZHUD::Panel(float X, float Y, float W, float H, const FLinearColor& Accent)
{
	DrawRect(Fill, X, Y, W, H);
	if (Accent.A > 0.f)
	{
		DrawRect(Accent, X, Y + 10.f*S, 4.f * S, H - 20.f*S);
	}
}

void AZHUD::Bar(float X, float Y, float W, float H, float K, const FLinearColor& C)
{
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.6f), X, Y, W, H);
	DrawRect(FLinearColor(1.f, 1.f, 1.f, 0.08f), X, Y, W, FMath::Max(1.f, S));
	DrawRect(C, X + 2.f * S, Y + 2.f * S, (W - 4.f * S) * FMath::Clamp(K, 0.f, 1.f), H - 4.f * S);
}

void AZHUD::Diamond(const FVector2D& Q, float R, const FLinearColor& C)
{
	for (float k = -R; k <= R; k += 1.f)
	{
		const float Hw = R - FMath::Abs(k);
		DrawLine(Q.X - Hw, Q.Y + k, Q.X + Hw, Q.Y + k, C, 1.2f);
	}
}

void AZHUD::DrawSubtitle(float W, float H)
{
	if (!SubtitleOn())
	{
		return;
	}
	const float Now = GetWorld()->GetTimeSeconds();
	int32 I = 0;
	while (I < SubEnds.Num() - 1 && Now >= SubEnds[I])
	{
		++I;
	}
	// le texte coupé en lignes de 60 % de l'écran au plus, centrées, sur un bandeau sombre
	const float MaxW = W * 0.6f;
	const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(this);
	const float Sz = 26.f * (Pa ? Pa->R.Subs : 1.f);    // taille des sous-titres (options, lot U10)
	TArray<FString> Lines;
	FString Ln;
	TArray<FString> Words;
	SubParts[I].ParseIntoArray(Words, TEXT(" "));
	for (const FString& Wd : Words)
	{
		const FString Try = Ln.IsEmpty() ? Wd : Ln + TEXT(" ") + Wd;
		if (Measure(Try, Sz).X > MaxW && !Ln.IsEmpty())
		{
			Lines.Add(Ln);
			Ln = Wd;
		}
		else
		{
			Ln = Try;
		}
	}
	if (!Ln.IsEmpty())
	{
		Lines.Add(Ln);
	}
	const float Lh = Sz * 1.3f * S;
	float Y = H * 0.84f - Lines.Num() * Lh;
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.5f), W * 0.2f - 16.f * S, Y - 34.f * S, W * 0.6f + 32.f * S, Lines.Num() * Lh + 46.f * S);
	Txt(SubWho, W * 0.2f, Y - 28.f * S, 18.f, Gold, 0, true);
	for (const FString& L : Lines)
	{
		Txt(L, W * 0.5f, Y, Sz, Light, 1);
		Y += Lh;
	}
}

void AZHUD::NewObjective()
{
	ObjFlashUntil = GetWorld()->GetTimeSeconds() + 4.f;
}

void AZHUD::DrawObjective(float W, float H)
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || Pr->StepCount() == 0)
	{
		return;
	}
	const FString Q = Pr->QuestTitle().ToUpper();
	const auto* LocalPawn = Cast<AZPlayerCharacter>(GetOwningPawn());
    const FString O = GetNetMode()==NM_Client && LocalPawn ? LocalPawn->LanObjective : Pr->Objective();
	if (O.IsEmpty())
	{
		return;
	}
	const float Now = GetWorld()->GetTimeSeconds();
	const float Fl = Now < ObjFlashUntil ? 0.5f + 0.5f * FMath::Sin(Now * 6.f) : 0.f;
	const float FontSize = 23.f * FMath::Min(1.f, (W - 410.f*S) / FMath::Max(1.f, float(Measure(O, 23.f).X)));
	const float Wd = FMath::Max(Measure(O, FontSize).X, Measure(Q, 16.f, true).X) + 44.f * S;
	const float X = 40.f * S, Y = 36.f * S;
	Panel(X, Y, Wd, 74.f * S, FLinearColor(Gold.R, Gold.G, Gold.B, 0.55f + 0.45f * Fl));
	if (Fl > 0.f)
	{
		DrawRect(FLinearColor(Gold.R, Gold.G, Gold.B, 0.12f * Fl), X, Y, Wd, 74.f * S);
	}
	Txt(Q, X + 22.f * S, Y + 10.f * S, 16.f, Gold, 0, true);
	Txt(O, X + 22.f * S, Y + 34.f * S, FontSize, Light);
}

void AZHUD::DrawZonePlan(float W, float H)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	const APawn* Me = GetOwningPawn();
	if (!Pr || !Me)
	{
		return;
	}
	const AActor* B = Pr->ShownBorne.Get();
	if (!B)
	{
		return;
	}
	if (FVector::Dist2D(B->GetActorLocation(), Me->GetActorLocation()) > AZInterphone::ShowR * 100.f)
	{
		Pr->ShownBorne = nullptr;
		return;
	}
	auto Map2 = [](const FVector& UE) { const FVector M = ZCoord::ToMap(UE); return FVector2D(M.X, M.Z); };
	const FVector2D A = Map2(B->GetActorLocation());
	const TOptional<FVector2D> Tg = Pr->Target();
	FVector2D Lo = A, Hi = A;
	if (Tg.IsSet())
	{
		Lo = FVector2D(FMath::Min(A.X, Tg->X), FMath::Min(A.Y, Tg->Y));
		Hi = FVector2D(FMath::Max(A.X, Tg->X), FMath::Max(A.Y, Tg->Y));
	}
	const double Side = FMath::Clamp(FMath::Max(Hi.X - Lo.X, Hi.Y - Lo.Y) + 28.0, 56.0, 240.0);
	const FVector2D C = (Lo + Hi) * 0.5;
	const FVector2D R0 = C - FVector2D(Side, Side) * 0.5;
	// le cadre, à droite de l'écran, nord en haut
	const float Sz = FMath::Min(H * 0.56f, 460.f * S);
	const FVector2D O(W - Sz - 40.f * S, (H - Sz) * 0.45f);
	Panel(O.X - 16.f * S, O.Y - 70.f * S, Sz + 32.f * S, Sz + 116.f * S, Gold);
	Txt(TEXT("PLAN DE LA ZONE"), O.X, O.Y - 60.f * S, 22.f, Gold, 0, true);
	Txt(Pr->Objective(), O.X, O.Y - 30.f * S, 18.f, Light);
	DrawRect(FLinearColor(0.025f, 0.03f, 0.035f, 1.f), O.X, O.Y, Sz, Sz);
	auto ToPx = [&](const FVector2D& Wm) { return O + FVector2D((Wm - R0) / Side) * Sz; };
	// la carte vue de dessus (lot U10b, ZCarte), nord en haut
	if (UTexture2D* Tx = ZCarte::Texture(this))
	{
		const FVector2D Uv = ZCarte::ToUV(R0);
		const FVector2D Wsz = ZCarte::World().GetSize();
		DrawTexture(Tx, O.X, O.Y, Sz, Sz, Uv.X, Uv.Y, Side / Wsz.X, Side / Wsz.Y);
	}
	// la borne
	const FVector2D Bq = ToPx(A);
	DrawRect(Hx(TEXT("40e666")), Bq.X - 5.f * S, Bq.Y - 5.f * S, 10.f * S, 10.f * S);
	Txt(TEXT("INTERPHONE"), Bq.X + 10.f * S, Bq.Y - 9.f * S, 14.f, Hx(TEXT("9affb3")), 0, true);
	// l'objectif : un losange doré qui bat
	if (Tg.IsSet())
	{
		FVector2D Q = ToPx(*Tg);
		Q.X = FMath::Clamp(Q.X, O.X + 8.f * S, O.X + Sz - 8.f * S);
		Q.Y = FMath::Clamp(Q.Y, O.Y + 8.f * S, O.Y + Sz - 8.f * S);
		Diamond(Q, (8.f + 2.f * FMath::Sin(GetWorld()->GetTimeSeconds() * 5.f)) * S, Gold);
		Txt(TEXT("OBJECTIF"), Q.X + 13.f * S, Q.Y - 9.f * S, 14.f, Gold, 0, true);
	}
	// le joueur : une flèche blanche
	const FVector2D Pp = ToPx(Map2(Me->GetActorLocation()));
	const FVector Fw3 = Me->GetControlRotation().Vector().GetSafeNormal2D();
	const FVector2D Fw(Fw3.X, Fw3.Y), Sd(-Fw3.Y, Fw3.X);
	const FVector2D T0 = Pp + Fw * 10.f * S, T1 = Pp - Fw * 6.f * S + Sd * 6.f * S, T2 = Pp - Fw * 6.f * S - Sd * 6.f * S;
	DrawLine(T0.X, T0.Y, T1.X, T1.Y, FLinearColor::White, 2.f * S);
	DrawLine(T1.X, T1.Y, T2.X, T2.Y, FLinearColor::White, 2.f * S);
	DrawLine(T2.X, T2.Y, T0.X, T0.Y, FLinearColor::White, 2.f * S);
	Txt(TEXT("N"), O.X + Sz - 10.f * S, O.Y + 6.f * S, 20.f, Sand, 2, true);
	Txt(FString::Printf(TEXT("Échelle : %d m de côté · le message se réécoute à la borne"), FMath::RoundToInt(Side)),
		O.X, O.Y + Sz + 12.f * S, 15.f, Dim);
}

void AZHUD::DrawMiniMap(float W, float H)
{
	const APawn* Me = GetOwningPawn();
	if (!Me)
	{
		return;
	}
	const FVector Mp = ZCoord::ToMap(Me->GetActorLocation());
	const FVector2D Pm(Mp.X, Mp.Z);
	const bool bUnder = Mp.Y < -20.0;
	// plus serré dans le complexe (au nord de la ville) et sous terre, plus large dans les rues
	const float Want = (bUnder || Pm.Y < 12.0) ? 28.f : 46.f;
	MiniR = FMath::FInterpTo(MiniR, Want, GetWorld()->GetDeltaSeconds(), 2.f);
	const float R = MiniR;
	const float Sz = 230.f * S;
	const FVector2D O(W - Sz - 40.f * S, 36.f * S);
	Panel(O.X - 5.f * S, O.Y - 5.f * S, Sz + 10.f * S, Sz + 46.f * S);
	DrawRect(Mint, O.X, O.Y - 5.f*S, 52.f*S, 3.f*S);
	DrawRect(FLinearColor(0.063f, 0.067f, 0.075f, 1.f), O.X, O.Y, Sz, Sz);
	const FVector2D R0 = Pm - FVector2D(R, R);
	auto ToPx = [&](const FVector2D& Wm) { return O + FVector2D((Wm - R0) / (2.f * R)) * Sz; };
	if (!bUnder)
	{
		if (UTexture2D* Tx = ZCarte::Texture(this))
		{
			const FVector2D Uv = ZCarte::ToUV(R0);
			const FVector2D Wsz = ZCarte::World().GetSize();
			DrawTexture(Tx, O.X, O.Y, Sz, Sz, Uv.X, Uv.Y, 2.f * R / Wsz.X, 2.f * R / Wsz.Y);
		}
	}
	else
	{
		// Réutiliser les salles du jeu et limiter chaque rectangle au cadre.
		const FLinearColor Sewer = Hx(TEXT("375452"));
		const FLinearColor Metro = Hx(TEXT("655744"));
		AZSouterrain::ParcourirPlan(
			[&](FVector2D Lo, FVector2D Hi, int32 Zone)
			{
				const FVector2D A = ToPx(Lo), B = ToPx(Hi);
				const double X0 = FMath::Max(O.X, A.X), Y0 = FMath::Max(O.Y, A.Y);
				const double X1 = FMath::Min(O.X + Sz, B.X), Y1 = FMath::Min(O.Y + Sz, B.Y);
				if (X1 > X0 && Y1 > Y0)
				{
					DrawRect(Zone == 1 ? Sewer : Metro, X0, Y0, X1 - X0, Y1 - Y0);
				}
			},
			[&](FVector2D ExitAt)
			{
				const FVector2D E = ToPx(ExitAt);
				const float D = 5.f * S;
				if (E.X < O.X + D || E.Y < O.Y + D || E.X > O.X + Sz - D || E.Y > O.Y + Sz - D)
				{
					return;
				}
				DrawRect(Hx(TEXT("9affb3")), E.X - D, E.Y - D, 2.f * D, 2.f * D);
				DrawRect(FLinearColor::Black, E.X - D * .55f, E.Y - D * .55f, D * 1.1f, D * 1.1f);
			});
	}
	FString Distance;
	if (const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this))
	{
		const TOptional<FVector2D> Tg = Pr->Target();
		if (Tg.IsSet())
		{
			Distance = FString::Printf(TEXT("%d m"), FMath::RoundToInt(FVector2D::Distance(Pm, *Tg)));
			FVector2D Q = ToPx(*Tg);
			// Intersection du rayon joueur-objectif avec le cadre, sans changer le cap.
			const FVector2D Center = O + FVector2D(Sz, Sz) * 0.5;
			const FVector2D Delta = Q - Center;
			const double Extent = FMath::Max(FMath::Abs(Delta.X), FMath::Abs(Delta.Y));
			const double Limit = Sz * 0.5 - 9.0 * S;
			const bool bOut = Extent > Limit;
			if (bOut)
			{
				Q = Center + Delta * (Limit / Extent);
			}
			const float Rr = (bOut ? 5.5f : 7.f + 1.5f * FMath::Sin(GetWorld()->GetTimeSeconds() * 5.f)) * S;
			Diamond(Q, Rr, bOut ? FLinearColor(Gold.R, Gold.G, Gold.B, 0.75f) : Gold);
		}
	}
	// le joueur au centre : une flèche vers où il regarde
	const FVector2D Pp = O + FVector2D(Sz, Sz) * 0.5f;
	const FVector Fw3 = Me->GetControlRotation().Vector().GetSafeNormal2D();
	const FVector2D Fw(Fw3.X, Fw3.Y), Sd(-Fw3.Y, Fw3.X);
	const FVector2D T0 = Pp + Fw * 10.f * S, T1 = Pp - Fw * 6.f * S + Sd * 6.f * S, T2 = Pp - Fw * 6.f * S - Sd * 6.f * S;
	for (float k = 0.f; k <= 1.f; k += 0.08f)
	{
		const FVector2D A = FMath::Lerp(T1, T0, k), B = FMath::Lerp(T2, T0, k);
		DrawLine(A.X, A.Y, B.X, B.Y, Mint, 1.6f * S);
	}
	Txt(TEXT("N"), O.X + Sz - 8.f * S, O.Y + 4.f * S, 16.f, Sand, 2, true);
	// sous la carte : où l'on est
	FString Where = bUnder ? TEXT("SOUS TERRE") : (Pm.Y < 12.0 ? TEXT("COMPLEXE") : TEXT("VILLE"));
	if (bUnder)
	{
		const int32 Zone = AZSouterrain::ZoneAt(Mp);
		if (Zone == 1) Where = TEXT("ÉGOUTS");
		if (Zone == 2) Where = TEXT("MÉTRO");
	}
	else
	{
		double Best = 22.0;
		for (const ZCarte::FLieu& L : ZCarte::Lieux())
		{
			const double D = FVector2D::Distance(L.At, Pm);
			if (D < Best)
			{
				Best = D;
				Where = FString(L.Name).ToUpper();
			}
		}
	}
	const float Room = Sz - Measure(Distance,16.f,true).X - 20.f*S;
	const float Label = 15.f * FMath::Min(1.f, Room / FMath::Max(1.f, float(Measure(Where,15.f,true).X)));
	Txt(Where, O.X + 5.f*S, O.Y + Sz + 10.f*S, Label, Mint, 0, true);
	Txt(Distance, O.X + Sz - 5.f*S, O.Y + Sz + 9.f*S, 16.f, Gold, 2, true);
}

void AZHUD::DrawVitals(AZPlayerCharacter* P, float W, float H)
{
	const float Dt = GetWorld()->GetDeltaSeconds();
	const float HpK = P->Health / FMath::Max(1.f, P->HealthMax);
	const int32 Meds = P->Sac ? P->Sac->Count(TEXT("trousse")) : 0;
	const int32 Bands = P->Sac ? P->Sac->Count(TEXT("bandage")) : 0;
	const bool bBleed = P->Wounds && P->Wounds->Bleed > 0;
	// le panneau s'efface quand tout va bien (vie pleine, souffle plein, lampe chargée)
	const bool bShow = HpK < 0.99f || P->Stamina < 0.99f || P->Battery < 0.6f || !P->bTorchOn || bBleed || P->HeldBreath > 0.f || P->HealLeft > 0.f;
	VitalsA = FMath::FInterpConstantTo(VitalsA, bShow ? 1.f : 0.78f, Dt, 1.5f);
	const float A = VitalsA;

	const float X = 40.f * S, Wd = 400.f * S, Hd = 156.f * S, Y = H - Hd - 36.f * S;
	// blessures au-dessus (clignotent tant que ça saigne)
	if (P->Wounds)
	{
		const FString Bl = P->Wounds->Status();
		if (!Bl.IsEmpty())
		{
			const float Ba = bBleed ? 0.65f + 0.35f * FMath::Sin(GetWorld()->GetTimeSeconds() * 5.f) : 1.f;
			Txt(Bl, X, Y - 32.f * S, 19.f, Hx(TEXT("ff7a59"), Ba), 0, true);
		}
	}
	Panel(X, Y, Wd, Hd, FLinearColor(0.75f, 0.14f, 0.11f, A));
	const float Ix = X + 22.f * S, Bw = Wd - 44.f * S;
	// vie
	const FLinearColor HpC = HpK > 0.35f ? Mint : Hx(TEXT("e0332a"), 0.75f + 0.25f * FMath::Sin(GetWorld()->GetTimeSeconds() * 6.f));
	Txt(TEXT("VIE"), Ix, Y + 12.f * S, 15.f, FLinearColor(Sand.R, Sand.G, Sand.B, A), 0, true);
	Txt(FString::Printf(TEXT("%d / %d"), FMath::CeilToInt(P->Health), FMath::RoundToInt(P->HealthMax)), Ix + Bw, Y + 12.f * S, 15.f,
		FLinearColor(Pale.R, Pale.G, Pale.B, A), 2);
	Bar(Ix, Y + 34.f * S, Bw, 14.f * S, HpK, HpC);
	// souffle
	Txt(P->HeldBreath > 0.f ? TEXT("SOUFFLE RETENU") : TEXT("SOUFFLE"), Ix, Y + 56.f * S, 15.f, FLinearColor(Sand.R, Sand.G, Sand.B, A), 0, true);
	Bar(Ix, Y + 78.f * S, Bw, 9.f * S, P->Stamina, P->Stamina < 0.25f ? Hx(TEXT("d69a40")) : Hx(TEXT("cfc8b8")));
	// lampe : bleue, orange sous 25 %, rouge vide ; éteinte = grise
	const int32 Pct = FMath::RoundToInt(P->Battery * 100.f);
	const FLinearColor Lc = !P->bTorchOn ? Dim : (P->Battery > 0.25f ? Hx(TEXT("8ad0ff")) : (P->Battery > 0.f ? Hx(TEXT("ffb040")) : Hx(TEXT("ff5a40"))));
	FString Lamp = FString::Printf(TEXT("LAMPE %d %%"), Pct);
	if (!P->bTorchOn)
	{
		Lamp += P->bPad ? FString(TEXT("  ·  ÉTEINTE (croix haut)")) : FString::Printf(TEXT("  ·  ÉTEINTE (%s)"), *KeyOf(TEXT("lampe")));
	}
	else if (P->Battery <= 0.25f)
	{
		Lamp += P->Battery <= 0.f ? TEXT("  ·  PILES VIDES") : TEXT("  ·  PILES FAIBLES");
		Lamp += P->bPad ? FString(TEXT("  ·  croix gauche : secouer")) : FString::Printf(TEXT("  ·  %s : secouer"), *KeyOf(TEXT("secouer")));
	}
	Txt(Lamp, Ix, Y + 98.f * S, 16.f, Lc, 0, true);
	// soins : trousses et bandages, et la touche quand il le faut
	FString Med = FString::Printf(TEXT("%s ×%d   ·   %s ×%d"), Meds < 2 ? TEXT("TROUSSE") : TEXT("TROUSSES"), Meds,
		Bands < 2 ? TEXT("BANDAGE") : TEXT("BANDAGES"), Bands);
	if ((HpK < 0.5f && Meds > 0) || (bBleed && (Bands > 0 || Meds > 0)))
	{
		Med += P->bPad ? FString(TEXT("   ·   croix bas : se soigner")) : FString::Printf(TEXT("   ·   %s : se soigner"), *KeyOf(TEXT("soigner")));
	}
	Txt(Med, Ix, Y + 122.f * S, 15.f, (Meds > 0 || Bands > 0) ? Hx(TEXT("7ee08a"), A) : FLinearColor(0.6f, 0.6f, 0.6f, 0.7f * A));
}

void AZHUD::DrawWeapon(AZPlayerCharacter* P, float W, float H)
{
	const UZWeaponComponent* Wc = P->Weapons;
	const FZGun* G = Wc ? Wc->Gun() : nullptr;
	const FZWeaponDef* D = G ? Wc->Def(G->Id) : nullptr;
	if (!D)
	{
		return;
	}
	const float Wd = 318.f * S, Hd = 150.f * S, X = W - Wd - 40.f * S, Y = H - Hd - 36.f * S;
	Panel(X, Y, Wd, Hd, Sand);
	const float Rx = X + Wd - 22.f * S;
	Txt(D->Name.ToUpper(), X + 22.f * S, Y + 12.f * S, 17.f, Sand, 0, true);
	// les emplacements (1, 2, 3…) : l'arme tenue en clair
	for (int32 i = 0; i < Wc->Guns.Num(); ++i)
	{
		const float Bx = Rx - (Wc->Guns.Num() - i) * 26.f * S + 4.f * S;
		const bool bCur = i == Wc->Cur;
		DrawRect(bCur ? Gold : FLinearColor(1.f, 1.f, 1.f, 0.12f), Bx, Y + 14.f * S, 20.f * S, 20.f * S);
		Txt(FString::FromInt(i + 1), Bx + 10.f * S, Y + 15.f * S, 13.f, bCur ? FLinearColor(0.05f, 0.05f, 0.05f) : Pale, 1, true);
	}
	// le chargeur en grand (rouge sous le quart), puis la réserve
	const bool bLow = G->Mag <= FMath::CeilToInt(D->Mag * 0.25f);
	const FString Res = FString::Printf(TEXT("/ %d"), Wc->Spare(*G));
	const FVector2D Rs = Measure(Res, 26.f);
	Txt(Res, Rx, Y + 66.f * S, 26.f, Pale, 2);
	Txt(FString::FromInt(G->Mag), Rx - Rs.X - 10.f * S, Y + 40.f * S, 58.f, bLow ? Hx(TEXT("ff4a3a")) : Light, 2, true);
	// l'état : rechargement, enrayée, usure…
	const FString St = Wc->Status();
	Txt(St, Rx, Y + 118.f * S, 15.f, G->bJam ? Hx(TEXT("ff7a50")) : Dim, 2);
	if (Wc->ReloadT > 0.f)
	{
		Txt(TEXT("RECHARGEMENT"), X + 22.f * S, Y + 84.f * S, 15.f, Gold, 0, true);
	}
}

void AZHUD::DrawPrompt(AZPlayerCharacter* P, float W, float H)
{
	if (!P->UseTarget())
	{
		return;
	}
	const FZPrompt& Pr = P->UsePrompt();
	const FString Key = P->bPad ? FString(TEXT("X")) : KeyOf(TEXT("utiliser"));
	const FString Line = Pr.bCan ? Pr.Text + (Pr.Hold > 0.f ? TEXT("  (maintenir)") : TEXT("")) : Pr.Text;
	const FVector2D Tz = Measure(Line, 21.f);
	const float Kw = Pr.bCan ? FMath::Max(34.f * S, Measure(Key, 18.f, true).X + 16.f * S) : 0.f;   // « Clic droit » est plus large que « E »
	const float Tot = Tz.X + Kw + (Pr.bCan ? 12.f * S : 0.f);
	const float X = W * 0.5f - Tot * 0.5f, Y = H * 0.68f;
	Panel(X - 16.f * S, Y - 10.f * S, Tot + 32.f * S, 52.f * S);
	if (Pr.bCan)
	{
		// la touche dans un petit cadre clair, comme une touche de clavier
		DrawRect(Light, X, Y, Kw, 32.f * S);
		DrawRect(FLinearColor(0.08f, 0.075f, 0.07f), X + 2.f * S, Y + 2.f * S, Kw - 4.f * S, 28.f * S);
		Txt(Key, X + Kw * 0.5f, Y + 4.f * S, 18.f, Light, 1, true);
	}
	Txt(Line, X + Kw + (Pr.bCan ? 12.f * S : 0.f), Y + 3.f * S, 21.f, Pr.bCan ? Light : Hx(TEXT("e08a6a")));
	const float K = P->HoldProgress();
	if (K >= 0.f)
	{
		const float Bw = Tot + 32.f*S;
		Bar(W * 0.5f - Bw * 0.5f, Y + 38.f * S, Bw, 8.f * S, K, Mint);
	}
}

void AZHUD::DrawHUD()
{
	Super::DrawHUD();
	AZPlayerCharacter* P = Cast<AZPlayerCharacter>(GetOwningPawn());
	if (!P || !Canvas)
	{
		return;
	}
	const float W = Canvas->ClipX;
	const float H = Canvas->ClipY;
	S = FMath::Min(H / 1080.f, W / 1600.f);

	if (const auto* PC = Cast<AZPlayerController>(PlayerOwner); PC && PC->InFilm())
	{
		const float T = PC->Elapsed();
		const float BarH = H*.095f;
		DrawRect(FLinearColor::Black,0,0,W,BarH);
		DrawRect(FLinearColor::Black,0,H-BarH,W,BarH);
		const bool Opening = PC->IsPrologue();
		const float Fade = Opening ? FMath::Max(1.f-T/.75f, (T-15.65f)/.75f) : 1.f-T/.5f;
		if (Fade > 0.f) DrawRect(Hx(TEXT("030506"), FMath::Min(1.f,Fade)),0,0,W,H);
		if (Opening && T >= 4.7f && T < 9.5f)
		{
			const float A = FMath::Clamp(FMath::Min(T-4.7f,9.5f-T)*2.f,0.f,1.f);
			Txt(TEXT("CHAPITRE   01"), W*.075f,H*.43f,22.f,Hx(TEXT("ffcd83"),A),0,true);
			Txt(TEXT("LA BRÈCHE"), W*.075f,H*.46f,70.f,Hx(TEXT("f0f3ea"),A),0,true);
		}
		if (Opening) Txt(P->bPad ? TEXT("A   /   Passer") : TEXT("ESPACE   /   Passer"),W-46.f*S,H-BarH*.66f,18.f,Pale,2,true);
		else Txt(TEXT("EXTRACTION     /     OPÉRATION CENDRES"),W*.06f,BarH*.35f,19.f,Gold,0,true);
		DrawSubtitle(W,H);
		return;
	}

	// coup reçu : voile rouge qui s'efface en 0,6 s
	const float Since = GetWorld()->GetTimeSeconds() - P->LastHurt;
	if (Since < 0.6f)
	{
		DrawRect(FLinearColor(0.55f, 0.f, 0.f, 0.35f * (1.f - Since / 0.6f)), 0.f, 0.f, W, H);
	}
	// à la mort, plus rien d'autre : la chute, puis l'écran de fin (UZMenuWidget)
    if (!P->IsAlive() && GetNetMode()!=NM_Standalone)
        Txt(TEXT("À terre · retour auprès de l’équipe"), W*.5f,H*.5f,28.f,Light,1,true);
	if (!P->IsAlive())
	{
		return;
	}

	DrawVitals(P, W, H);
	DrawWeapon(P, W, H);
	if (const auto* Pop = UZPopulationSubsystem::Get(this); Pop && Pop->Kills > 0)
	{
		const FString Stats = FString::Printf(TEXT("%d ÉLIM.    /    %d TIRS À LA TÊTE"), Pop->Kills, Pop->Heads);
		Txt(Stats, 62.f*S, 120.f*S, 16.f, Light, 0, true);
	}
    if (GetNetMode()==NM_Client)
    {
        for (const FVector& Point : P->Duo.Markers)
        {
            const FVector Screen=Project(Point);
            if (Screen.Z>0.f && FVector::DistSquared(Point,P->GetActorLocation())<62500.)
                DrawRect(Light,Screen.X-2.f*S,Screen.Y-2.f*S,4.f*S,4.f*S);
        }
    }


	// point de visée (disparaît en visée)
	if (P->Weapons && P->HoldProgress() < 0.f)
	{
		const float A = 1.f - .36f*P->Weapons->AdsK;
		DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.45f * A), W * 0.5f - 3.f * S, H * 0.5f - 3.f * S, 6.f * S, 6.f * S);
		DrawRect(FLinearColor(1.f, 1.f, 1.f, 0.8f * A), W * 0.5f - 2.f * S, H * 0.5f - 2.f * S, 4.f * S, 4.f * S);
	}

	
    // lot U7 : les petits points pâles de ce qu'on peut fouiller ou lire, seulement de près (2,5 m)
	if (const UZMondeSubsystem* M = UZMondeSubsystem::Get(this); M && GetNetMode()!=NM_Client)
    {
        const FVector Eye = P->GetActorLocation();
		for (const TWeakObjectPtr<AActor>& It : M->Interactables())
		{
			const IZInteractable* I = Cast<IZInteractable>(It.Get());
			FVector At;
			if (!I || !I->Marker(At) || FVector::DistSquared(At, Eye) > FMath::Square(250.f))
			{
				continue;
			}
			const FVector Sp = Project(At);
			if (Sp.Z > 0.f)
			{
				const float K = 1.f - FVector::Dist(At, Eye) / 250.f;
				DrawRect(FLinearColor(0.92f, 0.9f, 0.84f, 0.18f + 0.3f * K), Sp.X - 2.5f * S, Sp.Y - 2.5f * S, 5.f * S, 5.f * S);
			}
		}
	}

	// lot U7 : la ligne d'aide devant ce qu'on peut utiliser (E ou X), et la barre d'une action maintenue
	DrawPrompt(P, W, H);

	DrawObjective(W, H);
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (Pr && Pr->ShownBorne.IsValid())
	{
		DrawZonePlan(W, H);       // le grand plan de la borne remplace la mini-carte
	}
	else
	{
		DrawMiniMap(W, H);
	}
	DrawSubtitle(W, H);

	// messages : en haut, au centre, s'effacent sur la dernière demi-seconde
	const float Left = MsgUntil - GetWorld()->GetTimeSeconds();
	if (Left > 0.f && !Msg.IsEmpty())
	{
		FLinearColor C = MsgColor;
		C.A *= FMath::Clamp(Left / 0.5f, 0.f, 1.f);
		Txt(Msg, W * 0.5f, H * 0.22f, 30.f, C, 1, true);
	}
}
