#include "Interface/ZHUD.h"
#include "Core/ZPartieSubsystem.h"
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
#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "Engine/World.h"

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

void AZHUD::DrawSubtitle(float W, float H, float S, UFont* F)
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
	const float Sc = 1.15f * (Pa ? Pa->R.Subs : 1.f);    // taille des sous-titres (options, lot U10)
	TArray<FString> Lines;
	FString Ln;
	TArray<FString> Words;
	SubParts[I].ParseIntoArray(Words, TEXT(" "));
	for (const FString& Wd : Words)
	{
		const FString Try = Ln.IsEmpty() ? Wd : Ln + TEXT(" ") + Wd;
		float Tw = 0.f, Th = 0.f;
		GetTextSize(Try, Tw, Th, F, Sc);
		if (Tw > MaxW && !Ln.IsEmpty())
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
	const float Lh = 24.f * S * Sc;
	float Y = H * 0.84f - Lines.Num() * Lh;
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.45f), W * 0.2f - 16.f * S, Y - 30.f * S, W * 0.6f + 32.f * S, Lines.Num() * Lh + 40.f * S);
	DrawText(SubWho, FLinearColor(0.91f, 0.78f, 0.45f), W * 0.2f, Y - 24.f * S, F, 1.f);
	for (const FString& L : Lines)
	{
		float Tw = 0.f, Th = 0.f;
		GetTextSize(L, Tw, Th, F, Sc);
		DrawText(L, FLinearColor(0.93f, 0.91f, 0.86f), W * 0.5f - Tw * 0.5f, Y, F, Sc);
		Y += Lh;
	}
}

void AZHUD::NewObjective()
{
	ObjFlashUntil = GetWorld()->GetTimeSeconds() + 4.f;
}

void AZHUD::DrawObjective(float W, float H, float S, UFont* F)
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || Pr->StepCount() == 0)
	{
		return;
	}
	const FString Q = Pr->QuestTitle();
	const FString O = Pr->Objective();
	if (O.IsEmpty())
	{
		return;
	}
	const float Now = GetWorld()->GetTimeSeconds();
	const float Fl = Now < ObjFlashUntil ? 0.5f + 0.5f * FMath::Sin(Now * 6.f) : 0.f;
	float Tw = 0.f, Th = 0.f, Qw = 0.f;
	GetTextSize(O, Tw, Th, F, 1.15f);
	GetTextSize(Q, Qw, Th, F, 0.95f);
	const float X = 40.f * S, Y = 36.f * S;
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.38f + 0.2f * Fl), X - 12.f * S, Y - 8.f * S, FMath::Max(Tw, Qw) + 24.f * S, 58.f * S);
	if (Fl > 0.f)
	{
		DrawRect(FLinearColor(0.94f, 0.63f, 0.13f, 0.8f * Fl), X - 12.f * S, Y - 8.f * S, 3.f * S, 58.f * S);
	}
	DrawText(Q, FLinearColor(0.94f, 0.63f, 0.13f), X, Y, F, 0.95f);
	DrawText(O, FLinearColor(0.95f, 0.92f, 0.84f), X, Y + 22.f * S, F, 1.15f);
}

