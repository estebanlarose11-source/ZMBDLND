#include "Zombies/ZZombie.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "ZMBLAND.h"
#include "AIController.h"
#include "Animation/AnimSequenceBase.h"
#include "Components/CapsuleComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/DamageEvents.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Kismet/GameplayStatics.h"
#include "NavigationPath.h"
#include "NavigationSystem.h"
#include "PhysicsEngine/PhysicsAsset.h"

namespace
{
	constexpr float CorpseT = 25.f;     // le corps reste ce temps-là
	constexpr float SeeFar = 13.f;      // m (lampe allumée : ×1,7)
	constexpr float SeeCos = 0.5f;      // ±60° (±75° quand il cherche)
	constexpr float WakeShot = 24.f;    // un coup de feu à moins de ça le réveille
	constexpr ECollisionChannel BalleChannel = ECC_GameTraceChannel1;

	/** Yaw Unreal (degrés) d'une direction au sol. */
	float YawOf(const FVector& V) { return FMath::RadiansToDegrees(FMath::Atan2(V.Y, V.X)); }
}

AZZombie::AZZombie()
{
	PrimaryActorTick.bCanEverTick = true;
	AIControllerClass = AAIController::StaticClass();
	AutoPossessAI = EAutoPossessAI::PlacedInWorldOrSpawned;
	bUseControllerRotationYaw = false;

	UCapsuleComponent* Cap = GetCapsuleComponent();
	Cap->InitCapsuleSize(26.f, 90.f);
	// les balles traversent les corps (Overlap) : une balle peut toucher plusieurs zombies (armes.json « pen »)
	Cap->SetCollisionResponseToChannel(BalleChannel, ECR_Overlap);
	Cap->SetCollisionResponseToChannel(ECC_Camera, ECR_Ignore);

	USkeletalMeshComponent* M = GetMesh();
	M->SetCollisionEnabled(ECollisionEnabled::NoCollision);    // vivant : la capsule suffit (tête = haut de capsule)
	M->SetCollisionResponseToChannel(BalleChannel, ECR_Ignore);
	M->VisibilityBasedAnimTickOption = EVisibilityBasedAnimTickOption::OnlyTickPoseWhenRendered;

	UCharacterMovementComponent* Move = GetCharacterMovement();
	Move->bOrientRotationToMovement = false;
	Move->MaxAcceleration = 600.f;
	Move->BrakingDecelerationWalking = 600.f;
	Move->bUseRVOAvoidance = true;          // ils s'écartent les uns des autres (sep_x de zombie.gd)
	Move->AvoidanceConsiderationRadius = 150.f;
	Move->MaxStepHeight = 30.f;
	Move->SetWalkableFloorAngle(46.f);
}

void AZZombie::Setup(const FZZombieSpawn& S, float InBaseDamage)
{
	Spawn = S;
	BaseDamage = InBaseDamage;
	Hp = MaxHp = S.Hp;
}

