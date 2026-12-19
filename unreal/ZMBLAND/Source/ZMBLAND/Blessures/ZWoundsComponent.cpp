#include "Blessures/ZWoundsComponent.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Sac/ZInventoryComponent.h"
#include "Audio/ZAudioSubsystem.h"
#include "Core/ZPartieSubsystem.h"
#include "HAL/IConsoleManager.h"

static TAutoConsoleVariable<int32> CVarZmbDieu(TEXT("zmb.dieu"), 0, TEXT("1 : ni dégâts ni blessures (pour visiter la carte)."));

bool UZWoundsComponent::God()
{
	return CVarZmbDieu.GetValueOnGameThread() != 0;
}

AZPlayerCharacter* UZWoundsComponent::Player() const
{
	return Cast<AZPlayerCharacter>(GetOwner());
}

void UZWoundsComponent::Snd(FName Name, float Db, float Pitch) const
{
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(GetOwner()))
	{
		A->Play(Name, Db, Pitch);
	}
}

void UZWoundsComponent::Reset()
{
	Bleed = 0;
	Leg = 0;
	LegT = 0.f;
	bBite = false;
	Infect = 0.f;
	DoseT = 0.f;
}

void UZWoundsComponent::OnHit(bool bGrab)
{
	if (God())
	{
		return;
	}
	if (FMath::FRand() < 0.4f && Bleed < 3)
	{
		++Bleed;
		const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(this);
		Say(FString::Printf(TEXT("TU SAIGNES · %s : BANDAGE"), Pa ? *Pa->KeyLabel(TEXT("soigner")).ToUpper() : TEXT("H")), TEXT("ff6a50"));
	}
	if (FMath::FRand() < (bGrab ? 0.3f : 0.14f) && !bBite)
	{
		bBite = true;
		Infect = FMath::Max(Infect, 4.f);
		Say(TEXT("MORSURE · L'INFECTION COMMENCE"), TEXT("b8e05a"));
	}
	if (FMath::FRand() < 0.08f)
	{
		HurtLeg();
	}
}

void UZWoundsComponent::OnFall(float Vz)
{
	if (Vz < -11.f && !God())
	{
		HurtLeg();
	}
}

void UZWoundsComponent::HurtLeg()
{
	if (Leg == 1)
	{
		return;
	}
	Leg = 1;
	LegT = 0.f;
	Say(TEXT("JAMBE TOUCHÉE · IL FAUT UNE ATTELLE"), TEXT("ffb070"));
}

void UZWoundsComponent::Step(float Dt)
{
	AZPlayerCharacter* P = Player();
	if (!P || !P->IsAlive())
	{
		return;
	}
	SayT -= Dt;
	if (Bleed > 0 && !God())
	{
		P->Health -= Bleed * BleedHp * Dt;
		if (SayT <= 0.f && P->Health < 40.f)
		{
			SayT = 12.f;
			Say(TEXT("TU PERDS TON SANG · BANDE LA PLAIE"), TEXT("ff6a50"));
		}
		// les gouttes de sang au sol : effets Niagara (lot U11)
	}
	if (bBite)
	{
		if (DoseT > 0.f)
		{
			DoseT -= Dt;
		}
		else if (!God())
		{
			Infect = FMath::Min(100.f, Infect + Dt * 100.f / InfectTime);
		}
		if (Infect >= 100.f)
		{
			P->Health = 0.f;
		}
	}
	if (Leg == 2)
	{
		LegT -= Dt;
		if (LegT <= 0.f)
		{
			Leg = 0;
			Say(TEXT("TA JAMBE VA MIEUX"), TEXT("9be36a"));
		}
	}
}

float UZWoundsComponent::SpeedK() const
{
	float K = 1.f;
	if (Leg == 1)
	{
		K *= 0.62f;
	}
	else if (Leg == 2)
	{
		K *= 0.86f;
	}
	if (Infect > 60.f)
	{
		K *= 0.92f;
	}
	return K;
}

bool UZWoundsComponent::Useful(FName Id) const
{
	if (Id == "bandage") return Bleed > 0;
	if (Id == "attelle") return Leg == 1;
	if (Id == "dose") return bBite;
	return false;
}

