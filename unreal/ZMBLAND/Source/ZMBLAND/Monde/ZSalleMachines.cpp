#include "Monde/ZSalleMachines.h"
#include "Monde/ZDoor.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Core/ZCoord.h"
#include "ZMBLAND.h"
#include "Components/AudioComponent.h"
#include "Components/SceneComponent.h"
#include "Components/SpotLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"

namespace
{
	// act2.gd : VALVES (place contre le mur, normale vers la salle), turbine, manomètres, gyrophares
	const FVector4 ValveDefs[3] = {FVector4(19.3, 2.5, 1.0, 0.0), FVector4(28.0, -2.7, 0.0, 1.0), FVector4(36.7, 11.0, -1.0, 0.0)};
	const FVector FlywheelMap(33.3, 2.6, 6.5);
	const FVector PanelMap(26.4, 1.35, 10.31);
	const FVector BeaconMap[3] = {FVector(24.9, 4.95, 6.5), FVector(30.9, 4.95, 6.5), FVector(28.0, 6.9, 15.4)};
	const FVector TurbineMap(27.9, 2.6, 6.5);

	/** Une couronne de NSeg segments (tore approché) de rayon R, section T, dans le plan Y-Z du composant. */
	void Ring(AActor* Owner, USceneComponent* Parent, const TCHAR* Prefix, float R, float T, int32 NSeg, UMaterialInterface* M)
	{
		const float Len = 2.f * PI * R / NSeg * 1.08f;
		for (int32 k = 0; k < NSeg; ++k)
		{
			const float A = 2.f * PI * k / NSeg;
			UStaticMeshComponent* C = ZMonde::Piece(Owner, Parent, FName(*FString::Printf(TEXT("%s%d"), Prefix, k)), FVector(T, Len, T),
				FVector(0.f, R * FMath::Cos(A), R * FMath::Sin(A)), M, false);
			C->SetRelativeRotation(FRotator(0.f, 0.f, FMath::RadiansToDegrees(A) + 90.f));
		}
	}

	AZPlayerCharacter* ThePlayer(const UObject* Ctx)
	{
		APlayerController* PC = Ctx->GetWorld() ? Ctx->GetWorld()->GetFirstPlayerController() : nullptr;
		return PC ? Cast<AZPlayerCharacter>(PC->GetPawn()) : nullptr;
	}
}

// ------------------------------------------------------------------ une vanne
AZVanne::AZVanne()
{
	PrimaryActorTick.bCanEverTick = true;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Vanne")));
	Wheel = CreateDefaultSubobject<USceneComponent>(TEXT("Volant"));
	Wheel->SetupAttachment(GetRootComponent());
	Lamp = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Temoin"));
	Lamp->SetupAttachment(GetRootComponent());
	Lamp->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Lamp->SetCastShadow(false);
}

void AZVanne::Setup(int32 InIndex, const FVector2D& At, const FVector2D& N)
{
	Index = InIndex;
	UseAt = At + N * 0.9;
	// l'acteur : au centre du volant, l'axe X vers la salle
	SetActorLocation(ZCoord::ToUE(At.X + N.X * 0.5, 1.3, At.Y + N.Y * 0.5));
	SetActorRotation(FRotator(0.f, FMath::RadiansToDegrees(FMath::Atan2(N.Y, N.X)), 0.f));
	// le volant : jante, 3 rayons, moyeu (act2.gd : tore 0,26–0,32 m, rayons de 0,58 m)
	UMaterialInterface* Red = ZMonde::Solid(this, FLinearColor(0.434f, 0.0176f, 0.0116f), 0.45f, 0.3f);
	Ring(this, Wheel, TEXT("Jante"), 0.29f, 0.05f, 16, Red);
	for (int32 s = 0; s < 3; ++s)
	{
		UStaticMeshComponent* C = ZMonde::Piece(this, Wheel, FName(*FString::Printf(TEXT("Rayon%d"), s)), FVector(0.04f, 0.04f, 0.58f), FVector::ZeroVector, Red, false);
		C->SetRelativeRotation(FRotator(0.f, 0.f, s * 60.f));
	}
	ZMonde::Piece(this, Wheel, TEXT("Moyeu"), FVector(0.12f, 0.1f, 0.1f), FVector::ZeroVector, Red, false);
	// la lampe témoin (act2.gd : à 0,45 m sur le côté, 1,85 m du sol), posée sur celle du décor
	LampRed = ZMonde::Solid(this, FLinearColor(1.f, 0.08f, 0.04f), 0.4f, 0.f, 8.f);
	LampGreen = ZMonde::Solid(this, FLinearColor(0.2f, 1.f, 0.35f), 0.4f, 0.f, 8.f);
	Lamp->SetStaticMesh(ZMonde::Cylinder());
	// repère de la vanne d'origine : x sur le côté (à droite en regardant le mur), z vers la salle
	const FVector2D Side(N.Y, -N.X);
	const FVector LampW = ZCoord::ToUE(At.X + Side.X * 0.45, 1.85, At.Y + Side.Y * 0.45);
	Lamp->SetWorldLocation(LampW);
	Lamp->SetWorldRotation(FRotator(90.f, GetActorRotation().Yaw, 0.f));
	Lamp->SetWorldScale3D(FVector(0.132f, 0.132f, 0.11f));
	Lamp->SetMaterial(0, LampRed);
	if (IsOpen())
	{
		Anim = 1.f;
		Lamp->SetMaterial(0, LampGreen);
	}
}

