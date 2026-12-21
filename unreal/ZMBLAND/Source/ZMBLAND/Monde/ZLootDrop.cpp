#include "Monde/ZLootDrop.h"
#include "Monde/ZOuverture.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"

namespace
{
	struct FLootLook
	{
		const TCHAR* Id;         // modèle du registre
		FVector Size;            // taille du repli (cm) tant que le modèle manque
		float Scale;             // le vrai modèle, un peu agrandi s'il est minuscule (piles)
		const TCHAR* Name;       // « Ramasser : … »
		FLinearColor Col;        // couleur du repli et du message
	};

	FLootLook Look(FName Kind)
	{
		if (Kind == "trousse")
		{
			return {TEXT("butin/trousse"), FVector(30.f, 20.f, 14.f), 1.f, TEXT("la trousse de soin"), FLinearColor(0.85f, 0.84f, 0.8f)};
		}
		if (Kind == "piles")
		{
			return {TEXT("butin/piles"), FVector(10.f, 7.f, 19.f), 1.6f, TEXT("les piles"), FLinearColor(0.13f, 0.14f, 0.16f)};
		}
		return {TEXT("ph/ammo_box"), FVector(26.f, 9.f, 18.f), 1.f, TEXT("la boîte de munitions"), FLinearColor(0.25f, 0.27f, 0.16f)};
	}

	FLinearColor MsgColor(FName Kind)
	{
		if (Kind == "trousse") return FLinearColor(FColor(126, 224, 138));
		if (Kind == "piles") return FLinearColor(FColor(138, 208, 255));
		return FLinearColor(FColor(255, 216, 74));
	}
}

AZLootDrop::AZLootDrop()
{
	PrimaryActorTick.bCanEverTick = true;
	Mesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Butin"));
	SetRootComponent(Mesh);
	Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Mesh->SetCanEverAffectNavigation(false);
	Mesh->SetCastShadow(true);
}

void AZLootDrop::Setup(FName InKind, const FVector& Floor, float StartZ)
{
	Kind = InKind;
	FloorP = Floor;
	Drop = FMath::Clamp(StartZ - Floor.Z, 20.f, 120.f);
	SetActorLocation(Floor + FVector(0.f, 0.f, Drop));
	SetActorRotation(FRotator(0.f, FMath::FRandRange(0.f, 360.f), 0.f));
	const FLootLook L = Look(Kind);
	UZAssetsSubsystem* A = UZAssetsSubsystem::Get(this);
	if (UStaticMesh* Model = A ? Cast<UStaticMesh>(A->Asset(FName(L.Id), UStaticMesh::StaticClass())) : nullptr)
	{
		Mesh->SetStaticMesh(Model);
		Mesh->SetRelativeScale3D(FVector(L.Scale));
	}
	else
	{
		// en attendant le modèle : un bloc de la bonne taille et de la bonne couleur, posé sur sa base
		Mesh->SetStaticMesh(ZMonde::Cube());
		Mesh->SetRelativeScale3D(L.Size / 100.f);
		Mesh->SetMaterial(0, ZMonde::Solid(this, L.Col, 0.6f, Kind == "munitions" ? 0.5f : 0.f));
	}
	const FBoxSphereBounds Bounds = Mesh->Bounds;
	BaseOffset = GetActorLocation().Z - Bounds.Origin.Z + Bounds.BoxExtent.Z;
	AddActorWorldOffset(FVector(0.f, 0.f, BaseOffset));
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Register(this);
	}
}

void AZLootDrop::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

void AZLootDrop::Tick(float Dt)
{
	Super::Tick(Dt);
	if (ZOuverture::Contact(T, Dt))
	{
		if (UZAudioSubsystem* Audio = UZAudioSubsystem::Get(this))
			Audio->PlayAt(TEXT("clunk"), FloorP, Kind == "trousse" ? -21.f : -14.f);
	}
	T += Dt;
	FullT -= Dt;
	// elle tombe du corps (0,35 s), puis un petit rebond qui s'éteint
	float Z = ZOuverture::Hauteur(T, Drop);
	if (T > 0.35f)
	{
		Z += FMath::Abs(FMath::Sin((T - 0.35f) * 15.f)) * 4.f * (1.f - FMath::Min((T - 0.35f) / 0.6f, 1.f));
	}
	SetActorLocation(FloorP + FVector(0.f, 0.f, Z + BaseOffset));
	// la fin approche : elle clignote, de plus en plus vite
	if (T > Life - 6.f)
	{
		SetActorHiddenInGame(FMath::Fmod(T, 0.4f) >= (T < Life - 2.f ? 0.28f : 0.18f));
	}
	if (T > Life)
	{
		Destroy();
		return;
	}
	// on la ramasse en marchant dessus
	AZPlayerCharacter* P = Cast<AZPlayerCharacter>(UGameplayStatics::GetPlayerPawn(this, 0));
	if (!P || !P->IsAlive() || T < ZOuverture::DureeChute || FullT > 0.f)
	{
		return;
	}
	const FVector D = P->GetActorLocation() - FloorP;
	const float Feet = D.Z - P->GetSimpleCollisionHalfHeight();
	if (D.Size2D() < 95.f && FMath::Abs(Feet) < 120.f)
	{
		Take(P, false);
	}
}

bool AZLootDrop::Take(AZPlayerCharacter* P, bool bAsked)
{
	if (!P || !P->IsAlive() || IsActorBeingDestroyed()) return false;
	// Un mur ou une porte fermée empêche aussi le ramassage automatique.
	FCollisionQueryParams Query(SCENE_QUERY_STAT(ZMBRamassage), false, P);
	Query.AddIgnoredActor(this);
	if (GetWorld()->LineTraceTestByChannel(P->GetActorLocation(), FloorP + FVector(0., 0., 12.), ECC_Visibility, Query))
		return false;
	FString Msg;
	if (P->GiveLoot(Kind, Msg))
	{
		P->Say(Msg, MsgColor(Kind));
		Destroy();
		return true;
	}
	// pas besoin (sac plein, lampe chargée) : elle reste ; on le dit, pas à chaque pas
	if (bAsked || FullT <= 0.f)
	{
		P->Say(Msg, FLinearColor(FColor(184, 200, 216)));
		FullT = 2.5f;
	}
	return false;
}

float AZLootDrop::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P || T < 0.3f)
	{
		return -1.f;
	}
	if (FMath::Abs(P->GetActorLocation().Z - GetActorLocation().Z) > 250.f) return -1.f;
	const float D = FVector::Dist2D(P->GetActorLocation(), GetActorLocation()) / 100.f;
	return D < 1.6f ? D + 0.05f : -1.f;
}

bool AZLootDrop::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	Out.Text = FString(TEXT("Ramasser ")) + Look(Kind).Name;
	return true;
}

void AZLootDrop::Interact(AZPlayerCharacter* P)
{
	if (P)
	{
		Take(P, true);
	}
}

bool AZLootDrop::Marker(FVector& Where) const
{
	Where = GetActorLocation() + FVector(0.f, 0.f, 12.f);
	return !IsHidden();
}
