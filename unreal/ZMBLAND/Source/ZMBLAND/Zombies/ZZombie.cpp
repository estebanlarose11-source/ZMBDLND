#include "Zombies/ZZombie.h"
#include "Net/UnrealNetwork.h"
#include "ZSurvie.h"
#include "Core/ZPlayerController.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Monde/ZSearchSpot.h"
#include "EngineUtils.h"
#include "GameFramework/PlayerController.h"
#include "Components/SpotLightComponent.h"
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
#include "ZEntraide.h"
#include "PhysicsEngine/PhysicsAsset.h"

namespace
{
	constexpr float CorpseT = 25.f;     // le corps reste ce temps-là
	constexpr float WakeShot = 24.f;    // un coup de feu à moins de ça le réveille
	constexpr ECollisionChannel BalleChannel = ECC_GameTraceChannel1;

	/** Yaw Unreal (degrés) d'une direction au sol. */
	float YawOf(const FVector& V) { return FMath::RadiansToDegrees(FMath::Atan2(V.Y, V.X)); }

	// Les squelettes glTF n'ont pas tous le même axe avant. Le côté droit
	// du personnage doit être +Y local, quelle que soit la pose de marche.
	float FacingOffset(const USkeletalMesh* Asset)
	{
		const FReferenceSkeleton& RefSkeleton = Asset->GetRefSkeleton();
		const auto& Pose = RefSkeleton.GetRefBonePose();
		auto FindArm = [&](const TCHAR* Side, FVector& Result)
		{
			for (int32 I=0; I<Pose.Num(); ++I)
			{
				if (!RefSkeleton.GetBoneName(I).ToString().Contains(Side)) continue;
				Result = FVector::ZeroVector;
				for (int32 J=I; J!=INDEX_NONE; J=RefSkeleton.GetParentIndex(J))
					Result = Pose[J].TransformPosition(Result);
				return true;
			}
			return false;
		};
		FVector Left, Right;
		if (!FindArm(TEXT("LeftArm"), Left) || !FindArm(TEXT("RightArm"), Right)
			|| FVector::Dist2D(Left, Right)<1.) return 0.f;
		return FRotator::NormalizeAxis(90.f-YawOf(Right-Left));
	}
}

