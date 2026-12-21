#include "Monde/ZSecours.h"
#include "Monde/ZMondeSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "ZEntraide.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Progression/ZProgressionSubsystem.h"
#include "ZMBLAND.h"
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
	GetCharacterMovement()->MaxWalkSpeed = 245.f;
	GetCharacterMovement()->MaxAcceleration = 450.f;
	GetCharacterMovement()->BrakingDecelerationWalking = 540.f;
	GetCharacterMovement()->RotationRate = FRotator(0.f, 240.f, 0.f);
	bUseControllerRotationYaw = false;
	GetCapsuleComponent()->InitCapsuleSize(32.f,88.f);
	GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_Pawn,ECR_Ignore);
	GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_GameTraceChannel1,ECR_Ignore);
	GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_Visibility,ECR_Ignore);
	GetMesh()->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	GetMesh()->SetRelativeLocationAndRotation(FVector(0,0,-88), FRotator(0,90,0));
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
	UZAssetsSubsystem* Assets = UZAssetsSubsystem::Get(Monde);
	if (!Assets) return;
	const FName Roles[] = {"soins", "veille", "camille", "marc"};
	const TCHAR* Noms[] = {TEXT("Secouriste"), TEXT("Éclaireur"), TEXT("Camille Moreau"), TEXT("Marc Delacroix")};
	const FVector Sites[] = {ZCoord::Ground(51.6,110.92), ZCoord::Ground(42.99,44.53),
		ZCoord::Ground(59.3,46.6), ZCoord::Ground(14.55,60.45)};
	for (int32 I=0; I<UE_ARRAY_COUNT(Roles); ++I)
	{
		FActorSpawnParameters Sp;
		Sp.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		const FVector Sol = Sites[I];
		AZSecours* A = Monde->SpawnActor<AZSecours>(StaticClass(),Sol+FVector(0.,0.,92.),FRotator::ZeroRotator,Sp);
		if (!A) continue;
		A->Medical = I==0;
		A->Histoire = I>=2;
		A->Role = Roles[I];
		A->Cle = A->Histoire ? Roles[I] : FName(I==0 ? TEXT("soins_hopital") : TEXT("veille_ecole"));
		A->Allie = !A->Histoire && M->Secourus.Contains(A->Cle);
		A->Aide = M->DelaisAllies.FindRef(A->Cle);
		A->Repere->SetText(FText::FromString(Noms[I]));
		A->Repere->SetWorldSize(10.f);
		USkeletalMesh* Sk = Assets->Skeletal(FName(*(TEXT("pnj/") + Roles[I].ToString())));
		A->Repos = Assets->PersonClip(Roles[I], "repos");
		A->Pas = Assets->PersonClip(Roles[I], "marche");
		A->Parler = Assets->PersonClip(Roles[I], "parler");
		if (Sk && A->Repos)
		{
			A->GetMesh()->SetSkeletalMesh(Sk);
			A->Actuelle = A->Repos;
			A->GetMesh()->PlayAnimation(A->Repos,true);
			A->GetMesh()->SetPosition(.28f * I, false);
		}
		else UE_LOG(LogZMB, Warning, TEXT("Distribution absente pour %s"), Noms[I]);
		A->GetCharacterMovement()->DisableMovement();
		A->SetActorHiddenInGame(true);
		if (!A->Histoire) M->Register(A);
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
		Parole = 2.4f;
		P->Say(Medical ? TEXT("Je te soigne si ça tourne mal.") : TEXT("Je couvre tes arrières."),FLinearColor::White);
	}
}

