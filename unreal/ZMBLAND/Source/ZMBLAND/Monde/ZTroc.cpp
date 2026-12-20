#include "Monde/ZTroc.h"
#include "Monde/ZTrocWidget.h"
#include "Monde/ZMondeSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Audio/ZAudioSubsystem.h"
#include "Core/ZCoord.h"
#include "Components/SceneComponent.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "Blueprint/UserWidget.h"

AZTroc::AZTroc()
{
	PrimaryActorTick.bCanEverTick = false;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Porte")));
}

void AZTroc::Setup(FName InMarchand, double X, double Z)
{
	Marchand = InMarchand;
	FVector At = ZCoord::Ground(X, Z, 0.0);
	// le sol devant la porte (trottoir, marches)
	FHitResult H;
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZTrocSol), false, this);
	if (GetWorld() && GetWorld()->LineTraceSingleByChannel(H, At + FVector(0, 0, 250.f), At - FVector(0, 0, 250.f), ECC_Visibility, Q))
	{
		At.Z = H.ImpactPoint.Z;
	}
	SetActorLocation(At);
}

void AZTroc::BeginPlay()
{
	Super::BeginPlay();
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Register(this);
	}
}

void AZTroc::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

float AZTroc::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P)
	{
		return -1.f;
	}
	if (FMath::Abs(P->GetActorLocation().Z - GetActorLocation().Z) > 250.f) return -1.f;
	const float D = FVector::Dist2D(P->GetActorLocation(), GetActorLocation()) / 100.f;
	return D < Reach ? D + 0.2f : -1.f;
}

bool AZTroc::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	Out.Text = M && M->Survivant >= 1 && UZProgressionSubsystem::Get(this) && UZProgressionSubsystem::Get(this)->bCamille ? TEXT("Parler au réseau du gymnase · troc") : TEXT("Déverrouiller le gymnase · sauver Camille");
	return true;
}

void AZTroc::Interact(AZPlayerCharacter* P)
{
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!P || !M)
	{
		return;
	}
	if (M->Survivant < 1 || (UZProgressionSubsystem::Get(this) && !UZProgressionSubsystem::Get(this)->bCamille))
	{
		Knock(P);
		return;
	}
	APlayerController* PC = Cast<APlayerController>(P->GetController());
	if (!PC)
	{
		return;
	}
	if (!PC->IsLocalController()) { P->Trader = this; P->ClientTrade(Marchand); return; }
    if (!Widget)
	{
		Widget = CreateWidget<UZTrocWidget>(PC, UZTrocWidget::StaticClass());
	}
	if (Widget && !Widget->IsInViewport())
	{
		Widget->Open(P, Marchand);
	}
}

void AZTroc::Knock(AZPlayerCharacter* P)
{
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	M->Survivant = 1;
	M->Codes.Add("armurerie", TEXT("4071"));          // donné de vive voix : le même à chaque partie
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->PlayAt(TEXT("horror_coups"), GetActorLocation() + FVector(0, 0, 120.f), -8.f);
	}
	// sa réponse à travers la porte : la réplique « survivant » de radio.json (voix radio_survivant, sous-titrée)
	if (UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this))
	{
		Pr->Say("survivant");
  Pr->Say("seul");
  Pr->Say("mensonge");
  Pr->Say("draps");
  Pr->bCamille = true;
  Pr->Say("cam_ok");
	}
	P->Say(TEXT("CODE DE L'ARMURERIE : 4071"), FLinearColor(FColor(255, 216, 74)));
}

bool AZTroc::Marker(FVector& Where) const
{
	Where = GetActorLocation() + FVector(0, 0, 110.f);
	return true;
}