void AZHUD::DrawZonePlan(float W, float H, float S, UFont* F)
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
	DrawRect(FLinearColor(0.02f, 0.022f, 0.025f, 0.86f), O.X - 14.f * S, O.Y - 58.f * S, Sz + 28.f * S, Sz + 100.f * S);
	DrawText(TEXT("PLAN DE LA ZONE"), FLinearColor(0.94f, 0.63f, 0.13f), O.X, O.Y - 50.f * S, F, 1.3f);
	DrawText(Pr->Objective(), FLinearColor(0.95f, 0.92f, 0.84f), O.X, O.Y - 24.f * S, F, 0.95f);
	DrawRect(FLinearColor(0.025f, 0.03f, 0.035f, 1.f), O.X, O.Y, Sz, Sz);
	auto ToPx = [&](const FVector2D& Wm) { return O + FVector2D((Wm - R0) / Side) * Sz; };
	// la carte vue de dessus (lot U10b, ZCarte), puis un quadrillage de 10 m
	if (UTexture2D* Tx = ZCarte::Texture(this))
	{
		const FVector2D Uv = ZCarte::ToUV(R0);
		const FVector2D Wsz = ZCarte::World().GetSize();
		DrawTexture(Tx, O.X, O.Y, Sz, Sz, Uv.X, Uv.Y, Side / Wsz.X, Side / Wsz.Y);
	}
	for (double G = FMath::CeilToDouble(R0.X / 10.0) * 10.0; G < R0.X + Side; G += 10.0)
	{
		const float Px = ToPx(FVector2D(G, R0.Y)).X;
		DrawLine(Px, O.Y, Px, O.Y + Sz, FLinearColor(1.f, 1.f, 1.f, 0.06f), 1.f);
	}
	for (double G = FMath::CeilToDouble(R0.Y / 10.0) * 10.0; G < R0.Y + Side; G += 10.0)
	{
		const float Py = ToPx(FVector2D(R0.X, G)).Y;
		DrawLine(O.X, Py, O.X + Sz, Py, FLinearColor(1.f, 1.f, 1.f, 0.06f), 1.f);
	}
	// la borne
	const FVector2D Bq = ToPx(A);
	DrawRect(FLinearColor(0.25f, 0.9f, 0.4f), Bq.X - 5.f * S, Bq.Y - 5.f * S, 10.f * S, 10.f * S);
	DrawText(TEXT("INTERPHONE"), FLinearColor(0.6f, 1.f, 0.7f), Bq.X + 9.f * S, Bq.Y - 6.f * S, F, 0.85f);
	// l'objectif : un losange doré qui bat
	if (Tg.IsSet())
	{
		FVector2D Q = ToPx(*Tg);
		Q.X = FMath::Clamp(Q.X, O.X + 8.f * S, O.X + Sz - 8.f * S);
		Q.Y = FMath::Clamp(Q.Y, O.Y + 8.f * S, O.Y + Sz - 8.f * S);
		const float Rr = (8.f + 2.f * FMath::Sin(GetWorld()->GetTimeSeconds() * 5.f)) * S;
		const FLinearColor Gold(1.f, 0.76f, 0.23f);
		for (float k = 0.f; k <= Rr; k += 1.f)
		{
			DrawLine(Q.X - (Rr - k), Q.Y - k, Q.X + (Rr - k), Q.Y - k, Gold, 1.f);
			DrawLine(Q.X - (Rr - k), Q.Y + k, Q.X + (Rr - k), Q.Y + k, Gold, 1.f);
		}
		DrawText(TEXT("OBJECTIF"), Gold, Q.X + 12.f * S, Q.Y - 6.f * S, F, 0.85f);
	}
	// le joueur : une flèche blanche
	const FVector2D Pp = ToPx(Map2(Me->GetActorLocation()));
	const FVector Fw3 = Me->GetControlRotation().Vector().GetSafeNormal2D();
	const FVector2D Fw(Fw3.X, Fw3.Y), Sd(-Fw3.Y, Fw3.X);
	const FVector2D T0 = Pp + Fw * 10.f * S, T1 = Pp - Fw * 6.f * S + Sd * 6.f * S, T2 = Pp - Fw * 6.f * S - Sd * 6.f * S;
	DrawLine(T0.X, T0.Y, T1.X, T1.Y, FLinearColor::White, 2.f * S);
	DrawLine(T1.X, T1.Y, T2.X, T2.Y, FLinearColor::White, 2.f * S);
	DrawLine(T2.X, T2.Y, T0.X, T0.Y, FLinearColor::White, 2.f * S);
	DrawText(TEXT("N"), FLinearColor(0.85f, 0.82f, 0.7f), O.X + Sz - 22.f * S, O.Y + 6.f * S, F, 1.2f);
	DrawText(FString::Printf(TEXT("Échelle : %d m de côté · le message se réécoute à la borne"), FMath::RoundToInt(Side)),
		FLinearColor(0.7f, 0.68f, 0.6f), O.X, O.Y + Sz + 12.f * S, F, 0.85f);
}

void AZHUD::Bar(float X, float Y, float W, float H, float K, const FLinearColor& C, const FString& Label)
{
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.55f), X, Y, W, H);
	DrawRect(C, X + 2.f, Y + 2.f, (W - 4.f) * FMath::Clamp(K, 0.f, 1.f), H - 4.f);
	DrawText(Label, FLinearColor(0.85f, 0.82f, 0.75f), X, Y - 18.f, GEngine->GetSmallFont(), 1.f);
}

