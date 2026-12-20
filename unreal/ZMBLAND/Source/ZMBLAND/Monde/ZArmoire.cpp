#include "Monde/ZArmoire.h"
#include "Monde/ZPiece.h"
#include "Monde/ZDoor.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZDataSubsystem.h"
#include "Core/ZCoord.h"
#include "ZMBLAND.h"
#include "Components/PointLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/SceneComponent.h"
#include "Engine/PointLight.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "EngineUtils.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"

namespace
{
	const float Sock[3] = {-2.15f, 0.f, 2.15f};     // emplacements (m depuis le centre du mur), à 1,3 m du sol
	constexpr float SockY = 1.3f;
	const FLinearColor NeonCol(0.9f, 0.95f, 1.f);
	constexpr float NeonCd = 300.f;
}

const TArray<FName>& AZArmoire::Ids()
{
	static const TArray<FName> L = {"fusible", "lampe", "bobine"};
	return L;
}

AZArmoire::AZArmoire()
{
	PrimaryActorTick.bCanEverTick = true;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Mur")));
}

void AZArmoire::BeginPlay()
{
	Super::BeginPlay();
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	UZDataSubsystem* D = UZDataSubsystem::Get(this);
	const TSharedPtr<FJsonObject> G = D ? D->File(TEXT("game")) : nullptr;
	if (!M || !Pr || !G.IsValid())
	{
		return;
	}
	M->Register(this);
	const TSharedPtr<FJsonObject>* Pw = nullptr;
	if (G->TryGetObjectField(TEXT("PLAN_WALL"), Pw))
	{
		WallMap = FVector(ZMonde::Num(*Pw, TEXT("x")), ZMonde::Num(*Pw, TEXT("y")), ZMonde::Num(*Pw, TEXT("z")));
	}
	SetActorLocation(ZCoord::ToUE(WallMap.X, 0.0, WallMap.Z + 1.3));

	// les 3 pièces, chacune à une place tirée au début de la partie (gardée pour la sauvegarde)
	const TArray<TSharedPtr<FJsonValue>>* Items = nullptr;
	FActorSpawnParameters Sp;
	Sp.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	if (G->TryGetArrayField(TEXT("ITEMS"), Items))
	{
		for (const TSharedPtr<FJsonValue>& V : *Items)
		{
			const TSharedPtr<FJsonObject> It = V->AsObject();
			const FName Id(ZMonde::Str(It, TEXT("id")));
			const TArray<TSharedPtr<FJsonValue>>& At = It->GetArrayField(TEXT("at"));
			if (Pr->Pieces.Contains(Id) || At.Num() == 0)
			{
				continue;
			}
			int32* Spot = Pr->PieceSpot.Find(Id);
			if (!Spot || !At.IsValidIndex(*Spot))
			{
				Spot = &Pr->PieceSpot.Add(Id, FMath::RandRange(0, At.Num() - 1));
			}
			const TArray<TSharedPtr<FJsonValue>>& P3 = At[*Spot]->AsArray();
			if (AZPiece* Pc = GetWorld()->SpawnActor<AZPiece>(AZPiece::StaticClass(), FTransform::Identity, Sp))
			{
				Pc->Setup(Id, AZPiece::NameOf(Id), FVector(P3[0]->AsNumber(), P3[1]->AsNumber(), P3[2]->AsNumber()));
			}
		}
	}

	// les emplacements du mur : la pièce posée et un disque vert lumineux derrière (cachés tant qu'elle n'y est pas)
	for (int32 i = 0; i < 3; ++i)
	{
		USceneComponent* S = NewObject<USceneComponent>(this, FName(*FString::Printf(TEXT("Emplacement%d"), i)));
		S->SetupAttachment(GetRootComponent());
		S->RegisterComponent();
		S->SetWorldLocation(ZCoord::ToUE(WallMap.X + Sock[i], SockY, WallMap.Z + 0.075));
		USceneComponent* Mdl = NewObject<USceneComponent>(this, FName(*FString::Printf(TEXT("Posee%d"), i)));
		Mdl->SetupAttachment(S);
		Mdl->RegisterComponent();
		Mdl->SetRelativeLocation(ZCoord::ToUE(0.0, Ids()[i] == "fusible" ? -0.07 : -0.12, 0.12));
		AZPiece::Build(this, Mdl, Ids()[i], 1.9f);
		UStaticMeshComponent* Disc = NewObject<UStaticMeshComponent>(this, FName(*FString::Printf(TEXT("Disque%d"), i)));
		Disc->SetStaticMesh(ZMonde::Cylinder());
		Disc->SetupAttachment(S);
		Disc->SetRelativeLocation(ZCoord::ToUE(0.0, 0.0, 0.003));
		Disc->SetRelativeRotation(FRotator(0.f, 0.f, 90.f));     // l'axe du cylindre vers la salle
		Disc->SetRelativeScale3D(FVector(0.4f, 0.4f, 0.002f));
		Disc->SetMaterial(0, ZMonde::Solid(this, FLinearColor(0.55f, 1.f, 0.36f), 1.f, 0.f, 4.f));
		Disc->SetCollisionProfileName(TEXT("NoCollision"));
		Disc->SetCastShadow(false);
		Disc->RegisterComponent();
		S->SetVisibility(false, true);
		Sockets.Add(S);
		if (Pr->Placed.Contains(Ids()[i]))
		{
			ShowSocket(i);
		}
	}

	// les néons du secteur C : pièces « power » de game.json
	const TArray<TSharedPtr<FJsonValue>>* Rooms = nullptr;
	TArray<FBox2D> Boxes;
	if (G->TryGetArrayField(TEXT("ROOMS"), Rooms))
	{
		for (const TSharedPtr<FJsonValue>& V : *Rooms)
		{
			const TSharedPtr<FJsonObject> R = V->AsObject();
			if (!ZMonde::Bool(R, TEXT("power")))
			{
				continue;
			}
			const TArray<TSharedPtr<FJsonValue>>& Rr = R->GetArrayField(TEXT("r"));
			const FBox2D B(FVector2D(Rr[0]->AsNumber(), Rr[1]->AsNumber()), FVector2D(Rr[2]->AsNumber(), Rr[3]->AsNumber()));
			Boxes.Add(B);
			if (ZMonde::Str(R, TEXT("zone")) == TEXT("plan"))
			{
				PlanRoom = B;
			}
			const float Ceil = float(ZMonde::Num(R, TEXT("floor"))) + float(ZMonde::Num(R, TEXT("ceil"), 3.0)) - 0.06f;
			float Spc = 4.f;
			const TSharedPtr<FJsonObject>* Lp = nullptr;
			if (R->TryGetObjectField(TEXT("lamps"), Lp))
			{
				Spc = float(ZMonde::Num(*Lp, TEXT("sp"), 4.0));
			}
			const FVector2D Sz = B.GetSize() - FVector2D(1.0, 1.0);
			const int32 Nx = FMath::Max(1, FMath::RoundToInt(Sz.X / Spc)), Nz = FMath::Max(1, FMath::RoundToInt(Sz.Y / Spc));
			for (int32 a = 0; a < Nx; ++a)
			{
				for (int32 b = 0; b < Nz; ++b)
				{
					const double X = B.Min.X + 0.5 + Sz.X * (a + 0.5) / Nx;
					const double Z = B.Min.Y + 0.5 + Sz.Y * (b + 0.5) / Nz;
					UPointLightComponent* L = NewObject<UPointLightComponent>(this, FName(*FString::Printf(TEXT("Neon%d"), Neons.Num())));
					L->SetupAttachment(GetRootComponent());
					L->SetMobility(EComponentMobility::Movable);
					L->RegisterComponent();
					L->SetWorldLocation(ZCoord::ToUE(X, Ceil, Z));
					L->SetLightColor(NeonCol);
					L->SetIntensityUnits(ELightUnits::Candelas);
					L->SetIntensity(NeonCd);
					L->SetAttenuationRadius(1150.f);
					L->SetCastShadows(false);
					L->SetVisibility(false);
					Neons.Add(L);
				}
			}
		}
	}
	// les veilleuses rouges du décor dans ces pièces (posées par l'import de la carte)
	for (TActorIterator<APointLight> It(GetWorld()); It; ++It)
	{
		const FVector Mp = ZCoord::ToMap(It->GetActorLocation());
		for (const FBox2D& B : Boxes)
		{
			if (B.IsInside(FVector2D(Mp.X, Mp.Z)) && Mp.Y > 2.0)
			{
				if (UPointLightComponent* L = Cast<UPointLightComponent>(It->GetLightComponent()))
				{
					Veilleuses.Add(L);
					VeilleI.Add(L->Intensity);
				}
				break;
			}
		}
	}
	UE_LOG(LogZMB, Log, TEXT("Courant : %d néons du secteur C, %d veilleuses, pièces %d/3"), Neons.Num(), Veilleuses.Num(), Pr->Pieces.Num());

	// partie reprise courant rétabli : tout est allumé, le passage ouvert
	if (M->Power >= 2)
	{
		Lamps(1.f, false);
		if (AZDoor* S1 = M->FindDoor("s1"))
		{
			S1->Reveal(true);
			if (M->OpenDoors.Contains(S1->Id))
			{
				S1->Open(true);
			}
		}
	}
	// courant en train de revenir à la sauvegarde : la séquence reprend du début (PowerT = 0)
}