bool AZVanne::IsOpen() const
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	return Pr && (Pr->Valves & (1 << Index));
}

void AZVanne::BeginPlay()
{
	Super::BeginPlay();
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this)) M->Register(this);
}

void AZVanne::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this)) M->Unregister(this);
	Super::EndPlay(Reason);
}

void AZVanne::Tick(float Dt)
{
	Super::Tick(Dt);
	if (Anim > 0.f && Anim < 1.f)
	{
		Anim = FMath::Min(1.f, Anim + Dt / 1.4f);
		const float K = Anim * Anim * (3.f - 2.f * Anim);
		Wheel->SetRelativeRotation(FRotator(0.f, 0.f, -K * 720.f));
		if (Anim >= 1.f)
		{
			Lamp->SetMaterial(0, LampGreen);
		}
	}
}

float AZVanne::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P || IsOpen())
	{
		return -1.f;
	}
	const FVector Mp = ZCoord::ToMap(P->GetActorLocation());
	if (FMath::Abs(Mp.Y) > 3.) return -1.f;
	const float D = FVector2D::Distance(FVector2D(Mp.X, Mp.Z), UseAt);
	return D < 1.7f ? D : -1.f;
}

bool AZVanne::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	Out.Text = FString::Printf(TEXT("Ouvrir la vanne rouge · %d/3"), (Pr ? int32(FMath::CountBits(uint64(Pr->Valves & 7))) : 0) + 1);
	return true;
}

void AZVanne::Interact(AZPlayerCharacter* P)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || IsOpen())
	{
		return;
	}
	Pr->Valves |= 1 << Index;
	Anim = 0.001f;
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->PlayAt(TEXT("valve"), GetActorLocation());
	}
	if (OnOpened)
	{
		OnOpened(Index);
	}
}

bool AZVanne::Marker(FVector& Where) const
{
	if (IsOpen()) return false;
	Where = GetActorLocation();
	return true;
}

// ------------------------------------------------------------------ la salle
AZSalleMachines::AZSalleMachines()
{
	PrimaryActorTick.bCanEverTick = true;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Salle")));
	Flywheel = CreateDefaultSubobject<USceneComponent>(TEXT("VolantInertie"));
	Flywheel->SetupAttachment(GetRootComponent());
}