AZZombie::AZZombie()
{
    bReplicates = true;
    SetReplicateMovement(true);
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
	M->SetCollisionEnabled(ECollisionEnabled::NoCollision);    // capsule de repli sans physique adaptée
	M->SetCollisionResponseToChannel(BalleChannel, ECR_Ignore);
	M->VisibilityBasedAnimTickOption = EVisibilityBasedAnimTickOption::OnlyTickPoseWhenRendered;

	UCharacterMovementComponent* Move = GetCharacterMovement();
	Move->bOrientRotationToMovement = false;
	Move->MaxAcceleration = 435.f;
	Move->BrakingDecelerationWalking = 600.f;
	Move->bUseRVOAvoidance = true;          // ils s'écartent les uns des autres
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
	const float K = Scale() * (GetNetMode() == NM_Standalone ? FMath::FRandRange(0.95f, 1.05f) : 1.f);
	GaitPhase = FMath::FRandRange(0.f, 2.f * UE_PI);
	StrideScale = K / Scale();
	ZStep = GaitPhase / (2.f * UE_PI);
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
		const float Offset = FacingOffset(Sk);
		GetMesh()->SetRelativeRotation(FRotator(0.f,Offset,0.f));
		UE_LOG(LogZMB,Verbose,TEXT("Orientation %s %.1f"),*Sk->GetName(),Offset);
		// Réserver les impacts précis aux squelettes avec tête, tronc et membres.
		USkeletalMeshComponent* Corps = GetMesh();
		bool Tete = false, Tronc = false, Bras = false, Jambe = false;
		if (Corps->GetPhysicsAsset())
		{
			for (int32 I = 0; I < Corps->GetNumBones(); ++I)
			{
				const FName Os = Corps->GetBoneName(I);
				if (Corps->GetPhysicsAsset()->FindBodyIndex(Os) == INDEX_NONE) continue;
				const FString Nom = Os.ToString().ToLower();
				Tete |= Nom.Contains(TEXT("head"));
				Tronc |= Nom.Contains(TEXT("spine")) || Nom.Contains(TEXT("chest"));
				Bras |= Nom.Contains(TEXT("upperarm")) || Nom.Contains(TEXT("lowerarm"));
				Jambe |= Nom.Contains(TEXT("thigh")) || Nom.Contains(TEXT("calf"));
			}
			if (Tete && Tronc && Bras && Jambe)
			{
				Corps->SetCollisionResponseToAllChannels(ECR_Ignore);
				Corps->SetCollisionResponseToChannel(BalleChannel, ECR_Overlap);
				Corps->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
				GetCapsuleComponent()->SetCollisionResponseToChannel(BalleChannel, ECR_Ignore);
			}
		}
		// les modèles du registre ont les pieds à l'origine, face à +X (ASSETS-UE5.md)
		GetMesh()->SetRelativeLocation(FVector(0.f, 0.f, -Half));
		GetMesh()->SetRelativeScale3D(FVector(K / Scale()));   // le modèle est livré à sa vraie taille ; ±5 % chacun
		for (const TCHAR* Key : {TEXT("idle"), TEXT("walk"), TEXT("run"), TEXT("attack"), TEXT("death"), TEXT("coup"),
			TEXT("saisie"), TEXT("chute"), TEXT("ramper"), TEXT("devorer")})
		{
			if (UAnimSequenceBase* O = A->ZombieAnim(Spawn.Type, FName(Key), Sk))
			{
				Anims.Add(FName(Key), O);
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

	if (!HasAuthority()) return;
    SetActorRotation(FRotator(0.f, 90.f - FMath::RadiansToDegrees(Spawn.Yaw), 0.f));   // repère carte (sin, cos) -> Unreal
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
		// tourné vers le mur le plus proche, tout contre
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
	if (Spawn.Variante=="rampant" && Anims.Contains("ramper"))
	{
		bCrawl=true;
		Spawn.Speed=.3f;
		Spawn.Kind="walk";
		EndFall();
	}
}

APawn* AZZombie::Player() const
{
	APawn* Closest = UGameplayStatics::GetPlayerPawn(this, 0);
    if (GetNetMode() != NM_ListenServer) return Closest;
    double Best = TNumericLimits<double>::Max();
    for (auto It = GetWorld()->GetPlayerControllerIterator(); It; ++It)
    {
        APlayerController* PC = It->Get();
        auto* Candidate = PC ? Cast<AZPlayerCharacter>(PC->GetPawn()) : nullptr;
        if (!Candidate || !Candidate->IsAlive()) continue;
        const double D = FVector::DistSquared(Candidate->GetActorLocation(), GetActorLocation());
        if (D < Best) { Best = D; Closest = Candidate; }
    }
    return Closest;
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
		if (bLoop && (Key == "walk" || Key == "run" || Key == "idle"))
		{
			GetMesh()->SetPosition((*A)->GetPlayLength() * (GaitPhase / (2.f * UE_PI)), false);
		}
	}
	GetMesh()->SetPlayRate(Rate);
}

bool AZZombie::PlayOnce(FName Key, float Dur)
{
	UAnimSequenceBase* A = bHasSkeleton ? Anims.FindRef(Key).Get() : nullptr;
	if (!A || Dur <= 0.f)
	{
		return false;
	}
	CurAnim = NAME_None;                          // repart du début même si c'était déjà elle
	PlayAnim(Key, false, A->GetPlayLength() / Dur);
	LockT = Dur;
	return true;
}

FName AZZombie::ClipMort() const
{
	// hazmat n'a pas d'animation de mort : il s'effondre avec « chute » au lieu de rester debout
	return Anims.Contains(TEXT("death")) ? FName("death") : FName("chute");
}

void AZZombie::StartCrawl()
{
	// il s'effondre sur place (1,5 s), puis rampe : 0,3 m/s, ne court plus, ne titube plus
	bCrawl = true;
	State = State == EZZombieState::Attaque ? EZZombieState::Chasse : State;
	StagT = 0.f;
	FallT = 1.5f;
	PlayOnce(TEXT("chute"), FallT);
	Spawn.Speed = 0.3f;
	Spawn.Kind = "walk";
	Spawn.Pose = NAME_None;
	Voice(TEXT("zatk"));
}

void AZZombie::EndFall()
{
	// couché : la capsule devient une boule à la hauteur du bassin ; les pieds du modèle restent au sol
	FallT = -1.f;
	UCapsuleComponent* Cap = GetCapsuleComponent();
	const float R = Cap->GetUnscaledCapsuleRadius();
	Cap->SetCapsuleHalfHeight(R);
	GetMesh()->SetRelativeLocation(FVector(0.f, 0.f, -R));
	GetCharacterMovement()->MaxWalkSpeed = Spawn.Speed * 100.f;
}

void AZZombie::FaceYaw(float WantDeg, float Rate, float Dt)
{
	FRotator R = GetActorRotation();
	R.Yaw += FMath::FindDeltaAngleDegrees(R.Yaw, WantDeg) * (1.f - FMath::Exp(-Dt * Rate));
	SetActorRotation(R);
}

bool AZZombie::LibreVers(const APawn* Cible) const
{
	if (!Cible) return false;
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZMBVue), false, this);
	Q.AddIgnoredActor(Cible);
	const FVector Eye = GetActorLocation() + FVector(0., 0., GetCapsuleComponent()->GetScaledCapsuleHalfHeight() * 0.75);
	return !GetWorld()->LineTraceTestByChannel(Eye, Cible->GetPawnViewLocation(), ECC_Visibility, Q);
}

