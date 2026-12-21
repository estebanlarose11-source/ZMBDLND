#include "Monde/ZGunPickup.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Core/ZCoord.h"
#include "Engine/Texture2D.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Math/RandomStream.h"

namespace
{
	const FLinearColor Sable(FColor(232, 216, 168));
	constexpr float NearGun = 1.4f;
}

AZGunPickup::AZGunPickup()
{
	PrimaryActorTick.bCanEverTick = false;
	Mesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Arme"));
	SetRootComponent(Mesh);
	Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Mesh->SetCanEverAffectNavigation(false);
}

void AZGunPickup::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

FZGun AZGunPickup::Fresh(const UZWeaponComponent* W, FName InKey, FName GunId, bool bOnBody)
{
	FZGun G = W->NewGun(GunId);
	const FZWeaponDef* D = W->Def(GunId);
	if (!D)
	{
		return G;
	}
	FRandomStream R(GetTypeHash(InKey));
	const int32 M = D->Mag;
	G.Mags.Reset();
	if (bOnBody)
	{
		// sur un mort : chargeur entamé, un chargeur de rechange, déjà usée (elle a servi)
		G.Mag = R.RandRange(FMath::Max(1, M / 4), M);
		if (D->Feed == "mag")
		{
			G.Mags.Add(R.RandRange(FMath::Max(1, M / 2), M));
		}
		G.Wear = R.FRandRange(0.25f, 0.55f);
	}
	else
	{
		// dans une caisse : graissée, deux chargeurs pleins
		G.Mag = M;
		if (D->Feed == "mag")
		{
			G.Mags = {M, M};
		}
		G.Wear = 0.04f;
	}
	return G;
}

void AZGunPickup::Ready(const UZWeaponComponent* W)
{
	if (!bReady && W)
	{
		Gun = Fresh(W, Key, Gun.Id, bBody);
		bReady = true;
	}
}

void AZGunPickup::Setup(FName InKey, FName GunId, bool bOnBody, bool bVisible, const FZGun* Given)
{
	Key = InKey;
	bBody = bOnBody;
	Gun.Id = GunId;
	if (Given)
	{
		Gun = *Given;
		bReady = true;
	}
	UStaticMesh* Sm = nullptr;
	if (UZAssetsSubsystem* A = UZAssetsSubsystem::Get(this))
	{
		const FName Id(*(TEXT("armes/") + Gun.Id.ToString()));
		Sm = Cast<UStaticMesh>(A->Asset(Id, UStaticMesh::StaticClass()));
		if (Sm && A->PathOf(Id).StartsWith(TEXT("/Game/ZMB/_Import/Ramassage/")))
		{
			// Les GLB au sol sont déjà couchés. Garder la direction de la cache.
			SetActorRotation(FRotator(0.f, GetActorRotation().Yaw, 0.f));
			const FBoxSphereBounds Bounds = Sm->GetBounds();
			AddActorWorldOffset(FVector(0.f, 0.f, Bounds.BoxExtent.Z - Bounds.Origin.Z - (Given ? 3.f : 0.f)));
		}
	}
	if (Sm)
	{
		Mesh->SetStaticMesh(Sm);
	}
	else
	{
		// en attendant le modèle : une forme sombre de la taille d'une arme
		Mesh->SetStaticMesh(ZMonde::Cube());
		Mesh->SetWorldScale3D(FVector(0.75f, 0.06f, 0.18f));
		Mesh->SetMaterial(0, ZMonde::Solid(this, FLinearColor(0.05f, 0.05f, 0.05f), 0.5f, 0.6f));
	}
	bShown = bVisible;
	SetActorHiddenInGame(!bVisible);
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Register(this);
	}
}

void AZGunPickup::Show()
{
	bShown = true;
	SetActorHiddenInGame(false);
}

float AZGunPickup::InteractScore(const AZPlayerCharacter* P) const
{
	if (!bShown || !P)
	{
		return -1.f;
	}
	if (FMath::Abs(P->GetActorLocation().Z - GetActorLocation().Z) > 250.f) return -1.f;
	const float D = FVector::Dist2D(P->GetActorLocation(), GetActorLocation()) / 100.f;
	return D < NearGun ? D : -1.f;
}