void AZArmoire::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

void AZArmoire::ShowSocket(int32 I)
{
	if (Sockets.IsValidIndex(I))
	{
		Sockets[I]->SetVisibility(true, true);
	}
}

void AZArmoire::Lamps(float K, bool bRed)
{
	// K : 0 éteint, 1 allumé ; bRed : seules les veilleuses rouges (courant coupé)
	for (UPointLightComponent* L : Neons)
	{
		L->SetVisibility(K > 0.02f && !bRed);
		L->SetIntensity(NeonCd * K);
	}
	for (int32 i = 0; i < Veilleuses.Num(); ++i)
	{
		UPointLightComponent* L = Veilleuses[i];
		if (!L) continue;
		L->SetVisibility(bRed || K <= 0.02f);
		L->SetIntensity(VeilleI[i]);
	}
}

int32 AZArmoire::Carried() const
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	int32 N = 0;
	if (Pr)
	{
		for (const FName& Id : Pr->Pieces)
		{
			if (!Pr->Placed.Contains(Id)) ++N;
		}
	}
	return N;
}

float AZArmoire::InteractScore(const AZPlayerCharacter* P) const
{
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!P || !M || M->Power != 0)
	{
		return -1.f;
	}
	const FVector Mp = ZCoord::ToMap(P->GetActorLocation());
	if (FMath::Abs(Mp.Y) > 3. || !PlanRoom.IsInside(FVector2D(Mp.X, Mp.Z)))
	{
		return -1.f;
	}
	const float D = FVector2D::Distance(FVector2D(Mp.X, Mp.Z), FVector2D(WallMap.X, WallMap.Z + 1.3));
	return D < 3.4f ? D + 0.3f : -1.f;
}

