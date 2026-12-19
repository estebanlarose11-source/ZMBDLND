#include "Interface/ZHUD.h"
#include "Blessures/ZWoundsComponent.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZInteractable.h"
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
	const float Sc = 1.15f;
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