void AZZombie::BeginPlay()
{
	Super::BeginPlay();
	const float K = Scale() * FMath::FRandRange(0.95f, 1.05f);
	const float Half = Spawn.Height * 100.f * 0.5f * (K / Scale());
	GetCapsuleComponent()->SetCapsuleSize(FMath::Max(18.f, Spawn.Radius * 100.f), FMath::Max(Half, 40.f));
	GetCharacterMovement()->MaxWalkSpeed = Spawn.Speed * 100.f;

	// modèle : squelette du registre, sinon un repère de sa taille
	UZAssetsSubsystem* A = UZAssetsSubsystem::Get(this);
	USkeletalMesh* Sk = A ? A->Skeletal(FName(*(TEXT("zombies3d/") + Spawn.Type.ToString()))) : nullptr;
	if (Sk)
	{
		bHasSkeleton = true;
		GetMesh()->SetSkeletalMesh(Sk);
		// les modèles du registre ont les pieds à l'origine, face à +X (ASSETS-UE5.md)
		GetMesh()->SetRelativeLocation(FVector(0.f, 0.f, -Half));
		GetMesh()->SetRelativeScale3D(FVector(K / Scale()));   // le modèle est livré à sa vraie taille ; ±5 % chacun
		for (const TCHAR* Key : {TEXT("idle"), TEXT("walk"), TEXT("run"), TEXT("attack"), TEXT("death")})
		{
			if (UObject* O = A->Asset(FName(*(FString(TEXT("zombies3d/anim_")) + Key)), UAnimSequenceBase::StaticClass()))
			{
				Anims.Add(FName(Key), Cast<UAnimSequenceBase>(O));
			}
		}
		GetMesh()->SetAnimationMode(EAnimationMode::AnimationSingleNode);
	}
	else
	{
		Placeholder = NewObject<UStaticMeshComponent>(this, TEXT("Repere"));
		Placeholder->SetupAttachment(GetCapsuleComponent());
		Placeholder->RegisterComponent();
		Placeholder->SetStaticMesh(LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder")));
		Placeholder->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		const float R = GetCapsuleComponent()->GetScaledCapsuleRadius();
		Placeholder->SetRelativeScale3D(FVector(R * 2.f / 100.f, R * 2.f / 100.f, Half * 2.f / 100.f));
		if (UMaterialInterface* Mat = A ? A->Material(TEXT("zombies3d/repere")) : nullptr)
		{
			Placeholder->SetMaterial(0, Mat);
		}
	}

	SetActorRotation(FRotator(0.f, 90.f - FMath::RadiansToDegrees(Spawn.Yaw), 0.f));   // Godot (sin, cos) -> Unreal
	Home = ErreTo = GetActorLocation();
	ErreWait = FMath::FRandRange(0.f, 4.f);
	GroanT = FMath::FRandRange(0.5f, 6.f);
	LastPos = GetActorLocation();
	FallSign = FMath::FRand() < 0.6f ? -1.f : 1.f;

	if (Spawn.Pose == "endormi")
	{
		State = EZZombieState::Endormi;
	}
	else if (Spawn.Pose == "mur")
	{
		// tourné vers le mur le plus proche, tout contre (zombie.gd, _erre_setup)
		FHitResult H;
		FCollisionQueryParams Q(SCENE_QUERY_STAT(ZMBMur), false, this);
		const FVector O = GetActorLocation();
		float Best = 300.f;
		FVector BestDir = FVector::ZeroVector;
		for (int32 k = 0; k < 24; ++k)
		{
			const float Ang = k * UE_TWO_PI / 24.f;
			const FVector Dir(FMath::Cos(Ang), FMath::Sin(Ang), 0.f);
			if (GetWorld()->LineTraceSingleByObjectType(H, O, O + Dir * 300.f, FCollisionObjectQueryParams(ECC_WorldStatic), Q) && H.Distance > 5.f && H.Distance < Best)
			{
				Best = H.Distance;
				BestDir = Dir;
			}
		}
		if (!BestDir.IsZero())
		{
			SetActorRotation(FRotator(0.f, YawOf(BestDir), 0.f));
			SetActorLocation(O + BestDir * FMath::Max(0.f, Best - 50.f));
			Home = ErreTo = GetActorLocation();
		}
		else
		{
			Spawn.Pose = NAME_None;     // pas de mur tout près : il marche
		}
	}
	PlayAnim(TEXT("idle"), true);
}

APawn* AZZombie::Player() const
{
	return UGameplayStatics::GetPlayerPawn(this, 0);
}

void AZZombie::Voice(FName Name, float Db)
{
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->PlayAt(Name, GetActorLocation() + FVector(0.f, 0.f, 60.f * Scale()), Db, FMath::FRandRange(0.9f, 1.08f));
	}
}

void AZZombie::PlayAnim(FName Key, bool bLoop, float Rate)
{
	if (!bHasSkeleton)
	{
		return;
	}
	TObjectPtr<UAnimSequenceBase>* A = Anims.Find(Key);
	if (!A || !*A)
	{
		return;
	}
	if (CurAnim != Key)
	{
		CurAnim = Key;
		GetMesh()->PlayAnimation(*A, bLoop);
	}
	GetMesh()->SetPlayRate(Rate);
}

void AZZombie::FaceYaw(float WantDeg, float Rate, float Dt)
{
	FRotator R = GetActorRotation();
	R.Yaw += FMath::FindDeltaAngleDegrees(R.Yaw, WantDeg) * FMath::Min(1.f, Dt * Rate);
	SetActorRotation(R);
}

