#include "Monde/ZPiece.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Core/ZCoord.h"
#include "Components/PointLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/SceneComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"

AZPiece::AZPiece()
{
	PrimaryActorTick.bCanEverTick = true;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Piece")));
	Model = CreateDefaultSubobject<USceneComponent>(TEXT("Modele"));
	Model->SetupAttachment(GetRootComponent());
	Glow = CreateDefaultSubobject<UPointLightComponent>(TEXT("Lueur"));
	Glow->SetupAttachment(GetRootComponent());
	Glow->SetRelativeLocation(FVector(0.f, 0.f, 15.f));
	Glow->SetLightColor(FLinearColor(1.f, 0.78f, 0.5f));
	Glow->SetIntensityUnits(ELightUnits::Candelas);
	Glow->SetIntensity(30.f);
	Glow->SetAttenuationRadius(160.f);
	Glow->SetCastShadows(false);
}

FString AZPiece::NameOf(FName InId)
{
	if (InId == "fusible") return TEXT("Le fusible haute tension");
	if (InId == "lampe") return TEXT("La carte de commande");
	if (InId == "bobine") return TEXT("La batterie de secours");
	return InId.ToString();
}

void AZPiece::Build(AActor* Owner, USceneComponent* Parent, FName InId, float K)
{
	using ZMonde::Piece;
	using ZMonde::Solid;
	auto Bx = [&](const TCHAR* N, FVector S, FVector P, UMaterialInterface* M)
	{
		Piece(Owner, Parent, FName(*(InId.ToString() + N)), S * K, P * K, M, false);   // noms uniques dans l'acteur
	};
	if (InId == "fusible")
	{
		// le vrai fusible (registre « butin/fusible »), agrandi en fusible haute tension
		UZAssetsSubsystem* A = UZAssetsSubsystem::Get(Owner);
		if (UStaticMesh* Sm = A ? Cast<UStaticMesh>(A->Asset("butin/fusible", UStaticMesh::StaticClass())) : nullptr)
		{
			UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Owner, TEXT("fusibleModele"));
			C->SetStaticMesh(Sm);
			C->SetupAttachment(Parent);
			C->SetRelativeScale3D(FVector(1.5f * K));
			C->SetCollisionProfileName(TEXT("NoCollision"));
			C->RegisterComponent();
			return;
		}
		// céramique, capuchons de laiton, témoin orange
		UMaterialInterface* Ceram = Solid(Owner, FLinearColor(FColor(233, 227, 211)), 0.45f);
		UMaterialInterface* Brass = Solid(Owner, FLinearColor(FColor(184, 145, 63)), 0.32f, 1.f);
		Bx(TEXT("Ceramique"), FVector(0.13f, 0.06f, 0.06f), FVector(0.f, 0.f, 0.035f), Ceram);
		Bx(TEXT("CapG"), FVector(0.03f, 0.07f, 0.07f), FVector(-0.075f, 0.f, 0.035f), Brass);
		Bx(TEXT("CapD"), FVector(0.03f, 0.07f, 0.07f), FVector(0.075f, 0.f, 0.035f), Brass);
		Bx(TEXT("Temoin"), FVector(0.03f, 0.062f, 0.062f), FVector(0.f, 0.f, 0.035f), Solid(Owner, FLinearColor(1.f, 0.54f, 0.16f), 0.4f, 0.f, 6.f));
	}
	else if (InId == "lampe")
	{
		// carte de commande : circuit vert, puces, radiateur, connecteur doré, deux LED
		UMaterialInterface* Chip = Solid(Owner, FLinearColor(FColor(20, 21, 22)), 0.35f);
		UMaterialInterface* Alu = Solid(Owner, FLinearColor(FColor(185, 190, 196)), 0.38f, 1.f);
		Bx(TEXT("Circuit"), FVector(0.13f, 0.006f, 0.11f), FVector(0.f, 0.f, 0.067f), Solid(Owner, FLinearColor(FColor(29, 90, 55)), 0.42f));
		Bx(TEXT("Connecteur"), FVector(0.1f, 0.0065f, 0.012f), FVector(0.f, 0.f, 0.006f), Solid(Owner, FLinearColor(FColor(217, 178, 74)), 0.25f, 1.f));
		Bx(TEXT("Puce"), FVector(0.038f, 0.006f, 0.038f), FVector(-0.026f, 0.006f, 0.078f), Chip);
		for (int32 k = 0; k < 3; ++k)
		{
			Bx(*FString::Printf(TEXT("Puce%d"), k), FVector(0.018f, 0.004f, 0.012f), FVector(0.03f, 0.005f, 0.105f - k * 0.022f), Chip);
		}
		Bx(TEXT("Radiateur"), FVector(0.04f, 0.012f, 0.03f), FVector(0.03f, 0.009f, 0.035f), Alu);
		Bx(TEXT("LedV"), FVector(0.006f, 0.004f, 0.004f), FVector(-0.054f, 0.005f, 0.112f), Solid(Owner, FLinearColor(0.21f, 1.f, 0.48f), 0.4f, 0.f, 7.f));
		Bx(TEXT("LedB"), FVector(0.006f, 0.004f, 0.004f), FVector(-0.044f, 0.005f, 0.112f), Solid(Owner, FLinearColor(0.44f, 0.82f, 1.f), 0.4f, 0.f, 8.f));
	}
	else
	{
		// batterie de secours au lithium : boîtier, bande jaune, bornes, jauge à LED
		UMaterialInterface* Chip = Solid(Owner, FLinearColor(FColor(20, 21, 22)), 0.35f);
		Bx(TEXT("Boitier"), FVector(0.1f, 0.062f, 0.12f), FVector(0.f, 0.f, 0.06f), Solid(Owner, FLinearColor(FColor(42, 45, 49)), 0.5f, 0.1f));
		Bx(TEXT("Bande"), FVector(0.102f, 0.064f, 0.03f), FVector(0.f, 0.f, 0.082f), Solid(Owner, FLinearColor(FColor(242, 183, 5)), 0.45f));
		Bx(TEXT("Socle"), FVector(0.104f, 0.066f, 0.008f), FVector(0.f, 0.f, 0.004f), Chip);
		Bx(TEXT("BornePlus"), FVector(0.016f, 0.016f, 0.012f), FVector(-0.028f, 0.f, 0.126f), Solid(Owner, FLinearColor(FColor(200, 35, 29)), 0.4f));
		Bx(TEXT("BorneMoins"), FVector(0.016f, 0.016f, 0.012f), FVector(0.028f, 0.f, 0.126f), Chip);
		UMaterialInterface* Led = Solid(Owner, FLinearColor(0.21f, 1.f, 0.48f), 0.4f, 0.f, 7.f);
		for (int32 k = 0; k < 4; ++k)
		{
			Bx(*FString::Printf(TEXT("Jauge%d"), k), FVector(0.014f, 0.004f, 0.008f), FVector(-0.024f + k * 0.016f, 0.032f, 0.04f), k < 3 ? Led : Chip);
		}
	}
}