void AZSalleMachines::BeginPlay()
{
	Super::BeginPlay();
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	SetActorLocation(ZCoord::ToUE(TurbineMap.X, 0.0, TurbineMap.Z));
	FActorSpawnParameters Sp;
	Sp.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	for (int32 i = 0; i < 3; ++i)
	{
		const FVector4& V = ValveDefs[i];
		if (AZVanne* Va = GetWorld()->SpawnActor<AZVanne>(AZVanne::StaticClass(), FTransform::Identity, Sp))
		{
			Va->Setup(i, FVector2D(V.X, V.Y), FVector2D(V.Z, V.W));
			Va->OnOpened = [this](int32 I) { Opened(I); };
			Vannes.Add(Va);
		}
	}
	// le volant d'inertie (axe est-ouest = X) : jante rouge, 6 rayons, moyeu
	Flywheel->SetWorldLocation(ZCoord::ToUE(FlywheelMap.X, FlywheelMap.Y, FlywheelMap.Z));
	UMaterialInterface* Red = ZMonde::Solid(this, FLinearColor(0.434f, 0.0176f, 0.0116f), 0.45f, 0.3f);
	UMaterialInterface* Pipe = ZMonde::Solid(this, FLinearColor(0.109f, 0.144f, 0.156f), 0.5f, 0.6f);
	Ring(this, Flywheel, TEXT("JanteVI"), 2.075f, 0.45f, 32, Red);
	for (int32 k = 0; k < 6; ++k)
	{
		UStaticMeshComponent* C = ZMonde::Piece(this, Flywheel, FName(*FString::Printf(TEXT("RayonVI%d"), k)), FVector(0.2f, 0.22f, 3.9f), FVector::ZeroVector, Pipe, false);
		C->SetRelativeRotation(FRotator(0.f, 0.f, k * 30.f));
		C->SetCastShadow(true);
	}
	ZMonde::Piece(this, Flywheel, TEXT("MoyeuVI"), FVector(0.5f, 0.78f, 0.78f), FVector::ZeroVector, Pipe, false);
	// les aiguilles des 3 manomètres (le cadran est dans le décor, face au sud = +Y)
	UMaterialInterface* NeedleM = ZMonde::Solid(this, FLinearColor(0.527f, 0.009f, 0.005f), 0.4f);
	for (int32 k = 0; k < 3; ++k)
	{
		USceneComponent* Nd = NewObject<USceneComponent>(this, FName(*FString::Printf(TEXT("Aiguille%d"), k)));
		Nd->SetupAttachment(GetRootComponent());
		Nd->RegisterComponent();
		Nd->SetWorldLocation(ZCoord::ToUE(PanelMap.X - 1.0 + k, PanelMap.Y, PanelMap.Z));
		ZMonde::Piece(this, Nd, FName(*FString::Printf(TEXT("AiguilleTige%d"), k)), FVector(0.03f, 0.01f, 0.27f), FVector(0.f, 0.f, 0.11f), NeedleM, false);
		Nd->SetRelativeRotation(FRotator(FMath::RadiansToDegrees(2.1f), 0.f, 0.f));
		Needles.Add(Nd);
	}
	// les gyrophares (le culot est dans le décor) : un globe allumé par-dessus et un projecteur rouge qui tourne
	BulbRed = ZMonde::Solid(this, FLinearColor(1.f, 0.12f, 0.05f), 0.4f, 0.f, 10.f);
	BulbGreen = ZMonde::Solid(this, FLinearColor(0.2f, 1.f, 0.35f), 0.4f, 0.f, 6.f);
	for (int32 k = 0; k < 3; ++k)
	{
		USceneComponent* Hd = NewObject<USceneComponent>(this, FName(*FString::Printf(TEXT("Gyro%d"), k)));
		Hd->SetupAttachment(GetRootComponent());
		Hd->RegisterComponent();
		Hd->SetWorldLocation(ZCoord::ToUE(BeaconMap[k].X, BeaconMap[k].Y, BeaconMap[k].Z));
		UStaticMeshComponent* Bulb = NewObject<UStaticMeshComponent>(this, FName(*FString::Printf(TEXT("GyroGlobe%d"), k)));
		Bulb->SetStaticMesh(ZMonde::Cylinder());
		Bulb->SetupAttachment(Hd);
		Bulb->SetRelativeScale3D(FVector(0.36f, 0.36f, 0.32f));
		Bulb->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Bulb->SetCastShadow(false);
		Bulb->RegisterComponent();
		Bulb->SetVisibility(false);
		USpotLightComponent* L = NewObject<USpotLightComponent>(this, FName(*FString::Printf(TEXT("GyroLumiere%d"), k)));
		L->SetupAttachment(Hd);
		L->SetMobility(EComponentMobility::Movable);
		L->RegisterComponent();
		L->SetRelativeRotation(FRotator(-FMath::RadiansToDegrees(0.35f), 0.f, 0.f));
		L->SetLightColor(FLinearColor(1.f, 0.12f, 0.05f));
		L->SetIntensityUnits(ELightUnits::Candelas);
		L->SetIntensity(180.f);
		L->SetAttenuationRadius(1600.f);
		L->SetOuterConeAngle(28.f);
		L->SetInnerConeAngle(16.f);
		L->SetCastShadows(false);
		L->SetVisibility(false);
		BeaconHeads.Add(Hd);
		BeaconBulbs.Add(Bulb);
		BeaconLights.Add(L);
	}
	// partie reprise : la turbine tourne déjà (portail ouvert) ou montait en pression (la purge reprend du début)
	if (Pr && Pr->Turbine >= 2)
	{
		Done(true);
	}
	else if (Pr && Pr->Turbine == 1)
	{
		Pr->TurbineT = 0.f;
		Start();
	}
	UE_LOG(LogZMB, Log, TEXT("Salle des machines : %d vannes, turbine %d"), Vannes.Num(), Pr ? Pr->Turbine : -1);
}

void AZSalleMachines::Opened(int32 I)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	AZPlayerCharacter* P = ThePlayer(this);
	if (!Pr) return;
	const int32 N = FMath::CountBits(uint64(Pr->Valves & 7));
	if (N >= 3)
	{
		Start();
	}
	else if (P)
	{
		P->Say(FString::Printf(TEXT("VANNE · %d/3"), N), FLinearColor(FColor(255, 216, 74)));
	}
}