bool AZArmoire::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	const int32 C = Carried();
	const int32 Miss = 3 - (Pr ? Pr->Placed.Num() : 0) - C;
	if (C > 0)
	{
		Out.Text = (C > 1 ? FString::Printf(TEXT("Poser les %d pièces sur le plan"), C) : FString(TEXT("Poser la pièce sur le plan")))
			+ (Miss > 0 ? FString::Printf(TEXT(" · il en manque %d"), Miss) : FString());
		return true;
	}
	Out.bCan = false;
	Out.Text = FString::Printf(TEXT("Il manque %d pièce%s · plan du complexe"), Miss, Miss > 1 ? TEXT("s") : TEXT(""));
	return true;
}

void AZArmoire::Interact(AZPlayerCharacter* P)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!Pr || !M || !P)
	{
		return;
	}
	for (int32 i = 0; i < 3; ++i)
	{
		const FName Id = Ids()[i];
		if (Pr->Pieces.Contains(Id) && !Pr->Placed.Contains(Id))
		{
			Pr->Placed.Add(Id);
			ShowSocket(i);
		}
	}
	UZAudioSubsystem* Au = UZAudioSubsystem::Get(this);
	if (Au)
	{
		Au->PlayAt(TEXT("clunk"), ZCoord::ToUE(WallMap.X, 1.3, WallMap.Z));
	}
	if (Pr->Placed.Num() >= 3)
	{
		// le courant revient
		M->Power = 1;
		PowerT = 0.f;
		bLit = false;
		if (Au) Au->Play(TEXT("power"));
		P->Say(TEXT("LE COURANT REVIENT…"), FLinearColor(FColor(140, 255, 92)));
	}
	else
	{
		P->Say(FString::Printf(TEXT("PLAN · %d/3"), Pr->Placed.Num()), FLinearColor(FColor(232, 216, 168)));
	}
}

void AZArmoire::Tick(float Dt)
{
	Super::Tick(Dt);
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!M || M->Power != 1)
	{
		return;
	}
	PowerT += Dt;
	FlickT -= Dt;
	UZAudioSubsystem* Au = UZAudioSubsystem::Get(this);
	if (PowerT < 2.4f)
	{
		// les néons hésitent : de plus en plus souvent allumés, les relais claquent
		if (FlickT <= 0.f)
		{
			FlickT = FMath::FRandRange(0.05f, 0.14f);
			const bool bOn = PowerT > 0.5f && FMath::FRand() < PowerT / 2.4f;
			Lamps(bOn ? 1.f : FMath::FRandRange(0.f, 0.15f), false);
			if (Au && FMath::FRand() < 0.4f) Au->Play(TEXT("relay"), -10.f);
		}
		return;
	}
	if (!bLit)
	{
		bLit = true;
		Lamps(1.f, false);
		if (APlayerController* PC = GetWorld()->GetFirstPlayerController())
		{
			if (AZPlayerCharacter* P = Cast<AZPlayerCharacter>(PC->GetPawn()))
			{
				P->Say(TEXT("COURANT RÉTABLI"), FLinearColor(FColor(140, 255, 92)));
			}
		}
	}
	if (PowerT >= 3.4f)
	{
		M->Power = 2;
		if (AZDoor* S1 = M->FindDoor("s1"))
		{
			S1->Reveal(false);
			if (Au) Au->PlayAt(TEXT("wall_slide"), S1->GetActorLocation() + FVector(0, 0, 150.f), 4.f);
		}
		M->Noise(GetActorLocation(), 30.f, "courant");     // le mur qui descend s'entend loin
		if (APlayerController* PC = GetWorld()->GetFirstPlayerController())
		{
			if (AZPlayerCharacter* P = Cast<AZPlayerCharacter>(PC->GetPawn()))
			{
				P->Say(TEXT("UN PASSAGE S'OUVRE DANS LE MUR"), FLinearColor(FColor(255, 216, 74)));
			}
		}
		UE_LOG(LogZMB, Log, TEXT("Courant : rétabli, passage secret ouvert"));
	}
}