bool AZZombie::Sees(float D, const FVector& ToPlayer) const
{
	const APawn* P = Player();
	if (!P)
	{
		return false;
	}
	if (const AZPlayerCharacter* Pc = Cast<AZPlayerCharacter>(P))
	{
		if (!Pc->IsAlive())
		{
			return false;
		}
	}
	if (D < 1.4f)
	{
		return true;                            // tout contre lui : il le sent
	}
	const AZPlayerCharacter* Pc = Cast<AZPlayerCharacter>(P);
	const bool bLamp = Pc && Pc->bTorchOn && Pc->Battery > 0.f;
	float Far = SeeFar * (bLamp ? 1.7f : 1.f) * (AlertT > 0.f ? 1.25f : 1.f);
	if (!Spawn.Pose.IsNone())
	{
		Far *= 0.55f;                           // absorbé (le mur) : il ne remarque que ce qui est près
	}
	if (D > Far)
	{
		return false;
	}
	const float C = FVector::DotProduct(GetActorForwardVector(), ToPlayer.GetSafeNormal2D());
	if (C < SeeCos - (AlertT > 0.f ? 0.24f : 0.f))
	{
		return false;
	}
	FHitResult H;
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZMBVue), false, this);
	Q.AddIgnoredActor(P);
	const FVector Eye = GetActorLocation() + FVector(0.f, 0.f, GetCapsuleComponent()->GetScaledCapsuleHalfHeight() * 0.75f);
	const FVector Head = P->GetPawnViewLocation();
	return !GetWorld()->LineTraceSingleByObjectType(H, Eye, Head, FCollisionObjectQueryParams(ECC_WorldStatic), Q);
}