bool AZGunPickup::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	const UZWeaponComponent* W = P ? P->Weapons.Get() : nullptr;
	const FZWeaponDef* D = W ? W->Def(Gun.Id) : nullptr;
	if (!D)
	{
		return false;
	}
	const_cast<AZGunPickup*>(this)->Ready(W);
	Out = FZPrompt();
	Out.Text = TEXT("Prendre · ") + D->Name;
	const int32 At = W->ReplacedSlot(Gun.Id);
	if (At >= 0 && W->Guns.IsValidIndex(At) && W->Guns[At].Id != Gun.Id)
	{
		const FZWeaponDef* Old = W->Def(W->Guns[At].Id);
		Out.Text += TEXT(" · pose le ") + (Old ? Old->Name : W->Guns[At].Id.ToString());
	}
	return true;
}

void AZGunPickup::Interact(AZPlayerCharacter* P)
{
	UZWeaponComponent* W = P ? P->Weapons.Get() : nullptr;
	const FZWeaponDef* D = W ? W->Def(Gun.Id) : nullptr;
	if (!D)
	{
		return;
	}
	Ready(W);
	bool bMine = false;
	for (const FZGun& H : W->Guns)
	{
		bMine |= H.Id == Gun.Id;
	}
	if (bMine)
	{
		// la même arme : on prend ses chargeurs (le reste en cartouches)
		FZGun* Mine = W->Guns.FindByPredicate([this](const FZGun& H) { return H.Id == Gun.Id; });
		TArray<int32> All = Gun.Mags;
		All.Insert(Gun.Mag, 0);
		int32 Spill = 0;
		for (int32 N : All)
		{
			if (N <= 0) continue;
			if (D->Feed == "mag" && Mine->Mags.Num() < D->Mags) Mine->Mags.Add(N);
			else Spill += N;
		}
		if (Spill > 0)
		{
			W->Ammo.Add(D->Cal, W->Loose(D->Cal) + Spill);
		}
	}
	else
	{
		const int32 At = W->ReplacedSlot(Gun.Id);
		if (At >= 0 && W->Guns.IsValidIndex(At))
		{
			// plus de place pour cette sorte d'arme : on pose l'ancienne à ses pieds
			const FVector Fw = P->GetActorForwardVector();
			const FVector Where = P->GetActorLocation() - FVector(0.f, 0.f, P->GetSimpleCollisionHalfHeight() - 3.f) + Fw * 50.f;
			if (AZGunPickup* Old = GetWorld()->SpawnActor<AZGunPickup>(AZGunPickup::StaticClass(), FTransform(FRotator(0.f, P->GetActorRotation().Yaw, 90.f), Where)))
			{
				Old->Setup(TEXT("pose"), W->Guns[At].Id, false, true, &W->Guns[At]);
			}
		}
		W->TakeGun(Gun.Id, &Gun);
	}
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		if (Key != "pose")
		{
			M->TakenGuns.Add(Key);
		}
	}
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
	{
		A->Play(TEXT("pickup"), -6.f);
	}
	P->Say(D->Name.ToUpper(), Sable);
	Destroy();
}

// ------------------------------------------------------------------------------------------------ documents
AZDocument::AZDocument()
{
	PrimaryActorTick.bCanEverTick = false;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Racine")));
	Sheet = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Feuille"));
	Sheet->SetupAttachment(GetRootComponent());
	Sheet->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Sheet->SetCanEverAffectNavigation(false);
	Sheet->SetCastShadow(false);
}

void AZDocument::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