void AZPiece::Setup(FName InId, const FString& InName, const FVector& MapAt)
{
	Id = InId;
	Name = InName;
	SetActorLocation(ZCoord::ToUE(MapAt.X, MapAt.Y, MapAt.Z));
	SetActorRotation(FRotator(0.f, FMath::FRandRange(0.f, 360.f), 0.f));
	Build(this, Model, Id, 1.45f);
	Ph = FMath::FRand() * 6.f;
}

void AZPiece::BeginPlay()
{
	Super::BeginPlay();
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Register(this);
	}
}

void AZPiece::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

void AZPiece::Tick(float Dt)
{
	Super::Tick(Dt);
	AddActorLocalRotation(FRotator(0.f, FMath::RadiansToDegrees(Dt * 0.6f), 0.f));
	const float K = 0.5f + 0.5f * FMath::Sin(GetWorld()->GetTimeSeconds() * 3.f + Ph);
	Glow->SetIntensity(18.f + K * 26.f);
}

float AZPiece::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P)
	{
		return -1.f;
	}
	if (FMath::Abs(P->GetActorLocation().Z - GetActorLocation().Z) > 250.f) return -1.f;
	const float D = FVector::Dist2D(P->GetActorLocation(), GetActorLocation()) / 100.f;
	return D < 1.5f ? D : -1.f;
}

bool AZPiece::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	Out.Text = TEXT("Ramasser · ") + Name;
	return true;
}

void AZPiece::Interact(AZPlayerCharacter* P)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || !P)
	{
		return;
	}
	Pr->Pieces.Add(Id);
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->Play(TEXT("pickup"), -4.f);
	}
	P->Say(FString::Printf(TEXT("%s · %d/3"), *Name.ToUpper(), Pr->Pieces.Num()), FLinearColor(FColor(255, 216, 74)));
	if (Pr->Pieces.Num() < 3)
	{
		Pr->Event("piece");       // pas la dernière : la nouvelle étape le dit déjà
	}
	Destroy();
}

bool AZPiece::Marker(FVector& Where) const
{
	Where = GetActorLocation() + FVector(0.f, 0.f, 15.f);
	return true;
}