void AZZombie::Spot()
{
	if (State != EZZombieState::Erre)
	{
		return;
	}
	State = EZZombieState::Chasse;
	AlertT = 0.f;
	Spawn.Pose = NAME_None;
	GroanT = FMath::FRandRange(2.5f, 4.f);
	StuckT = 0.f;
	Voice(TEXT("zrepere"));
	// ses voisins l'entendent et viennent voir
	if (UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
	{
		Pop->Noise(GetActorLocation(), 9.f, TEXT("cri"));
	}
}

void AZZombie::Alert(const FVector& Where, float Dur)
{
	AlertP = Where;
	AlertT = Dur;
	Spawn.Pose = NAME_None;
	ErreWait = 0.f;
}

void AZZombie::Wake(float Delay)
{
	if (State == EZZombieState::Endormi && WakeT < 0.f)
	{
		WakeT = Delay;
	}
}

void AZZombie::Hear(const FVector& Where, float Wd, float Range, FName Kind)
{
	if (State == EZZombieState::Mort)
	{
		return;
	}
	if (State == EZZombieState::Endormi)
	{
		// endormi : un coup de feu ou des pas le réveillent ; une bouteille, un cri : il va voir
		if (Kind == "leurre" || Kind == "cri")
		{
			State = EZZombieState::Erre;
			WakeT = -1.f;
			Home = GetActorLocation();
			Alert(Where, FMath::FRandRange(8.f, 12.f));
		}
		else if (Kind != "tir" || Wd < WakeShot)
		{
			Wake(FMath::FRandRange(0.05f, 0.4f) + Wd / 40.f);
		}
		return;
	}
	if (State == EZZombieState::Erre)
	{
		if (Kind == "pas" && AlertT > 0.f && FVector::Dist2D(Where, AlertP) < 200.f)
		{
			return;
		}
		Alert(Where, Kind != "pas" ? FMath::FRandRange(8.f, 12.f) : FMath::FRandRange(4.f, 6.f));
		if (Kind == "tir" && Wd < Range * 0.35f)
		{
			Spot();                              // un coup de feu tout près : il a compris d'où ça vient
		}
	}
}

void AZZombie::MoveTo(const FVector& Target, float SpeedMs, float Dt)
{
	UCharacterMovementComponent* Move = GetCharacterMovement();
	Move->MaxWalkSpeed = SpeedMs * 100.f;
	if (SpeedMs <= 0.01f)
	{
		return;
	}
	const FVector Me = GetActorLocation();
	RepathT -= Dt;
	if (RepathT <= 0.f || FVector::Dist2D(Target, PathGoal) > 150.f)
	{
		RepathT = FMath::FRandRange(0.4f, 0.7f);
		PathGoal = Target;
		Path.Reset();
		PathI = 0;
		if (UNavigationPath* NP = UNavigationSystemV1::FindPathToLocationSynchronously(this, Me, Target, this))
		{
			if (NP->IsValid() && NP->PathPoints.Num() > 1)
			{
				Path = NP->PathPoints;
				PathI = 1;
			}
		}
	}
	FVector To = Target;                          // pas de navmesh (ou pas de chemin) : tout droit
	while (Path.IsValidIndex(PathI))
	{
		if (FVector::Dist2D(Me, Path[PathI]) < 60.f && PathI < Path.Num() - 1)
		{
			++PathI;
			continue;
		}
		To = Path[PathI];
		break;
	}
	FVector Dir = To - Me;
	Dir.Z = 0.f;
	if (Dir.SizeSquared() > 1.f)
	{
		AddMovementInput(Dir.GetSafeNormal(), 1.f);
	}
}

void AZZombie::Tick(float Dt)
{
	Super::Tick(Dt);
	T += Dt;
	HitCd -= Dt;
	if (State == EZZombieState::Mort)
	{
		TickMort(Dt);
		return;
	}
	APawn* P = Player();
	if (!P)
	{
		return;
	}
	FVector ToPlayer = P->GetActorLocation() - GetActorLocation();
	ToPlayer.Z = 0.f;
	const float D = FMath::Max(ToPlayer.Size() / 100.f, 1e-4f);

	// loin et calme : il pense moins souvent (la ville entière est peuplée)
	SetActorTickInterval(IsCalm() && D > 50.f ? 0.4f : 0.f);

	Flinch -= Dt;
	StagT = FMath::Max(0.f, StagT - Dt);
	StagCd -= Dt;
	Stag = FMath::Max(0.f, Stag - MaxHp * 0.35f * Dt);

	if (State == EZZombieState::Endormi)
	{
		const AZPlayerCharacter* Pc = Cast<AZPlayerCharacter>(P);
		if (WakeT < 0.f && D < ((Pc && Pc->bSprinting) ? 6.5f : 3.6f))
		{
			Wake(0.f);
		}
		if (WakeT >= 0.f)
		{
			WakeT -= Dt;
			if (WakeT <= 0.f)
			{
				State = EZZombieState::Chasse;
				GroanT = 0.f;
				if (UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
				{
					Pop->WakeNear(GetActorLocation(), 8.f);     // ses voisins se réveillent un peu après
				}
			}
		}
		PlayAnim(TEXT("idle"), true);
		return;
	}
	if (StagT > 0.f)
	{
		// il titube : repoussé dans le sens du coup, de moins en moins, avec un pas de travers
		const float E = StagT / StagDur;
		const FVector Side(-StagDir.Y * StagSide, StagDir.X * StagSide, 0.f);
		const FVector V = StagDir * 1.9f * E * E + Side * FMath::Sin((1.f - E) * UE_PI * 2.f) * 0.6f;
		GetCharacterMovement()->MaxWalkSpeed = FMath::Max(50.f, V.Size() * 100.f);
		AddMovementInput(V.GetSafeNormal(), 1.f);
	}
	else if (State == EZZombieState::Erre)
	{
		TickErre(Dt, D, ToPlayer);
	}
	else
	{
		TickChasse(Dt, D, ToPlayer);
	}

	// ses pas, tout près (on l'entend venir, surtout dans le dos)
	const float Spd = GetVelocity().Size2D() / 100.f;
	if (D < 10.f && Spd > 0.3f)
	{
		ZStep += Dt * Spd * 0.85f;
		if (ZStep >= 1.f)
		{
			ZStep -= 1.f;
			const bool bBehind = FVector::DotProduct(P->GetActorForwardVector(), -ToPlayer.GetSafeNormal2D()) < -0.2f;
			if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
			{
				Au->PlayAt(TEXT("step"), GetActorLocation() - FVector(0.f, 0.f, GetCapsuleComponent()->GetScaledCapsuleHalfHeight()),
					-21.f + (Spawn.bBrute ? 5.f : 0.f) + (bBehind ? 4.f : 0.f) + (1.f - D / 10.f) * 4.f);
			}
		}
	}

	// animation : repos, marche, course (vitesse de jeu réglée sur la vitesse réelle, pas de pieds qui glissent)
	if (State != EZZombieState::Attaque)
	{
		const bool bRun = Spawn.Kind == "run" && State == EZZombieState::Chasse && Anims.Contains(TEXT("run"));
		if (Spd < 0.15f)
		{
			PlayAnim(TEXT("idle"), true);
		}
		else
		{
			PlayAnim(bRun ? FName("run") : FName("walk"), true, FMath::Clamp(Spd / (bRun ? 1.6f : 0.9f), 0.3f, 2.5f));
		}
	}
}

void AZZombie::TickErre(float Dt, float D, const FVector& ToPlayer)
{
	LookT -= Dt;
	if (LookT <= 0.f)
	{
		LookT = FMath::FRandRange(0.15f, 0.3f);
		if (Sees(D, ToPlayer))
		{
			Spot();
			return;
		}
	}
	const float Walk = FMath::Min(Spawn.Speed, 1.05f);
	const FVector Me = GetActorLocation();
	if (AlertT > 0.f)
	{
		AlertT -= Dt;
		if (FVector::Dist2D(Me, AlertP) > 130.f)
		{
			MoveTo(AlertP, Walk * 0.9f, Dt);
			FaceYaw(YawOf(GetVelocity()), 4.f, Dt);
		}
		else
		{
			AlertT = FMath::Min(AlertT, FMath::FRandRange(1.5f, 3.f));   // arrivé : il regarde autour un moment
			FaceYaw(GetActorRotation().Yaw + FMath::Sin(T * 1.3f) * 20.f, 0.8f, Dt);
		}
		if (AlertT <= 0.f)
		{
			Home = ErreTo = GetActorLocation();
			ErreWait = FMath::FRandRange(2.f, 5.f);
		}
	}
	else if (Spawn.Pose.IsNone())
	{
		if (FVector::Dist2D(Me, ErreTo) > 45.f && ErreGo < 7.f)
		{
			ErreGo += Dt;
			MoveTo(ErreTo, Walk * 0.42f, Dt);
			if (GetVelocity().Size2D() > 15.f)
			{
				FaceYaw(YawOf(GetVelocity()), 4.f, Dt);
			}
		}
		else
		{
			ErreWait -= Dt;
			if (ErreWait <= 0.f)
			{
				ErreWait = FMath::FRandRange(2.5f, 7.f);
				ErreGo = 0.f;
				// un petit trajet autour de sa place, là où l'on peut marcher
				const float Ang = FMath::FRandRange(0.f, UE_TWO_PI);
				const FVector C = Home + FVector(FMath::Cos(Ang), FMath::Sin(Ang), 0.f) * FMath::FRandRange(150.f, 550.f);
				FNavLocation Out;
				UNavigationSystemV1* Nav = FNavigationSystem::GetCurrent<UNavigationSystemV1>(GetWorld());
				ErreTo = (Nav && Nav->ProjectPointToNavigation(C, Out, FVector(100.f, 100.f, 200.f))) ? Out.Location : C;
			}
		}
	}
	// il grogne bas, de temps en temps (on l'entend avant de le voir)
	GroanT -= Dt;
	if (GroanT <= 0.f)
	{
		GroanT = FMath::FRandRange(5.f, 11.f);
		if (D < 30.f)
		{
			Voice(TEXT("groan"), -4.f);
		}
	}
}

void AZZombie::TickChasse(float Dt, float D, const FVector& ToPlayer)
{
	APawn* P = Player();
	AZPlayerCharacter* Pc = Cast<AZPlayerCharacter>(P);
	const bool bPlaying = Pc && Pc->IsAlive();
	const float Extra = Spawn.bBrute ? 0.15f : 0.f;
	float Sp = Spawn.Speed * (Flinch > 0.f ? 0.35f : 1.f);
	if (State == EZZombieState::Attaque)
	{
		Sp *= 0.2f;
	}
	if (!bPlaying && D < 2.5f)
	{
		Sp = 0.f;
	}
	const float Reach = Spawn.bBrute ? 0.85f : 0.72f;
	if (D > Reach)
	{
		MoveTo(P->GetActorLocation(), Sp, Dt);
	}
	else
	{
		GetCharacterMovement()->MaxWalkSpeed = 0.f;
	}

	// bloqué ? (moins de 0,5 m en 2,5 s alors qu'il est loin) : petit pas de côté, chemin refait
	StuckT += Dt;
	if (StuckT > 2.5f)
	{
		if (FVector::Dist2D(GetActorLocation(), LastPos) < 50.f && D > 2.f && Sp > 0.f)
		{
			RepathT = 0.f;
			LaunchCharacter(FVector(FMath::FRandRange(-1.f, 1.f), FMath::FRandRange(-1.f, 1.f), 0.f).GetSafeNormal() * 150.f, true, false);
		}
		StuckT = 0.f;
		LastPos = GetActorLocation();
	}

	// attaque : bras levés puis abattus, coup donné au milieu du geste
	if (bPlaying && StagT <= 0.f)
	{
		if (State == EZZombieState::Chasse && D < 1.25f + Extra)
		{
			State = EZZombieState::Attaque;
			Atk = 0.f;
			bAtkHit = false;
			Voice(TEXT("zatk"));
			if (bHasSkeleton && Anims.FindRef(TEXT("attack")))
			{
				CurAnim = NAME_None;
				PlayAnim(TEXT("attack"), false, Anims.FindRef(TEXT("attack"))->GetPlayLength() / AtkLen);
			}
		}
		if (State == EZZombieState::Attaque)
		{
			Atk += Dt;
			if (!bAtkHit && Atk > AtkAt)
			{
				bAtkHit = true;
				if (D < 1.55f + Extra * 1.3f)
				{
					UGameplayStatics::ApplyDamage(P, BaseDamage * Spawn.DmgK, GetController(), this, nullptr);
					Voice(TEXT("zhit"));
				}
			}
			if (Atk > AtkLen)
			{
				State = EZZombieState::Chasse;
			}
		}
	}
	else if (State == EZZombieState::Attaque)
	{
		State = EZZombieState::Chasse;
	}

	// grognements
	GroanT -= Dt;
	if (GroanT <= 0.f)
	{
		GroanT = FMath::FRandRange(2.5f, 6.5f);
		if (State != EZZombieState::Attaque)
		{
			Voice(Spawn.Kind == "run" ? FName("zrun") : FName("groan"));
		}
	}
	// il se tourne vers là où il marche ; de près (ou en frappant), vers le joueur
	const float Spd = GetVelocity().Size2D() / 100.f;
	const bool bFacePlayer = State == EZZombieState::Attaque || D < 2.2f || Spd < 0.15f;
	FaceYaw(bFacePlayer ? YawOf(ToPlayer) : YawOf(GetVelocity()), Spawn.Kind == "run" ? 9.f : 6.f, Dt);
}

float AZZombie::TakeDamage(float Damage, const FDamageEvent& DamageEvent, AController* EventInstigator, AActor* DamageCauser)
{
	if (State == EZZombieState::Mort || Damage <= 0.f)
	{
		return 0.f;
	}
	const float Dmg = Super::TakeDamage(Damage, DamageEvent, EventInstigator, DamageCauser);
	FVector Pt = GetActorLocation();
	FVector Dir = DamageCauser ? (GetActorLocation() - DamageCauser->GetActorLocation()).GetSafeNormal2D() : FVector::ZeroVector;
	const FHitResult* Hit = nullptr;
	bool bHead = false;
	if (DamageEvent.IsOfType(FPointDamageEvent::ClassID))
	{
		const FPointDamageEvent& PE = static_cast<const FPointDamageEvent&>(DamageEvent);
		Hit = &PE.HitInfo;
		Pt = PE.HitInfo.ImpactPoint;
		Dir = PE.ShotDirection.GetSafeNormal();
		const float Top = GetActorLocation().Z + GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
		bHead = PE.HitInfo.BoneName.ToString().Contains(TEXT("head"), ESearchCase::IgnoreCase) || Pt.Z > Top - 26.f * Scale();
	}
	Hp -= Dmg;
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->PlayAt(bHead ? FName("flesh_head") : FName("flesh"), Pt, -2.f);
	}
	if (Hp <= 0.f)
	{
		Die(bHead, Dir * FMath::Clamp(Dmg / 28.f, 1.4f, 5.5f), Hit);
		return Dmg;
	}
	// touché : il se réveille, il a compris
	if (State == EZZombieState::Endormi)
	{
		Wake(0.f);
	}
	if (State == EZZombieState::Erre)
	{
		Spot();
	}
	Flinch = 0.16f;
	// il titube : un tir à la tête, ou beaucoup de dégâts d'un coup (chevrotine, gros calibre, rafale serrée)
	Stag += Dmg * (bHead ? 1.8f : 1.f);
	const float Seuil = MaxHp * (Spawn.bBrute ? 0.5f : 0.3f);
	if (StagCd <= 0.f && StagT <= 0.f && (Stag >= Seuil || (bHead && Dmg > MaxHp * 0.12f)))
	{
		StagDir = Dir.GetSafeNormal2D();
		StagDur = Spawn.bBrute ? FMath::FRandRange(0.42f, 0.55f) : FMath::FRandRange(0.6f, 0.85f);
		StagT = StagDur;
		StagCd = StagDur + 1.1f;
		Stag = 0.f;
		StagSide = FMath::FRand() < 0.5f ? -1.f : 1.f;
		if (State == EZZombieState::Attaque)
		{
			State = EZZombieState::Chasse;
		}
		Voice(TEXT("zatk"));
	}
	// dans les jambes : il finit par boiter (plus lent, ne court plus)
	const float Feet = GetActorLocation().Z - GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
	if (!bLame && !bHead && Pt.Z - Feet < Spawn.Height * 100.f * 0.46f)
	{
		LegDmg += Dmg;
		if (LegDmg > MaxHp * 0.4f)
		{
			bLame = true;
			Spawn.Speed *= 0.62f;
			if (Spawn.Kind == "run")
			{
				Spawn.Kind = "jog";
			}
		}
	}
	return Dmg;
}

void AZZombie::Die(bool bHead, const FVector& Push, const FHitResult* Hit)
{
	State = EZZombieState::Mort;
	T = 0.f;
	DeadT = 0.f;
	SetActorTickInterval(0.f);
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->PlayAt(TEXT("zdie"), GetActorLocation(), -3.f);
	}
	if (AController* C = GetController())
	{
		C->UnPossess();
	}
	GetCharacterMovement()->DisableMovement();
	GetCapsuleComponent()->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	USkeletalMeshComponent* M = GetMesh();
	if (bHasSkeleton && M->GetPhysicsAsset())
	{
		// ragdoll : le corps part dans le sens du coup (plus fort pour une grosse arme)
		M->SetCollisionProfileName(TEXT("Ragdoll"));
		M->SetCollisionResponseToChannel(BalleChannel, ECR_Ignore);
		M->SetSimulatePhysics(true);
		M->WakeAllRigidBodies();
		const FName Bone = (Hit && !Hit->BoneName.IsNone()) ? Hit->BoneName : NAME_None;
		M->SetAllPhysicsLinearVelocity(Push * 100.f * 0.5f);      // tout le corps part un peu
		M->AddImpulse(Push * 100.f, Bone, true);                  // l'endroit touché, plus fort (changement de vitesse)
		if (bHead)
		{
			// tir à la tête : la tête n'est plus là (le sang et les morceaux : Niagara, lot U11)
			for (int32 i = 0; i < M->GetNumBones(); ++i)
			{
				const FName B = M->GetBoneName(i);
				if (B.ToString().EndsWith(TEXT("head"), ESearchCase::IgnoreCase))
				{
					M->HideBoneByName(B, EPhysBodyOp::PBO_None);
					break;
				}
			}
		}
	}
	else if (bHasSkeleton && Anims.Contains(TEXT("death")))
	{
		CurAnim = NAME_None;
		PlayAnim(TEXT("death"), false, 1.6f);
	}
	if (UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
	{
		Pop->OnDeath(this, bHead);
	}
}

void AZZombie::TickMort(float Dt)
{
	DeadT += Dt;
	if (Placeholder)
	{
		// repère sans squelette : il bascule en 0,6 s
		const float K = FMath::SmoothStep(0.f, 1.f, FMath::Min(1.f, DeadT / 0.6f));
		Placeholder->SetRelativeRotation(FRotator(0.f, 0.f, FallSign * 88.f * K));
		const float Half = GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
		const float R = GetCapsuleComponent()->GetScaledCapsuleRadius();
		Placeholder->SetRelativeLocation(FVector(0.f, -FallSign * Half * K, -(Half - R) * K));
	}
	if (DeadT > CorpseT)
	{
		AddActorWorldOffset(FVector(0.f, 0.f, -30.f * Dt));     // il s'enfonce dans le sol
		if (bHasSkeleton && GetMesh()->IsSimulatingPhysics())
		{
			GetMesh()->SetSimulatePhysics(false);
		}
	}
	if (DeadT > CorpseT + 2.5f)
	{
		Destroy();
	}
}