bool AZZombie::EclairePar(const APawn* Cible) const
{
	const AZPlayerCharacter* Pc = Cast<AZPlayerCharacter>(Cible);
	if (!Pc || !Pc->IsAlive() || !Pc->bTorchOn || Pc->Battery <= 0.f || !Pc->Torch || !Pc->Torch->IsVisible()) return false;
	const USpotLightComponent* Lampe = Pc->Torch.Get();
	const FVector Rayon = GetActorLocation() - Lampe->GetComponentLocation();
	return ZFurtivite::DansCone(Rayon.SizeSquared(), Lampe->AttenuationRadius,
		FVector::DotProduct(Lampe->GetForwardVector(), Rayon.GetSafeNormal()),
		FMath::Cos(FMath::DegreesToRadians(Lampe->OuterConeAngle)));
}

bool AZZombie::Sees(float D, const FVector& ToPlayer) const
{
	const APawn* P = Player();
	const AZPlayerCharacter* Pc = Cast<AZPlayerCharacter>(P);
	if (!P || (Pc && !Pc->IsAlive()) || D > 28.f) return false;
	const float C = FVector::DotProduct(GetActorForwardVector(), ToPlayer.GetSafeNormal2D());
	return ZFurtivite::Repere(D, C, EclairePar(P), AlertT > 0.f, !Spawn.Pose.IsNone()) && LibreVers(P);
}

