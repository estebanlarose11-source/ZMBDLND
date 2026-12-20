#include "Monde/ZAtelier.h"
#include "Monde/ZMondeOutils.h"
#include "Monde/ZMondeSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Core/ZCoord.h"
#include "Camera/CameraComponent.h"
#include "Engine/World.h"

namespace AtelierZ
{
	struct FRecette
	{
		FName Arme;
		TArray<FName> Sites;
		TArray<FString> Pieces;
	};
	const TArray<FRecette>& Plans()
	{
		static const TArray<FRecette> Liste={
			{"riveteuse",{"tech_outils","plan_casier","forte_caisse"},{TEXT("Tiges"),TEXT("Ressort"),TEXT("Châssis")}},
			{"chalumeau",{"labo_armoire","maison_armoire","pharma_casier"},{TEXT("Gaz"),TEXT("Allumeur"),TEXT("Tuyau")}},
			{"arbalete",{"maison_commode","police_casier1","police_caisse"},{TEXT("Arc"),TEXT("Charge"),TEXT("Détente")}},
			{"masse",{"egout_outils1","egout_outils2","metro_caisse"},{TEXT("Tête de masse"),TEXT("Cuivre"),TEXT("Cellule")}},
			{"baton",{"labo_classeur","hop_labo","police_casier2","egout_caisse"},{TEXT("Cristal"),TEXT("Hampe"),TEXT("Anneau"),TEXT("Accu")}}
		};
		return Liste;
	}
}

AZAtelier::AZAtelier()
{
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Plateau")));
}

FString AZAtelier::Trouvaille(FName Id)
{
	for (const auto& R : AtelierZ::Plans())
	{
		const int32 I=R.Sites.IndexOfByKey(Id);
		if (I!=INDEX_NONE) return R.Pieces[I];
	}
	return {};
}

void AZAtelier::Installer(UWorld* W)
{
	using namespace ZMonde;
	for(int32 I=0;I<AtelierZ::Plans().Num();++I)
	{
		auto* A=W->SpawnActor<AZAtelier>(ZCoord::Ground(42.+(I-2)*.49,-67.58),FRotator::ZeroRotator);
		if(!A) continue;
		A->CaseAtelier=I;
		UZMondeSubsystem::Get(W)->Register(A);
		auto* Base=A->GetRootComponent();
		auto* Bois=Solid(A,FLinearColor(.24f,.13f,.06f));
		Piece(A,Base,"Table",{.49,.78,.08},{0,0,.92},Bois,true);
		if (I==0 || I==4) Piece(A,Base,"Pied",{.08,.72,.88},{0,0,.44},Bois,true);
		Piece(A,Base,"Casier",{.42,.51,.09},{0,0,1.005},Solid(A,FLinearColor(.09f,.12f,.1f)),false);
		Piece(A,Base,"Etiquette",{.24,.02,.055},{0,.26,1.01},Solid(A,FLinearColor(.7f,.52f,.2f)),false);
	}
}

float AZAtelier::InteractScore(const AZPlayerCharacter* P) const
{
	if(!P || !P->Camera) return -1.f;
	const FVector V=GetActorLocation()+FVector(0,0,105)-P->Camera->GetComponentLocation();
	const double Vis=FVector::DotProduct(V.GetSafeNormal(),P->Camera->GetForwardVector());
	return V.Size()<210 && Vis>.92 ? float(1.-Vis) : -1.f;
}

bool AZAtelier::Prompt(const AZPlayerCharacter* P,FZPrompt& Out) const
{
	const auto* M=UZMondeSubsystem::Get(this);
	if(!M || !P || !P->Weapons) return false;
	const auto& R=AtelierZ::Plans()[CaseAtelier];
	const auto* Def=P->Weapons->Def(R.Arme);
	if(!Def) return false;
	Out=FZPrompt();
	Out.bCan=false;
	Out.Text=Def->Name+TEXT(" · ");
	if(M->Fabriquees.Contains(R.Arme)) { Out.Text+=TEXT("déjà fabriquée"); return true; }
	TArray<FString> Manque;
	for(int32 I=0;I<R.Sites.Num();++I)
		if(!M->DoneSpots.Contains(R.Sites[I])) Manque.Add(R.Pieces[I]);
	if(Manque.Num()) Out.Text+=TEXT("manque ")+FString::Join(Manque,TEXT(", "));
	else if(P->Weapons->Guns.ContainsByPredicate([&](const FZGun& G){return G.Id==R.Arme;})) Out.Text+=TEXT("déjà équipée");
	else if(P->Weapons->ReplacedSlot(R.Arme)>=0) Out.Text+=TEXT("libérer une place avant de fabriquer");
	else
	{
		Out.bCan=true;
		Out.Hold=2.f;
		Out.Text+=TEXT("fabriquer");
	}
	return true;
}

void AZAtelier::Interact(AZPlayerCharacter* P)
{
	FZPrompt Offre;
	if(InteractScore(P)<0 || !P->IsAlive() || !Prompt(P,Offre) || !Offre.bCan) return;
	const FName Id=AtelierZ::Plans()[CaseAtelier].Arme;
	P->Weapons->TakeGun(Id);
	if(P->Weapons->Guns.ContainsByPredicate([Id](const FZGun& G){return G.Id==Id;}))
	{
		UZMondeSubsystem::Get(this)->Fabriquees.Add(Id);
		P->Say(TEXT("Arme fabriquée · ")+P->Weapons->Def(Id)->Name);
	}
}