void AZSecours::Animer(float Dt, const FVector& VersJoueur, bool Dialogue)
{
	const float Vitesse = GetVelocity().Size2D();
	Marche = Vitesse > (Marche ? 9.f : 23.f);
	if (!Marche && VersJoueur.SizeSquared() < 850.*850.)
	{
		FRotator Visee(0., VersJoueur.Rotation().Yaw, 0.);
		SetActorRotation(FMath::RInterpTo(GetActorRotation(), Visee, Dt, 4.f));
	}
	UAnimSequence* Clip = Marche ? Pas.Get() : (Dialogue ? Parler.Get() : Repos.Get());
	if (Clip && Clip != Actuelle)
	{
		Actuelle = Clip;
		GetMesh()->PlayAnimation(Clip,true);
	}
	if (Clip) GetMesh()->SetPlayRate(Marche ? FMath::Clamp(Vitesse/145.f, .38f, 1.75f) : 1.f);
}

void AZSecours::Tick(float Dt)
{
	Super::Tick(Dt);
	AZPlayerCharacter* P = Cast<AZPlayerCharacter>(UGameplayStatics::GetPlayerPawn(this,0));
	if (!P || !P->IsAlive()) return;
	UZMondeSubsystem* MondeActif = UZMondeSubsystem::Get(this);
	if (!MondeActif) return;
	const auto* Pr = UZProgressionSubsystem::Get(this);
	if (Histoire && (!Pr || !(Role=="camille" ? Pr->bCamille : Pr->bMarc)))
	{
		SetActorHiddenInGame(true);
		GetCapsuleComponent()->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		return;
	}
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
		// Choisir un sol libre, même si une caisse fait partie de la surface navigable.
		if (Histoire)
		{
			FCollisionQueryParams Check(SCENE_QUERY_STAT(ZAbri),false,this);
			for (int32 I=0;I<=24;++I)
			{
				const FVector Candidat = Origine + FVector(I==0 ? 0. : I<=12 ? 90. : 155.,0.,0.).RotateAngleAxis(30.*I,FVector::UpVector);
				FNavLocation Test;
				if (!Nav->ProjectPointToNavigation(Candidat,Test,FVector(40,40,130)) || FMath::Abs(Test.Location.Z)>17.) continue;
				if (GetWorld()->OverlapBlockingTestByChannel(Test.Location+FVector(0,0,86),FQuat::Identity,
					ECC_Pawn,FCollisionShape::MakeCapsule(39.f,85.f),Check)) continue;
				N=Test;
				break;
			}
		}
		GetCapsuleComponent()->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
		SetActorLocation(N.Location+FVector(0,0,90));
		UE_LOG(LogZMB, Log, TEXT("Survivant %s : %s"), *Role.ToString(), *N.Location.ToString());
		Etape = GetActorLocation();
		GetCharacterMovement()->SetMovementMode(MOVE_Walking);
		SetActorHiddenInGame(false);
		Place = true;
	}
	const FVector Ici = GetActorLocation();
	const double D = FVector::Dist(But,Ici);
	Repere->SetVisibility(D < (Allie ? 450. : 850.) && Libre(P));
	Repere->SetWorldRotation((But-Ici).Rotation());
	Parole = FMath::Max(0.f, Parole-Dt);
	const bool Dialogue = Histoire && Pr && Pr->Speaking() && FName(*Pr->LastWho()) == Role;
	Animer(Dt, But-Ici, Dialogue || Parole > 0.f);
	if (Histoire) return;
	if (!Allie)
	{
		Appel -= Dt;
		if (D<1500. && D>360. && Appel<=0.f && (!Pr || !Pr->Speaking()))
		{
			Appel = 18.f;
			Parole = 2.2f;
			if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this)) A->PlayAt(TEXT("horror_cri"),Ici,-6.f);
			P->Say(Medical ? TEXT("À l’aide ! Dans l’hôpital !") : TEXT("À l’école ! Ne me laissez pas !"),FLinearColor::White);
		}
		return;
	}
	// Regroupement après un changement de secteur, hors champ et derrière un obstacle.
	GetCharacterMovement()->MaxWalkSpeed = Consigne == 2 ? 135.f : 245.f;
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
}