void AZDocument::Setup(const TSharedPtr<FJsonObject>& E)
{
	using namespace ZMonde;
	Id = FName(Str(E, TEXT("id")));
	Kind = Str(E, TEXT("sorte"));
	bWall = Bool(E, TEXT("mur"));
	SetActorLocation(ZCoord::ToUE(Num(E, TEXT("x")), Num(E, TEXT("y")), Num(E, TEXT("z"))));
	SetActorRotation(FRotator(0.f, ZCoord::ObjectYaw(Num(E, TEXT("yaw"))), 0.f));
	FVector2D Size(0.21, 0.297);
	const TArray<TSharedPtr<FJsonValue>>* T = nullptr;
	if (E->TryGetArrayField(TEXT("taille"), T) && T->Num() == 2)
	{
		Size = FVector2D((*T)[0]->AsNumber(), (*T)[1]->AsNumber());
	}
	if (Kind == TEXT("dictaphone"))
	{
		// le dictaphone : un petit boîtier noir (le modèle « recit/dictaphone » viendra du registre)
		Sheet->SetStaticMesh(Cube());
		Sheet->SetRelativeScale3D(FVector(0.05f, 0.11f, 0.025f));
		Sheet->SetRelativeLocation(FVector(0.f, 0.f, 1.3f));
		Sheet->SetMaterial(0, Solid(this, FLinearColor(0.03f, 0.03f, 0.03f), 0.5f));
	}
	else
	{
		// le plan d'Unreal : 100 × 100, face vers +Z ; posé à plat, ou debout contre le mur (face à la pièce)
		Sheet->SetStaticMesh(Plane());
		Sheet->SetRelativeScale3D(FVector(Size.X, Size.Y, 1.f));
		if (bWall)
		{
			// la face (+Z du plan) vers l'avant de l'objet (+Z du repère carte = +Y ici)
			Sheet->SetRelativeRotation(FRotationMatrix::MakeFromZX(FVector(0.f, 1.f, 0.f), FVector(1.f, 0.f, 0.f)).Rotator());
			Sheet->SetRelativeLocation(FVector(0.f, 0.6f, 0.f));
		}
		else
		{
			Sheet->SetRelativeRotation(FRotator(0.f, FMath::FRandRange(-7.f, 7.f), 0.f));
			Sheet->SetRelativeLocation(FVector(0.f, 0.f, 0.2f));
		}
		UMaterialInstanceDynamic* M = Solid(this, FLinearColor(0.92f, 0.9f, 0.84f), 0.92f);
		const FString Path = FString::Printf(TEXT("/Game/ZMB/Documents/T_Doc_%s.T_Doc_%s"), *Id.ToString(), *Id.ToString());
		if (UTexture2D* Tx = LoadObject<UTexture2D>(nullptr, *Path, nullptr, LOAD_NoWarn | LOAD_Quiet))
		{
			M->SetTextureParameterValue(TEXT("BC"), Tx);
			M->SetVectorParameterValue(TEXT("Teinte"), FLinearColor::White);
		}
		Sheet->SetMaterial(0, M);
	}
	if (UZMondeSubsystem* Mo = UZMondeSubsystem::Get(this))
	{
		Mo->Register(this);
		if (Found())
		{
			SetFound();
		}
	}
}

bool AZDocument::Found() const
{
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	return M && M->FoundDocs.Contains(Id);
}

void AZDocument::SetFound()
{
	// ramassé (les affiches restent au mur, le dictaphone sur la table)
	if (!bWall && Kind != TEXT("dictaphone"))
	{
		SetActorHiddenInGame(true);
	}
}

float AZDocument::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P || (Found() && Kind != TEXT("dictaphone") && !bWall) || IsHidden())
	{
		return -1.f;
	}
	const FVector Me = P->GetActorLocation() + FVector(0.f, 0.f, 10.f);
	const FVector To = GetActorLocation() - Me;
	const float Flat = To.Size2D() / 100.f;
	if (Flat > 1.6f || FMath::Abs(To.Z) > 160.f)
	{
		return -1.f;
	}
	const float Face = Flat > 0.1f ? FVector::DotProduct(P->GetControlRotation().Vector().GetSafeNormal2D(), To.GetSafeNormal2D()) : 1.f;
	return Face < 0.2f ? -1.f : FMath::Max(0.f, Flat - Face);
}

bool AZDocument::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	const FZDocText* D = M ? M->Doc(Id) : nullptr;
	Out = FZPrompt();
	if (Kind == TEXT("dictaphone")) Out.Text = TEXT("Écouter le dictaphone");
	else if (Kind == TEXT("photo")) Out.Text = TEXT("Regarder la photo");
	else if (bWall) Out.Text = TEXT("Lire l'affiche");
	else Out.Text = TEXT("Lire : ") + (D ? D->Titre : Id.ToString());
	return true;
}

void AZDocument::Interact(AZPlayerCharacter* P)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->ReadDoc(Id, P);
	}
}

bool AZDocument::Marker(FVector& Where) const
{
	if (Found() || IsHidden())
	{
		return false;
	}
	Where = GetActorLocation() + FVector(0.f, 0.f, bWall ? 0.f : 8.f);
	return true;
}