bool UZWoundsComponent::Use(FName Id)
{
	AZPlayerCharacter* P = Player();
	if (!P || !P->Sac || P->Sac->Count(Id) <= 0 || !Useful(Id))
	{
		return false;
	}
	if (Id == "bandage")
	{
		--Bleed;
		Snd(TEXT("pickup"), -8.f, 0.7f);
		Say(Bleed > 0 ? FString::Printf(TEXT("PLAIE BANDÉE · ENCORE %d"), Bleed) : FString(TEXT("PLAIE BANDÉE")), TEXT("9be36a"));
	}
	else if (Id == "attelle")
	{
		Leg = 2;
		LegT = SplintTime;
		Snd(TEXT("clunk"), -10.f);
		Say(TEXT("ATTELLE POSÉE · PAS DE COURSE"), TEXT("9be36a"));
	}
	else
	{
		Infect = FMath::Max(0.f, Infect - 35.f);
		DoseT = DosePause;
		if (Infect <= 0.f)
		{
			bBite = false;
		}
		Snd(TEXT("drink"), -8.f, 1.3f);
		Say(bBite ? FString::Printf(TEXT("DOSE INJECTÉE · INFECTION %d %%"), FMath::RoundToInt(Infect)) : FString(TEXT("DOSE INJECTÉE · L'INFECTION EST TOMBÉE")),
			TEXT("b8e05a"));
	}
	P->Sac->Remove(Id);
	return true;
}

void UZWoundsComponent::Urgent()
{
	AZPlayerCharacter* P = Player();
	if (!P)
	{
		return;
	}
	if (Bleed > 0 && Use(TEXT("bandage")))
	{
		return;
	}
	if (P->UseMed())
	{
		return;
	}
	if (Bleed > 0)
	{
		Say(TEXT("PAS DE BANDAGE NI DE TROUSSE"), TEXT("ff7060"));
	}
	else if (P->Sac && P->Sac->Count(TEXT("trousse")) <= 0)
	{
		Say(TEXT("PAS DE TROUSSE DE SOIN"), TEXT("ff7060"));
	}
}

FName UZWoundsComponent::RollMed(FName Kind)
{
	const bool bMedical = Kind == "medic" || Kind == "corps_medecin" || Kind == "trousse";
	const float R = FMath::FRand();
	if (R < 0.42f) return TEXT("trousse");
	if (R < 0.72f) return TEXT("bandage");
	if (R < 0.86f) return TEXT("attelle");
	return (bMedical || FMath::FRand() < 0.4f) ? FName(TEXT("dose")) : FName(TEXT("bandage"));
}

FString UZWoundsComponent::Status() const
{
	TArray<FString> T;
	if (Bleed > 0) T.Add(Bleed > 1 ? FString::Printf(TEXT("SAIGNE ×%d"), Bleed) : FString(TEXT("SAIGNE")));
	if (Leg == 1) T.Add(TEXT("JAMBE TOUCHÉE"));
	else if (Leg == 2) T.Add(TEXT("ATTELLE"));
	if (bBite) T.Add(FString::Printf(TEXT("INFECTION %d %%"), FMath::RoundToInt(Infect)));
	return FString::Join(T, TEXT(" · "));
}

TArray<FString> UZWoundsComponent::Lines() const
{
	TArray<FString> L;
	if (Bleed > 0) L.Add(FString::Printf(TEXT("Saigne · %d plaie%s · bandage"), Bleed, Bleed > 1 ? TEXT("s") : TEXT("")));
	if (Leg == 1) L.Add(TEXT("Jambe touchée · attelle"));
	else if (Leg == 2) L.Add(FString::Printf(TEXT("Attelle · encore %d min"), FMath::CeilToInt(LegT / 60.f)));
	if (bBite) L.Add(FString::Printf(TEXT("Morsure · infection %d %%%s"), FMath::RoundToInt(Infect), DoseT > 0.f ? TEXT(" (retenue)") : TEXT("")));
	return L;
}