void AZSalleMachines::Start()
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr) return;
	Pr->Turbine = 1;
	SpikeT = 0.f;
	if (AZPlayerCharacter* P = ThePlayer(this))
	{
		P->Say(TEXT("LA TURBINE DÉMARRE · TENEZ 60 SECONDES"), FLinearColor(FColor(255, 100, 80)));
	}
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		if (!TurbSnd) TurbSnd = Au->LoopAt(TEXT("turbine"), ZCoord::ToUE(TurbineMap.X, TurbineMap.Y, TurbineMap.Z), -14.f);
		if (TurbSnd) TurbSnd->SetPitchMultiplier(0.5f);
	}
	Beacons(1);
}

void AZSalleMachines::Done(bool bInstant)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!Pr || !M) return;
	Pr->Turbine = 2;
	Pr->TurbineT = Hold;
	UZAudioSubsystem* Au = UZAudioSubsystem::Get(this);
	if (AZDoor* Portal = M->FindDoor("portail"))
	{
		Portal->Unlock();
		Portal->Open(bInstant);
		if (!bInstant && Au) Au->PlayAt(TEXT("gate"), ZCoord::ToUE(28.0, 2.5, 16.5), 4.f);
	}
	if (!bInstant)
	{
		if (AZPlayerCharacter* P = ThePlayer(this))
		{
			P->Say(TEXT("PRESSION OK · LE GRAND PORTAIL S'OUVRE"), FLinearColor(FColor(140, 255, 92)));
		}
	}
	if (Au && !TurbSnd)
	{
		TurbSnd = Au->LoopAt(TEXT("turbine"), ZCoord::ToUE(TurbineMap.X, TurbineMap.Y, TurbineMap.Z), -5.f);
	}
	if (TurbSnd)
	{
		TurbSnd->SetPitchMultiplier(1.f);
		TurbSnd->SetVolumeMultiplier(FMath::Pow(10.f, -5.f / 20.f));
	}
	Beacons(2);
	UE_LOG(LogZMB, Log, TEXT("Salle des machines : la turbine tourne, portail ouvert"));
}

void AZSalleMachines::Beacons(int32 State)
{
	for (int32 k = 0; k < BeaconBulbs.Num(); ++k)
	{
		BeaconBulbs[k]->SetVisibility(State > 0);
		BeaconBulbs[k]->SetMaterial(0, State == 2 ? BulbGreen.Get() : BulbRed.Get());
		BeaconLights[k]->SetVisibility(State == 1);
	}
}

void AZSalleMachines::Tick(float Dt)
{
	Super::Tick(Dt);
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr) return;
	float Pk = 0.f;
	if (Pr->Turbine == 1)
	{
		Pr->TurbineT += Dt;
		Pk = FMath::Clamp(Pr->TurbineT / Hold, 0.f, 1.f);
		// le bruit de la turbine attire les infectés du complexe, toutes les 12 s
		SpikeT -= Dt;
		if (SpikeT <= 0.f)
		{
			SpikeT = 12.f;
			if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
			{
				M->Noise(ZCoord::ToUE(TurbineMap.X, TurbineMap.Y, TurbineMap.Z), 45.f, "turbine");
			}
		}
		if (TurbSnd)
		{
			TurbSnd->SetPitchMultiplier(FMath::Lerp(0.5f, 1.f, Pk));
			TurbSnd->SetVolumeMultiplier(FMath::Pow(10.f, FMath::Lerp(-14.f, -3.f, Pk) / 20.f));
		}
		for (USceneComponent* B : BeaconHeads)
		{
			B->AddRelativeRotation(FRotator(0.f, FMath::RadiansToDegrees(Dt * 5.f), 0.f));
		}
		if (Pr->TurbineT >= Hold)
		{
			Done(false);
		}
	}
	else if (Pr->Turbine == 2)
	{
		Pk = 1.f;
		if (!Pr->bCitySeen && Pr->InCity())
		{
			Pr->bCitySeen = true;     // l'histoire : dehors pour la première fois
		}
	}
	const float Spin = Pr->Turbine == 0 ? 0.f : (Pr->Turbine == 1 ? FMath::Lerp(0.4f, 6.f, Pk * Pk) : 6.f);
	if (Spin > 0.f)
	{
		Flywheel->AddRelativeRotation(FRotator(0.f, 0.f, FMath::RadiansToDegrees(Spin * Dt)));
	}
	const float T = GetWorld()->GetTimeSeconds();
	for (int32 k = 0; k < Needles.Num(); ++k)
	{
		const float Jit = FMath::Sin(T * (9.f + k * 3.f)) * 0.04f * Pk;
		Needles[k]->SetRelativeRotation(FRotator(FMath::RadiansToDegrees(FMath::Lerp(2.1f, -1.f - k * 0.12f, Pk) + Jit), 0.f, 0.f));
	}
}