void AZZombie::Spot()
{
	if (State != EZZombieState::Erre)
	{
		return;
	}
	State = EZZombieState::Chasse;
	// il sait où était le joueur à cet instant (vu, ou touché par une balle venue de là, même à travers un mur) :
	// sans ligne de vue au premier contrôle, il y va puis cherche, au lieu de renoncer tout de suite
	Suivi = {};
	Suivi.Observer(true, 0.f);
	if (const APawn* Pj = Player())
	{
		DerniereVue = Pj->GetActorLocation();
	}
	ControleVue = 0.f;
	AlertT = 0.f;
	Spawn.Pose = NAME_None;
	GroanT = FMath::FRandRange(2.5f, 4.f);
	StuckT = 0.f;
	Voice(TEXT("zrepere"));
	// ses voisins l'entendent et viennent voir
	if (UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
	{
		const bool Hurle=Spawn.Variante=="hurleur" && GetWorld()->GetTimeSeconds()>=CriPret;
		if (Hurle)
		{
			CriPret=GetWorld()->GetTimeSeconds()+25.f;
			Voice("zatk");
		}
		Pop->Noise(GetActorLocation(), Hurle ? 38.f : 9.f, TEXT("cri"));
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
	if (State == EZZombieState::Chasse && !ContactVisuel && Suivi.Connu)
	{
		// Pendant la perte de vue, un son donne un lieu précis, pas une cible mobile.
		DerniereVue = Where;
		RepathT = 0.f;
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
			Alert(Where, ZFurtivite::DureeRecherche(Wd, FMath::Min(Spawn.Speed, 1.05f) * 0.9f));
		}
		else if (Kind != "tir" || Wd < WakeShot)
		{
			DerniereVue = Where;
			Suivi.Observer(true, 0.f);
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
		const float Recherche = ZFurtivite::DureeRecherche(Wd, FMath::Min(Spawn.Speed, 1.05f) * 0.9f);
		Alert(Where, Kind != "pas" ? Recherche : FMath::FRandRange(4.f, 6.f));
		if (Kind == "tir" && Wd < Range * 0.35f && LibreVers(Player()))
		{
			Spot();                              // un coup de feu tout près : il a compris d'où ça vient
		}
	}
}

void AZZombie::MoveTo(const FVector& Target, float SpeedMs, float Dt)
{
	UCharacterMovementComponent* Move = GetCharacterMovement();
	// Le côté blessé ne pousse pas aussi fort. Le cycle suit la distance réellement parcourue.
	const float Limp = bCrawl || SpeedMs > 1.85f ? 0.f : (bLame ? .24f : .115f);
	const float Drive = 1.f + Limp * FMath::Sin(GaitPhase);
	Move->MaxWalkSpeed = SpeedMs * 100.f * Drive;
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
		const FVector Forward = Dir.GetSafeNormal();
		const float Align = FVector::DotProduct(Forward, GetActorForwardVector());
		Move->MaxWalkSpeed *= FMath::Clamp(.7f + .55f*Align, .3f, 1.f);
		const FVector Side(-Forward.Y, Forward.X, 0.);
		const float Sway = .5f*Limp*FMath::Cos(GaitPhase);
		AddMovementInput((Forward + Side*(Sway + SideStep)).GetSafeNormal(), 1.f);
	}
}

void AZZombie::Tick(float Dt)
{
	Super::Tick(Dt);
	if (const auto* Local = Cast<AZPlayerController>(GetWorld()->GetFirstPlayerController()); Local && Local->IsPrologue()) return;
    if (!HasAuthority())
    {
        if (IsDead())
        {
            SetActorEnableCollision(false);
            PlayAnim(ClipMort(), false);
            if (!Anims.Contains(ClipMort())) SetActorHiddenInGame(true);
        }
        else if (State == EZZombieState::Attaque) PlayAnim(TEXT("attack"), true);
        else PlayAnim(GetVelocity().SizeSquared2D() > 100. ? FName("walk") : FName("idle"), true);
        return;
    }
	SideStep = FMath::FInterpConstantTo(SideStep, 0.f, Dt, 3.f);
	T += Dt;
	HitCd -= Dt;
	if (State == EZZombieState::Mort)
	{
		// Six secondes de danger autour du corps, sans traverser les murs.
		if (Spawn.Variante=="gonfle" && T<6.f && T>=ProchaineToux)
		{
			ProchaineToux=T+1.f;
			APawn* Cible=Player();
			if (Cible && FVector::Dist(Cible->GetActorLocation(),GetActorLocation())<320 && LibreVers(Cible))
			{
				UGameplayStatics::ApplyDamage(Cible,3.f,nullptr,nullptr,nullptr);
				if (auto* Victime=Cast<AZPlayerCharacter>(Cible)) Victime->Say(TEXT("AIR IRRESPIRABLE · ÉLOIGNEZ-VOUS DU CORPS"));
			}
		}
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
	LockT = FMath::Max(0.f, LockT - Dt);
	if (FallT > 0.f)
	{
		// il s'effondre : immobile jusqu'au sol
		GetCharacterMovement()->MaxWalkSpeed = 0.f;
		FallT -= Dt;
		if (FallT <= 0.f)
		{
			EndFall();
		}
		return;
	}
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
		if (RotationChoc != 0.f)
			AddActorWorldRotation(FRotator(0., RotationChoc * FMath::Min(Dt / StagDur, 1.f), 0.));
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
	SmoothedSpeed = FMath::Lerp(SmoothedSpeed, Spd, 1.f-FMath::Exp(-Dt*12.f));
	const float Stride = StrideScale * (Spd > 1.85f ? 1.95f : 1.13f);
	GaitPhase = FMath::Fmod(GaitPhase + 2.f*UE_PI*Dt*Spd/Stride, 2.f*UE_PI);
	if (D < 10.f && Spd > 0.3f && !bCrawl)
	{
		ZStep += 2.f * Dt * Spd / Stride;
		if (ZStep >= 1.f)
		{
			ZStep = FMath::Fmod(ZStep, 1.f);
			const bool bBehind = FVector::DotProduct(P->GetActorForwardVector(), -ToPlayer.GetSafeNormal2D()) < -0.2f;
			if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
			{
				Au->PlayAt(TEXT("step"), GetActorLocation() - FVector(0.f, 0.f, GetCapsuleComponent()->GetScaledCapsuleHalfHeight()),
					-21.f + (Spawn.bBrute ? 5.f : 0.f) + (bBehind ? 4.f : 0.f) + (1.f - D / 10.f) * 4.f);
			}
		}
	}

	// animation : repos, marche, course (vitesse de jeu réglée sur la vitesse réelle, pas de pieds qui glissent)
	if (LockT > 0.f)
	{
		// coup reçu ou chute : on la laisse finir
	}
	else if (bCrawl)
	{
		// il rampe, même en frappant (il agrippe les chevilles) ; à l'arrêt, le geste ralentit sans s'arrêter tout à fait
		PlayAnim(TEXT("ramper"), true, Spd < 0.05f ? 0.2f : FMath::Clamp(Spd / 0.3f, 0.3f, 1.6f));
	}
	else if (State != EZZombieState::Attaque)
	{
		const bool bRun = State == EZZombieState::Chasse && SmoothedSpeed > (CurAnim == "run" ? 1.55f : 1.85f) && Anims.Contains(TEXT("run"));
		const bool bStill = SmoothedSpeed < (CurAnim == "idle" ? .19f : .085f);
		if (bStill && Spawn.Pose == "repas" && State == EZZombieState::Erre && Anims.Contains(TEXT("devorer")))
		{
			PlayAnim(TEXT("devorer"), true);
		}
		else if (bStill)
		{
			PlayAnim(TEXT("idle"), true);
		}
		else
		{
			const FName Clip = bRun ? FName("run") : FName("walk");
			if (const UAnimSequenceBase* Cycle = Anims.FindRef(Clip).Get())
			{
				const float Distance = StrideScale * (bRun ? 1.95f : 1.13f);
				PlayAnim(Clip, true, FMath::Clamp(SmoothedSpeed * Cycle->GetPlayLength() / Distance, .32f, 2.15f));
			}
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
		// Un faisceau dans le dos attire l’attention sans déclencher une poursuite immédiate.
		const APawn* Source = Player();
		if (D <= 18.f && EclairePar(Source) && LibreVers(Source))
		{
			Alert(Source->GetActorLocation(), 5.f);
			FaceYaw(YawOf(ToPlayer), 5.f, Dt);
		}
	}
	const float Walk = FMath::Min(Spawn.Speed, 1.05f);
	const FVector Me = GetActorLocation();
	if (Spawn.Variante=="patrouille" && AlertT<=0.f)
	{
		// Même horloge pour le groupe. Les alertes et la poursuite restent prioritaires.
		static const FVector Etapes[]={FVector(725,9552,0),FVector(1037,8664,0),FVector(2373,8175,0),FVector(1037,8664,0)};
		const int32 Phase=int32(GetWorld()->GetTimeSeconds()/23.f)%4;
		const FVector But=Etapes[Phase]+FVector(0,145*(Spawn.Rang-1),Me.Z);
		if(FVector::Dist2D(Me,But)>100)
		{
			MoveTo(But,Walk*.85f,Dt);
			FaceYaw(YawOf(GetVelocity()),4.f,Dt);
		}
		return;
	}
	if (!bEatChecked)
	{
		// un corps tout près de sa place : souvent, il est penché dessus (une fois, au premier passage)
		bEatChecked = true;
		if (AlertT <= 0.f && Spawn.Pose.IsNone() && !Spawn.bBrute && !bCrawl && Anims.Contains(TEXT("devorer")) && FMath::FRand() < 0.7f)
		{
			float Best = 300.f;
			for (TActorIterator<AZCorpse> It(GetWorld()); It; ++It)
			{
				const float Dd = FVector::Dist2D(It->GetActorLocation(), Home);
				if (Dd < Best && FMath::Abs(It->GetActorLocation().Z - Home.Z) < 180.f)
				{
					Best = Dd;
					EatAt = It->GetActorLocation();
					Spawn.Pose = "repas";
				}
			}
		}
	}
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
	else if (Spawn.Pose == "repas")
	{
		// à genoux contre le corps, tourné vers lui
		const FVector To = EatAt - Me;
		if (To.Size2D() > 75.f && ErreGo < 7.f)
		{
			ErreGo += Dt;
			MoveTo(EatAt - To.GetSafeNormal2D() * 60.f, Walk * 0.42f, Dt);
		}
		else
		{
			GetCharacterMovement()->MaxWalkSpeed = 0.f;
		}
		FaceYaw(YawOf(To), 3.f, Dt);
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
	// La poursuite conserve une position fixe entre deux observations.
	ControleVue -= Dt;
	if (ControleVue <= 0.f)
	{
		ControleVue = FMath::FRandRange(0.18f, 0.28f);
		ContactVisuel = bPlaying && D < 35.f && LibreVers(P);
		if (ContactVisuel) DerniereVue = P->GetActorLocation();
	}
	Suivi.Observer(ContactVisuel, Dt);
	if (Suivi.Chercher())
	{
		State = EZZombieState::Erre;
		Alert(Suivi.Connu ? DerniereVue : GetActorLocation(), 6.f);
		Suivi = {};
		ControleVue = 0.f;
		RepathT = 0.f;
		return;
	}
	if (!ContactVisuel)
	{
		State = EZZombieState::Chasse;
		const FVector Vers = DerniereVue - GetActorLocation();
		if (Vers.Size2D() > 90.f) MoveTo(DerniereVue, Spawn.Speed, Dt);
		else GetCharacterMovement()->MaxWalkSpeed = 0.f;
		if (Vers.Size2D() > 10.f) FaceYaw(YawOf(Vers), 5.f, Dt);
		return;
	}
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
	const float Reach = bCrawl ? 0.6f : (Spawn.bBrute ? 0.85f : 0.72f);
	if (D > Reach)
	{
		MoveTo(DerniereVue, Sp, Dt);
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
			SideStep = FMath::RandBool() ? 1.7f : -1.7f;
		}
		StuckT = 0.f;
		LastPos = GetActorLocation();
	}

	// attaque : bras levés puis abattus, coup donné au milieu du geste
	if (bPlaying && StagT <= 0.f && LockT <= 0.f)
	{
		if (State == EZZombieState::Chasse && D < (bCrawl ? 0.95f : 1.25f + Extra))
		{
			State = EZZombieState::Attaque;
			Atk = 0.f;
			bAtkHit = false;
			Voice(TEXT("zatk"));
			CurAtkLen = AtkLen;
			CurAtkAt = AtkAt;
			CurAtkK = BrasPerdu ? .65f : 1.f;
			if (bCrawl)
			{
				// par terre : il agrippe une cheville et mord, plus lentement, moins fort
				CurAtkLen = 1.4f;
				CurAtkAt = 0.75f;
				CurAtkK = BrasPerdu ? .39f : .6f;
			}
			else if (!BrasPerdu && !Spawn.bBrute && Anims.Contains(TEXT("saisie")) && FMath::FRand() < 0.35f)
			{
				// il agrippe : les bras tendus se referment (geste plus long, la prise au milieu)
				CurAtkLen = 1.5f;
				CurAtkAt = 0.62f;
				CurAnim = NAME_None;
				PlayAnim(TEXT("saisie"), false, Anims.FindRef(TEXT("saisie"))->GetPlayLength() / CurAtkLen);
			}
			else if (bHasSkeleton && Anims.FindRef(TEXT("attack")))
			{
				CurAnim = NAME_None;
				PlayAnim(TEXT("attack"), false, Anims.FindRef(TEXT("attack"))->GetPlayLength() / AtkLen);
			}
		}
		if (State == EZZombieState::Attaque)
		{
			Atk += Dt;
			if (!bAtkHit && Atk > CurAtkAt)
			{
				bAtkHit = true;
				if (D < (bCrawl ? 1.1f : 1.55f + Extra * 1.3f) && LibreVers(P))
				{
					UGameplayStatics::ApplyDamage(P, BaseDamage * Spawn.DmgK * CurAtkK, GetController(), this, nullptr);
					Voice(TEXT("zhit"));
				}
			}
			if (Atk > CurAtkLen)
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
		if (PE.HitInfo.BoneName.ToString().Contains(TEXT("head"), ESearchCase::IgnoreCase))
		{
			bHead = true;
		}
		else if (!PE.HitInfo.BoneName.IsNone())
		{
			bHead = false;  // un bras levé ne devient pas une tête
		}
		else if (bCrawl)
		{
			// couché, la tête est devant lui
			bHead = FVector::DotProduct(Pt - GetActorLocation(), GetActorForwardVector()) > GetCapsuleComponent()->GetScaledCapsuleRadius() * 0.6f;
		}
		else
		{
			bHead = Pt.Z > Top - 26.f * Scale();
		}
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
	const FVector LocalHit = GetActorTransform().InverseTransformPosition(Pt);
	const FString OsChoc = Hit ? Hit->BoneName.ToString().ToLower() : FString();
	const double Taille = GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
	const double Hauteur = (LocalHit.Z / FMath::Max(Taille,1.) + 1.) * .5;
	const bool Approx = Hit && Hit->BoneName.IsNone();
	const bool Epaule = OsChoc.Contains(TEXT("upperarm")) || OsChoc.Contains(TEXT("clavicle")) ||
		(Approx && Hauteur > .66 && Hauteur < .84 && FMath::Abs(LocalHit.Y) > 12.);
	const bool Genou = OsChoc.Contains(TEXT("calf")) || OsChoc.Contains(TEXT("thigh")) ||
		(Approx && Hauteur > .16 && Hauteur < .38);
	const int32 Choc = ZEntraide::Choc(Epaule,Genou,Dmg/FMath::Max(1.f,MaxHp),Spawn.bBrute);
	const float Seuil = MaxHp * (Spawn.bBrute ? 0.5f : 0.3f);
	if (!bCrawl && StagCd <= 0.f && StagT <= 0.f && (Choc || Stag >= Seuil || (bHead && Dmg > MaxHp * 0.12f)))
	{
		StagDir = Dir.GetSafeNormal2D();
		StagDur = Spawn.bBrute ? FMath::FRandRange(0.42f, 0.55f) : FMath::FRandRange(0.6f, 0.85f);
		if (Choc == 2) StagDur = .97f;
		RotationChoc = Choc == 1 ? (LocalHit.Y > 0. ? 32.f : -32.f) : 0.f;
		StagT = StagDur;
		StagCd = StagDur + 1.1f;
		Stag = 0.f;
		StagSide = Choc ? (LocalHit.Y > 0. ? -1.f : 1.f) : (FMath::FRand() < 0.5f ? -1.f : 1.f);
		if (State == EZZombieState::Attaque)
		{
			State = EZZombieState::Chasse;
		}
		PlayOnce(TEXT("coup"), StagDur);
		Voice(TEXT("zatk"));
	}
	else if (!bCrawl && StagT <= 0.f && LockT <= 0.f && State != EZZombieState::Attaque && Dmg > MaxHp * 0.15f)
	{
		PlayOnce(TEXT("coup"), 0.55f);          // gros impact sans tituber : le buste part en arrière, un instant
	}
	if (Hit && !Hit->BoneName.IsNone() && !bHead && !Spawn.bBrute && bHasSkeleton)
	{
		const FString Nom = Hit->BoneName.ToString().ToLower();
		const bool Bras = Nom.Contains(TEXT("upperarm")) || Nom.Contains(TEXT("lowerarm"));
		const bool Jambe = Nom.Contains(TEXT("thigh")) || Nom.Contains(TEXT("calf"));
		const bool PeutRamper = Anims.Contains(TEXT("chute")) && Anims.Contains(TEXT("ramper"));
		if (Bras || (Jambe && PeutRamper))
		{
			if (ZSurvie::Rupture(ImpactsMembres.FindOrAdd(Hit->BoneName), Dmg, MaxHp, Bras))
			{
				GetMesh()->HideBoneByName(Hit->BoneName, EPhysBodyOp::PBO_Term);
				if (Bras)
				{
					BrasPerdu = true;
					if (State == EZZombieState::Attaque) State = EZZombieState::Chasse;
				}
				else if (!bCrawl) StartCrawl();
			}
			return Dmg;
		}
		if (!Jambe) return Dmg;
	}
	// dans les jambes : il finit par boiter (plus lent, ne court plus)
	const float Feet = GetActorLocation().Z - GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
	if (!bCrawl && !bHead && Pt.Z - Feet < Spawn.Height * 100.f * 0.46f)
	{
		LegDmg += Dmg;
		// jambes brisées : il s'effondre et rampe (pas les brutes ni le Colosse, trop massifs ; il faut les animations)
		if (bLame && LegDmg > MaxHp * 0.75f && !Spawn.bBrute && Anims.Contains(TEXT("chute")) && Anims.Contains(TEXT("ramper")))
		{
			StartCrawl();
			return Dmg;
		}
		if (!bLame && LegDmg > MaxHp * 0.4f)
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
	// Les contraintes automatiques des squelettes importés deviennent instables
	// avec les grandes silhouettes. Jouer la chute sur le squelette de la victime.
	M->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (bHasSkeleton && bCrawl)
	{
		// Déjà au sol : il se fige là où il rampait. La chute de « death » part debout et le relèverait d'un coup.
		if (FallT <= 0.f) GetMesh()->SetPlayRate(0.f);
	}
	else if (bHasSkeleton)
	{
		CurAnim = NAME_None;
		PlayAnim(ClipMort(), false, Spawn.Type=="colosse" ? 1.f : 1.35f);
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

void AZZombie::GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const
{
    Super::GetLifetimeReplicatedProps(OutLifetimeProps);
    DOREPLIFETIME(AZZombie, Spawn);
    DOREPLIFETIME(AZZombie, State);
}
