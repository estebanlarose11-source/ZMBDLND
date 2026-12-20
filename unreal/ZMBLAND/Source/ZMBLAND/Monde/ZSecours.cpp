#include "Monde/ZSecours.h"
#include "Monde/ZMondeSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "ZEntraide.h"
#include "ZRelais.h"
#include "Core/ZCoord.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Components/TextRenderComponent.h"
#include "Engine/SkeletalMesh.h"
#include "Animation/AnimSequence.h"
#include "Kismet/GameplayStatics.h"
#include "NavigationSystem.h"
#include "NavigationPath.h"
#include "Engine/World.h"

AZSecours::AZSecours()
{
	PrimaryActorTick.bCanEverTick = true;
	AutoPossessAI = EAutoPossessAI::Disabled;
	GetCharacterMovement()->bRunPhysicsWithNoController = true;
	GetCharacterMovement()->bOrientRotationToMovement = true;
	GetCharacterMovement()->MaxWalkSpeed = 325.f;
	GetCapsuleComponent()->InitCapsuleSize(32.f,88.f);
	GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_Pawn,ECR_Ignore);
	GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_GameTraceChannel1,ECR_Ignore);
	GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_Visibility,ECR_Ignore);
	GetMesh()->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	GetMesh()->SetRelativeLocation(FVector(0,0,-88));
	Repere = CreateDefaultSubobject<UTextRenderComponent>(TEXT("RepereAide"));
	Repere->SetupAttachment(GetRootComponent());
	Repere->SetRelativeLocation(FVector(0,0,105));
	Repere->SetHorizontalAlignment(EHTA_Center);
	Repere->SetWorldSize(14.f);
	Repere->SetCastShadow(false);
}

void AZSecours::Creer(UWorld* Monde)
{
	UZMondeSubsystem* M = UZMondeSubsystem::Get(Monde);
	if (!M) return;
	for (int32 I=0; I<2; ++I)
	{
		FActorSpawnParameters Sp;
		Sp.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		const FVector Sol = I==0 ? ZCoord::Ground(51.6,110.92,0.) : ZCoord::Ground(42.99,44.53,0.);
		AZSecours* A = Monde->SpawnActor<AZSecours>(StaticClass(),Sol+FVector(0.,0.,92.),FRotator::ZeroRotator,Sp);
		if (!A) continue;
		A->Medical = I==0;
		A->Cle = I==0 ? TEXT("soins_hopital") : TEXT("veille_ecole");
		A->Allie = M->Secourus.Contains(A->Cle);
		A->Aide = M->DelaisAllies.FindRef(A->Cle);
		A->Repere->SetText(FText::FromString(I==0 ? TEXT("Secouriste") : TEXT("Éclaireur")));
		const FString Base = I==0 ? TEXT("/Game/ZMB/Secours/Soins/") : TEXT("/Game/ZMB/Secours/Veille/");
		if (USkeletalMesh* Sk = LoadObject<USkeletalMesh>(nullptr,*(Base+TEXT("SK_Allie.SK_Allie")),nullptr,LOAD_NoWarn))
		{
			A->GetMesh()->SetSkeletalMesh(Sk);
			A->Repos = LoadObject<UAnimSequence>(nullptr,*(Base+TEXT("A_Repos.A_Repos")),nullptr,LOAD_NoWarn);
			A->Pas = LoadObject<UAnimSequence>(nullptr,*(Base+TEXT("A_Marche.A_Marche")),nullptr,LOAD_NoWarn);
			if (A->Repos) A->GetMesh()->PlayAnimation(A->Repos,true);
		}
		A->GetCharacterMovement()->DisableMovement();
		A->SetActorHiddenInGame(true);
		M->Register(A);
	}
}

void AZSecours::EndPlay(const EEndPlayReason::Type R)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this)) M->Unregister(this);
	Super::EndPlay(R);
}

bool AZSecours::Libre(const AActor* Cible) const
{
	if (!Cible) return false;
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZMBSecours),false,this);
	Q.AddIgnoredActor(Cible);
	return !GetWorld()->LineTraceTestByChannel(GetActorLocation(),Cible->GetActorLocation(),ECC_Visibility,Q);
}

float AZSecours::InteractScore(const AZPlayerCharacter* P) const
{
	if (!Place || Allie || !P || FVector::DistSquared(P->GetActorLocation(),GetActorLocation())>180.*180. || !Libre(P)) return -1.f;
	return .1f;
}
bool AZSecours::Prompt(const AZPlayerCharacter* P,FZPrompt& Out) const
{
	Out = FZPrompt();
	Out.Hold = 1.2f;
	Out.Text = Medical ? TEXT("Aider la secouriste") : TEXT("Libérer l’éclaireur");
	return Place && !Allie;
}
bool AZSecours::Marker(FVector& Where) const
{
	Where = GetActorLocation();
	return Place && !Allie;
}
void AZSecours::Interact(AZPlayerCharacter* P)
{
	if (InteractScore(P)<0.f) return;
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Secourus.Add(Cle);
		Allie = true;
		P->Say(Medical ? TEXT("Je te soigne si ça tourne mal.") : TEXT("Je couvre tes arrières."),FLinearColor::White);
	}
}

