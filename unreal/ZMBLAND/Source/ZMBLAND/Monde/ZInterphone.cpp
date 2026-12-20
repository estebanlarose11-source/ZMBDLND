#include "Monde/ZInterphone.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Core/ZCoord.h"
#include "Components/StaticMeshComponent.h"
#include "Components/SceneComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Engine/World.h"

AZInterphone::AZInterphone()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickInterval = 0.1f;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Borne")));
	// le voyant (à droite du bouton d'appel), posé juste devant celui du décor
	Led = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Voyant"));
	Led->SetupAttachment(GetRootComponent());
	Led->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Led->SetCastShadow(false);
}

void AZInterphone::Setup(double X, double Z, double Y, double Yaw)
{
	SetActorLocation(ZCoord::ToUE(X, Y, Z));
	SetActorRotation(FRotator(0.f, ZCoord::ObjectYaw(Yaw), 0.f));
	Led->SetStaticMesh(ZMonde::Cube());
	// repère de la borne d'origine (x, y en haut, z vers l'avant), passé par ZCoord::ToUE comme le décor importé ;
	// le voyant du décor fait 18 × 18 × 8 mm, centré à 9,5 cm devant le poteau : celui-ci dépasse de 3 mm
	Led->SetRelativeLocation(ZCoord::ToUE(0.075, 1.3, 0.102));
	Led->SetRelativeScale3D(FVector(0.02f, 0.008f, 0.02f));
	LedNew = ZMonde::Solid(this, FLinearColor(1.f, 0.6f, 0.1f), 0.4f, 0.f, 30.f);
	LedOn = ZMonde::Solid(this, FLinearColor(0.2f, 1.f, 0.35f), 0.4f, 0.f, 12.f);
	Led->SetMaterial(0, LedNew);
}

void AZInterphone::BeginPlay()
{
	Super::BeginPlay();
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Register(this);
	}
}

void AZInterphone::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

void AZInterphone::Tick(float Dt)
{
	Super::Tick(Dt);
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	const bool bFresh = Pr && Pr->Final == 0 && Pr->Fresh();
	const int32 St = bFresh && FMath::Fmod(GetWorld()->GetTimeSeconds(), 1.f) < 0.5f ? 1 : 0;
	if (St != LedState)
	{
		LedState = St;
		Led->SetMaterial(0, St ? LedNew.Get() : LedOn.Get());
	}
}

float AZInterphone::InteractScore(const AZPlayerCharacter* P) const
{
	const auto* Story = UZProgressionSubsystem::Get(this);
	if (!P || (Story && Story->Final >= 1))
	{
		return -1.f;
	}
	const FVector To = GetActorLocation() - P->GetActorLocation();
	if (FMath::Abs(To.Z) > 250.f) return -1.f;
	const float D = FVector(To.X, To.Y, 0.f).Size() / 100.f;
	if (D > Near)
	{
		return -1.f;
	}
	// devant soi (interphones.gd : on regarde vers la borne)
	const FVector Look = P->GetControlRotation().Vector().GetSafeNormal2D();
	if (D > 0.3f && FVector::DotProduct(Look, To.GetSafeNormal2D()) < 0.2f)
	{
		return -1.f;
	}
	return D;
}

bool AZInterphone::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	Out.Text = TEXT("Interphone · écouter le message et voir le plan de la zone");
	return true;
}

void AZInterphone::Interact(AZPlayerCharacter* P)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr)
	{
		return;
	}
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->PlayAt(TEXT("casier"), GetActorLocation() + FVector(0, 0, 130.f), -14.f, 2.6f);
	}
	const FName Id = Pr->MessageId();
	Pr->PlayNow(Id);
	Pr->Heard = Pr->Cur();
	if (P && !P->IsLocallyControlled()) P->ActivePhone=this;
    else Pr->ShownBorne = this;
}

bool AZInterphone::Marker(FVector& Where) const
{
	Where = GetActorLocation() + FVector(0, 0, 130.f);
	return true;
}
