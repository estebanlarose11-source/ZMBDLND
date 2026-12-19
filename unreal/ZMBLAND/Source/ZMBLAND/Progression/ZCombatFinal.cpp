#include "Progression/ZProgressionSubsystem.h"
#include "Progression/ZFinale.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Monde/ZDepart.h"
#include "Core/ZCoord.h"
#include "Core/ZPartieSubsystem.h"
#include "Engine/World.h"
#include "Components/PointLightComponent.h"

void UZProgressionSubsystem::CombatFinal(float Dt, AZPlayerCharacter* P)
{
	if (Vaccine<2 || !P->IsAlive() || CarPresent || Extraction>=4) return;
	auto* Pop=UZPopulationSubsystem::Get(this);
	if (!Pop) return;
	auto* Pa=UZPartieSubsystem::Get(this);
	const bool Difficile=Pa && Pa->Mode(this).Id=="hard";
	const bool Vide=Pop->SansZombies();
	auto Carte=[](AActor* A)
	{
		const FVector V=ZCoord::ToMap(A->GetActorLocation());
		return FVector2D(V.X,V.Z);
	};
	auto Creer=[&](bool Chef, bool Rapide)->AZZombie*
	{
		FVector Point;
		if (Vide || (!Pop->PickSpawn(10,21,Point) && !Pop->PickSpawn(5,12,Point))) return nullptr;
		const FVector Pos=ZCoord::ToMap(Point);
		FZZombieSpawn S;
		S.X=Pos.X; S.Y=Pos.Y; S.Z=Pos.Z;
		S.Type=Chef ? "brute" : (Rapide ? "soldat" : "civil");
		S.Kind=Rapide ? "run" : "walk";
		S.Hp=Chef ? 30000.f : 180.f;
		S.Speed=Chef ? 1.25f : (Rapide ? 3.4f : 1.35f);
		S.DmgK=Chef ? 1.8f : 1.f;
		return Pop->SpawnExtra(S,true);
	};
	Renforts.RemoveAll([](const TWeakObjectPtr<AZZombie>& Z){return !Z.IsValid() || Z->IsDead();});
	Prochain-=Dt;
	if (Final<2)
	{
		if (!CombatLance)
		{
			CombatLance=true;
			Final=1;
			EnAttente=Vide ? 0 : (CombatSauve ? FinalLeft : ZFinale::Renforts(Difficile,false));
			CombatSauve=true;
			Prochain=3.f;
			if (!Vaincu) Say("colosse",true);
		}
		DelaiChef-=Dt;
		if (Vide || (ChefFinal.IsValid() && ChefFinal->IsDead())) Vaincu=true;
		if (!Vaincu && !ChefFinal.IsValid() && DelaiChef<=0)
		{
			ChefFinal=Creer(true,false);
			if (ChefFinal.IsValid() && VieChef>0.f) ChefFinal->Hp=FMath::Min(ChefFinal->MaxHp,VieChef);
			DelaiChef=2.f;
			if (!ChefFinal.IsValid()) P->Say(TEXT("Rejoignez une voie dégagée près du camp"));
		}
		BossAt.Reset();
		if (!Vaincu && ChefFinal.IsValid())
		{
			BossAt=Carte(ChefFinal.Get());
			VieChef=ChefFinal->Hp;
			if (!Rage && ChefFinal->Hp<=ChefFinal->MaxHp*.5f)
			{
				Rage=true;
				EnAttente+=ZFinale::Renforts(Difficile,true);
				P->Say(TEXT("LE COLOSSE EST ENRAGÉ"));
			}
		}
		if (EnAttente>0 && Renforts.Num()<9 && Prochain<=0)
		{
			if (AZZombie* Z=Creer(false,Rage))
			{
				Renforts.Add(Z);
				--EnAttente;
			}
			Prochain=FMath::FRandRange(1.2f,2.4f);
		}
		FinalLeft=EnAttente+Renforts.Num();
		// Les autres quartiers ne comptent jamais dans la victoire.
		CibleFinale=BossAt;
		if (!CibleFinale.IsSet() && Renforts.Num()) CibleFinale=Carte(Renforts[0].Get());
		if (!ZFinale::PriveDeCibles(Vaincu,EnAttente,Renforts.Num())) return;
		Final=2;
		Extraction=1;
		Prochain=6.f;
		PlayNow("victoire");
	}
	if (Extraction<3 && !Balise.IsValid())
	{
		auto* L=NewObject<UPointLightComponent>(P);
		L->SetAbsolute(true,true,true);
		L->SetWorldLocation(ZCoord::ToUE(70,1.8,142));
		L->SetLightColor(FLinearColor(.04f,1.f,.15f));
		L->SetIntensity(8500.f);
		L->SetAttenuationRadius(750.f);
		L->SetCastShadows(false);
		L->RegisterComponent();
		Balise=L;
	}
	const FVector Me=ZCoord::ToMap(P->GetActorLocation());
	const bool Avant=bInLZ;
	bInLZ=ZFinale::Zone(Me.X,Me.Z,Me.Y);
	if (Extraction<2 && bInLZ)
	{
		Extraction=2;
		ExtractLeft=Difficile ? 120.f : 90.f;
		Prochain=6.f;
		PlayNow("lz");
	}
	if (Extraction==2)
	{
		if (Avant && !bInLZ) Event("lz_dehors");
		ExtractLeft=ZFinale::Tenir(ExtractLeft,Dt,bInLZ);
		if (ExtractLeft<=0) Extraction=3;
		else if (!Vide && bInLZ && Prochain<=0 && Renforts.Num()<6)
		{
			if (AZZombie* Z=Creer(false,ExtractLeft<30.f))
			{
				if (!VagueAnnoncee) { Event("lz_vague"); VagueAnnoncee=true; }
				Renforts.Add(Z);
			}
			Prochain=Difficile ? 5.f : 8.f;
		}
	}
	if (Extraction==3 && !CarPresent)
	{
		CarPresent=true;
		AZDepart::Installer(GetWorld());
		if (Balise.IsValid()) Balise->DestroyComponent();
		PlayNow("helico_pose");
	}
}