void AZHUD::DrawHUD()
{
	Super::DrawHUD();
	const AZPlayerCharacter* P = Cast<AZPlayerCharacter>(GetOwningPawn());
	if (!P || !Canvas)
	{
		return;
	}
	const float W = Canvas->ClipX;
	const float H = Canvas->ClipY;
	const float S = H / 1080.f;
	UFont* Big = GEngine->GetLargeFont();
	UFont* Small = GEngine->GetSmallFont();

	// coup reçu : voile rouge qui s'efface en 0,6 s
	const float Since = GetWorld()->GetTimeSeconds() - P->LastHurt;
	if (Since < 0.6f)
	{
		DrawRect(FLinearColor(0.55f, 0.f, 0.f, 0.35f * (1.f - Since / 0.6f)), 0.f, 0.f, W, H);
	}

	// H6 : plaies, jambe, infection (au-dessus de la vie ; clignote tant que ça saigne)
	if (P->Wounds)
	{
		const FString Bl = P->Wounds->Status();
		if (!Bl.IsEmpty())
		{
			const float A = P->Wounds->Bleed > 0 ? 0.65f + 0.35f * FMath::Sin(GetWorld()->GetTimeSeconds() * 5.f) : 1.f;
			DrawText(Bl, FLinearColor(1.f, 0.48f, 0.35f, A), 40.f * S, H - 150.f * S, Small, 1.2f);
		}
	}

	// en bas à gauche : vie, souffle, lampe
	Bar(40.f * S, H - 120.f * S, 300.f * S, 14.f * S, P->Health / FMath::Max(1.f, P->HealthMax), FLinearColor(0.75f, 0.12f, 0.1f), TEXT("VIE"));
	Bar(40.f * S, H - 80.f * S, 300.f * S, 10.f * S, P->Stamina, FLinearColor(0.8f, 0.78f, 0.7f),
		P->HeldBreath > 0.f ? TEXT("SOUFFLE RETENU") : TEXT("SOUFFLE"));
	DrawText(FString::Printf(TEXT("LAMPE %d %%%s"), FMath::RoundToInt(P->Battery * 100.f), P->bTorchOn ? TEXT("") : TEXT(" · ÉTEINTE")),
		FLinearColor(0.6f, 0.7f, 0.8f), 40.f * S, H - 55.f * S, Small, 1.f);

	// en bas à droite : l'arme
	if (const UZWeaponComponent* Wc = P->Weapons)
	{
		if (const FZGun* G = Wc->Gun())
		{
			if (const FZWeaponDef* D = Wc->Def(G->Id))
			{
				const FString Ammo = FString::Printf(TEXT("%d / %d"), G->Mag, Wc->Spare(*G));
				float Tw = 0.f, Th = 0.f;
				GetTextSize(Ammo, Tw, Th, Big, 2.f);
				DrawText(D->Name.ToUpper(), FLinearColor(0.85f, 0.82f, 0.75f), W - 360.f * S, H - 150.f * S, Small, 1.2f);
				DrawText(Ammo, FLinearColor::White, W - 40.f * S - Tw, H - 125.f * S, Big, 2.f);
				const FString St = Wc->Status();
				GetTextSize(St, Tw, Th, Small, 1.f);
				DrawText(St, G->bJam ? FLinearColor(1.f, 0.5f, 0.35f) : FLinearColor(0.75f, 0.72f, 0.65f), W - 40.f * S - Tw, H - 50.f * S, Small, 1.f);
			}
		}
		// point de visée (disparaît en visée)
		if (Wc->AdsK < 0.8f)
		{
			const float A = 1.f - Wc->AdsK;
			DrawRect(FLinearColor(1.f, 1.f, 1.f, 0.7f * A), W * 0.5f - 2.f, H * 0.5f - 2.f, 4.f, 4.f);
		}
	}

	// lot U7 : les petits points pâles de ce qu'on peut fouiller ou lire, seulement de près (2,5 m)
	if (P->IsAlive())
	{
		if (const UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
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
	}

	// lot U7 : la ligne d'aide devant ce qu'on peut utiliser (E ou X), et la barre d'une action maintenue
	if (P->IsAlive() && P->UseTarget())
	{
		const FZPrompt& Pr = P->UsePrompt();
		const FString Key = P->bPad ? TEXT("X") : TEXT("E");
		const FString Line = Pr.bCan ? FString::Printf(TEXT("[%s]  %s%s"), *Key, *Pr.Text, Pr.Hold > 0.f ? TEXT(" (maintenir)") : TEXT("")) : Pr.Text;
		float Tw = 0.f, Th = 0.f;
		GetTextSize(Line, Tw, Th, Small, 1.4f);
		const float X = W * 0.5f - Tw * 0.5f, Y = H * 0.68f;
		DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.45f), X - 14.f * S, Y - 8.f * S, Tw + 28.f * S, Th + 16.f * S);
		DrawText(Line, Pr.bCan ? FLinearColor(0.92f, 0.88f, 0.78f) : FLinearColor(0.85f, 0.55f, 0.45f), X, Y, Small, 1.4f);
		const float K = P->HoldProgress();
		if (K >= 0.f)
		{
			const float Bw = 260.f * S;
			DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.55f), W * 0.5f - Bw * 0.5f, Y + Th + 16.f * S, Bw, 8.f * S);
			DrawRect(FLinearColor(0.91f, 0.85f, 0.66f), W * 0.5f - Bw * 0.5f + 2.f, Y + Th + 16.f * S + 2.f, (Bw - 4.f) * K, 8.f * S - 4.f);
		}
	}

	if (P->IsAlive())
	{
		DrawObjective(W, H, S, Small);
		DrawZonePlan(W, H, S, Small);
	}
	DrawSubtitle(W, H, S, Small);

	// messages
	if (GetWorld()->GetTimeSeconds() < MsgUntil && !Msg.IsEmpty())
	{
		float Tw = 0.f, Th = 0.f;
		GetTextSize(Msg, Tw, Th, Big, 1.f);
		DrawText(Msg, MsgColor, W * 0.5f - Tw * 0.5f, H * 0.22f, Big, 1.f);
	}
	if (!P->IsAlive())
	{
		const FString T = TEXT("VOUS ÊTES MORT");
		float Tw = 0.f, Th = 0.f;
		GetTextSize(T, Tw, Th, Big, 2.f);
		DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.5f), 0.f, 0.f, W, H);
		DrawText(T, FLinearColor(0.8f, 0.1f, 0.08f), W * 0.5f - Tw * 0.5f, H * 0.45f, Big, 2.f);
	}
}