void AZSecours::Tick(float Dt)
{
	Super::Tick(Dt);
	AZPlayerCharacter* P = Cast<AZPlayerCharacter>(UGameplayStatics::GetPlayerPawn(this,0));
	if (!P || !P->IsAlive()) return;
	UZMondeSubsystem* MondeActif = UZMondeSubsystem::Get(this);
	if (!MondeActif) return;
	const FVector But = P->GetActorLocation();
	const int32 Consigne = MondeActif->OrdresAllies.FindRef(Cle);
	const bool Mobile = ZRelais::Mobile(Consigne);
	const bool Garde = Consigne == 3;
	const FVector* Poste = MondeActif->PostesAllies.Find(Cle);
	if (!Place)
	{
		Placement -= Dt;
		if (Placement > 0.f) return;
		Placement = 1.f;
		FNavLocation N;
		UNavigationSystemV1* Nav = FNavigationSystem::GetCurrent<UNavigationSystemV1>(GetWorld());
		const FVector Origine = Allie && !Mobile && Poste ? *Poste : Allie ? But - P->GetActorForwardVector()*150. + P->GetActorRightVector()*(Medical ? 80. : -80.) : GetActorLocation();
		if (!Nav || !Nav->ProjectPointToNavigation(Origine,N,FVector(180.,180.,180.))) return;
		SetActorLocation(N.Location+FVector(0,0,90));
		Etape = GetActorLocation();
		GetCharacterMovement()->SetMovementMode(MOVE_Walking);
		SetActorHiddenInGame(false);
		Place = true;
	}
	const FVector Ici = GetActorLocation();
	const double D = FVector::Dist(But,Ici);
	Repere->SetVisibility(D < (Allie ? 450. : 850.) && Libre(P));
	Repere->SetWorldRotation((But-Ici).Rotation());
	if (!Allie)
	{
		Appel -= Dt;
		if (D<1800. && Appel<=0.f)
		{
			Appel = 18.f;
			if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this)) A->PlayAt(TEXT("horror_cri"),Ici,-6.f);
			P->Say(Medical ? TEXT("À l’aide ! Dans l’hôpital !") : TEXT("À l’école ! Ne me laissez pas !"),FLinearColor::White);
		}
		return;
	}
	// Regroupement après un changement de secteur, hors champ et derrière un obstacle.
	GetCharacterMovement()->MaxWalkSpeed = Consigne == 2 ? 155.f : 325.f;
	HorsPortee = Mobile && D>2500. ? HorsPortee+Dt : 0.f;
	if (HorsPortee>10.f && !Libre(P))
	{
		UNavigationSystemV1* Nav = FNavigationSystem::GetCurrent<UNavigationSystemV1>(GetWorld());
		FNavLocation N;
		const FVector Point = But-P->GetActorForwardVector()*240.+P->GetActorRightVector()*(Medical ? 90. : -90.);
		HorsPortee = 0.f;
		if (Nav && Nav->ProjectPointToNavigation(Point,N,FVector(95.,95.,170.)) &&
			FVector::DotProduct(N.Location-But,P->GetActorForwardVector())<0.)
		{
			if (TeleportTo(N.Location+FVector(0,0,90),GetActorRotation()))
			{
				Etape = GetActorLocation();
				Calcul = 0.f;
				return;
			}
		}
	}
	Calcul -= Dt;
	Aide = FMath::Max(0.f,Aide-Dt);
	if (!Mobile)
	{
		Etape = Ici;
		GetCharacterMovement()->StopMovementImmediately();
	}
	if (Calcul<=0.f)
	{
		Calcul = .65f;
		Etape = Ici;
		if (Mobile && D>190. && D<6000.)
		{
			UNavigationPath* Chemin = UNavigationSystemV1::FindPathToLocationSynchronously(this,Ici,But,this);
			if (Chemin && Chemin->IsValid())
				for (const FVector& Point : Chemin->PathPoints)
					if (FVector::Dist2D(Ici,Point)>40.) { Etape = Point; break; }
		}
		if (Consigne!=1 && Medical && ZEntraide::Soigner(P->Health,P->HealthMax,Aide,D) && Libre(P))
		{
			P->Health = FMath::Min(P->HealthMax,P->Health+20.f);
			Aide = 90.f;
			P->Say(TEXT("Secouriste · +20 soins"),FLinearColor::White);
		}
		if (!Medical && ZRelais::PeutRepousser(Consigne) && Aide<=0.f && (Garde || (D<400. && Libre(P))))
		{
			if (const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
			for (const auto& Ref : Pop->Zombies())
			{
				AZZombie* Z = Ref.Get();
				if (!Z || Z->IsDead() || Z->IsCalm() || Z->Spawn.bBrute ||
					FVector::Dist(Ici,Z->GetActorLocation())>200. || (!Garde && FVector::Dist(But,Z->GetActorLocation())>170.) || !Libre(Z)) continue;
				Z->LaunchCharacter((Z->GetActorLocation()-(Garde ? Ici : But)).GetSafeNormal2D()*380.,true,false);
				Aide = 12.f;
				break;
			}
		}
	}
	MondeActif->DelaisAllies.FindOrAdd(Cle) = Aide;
	const bool Avance = Mobile && D>165. && FVector::Dist2D(Ici,Etape)>30.;
	if (Avance) AddMovementInput((Etape-Ici).GetSafeNormal2D(),1.f);
	if (Avance!=Marche && Repos && Pas)
	{
		Marche = Avance;
		GetMesh()->PlayAnimation(Marche ? Pas.Get() : Repos.Get(),true);
	}
}
