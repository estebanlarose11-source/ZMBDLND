#include "Monde/ZDepart.h"
#include "Monde/ZMondeOutils.h"
#include "Monde/ZMondeSubsystem.h"
#include "Core/ZCoord.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Progression/ZFinale.h"
#include "Interface/ZMenuWidget.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Blessures/ZWoundsComponent.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"

AZDepart::AZDepart()
{
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Sol")));
}

void AZDepart::Installer(UWorld* W)
{
	const FVector Lieux[] = {ZCoord::ToUE(70,0,142), ZCoord::ToUE(66,0,142), ZCoord::ToUE(74,0,142)};
	for (int32 I=0; I<3; ++I)
	{
		AZDepart* A = W->SpawnActor<AZDepart>(Lieux[I], FRotator::ZeroRotator);
		if (!A) continue;
		A->Poste=I;
		A->Construire();
		UZMondeSubsystem::Get(W)->Register(A);
	}
}

void AZDepart::Construire()
{
	using namespace ZMonde;
	auto* Vert=Solid(this,FLinearColor(.07f,.8f,.3f),.6f,0.f,3.f);
	auto* Gris=Solid(this,FLinearColor(.12f,.14f,.15f));
	auto* Ivoire=Solid(this,FLinearColor(.62f,.57f,.44f));
	auto* Vitre=Solid(this,FLinearColor(.03f,.06f,.08f),.18f,.3f);
	int32 N=0;
	auto Bloc=[&](FVector Taille,FVector Position,UMaterialInterface* Matiere)
	{
		Piece(this,GetRootComponent(),FName(*FString::Printf(TEXT("Piece%d"),++N)),Taille,Position,Matiere,false);
	};
	// Gabarit provisoire sans collision pour ne jamais coincer le joueur à l'arrivée.
	if (Poste==0)
	{
		Bloc({10,2.4,1.35},{-3,2.6,1.15},Ivoire);
		Bloc({10,2.4,1.08},{-3,2.6,2.36},Vitre);
		Bloc({10,2.4,.22},{-3,2.6,3},Ivoire);
		for(int32 I=0;I<=8;++I) Bloc({.09,2.42,1.14},{2.-I*1.25,2.6,2.36},Gris);
		for(double X : {-6.3, .9})
		{
			auto* Roue=Piece(this,GetRootComponent(),X<0?FName("Arriere"):FName("Avant"),{1.1,1.1,2.5},{X,2.6,.55},Gris,false);
			Roue->SetStaticMesh(Cylinder());
			Roue->SetRelativeRotation(FRotator(0,0,90));
		}
		Bloc({1.05,.08,2.26},{0,1.35,1.56},Vitre);
		Bloc({1.05,.1,.06},{0,1.35,2.74},Vert);
		Bloc({1,.55,.24},{0,1.1,.12},Gris);
	}
	else
	{
		Bloc({.32,.32,1.1},{0,0,.55},Gris);
		Bloc({.54,.4,.32},{0,0,1.24},Poste==1?Vitre:Ivoire);
		Bloc({.25,.04,.05},{0,-.21,1.26},Vert);
		if(Poste==1) Bloc({.02,.02,.7},{.2,0,1.74},Gris);
		else Bloc({.08,.12,.43},{0,-.26,1.03},Ivoire);
	}
}

float AZDepart::InteractScore(const AZPlayerCharacter* P) const
{
	const auto* Pr=UZProgressionSubsystem::Get(this);
	if(!P || !Pr || Pr->Extraction!=3) return -1.f;
	const FVector Delta=P->GetActorLocation()-GetActorLocation();
	return FMath::Abs(Delta.Z)<210 && Delta.Size2D()<170 ? float(Delta.Size2D()*.01) : -1.f;
}

bool AZDepart::Marker(FVector& Where) const
{
	Where=GetActorLocation()+FVector(0,0,125);
	return true;
}

bool AZDepart::Prompt(const AZPlayerCharacter* P,FZPrompt& Out) const
{
	const auto* M=UZMondeSubsystem::Get(this);
	if(!M || InteractScore(P)<0) return false;
	Out=FZPrompt();
	Out.Hold=1.5f;
	if(Poste==1)
	{
		Out.bCan=M->FoundDocs.Contains("e05") && M->FoundDocs.Contains("e08");
		Out.Text=Out.bCan ? TEXT("Diffuser les preuves et partir") : TEXT("Radio · il manque les deux listes de transport");
	}
	else if(Poste==2)
	{
		Out.bCan=M->Secourus.Num()>0;
		Out.Text=Out.bCan ? TEXT("Rester pour tenir la grille et sauver les autres") : TEXT("Grille · personne à faire passer");
	}
	else Out.Text=TEXT("Monter · radio à l’ouest, grille à l’est");
	return true;
}

void AZDepart::Interact(AZPlayerCharacter* P)
{
	FZPrompt Offre;
	if(!P || !P->IsAlive() || !Prompt(P,Offre) || !Offre.bCan) return;
	auto* PC=Cast<APlayerController>(P->GetController());
	auto* Pr=UZProgressionSubsystem::Get(this);
	auto* M=UZMondeSubsystem::Get(this);
	if(!PC || !Pr || !M) return;
	using namespace ZFinale;
	const ZFinale::Fin Choix=Poste==2 ? Fin::Sacrifice : Poste==1 ? Fin::Verite :
		ZFinale::Depart(P->Wounds ? P->Wounds->Infect : 0.f,M->FoundDocs.Contains("e06"),M->FoundDocs.Contains("e08"));
	switch(Choix)
	{
	case Fin::Survivant:
		Pr->TitreFin=TEXT("LE SURVIVANT");
		Pr->Epilogue=TEXT("Le car franchit le barrage. La dose est intacte. Le siège à côté de Julien reste vide."); break;
	case Fin::Famille:
		Pr->TitreFin=TEXT("LA FAMILLE");
		Pr->Epilogue=TEXT("Au fond du car, une voix familière. « Ju, je t’ai gardé une place. » Élise lui rend sa veste."); break;
	case Fin::Sacrifice:
		Pr->TitreFin=TEXT("LE SACRIFICE");
		Pr->Epilogue=TEXT("Julien garde la main sur la commande. Le dernier passager passe. La grille retombe derrière le car."); break;
	case Fin::Verite:
		Pr->TitreFin=TEXT("LA VÉRITÉ");
		Pr->Epilogue=TEXT("Julien lit les deux listes à l’antenne. Au-delà du barrage, une voix répond. « On a tout enregistré. »"); break;
	case Fin::Contamination:
		Pr->TitreFin=TEXT("LA CONTAMINATION");
		Pr->Epilogue=TEXT("La ville disparaît dans le rétroviseur. Sous la manche de Julien, la trace noire a dépassé le coude."); break;
	}
	Pr->Extraction=4;
	UZMenuWidget::Show(PC,EZEcran::Fin,true);
}
