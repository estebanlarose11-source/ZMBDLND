#include "Monde/ZSouterrain.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Core/ZCoord.h"
#include "Core/ZPartieSubsystem.h"
#include "ZMBLAND.h"
#include "Components/AudioComponent.h"
#include "Components/BoxComponent.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/SpotLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/TextRenderComponent.h"
#include "Engine/DirectionalLight.h"
#include "Engine/ExponentialHeightFog.h"
#include "Engine/SkyLight.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "Camera/PlayerCameraManager.h"

namespace
{
	// souterrain.gd (repère carte, m ; y : au-dessus du sol du souterrain, qui est à SousY)
	struct FSalle { double X0, Z0, X1, Z1; int32 Zone; };
	const FSalle Salles[] = {
		{-20, 0, -14, 6, 1}, {-58, 1, -20, 5, 1}, {-44, -30, -42, 1, 1}, {-52, -16, -44, -14, 1}, {-50, -42, -34, -30, 1},
		{-66, -40, -50, -38, 1}, {-66, -46, -64, -40, 1},
		{-70, -58, -24, -46, 2}, {-76, -54, -70, -50, 2}, {-24, -54, -14, -50, 2}, {-60, -46, -57, -44, 2}, {-38, -46, -35, -44, 2},
		{-48, -61, -45, -58, 2}, {-48, -70, -45, -61, 2}};

	/** Passages : où l'on se tient (x, z), rayon, texte, vers (x, z, lacet), dessous (y du point d'arrivée). */
	struct FPassage { double X, Z, R; const TCHAR* Txt; double ToX, ToZ, ToYaw; bool bToUnder; bool bFrom_Under; };
	const FPassage Passages[] = {
		{-5.5, 84.5, 1.3, TEXT("Descendre dans les égouts"), -16.5, 4.9, 0.0, true, false},
		{-16.5, 5.45, 1.1, TEXT("Remonter dans la rue"), -5.5, 86.0, PI, false, true},
		{-46.5, -60.2, 1.3, TEXT("Monter vers la rue"), 35.0, 126.5, PI / 2, false, true},
		{36.5, 126.5, 1.3, TEXT("Descendre dans le métro"), -46.5, -58.6, PI, true, false},
	};
	struct FRefus { double X, Z, R; const TCHAR* Txt; };
	const FRefus Refus[] = {
		{-35.6, -41.3, 1.2, TEXT("Plaque soudée par l'armée : impossible de sortir par là")},
		{-58.5, -44.6, 1.4, TEXT("Rideau de fer baissé : sortie Place du Marché fermée")},
	};
	const double Cars[2] = {-55.05, -39.15};
	constexpr double CarZ = -52.0;
	constexpr double DoorN = 0.0;
	constexpr double DoorS = 4.67;
	constexpr double DoorHalf = 0.62;
	constexpr double Ballast = -1.45;

	FVector Sous(double X, double Y, double Z) { return ZCoord::ToUE(X, AZSouterrain::SousY + Y, Z); }

	/** Godot : un texte (Label3D) lisible depuis son +z local, tourné de Ry -> lacet Unreal d'un TextRender (lu depuis +X). */
	double FaceYaw(double Ry) { return FMath::RadiansToDegrees(FMath::Atan2(FMath::Cos(Ry), FMath::Sin(Ry))); }

	const FLinearColor Warm(1.0f, 0.7f, 0.4f);
	const FLinearColor Day(0.72f, 0.8f, 0.95f);
	const FLinearColor Neon(0.86f, 0.93f, 1.0f);
	const FLinearColor Deny = FLinearColor(FColor(224, 160, 80));
	constexpr float Cd = 60.f;                     // énergie Godot -> candelas (comme zmb_import_carte.py)
}

AZSouterrain::AZSouterrain()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickInterval = 0.f;
	Base = CreateDefaultSubobject<USceneComponent>(TEXT("Base"));
	SetRootComponent(Base);
}

void AZSouterrain::ParcourirPlan(TFunctionRef<void(FVector2D, FVector2D, int32)> Salle,
	TFunctionRef<void(FVector2D)> Sortie)
{
	for (const FSalle& Room : Salles)
	{
		Salle(FVector2D(Room.X0, Room.Z0), FVector2D(Room.X1, Room.Z1), Room.Zone);
	}
	for (const FPassage& Link : Passages)
	{
		if (Link.bFrom_Under && !Link.bToUnder)
		{
			Sortie(FVector2D(Link.X, Link.Z));
		}
	}
}

int32 AZSouterrain::ZoneAt(const FVector& Map)
{
	if (Map.Y > SousY + 15.0)
	{
		return 0;
	}
	for (const FSalle& S : Salles)
	{
		if (Map.X >= S.X0 && Map.X < S.X1 && Map.Z >= S.Z0 && Map.Z < S.Z1)
		{
			return S.Zone;
		}
	}
	return 0;
}

void AZSouterrain::BeginPlay()
{
	Super::BeginPlay();
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Register(this);
	}
	Build();
	UE_LOG(LogZMB, Log, TEXT("Souterrain : %d lumières, passages %d, sorties condamnées %d"), Lums.Num(), int32(UE_ARRAY_COUNT(Passages)), int32(UE_ARRAY_COUNT(Refus)));
}

void AZSouterrain::EndPlay(const EEndPlayReason::Type Reason)
{
	if (bCaptured)
	{
		CityK = 1.f;
		ApplyCity();
		SetUnder(false);
	}
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

// ================================================================================================= construction
void AZSouterrain::AddLight(const FVector& MapAt, const FLinearColor& Col, float Energy, float RangeM, uint8 Kind, bool bShadow,
	const FVector& SpotDir, float Angle, UMaterialInstanceDynamic* Emit, float EmitBase)
{
	const FName N(*FString::Printf(TEXT("Lumiere_%d"), ++Steps));
	ULocalLightComponent* L = nullptr;
	if (!SpotDir.IsNearlyZero())
	{
		USpotLightComponent* S = NewObject<USpotLightComponent>(this, N);
		S->SetOuterConeAngle(Angle);
		S->SetInnerConeAngle(Angle * 0.6f);
		S->SetWorldRotation(FVector(SpotDir.X, SpotDir.Z, SpotDir.Y).Rotation());
		L = S;
	}
	else
	{
		L = NewObject<UPointLightComponent>(this, N);
	}
	L->SetupAttachment(Base);
	L->SetMobility(EComponentMobility::Movable);
	L->SetWorldLocation(Sous(MapAt.X, MapAt.Y, MapAt.Z));
	L->SetIntensityUnits(ELightUnits::Candelas);
	L->SetIntensity(Energy * Cd);
	L->SetLightColor(Col);
	L->SetAttenuationRadius(RangeM * 100.f);
	L->SetCastShadows(bShadow && Kind != 1);
	L->MaxDrawDistance = 3800.f;                   // Godot : distance_fade 30 m + 8 m
	L->MaxDistanceFadeRange = 800.f;
	L->RegisterComponent();
	FZLumiereSous E;
	E.L = L;
	E.Base = Energy * Cd;
	E.Kind = Kind;
	E.Seed = FMath::FRand() * 10.f;
	E.Emit = Emit;
	E.EmitBase = EmitBase;
	Lums.Add(E);
}

void AZSouterrain::AddText(const TCHAR* Name, const FString& Txt, float SizeM, const FColor& Col, const FVector& MapAt, float Ry)
{
	UTextRenderComponent* Tx = NewObject<UTextRenderComponent>(this, Name);
	Tx->SetupAttachment(Base);
	Tx->SetText(FText::FromString(Txt));
	Tx->SetHorizontalAlignment(EHTA_Center);
	Tx->SetVerticalAlignment(EVRTA_TextCenter);
	Tx->SetWorldSize(SizeM * 100.f);
	Tx->SetTextRenderColor(Col);
	Tx->SetWorldLocation(Sous(MapAt.X, MapAt.Y, MapAt.Z));
	Tx->SetWorldRotation(FRotator(0.f, FaceYaw(Ry), 0.f));
	Tx->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Tx->SetCastShadow(false);
	Tx->RegisterComponent();
}

void AZSouterrain::AddBlock(const TCHAR* Name, double X0, double Z0, double X1, double Z1, double Y0, double Y1)
{
	// un mur bas invisible : il arrête le joueur et les zombies, pas les balles ni le regard (souterrain.gd LOW)
	UBoxComponent* B = NewObject<UBoxComponent>(this, Name);
	B->SetupAttachment(Base);
	const FVector A = Sous(X0, Y0, Z0), C = Sous(X1, Y1, Z1);
	B->SetWorldLocation((A + C) * 0.5);
	B->SetBoxExtent((C - A).GetAbs() * 0.5);
	B->SetCollisionObjectType(ECC_WorldDynamic);
	B->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	B->SetCollisionResponseToAllChannels(ECR_Block);
	B->SetCollisionResponseToChannel(ECC_Visibility, ECR_Ignore);
	B->SetCollisionResponseToChannel(ECC_Camera, ECR_Ignore);
	B->SetCollisionResponseToChannel(ECC_GameTraceChannel1, ECR_Ignore);     // « Balle »
	B->SetCanEverAffectNavigation(true);
	B->SetHiddenInGame(true);
	B->RegisterComponent();
}

void AZSouterrain::AddWater(const TCHAR* Name, double X0, double Z0, double X1, double Z1, double Y, const FLinearColor& Col)
{
	UStaticMeshComponent* W = NewObject<UStaticMeshComponent>(this, Name);
	W->SetStaticMesh(ZMonde::Plane());
	W->SetupAttachment(Base);
	W->SetWorldLocation(Sous((X0 + X1) * 0.5, Y, (Z0 + Z1) * 0.5));
	W->SetWorldScale3D(FVector(FMath::Abs(X1 - X0), FMath::Abs(Z1 - Z0), 1.0));
	UMaterialInstanceDynamic* M = ZMonde::Solid(this, Col, 0.04f, 0.f);
	Mids.Add(M);
	W->SetMaterial(0, M);
	W->SetCollisionProfileName(TEXT("NoCollision"));
	W->SetCanEverAffectNavigation(false);
	W->SetCastShadow(false);
	W->RegisterComponent();
}

void AZSouterrain::Build()
{
	// --- les égouts
	AddLight(FVector(-16.5, 4.6, 5.5), Day, 5.0f, 8.f, 0, true, FVector(0.05, -1, -0.12), 34.f);          // le jour par la plaque
	AddLight(FVector(-14.6, 2.4, 3.0), FLinearColor(1.0f, 0.72f, 0.42f), 2.0f, 8.f, 2, true);
	for (const double Gx : {-27.0, -49.5})                                                              // grilles de la rue
	{
		AddLight(FVector(Gx, 3.0, 3.0), FLinearColor(0.7f, 0.78f, 0.92f), 2.6f, 6.f, 0, true, FVector(0.08, -1, -0.05), 30.f);
	}
	AddLight(FVector(-24.0, 1.45, 4.45), Warm, 2.2f, 9.f, 2, true);                                     // appliques grillagées
	AddLight(FVector(-35.0, 1.45, 4.45), Warm, 2.2f, 9.f, 0, true);
	AddLight(FVector(-46.0, 1.45, 4.45), Warm, 2.2f, 9.f, 1, false);
	AddLight(FVector(-42.4, 1.9, -12.0), FLinearColor(1.0f, 0.55f, 0.3f), 0.6f, 5.f, 1, false);         // lampe de secours de G1
	AddLight(FVector(-48.12, 0.1, -14.62), FLinearColor(1.0f, 0.84f, 0.6f), 0.4f, 5.f, 2, false, FVector(-1, -0.12, -0.05), 20.f);
	AddLight(FVector(-44.5, 4.35, -36.0), FLinearColor(1.0f, 0.78f, 0.5f), 3.6f, 15.f, 2, true);         // chambre des vannes
	AddLight(FVector(-36.0, 2.6, -31.2), FLinearColor(1.0f, 0.62f, 0.36f), 0.9f, 8.f, 1, false);
	AddLight(FVector(-42.0, -0.4, -36.0), FLinearColor(0.45f, 1.0f, 0.35f), 1.2f, 7.f, 2, false);        // la Brèche : lueur verte du bassin
	AddWater(TEXT("Eau_Cunette"), -57.0, 2.0, -21.0, 4.0, -0.24, FLinearColor(0.16f, 0.15f, 0.1f));
	AddWater(TEXT("Eau_Bassin"), -47.0, -39.0, -37.0, -33.0, -0.95, FLinearColor(0.09f, 0.14f, 0.08f));
	AddText(TEXT("Texte_Regard"), TEXT("RG 14-07"), 0.3f, FColor(217, 217, 204), FVector(-14.03, 2.2, 2.5), -PI / 2);
	AddText(TEXT("Texte_Condamne"), TEXT("ACCÈS CONDAMNÉ<br>ARMÉE · 03/04"), 0.2f, FColor(235, 217, 51), FVector(-34.03, 2.0, -40.6), -PI / 2);
	// on ne descend pas dans la cunette ni dans le bassin : on passe par la passerelle et le caillebotis
	AddBlock(TEXT("Bas_Cunette_O"), -57.0, 2.0, -31.0, 4.0, -0.6, 1.2);
	AddBlock(TEXT("Bas_Cunette_E"), -29.0, 2.0, -21.0, 4.0, -0.6, 1.2);
	AddBlock(TEXT("Bas_Bassin_O"), -47.0, -39.0, -43.0, -33.0, -1.6, 1.2);
	AddBlock(TEXT("Bas_Bassin_E"), -41.0, -39.0, -37.0, -33.0, -1.6, 1.2);

	// --- le métro : rampes de néons qui marchent encore (les autres sont mortes, dans le décor)
	struct FNeon { int32 X; double Side; uint8 Kind; };
	const FNeon Neons[] = {{-62, -46.45, 0}, {-44, -46.45, 1}, {-30, -46.45, 2}, {-56, -57.55, 0}, {-40, -57.55, 2}};
	for (const FNeon& Nn : Neons)
	{
		UStaticMeshComponent* Tube = NewObject<UStaticMeshComponent>(this, FName(*FString::Printf(TEXT("Neon_%d_%d"), Nn.X, Nn.Side > -50.0 ? 1 : 0)));
		Tube->SetStaticMesh(ZMonde::Cylinder());
		Tube->SetupAttachment(Base);
		Tube->SetWorldLocation(Sous(Nn.X + 0.5, 2.99, Nn.Side));
		Tube->SetWorldRotation(FRotator(90.f, 0.f, 0.f));              // le cylindre (axe Z) couché le long de X
		Tube->SetWorldScale3D(FVector(0.05, 0.05, 1.22));
		UMaterialInstanceDynamic* M = ZMonde::Solid(this, FLinearColor(0.9f, 0.95f, 1.0f), 0.3f, 0.f, 12.f);
		Mids.Add(M);
		Tube->SetMaterial(0, M);
		Tube->SetCollisionProfileName(TEXT("NoCollision"));
		Tube->SetCanEverAffectNavigation(false);
		Tube->SetCastShadow(false);
		Tube->RegisterComponent();
		AddLight(FVector(Nn.X + 0.5, 2.85, Nn.Side + (Nn.Side > -50.0 ? -0.8 : 0.8)), Neon, 2.2f, 11.f, Nn.Kind, true, FVector::ZeroVector, 35.f, M, 12.f);
	}
	// le feu rouge au fond du tunnel est
	{
		UStaticMeshComponent* Feu = NewObject<UStaticMeshComponent>(this, TEXT("FeuRouge"));
		Feu->SetStaticMesh(ZMonde::Cube());
		Feu->SetupAttachment(Base);
		Feu->SetWorldLocation(Sous(-17.0, 0.5, -53.7));
		Feu->SetWorldScale3D(FVector(0.1, 0.02, 0.1));
		UMaterialInstanceDynamic* M = ZMonde::Solid(this, FLinearColor(1.0f, 0.1f, 0.05f), 0.4f, 0.f, 24.f);
		Mids.Add(M);
		Feu->SetMaterial(0, M);
		Feu->SetCollisionProfileName(TEXT("NoCollision"));
		Feu->SetCastShadow(false);
		Feu->RegisterComponent();
		AddLight(FVector(-17.0, 0.5, -53.4), FLinearColor(1.0f, 0.08f, 0.04f), 0.8f, 5.f, 0, false);
	}
	// une seule lumière vacille encore dans la deuxième voiture ; la première est presque morte
	AddLight(FVector(Cars[1] - 3.0, 2.0, CarZ), FLinearColor(0.85f, 0.92f, 1.0f), 1.1f, 7.f, 1, false);
	AddLight(FVector(Cars[0] + 2.0, 1.9, CarZ), FLinearColor(0.85f, 0.9f, 1.0f), 0.35f, 5.f, 2, false);
	AddLight(FVector(-46.5, 2.5, -57.6), FLinearColor(0.3f, 1.0f, 0.5f), 0.12f, 2.5f, 0, false);          // « SORTIE »
	AddLight(FVector(-46.5, 3.4 + 2.5, -69.0), FLinearColor(0.75f, 0.82f, 0.95f), 4.0f, 14.f, 0, true, FVector(0, -0.55, 1), 40.f);
	AddText(TEXT("Texte_Fermee"), TEXT("STATION FERMÉE<br>PAR ORDRE DE LA PRÉFECTURE"), 0.18f, FColor(242, 242, 235), FVector(-58.5, 1.9, -44.19), PI);
	AddText(TEXT("Texte_Marche"), TEXT("Sortie Place du Marché"), 0.16f, FColor(242, 242, 235), FVector(-58.5, 2.35, -45.95), PI);
	AddText(TEXT("Texte_Tanneurs"), TEXT("Sortie Rue des Tanneurs"), 0.16f, FColor(242, 242, 235), FVector(-36.5, 2.35, -45.95), PI);
	AddText(TEXT("Texte_Gare"), TEXT("Sortie<br>Avenue de la Gare"), 0.18f, FColor(242, 242, 235), FVector(-46.5, 2.75, -58.04), 0.0);

	// on ne descend pas sur les voies : on traverse par les portes arrachées de la rame
	for (int32 Side = 0; Side < 2; ++Side)
	{
		const double Z0 = Side == 0 ? -50.4 : -54.0;
		const double Z1 = Side == 0 ? -50.0 : -53.6;
		TArray<double> Cuts = {-70.0};
		for (const double Cx : Cars)
		{
			const double Dx = Cx + (Side == 0 ? DoorN : DoorS);
			Cuts.Add(Dx - DoorHalf);
			Cuts.Add(Dx + DoorHalf);
		}
		Cuts.Add(-24.0);
		for (int32 I = 0; I + 1 < Cuts.Num(); I += 2)
		{
			AddBlock(*FString::Printf(TEXT("Bord_Quai_%d_%d"), Side, I / 2), Cuts[I], Z0, Cuts[I + 1], Z1, Ballast, 1.2);
		}
	}
	// le palier au pied de l'escalier : on remonte par le passage, pas à pied (souterrain.gd)
	AddBlock(TEXT("Palier_Escalier"), -48.0, -61.0, -45.0, -60.0, 0.0, 3.2);
}

// ================================================================================================= passages
int32 AZSouterrain::Nearest(const FVector2D& Me, bool& bDeny) const
{
	int32 Best = -1;
	double BestD = 1e9;
	bDeny = false;
	for (int32 I = 0; I < int32(UE_ARRAY_COUNT(Passages)); ++I)
	{
		const double D = FVector2D::Distance(Me, FVector2D(Passages[I].X, Passages[I].Z));
		if (D < Passages[I].R && D < BestD)
		{
			Best = I;
			BestD = D;
		}
	}
	for (int32 I = 0; I < int32(UE_ARRAY_COUNT(Refus)); ++I)
	{
		const double D = FVector2D::Distance(Me, FVector2D(Refus[I].X, Refus[I].Z));
		if (D < Refus[I].R && D < BestD)
		{
			Best = I;
			BestD = D;
			bDeny = true;
		}
	}
	return Best;
}

float AZSouterrain::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P || PendingLink >= 0)
	{
		return -1.f;
	}
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	const bool bMeUnder = Me.Y < SousY + 15.0;
	bool bDeny = false;
	const int32 I = Nearest(FVector2D(Me.X, Me.Z), bDeny);
	if (I < 0)
	{
		return -1.f;
	}
	if (bDeny ? !bMeUnder : (Passages[I].bFrom_Under != bMeUnder))
	{
		return -1.f;                     // le même endroit, mais l'autre monde (la rue au-dessus du métro)
	}
	const FVector2D At = bDeny ? FVector2D(Refus[I].X, Refus[I].Z) : FVector2D(Passages[I].X, Passages[I].Z);
	return float(FVector2D::Distance(FVector2D(Me.X, Me.Z), At));
}

bool AZSouterrain::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	if (!P)
	{
		return false;
	}
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	bool bDeny = false;
	const int32 I = Nearest(FVector2D(Me.X, Me.Z), bDeny);
	if (I < 0)
	{
		return false;
	}
	if (bDeny)
	{
		Out.Text = Refus[I].Txt;
		Out.bCan = false;
		return true;
	}
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (I == 0 && Pr && !Pr->bPlan)
	{
		Out.Text = TEXT("Plaque scellée par la police : la clé est au commissariat");
		Out.bCan = false;
		return true;
	}
	Out.Text = Passages[I].Txt;
	Out.bCan = true;
	return true;
}

void AZSouterrain::Interact(AZPlayerCharacter* P)
{
	FZPrompt Pr;
	if (!P || !Prompt(P, Pr))
	{
		return;
	}
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	bool bDeny = false;
	const int32 I = Nearest(FVector2D(Me.X, Me.Z), bDeny);
	if (!Pr.bCan)
	{
		if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this)) Au->Play(TEXT("deny"), -4.f);
		P->Say(Pr.Text, Deny);
		return;
	}
	if (PendingLink < 0 && I >= 0 && I < int32(UE_ARRAY_COUNT(Passages))) Go(I);
}

void AZSouterrain::Go(int32 Link)
{
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this)) Au->Play(TEXT("clunk"), -6.f);
	PendingLink = Link;
	FadeT = 0.f;
	if (APlayerController* Pc = GetWorld()->GetFirstPlayerController())
	{
		if (Pc->PlayerCameraManager)
		{
			Pc->PlayerCameraManager->StartCameraFade(0.f, 1.f, 0.3f, FLinearColor::Black, false, true);
		}
	}
}

void AZSouterrain::Jump()
{
	const FPassage& L = Passages[PendingLink];
	APlayerController* Pc = GetWorld()->GetFirstPlayerController();
	if (AZPlayerCharacter* P = Pc ? Cast<AZPlayerCharacter>(Pc->GetPawn()) : nullptr)
	{
		double Y = L.bToUnder ? SousY : 0.0;
		if (!L.bToUnder)
		{
			// dans la rue, le sol n'est pas tout à fait à 0 : on le cherche sous le point d'arrivée
			FHitResult H;
			FCollisionQueryParams Q(SCENE_QUERY_STAT(ZSousSol), false, P);
			if (GetWorld()->LineTraceSingleByChannel(H, ZCoord::ToUE(L.ToX, 6.0, L.ToZ), ZCoord::ToUE(L.ToX, -6.0, L.ToZ), ECC_Visibility, Q))
			{
				Y = H.ImpactPoint.Z / 100.0;
			}
		}
		P->PlaceAtMap(L.ToX, L.ToZ, L.ToYaw, Y);
        for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
        {
            auto* Other=It->Get();
            auto* Ally=Other ? Cast<AZPlayerCharacter>(Other->GetPawn()) : nullptr;
            if (!Ally || Ally==P) continue;
            const FVector Side=P->GetActorRightVector()*90.;
            const FVector Center=P->GetActorLocation();
            const FRotator Facing=P->GetActorRotation();
            Ally->GetCharacterMovement()->StopMovementImmediately();
            if (!Ally->TeleportTo(Center+Side,Facing) && !Ally->TeleportTo(Center-Side,Facing))
                Ally->SetActorLocation(Center,false,nullptr,ETeleportType::TeleportPhysics);
            Other->SetControlRotation(Facing);
            Other->ClientSetRotation(Facing,true);
            Ally->ForceNetUpdate();
        }
		if (UCharacterMovementComponent* Mv = P->GetCharacterMovement())
		{
			Mv->StopMovementImmediately();
		}
	}
	SetUnder(L.bToUnder);
}

// ================================================================================================= la ville au-dessus
void AZSouterrain::CaptureCity()
{
	bCaptured = true;
	UWorld* W = GetWorld();
	for (TActorIterator<ADirectionalLight> It(W); It; ++It)
	{
		if (ULightComponent* L = It->GetLightComponent())
		{
			CityLights.Add(L);
			CityLightBase.Add(L->Intensity);
		}
	}
	for (TActorIterator<ASkyLight> It(W); It; ++It)
	{
		if (USkyLightComponent* L = It->GetLightComponent())
		{
			CitySkies.Add(L);
			CitySkyBase.Add(L->Intensity);
		}
	}
	for (TActorIterator<AExponentialHeightFog> It(W); It; ++It)
	{
		Fog = It->GetComponent();
		if (Fog.IsValid())
		{
			FogBase = FVector2D(Fog->FogDensity, Fog->FogHeightFalloff);
		}
		break;
	}
}

void AZSouterrain::ApplyCity()
{
	const float K = FMath::Max(CityK, 0.02f);
	for (int32 I = 0; I < CityLights.Num(); ++I)
	{
		if (ULightComponent* L = CityLights[I].Get()) L->SetIntensity(CityLightBase[I] * K);
	}
	for (int32 I = 0; I < CitySkies.Num(); ++I)
	{
		if (USkyLightComponent* L = CitySkies[I].Get()) L->SetIntensity(CitySkyBase[I] * K);
	}
}

void AZSouterrain::SetUnder(bool bNow)
{
	if (!bCaptured)
	{
		CaptureCity();
	}
	bUnder = bNow;
	// la brume de la ville épaissit en descendant : 40 m plus bas elle noierait tout ; dessous, un voile léger et égal
	if (UExponentialHeightFogComponent* F = Fog.Get())
	{
		F->SetFogDensity(bNow ? 0.012f : float(FogBase.X));
		F->SetFogHeightFalloff(bNow ? 0.001f : float(FogBase.Y));
	}
}

// ================================================================================================= chaque image
void AZSouterrain::Tick(float Dt)
{
	Super::Tick(Dt);
	T += Dt;
	APlayerController* Pc = GetWorld()->GetFirstPlayerController();
	AZPlayerCharacter* P = Pc ? Cast<AZPlayerCharacter>(Pc->GetPawn()) : nullptr;

	// le passage en cours : 0,3 s au noir, on saute, 0,25 s, on revient en 0,5 s
	if (PendingLink >= 0)
	{
		const float Before = FadeT;
		FadeT += Dt;
		if (Before < 0.3f && FadeT >= 0.3f)
		{
			Jump();
		}
		if (Before < 0.55f && FadeT >= 0.55f)
		{
			if (Pc && Pc->PlayerCameraManager)
			{
				Pc->PlayerCameraManager->StartCameraFade(1.f, 0.f, 0.5f, FLinearColor::Black, false, false);
			}
			PendingLink = -1;
		}
	}
	if (!P)
	{
		return;
	}
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	const int32 Zone = ZoneAt(Me);
	const bool bNowUnder = Me.Y < SousY + 15.0;
	if (bNowUnder != bUnder)
	{
		SetUnder(bNowUnder);
	}

	// l'état de la progression : égouts, métro, ressorti derrière le barrage
	if (UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this); Pr && GetNetMode()!=NM_Client)
    {
        if (Zone == 1 && Pr->Sous < 1)
		{
			Pr->Sous = 1;
		}
		else if (Zone == 2 && Pr->Sous < 2)
		{
			Pr->Sous = 2;
		}
		else if (!bNowUnder && Pr->Sous == 2 && Me.Z > 117.5)
		{
			Pr->Sous = 3;
		}
	}
	if (Zone > 0)
	{
		if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
		{
			M->OpenZone(Zone == 1 ? FName(TEXT("egouts")) : FName(TEXT("metro")));
		}
	}

	// soleil et ciel : baissés en 1,5 s dessous (le relief de la ville est à 40 m au-dessus, la lumière passerait)
	const float Want = bUnder ? 0.f : 1.f;
	const float K = FMath::FInterpConstantTo(CityK, Want, Dt, 1.f / 1.5f);
	if (bCaptured && !FMath::IsNearlyEqual(K, CityK))
	{
		CityK = K;
		ApplyCity();
	}

	// ambiances : l'eau dans les égouts, le tunnel dans le métro (fondu en 0,5 s)
	UZAudioSubsystem* Au = UZAudioSubsystem::Get(this);
	auto Amb = [Au, Dt](TObjectPtr<UAudioComponent>& C, float& Vol, float Target, FName Snd)
	{
		Vol = FMath::Lerp(Vol, Target, FMath::Min(1.f, Dt * 2.f));
		if (Vol > -70.f && !C && Au)
		{
			C = Au->Ambiance(Snd, 0.f);
		}
		if (C)
		{
			if (Vol <= -70.f)
			{
				C->Stop();
				C = nullptr;
			}
			else
			{
				C->SetVolumeMultiplier(FMath::Pow(10.f, Vol / 20.f) * UZPartieSubsystem::AmbK(Au));
			}
		}
	};
	Amb(AmbE, VolE, Zone == 1 ? -6.f : -80.f, TEXT("amb_egouts"));
	Amb(AmbM, VolM, Zone == 2 ? -5.f : -80.f, TEXT("amb_metro"));
	if (bNowUnder && Au)
	{
		DripT -= Dt;
		if (DripT <= 0.f)
		{
			DripT = FMath::FRandRange(1.5f, 5.f);
			const float A = FMath::FRand() * 2.f * PI;
			const float D = FMath::FRandRange(2.f, 8.f);
			Au->PlayAmbAt(TEXT("goutte"), Sous(Me.X + FMath::Sin(A) * D, 2.5, Me.Z + FMath::Cos(A) * D), -6.f);
		}
	}

	// les lumières qui grésillent ou vacillent (seulement quand on est dessous : sinon personne ne les voit)
	if (!bNowUnder)
	{
		return;
	}
	for (FZLumiereSous& E : Lums)
	{
		if (!E.L || E.Kind == 0)
		{
			continue;
		}
		float On = 1.f;
		if (E.Kind == 1)
		{
			const float S = FMath::Sin(T * 23.f + E.Seed) + FMath::Sin(T * 7.3f + E.Seed * 2.f) + FMath::Sin(T * 1.7f + E.Seed);
			On = S > 1.6f ? 0.f : (S > 1.1f ? 0.35f : 1.f);
		}
		else
		{
			On = 0.82f + 0.18f * FMath::Sin(T * 1.3f + E.Seed) * FMath::Sin(T * 0.7f + E.Seed);
		}
		E.L->SetIntensity(E.Base * On);
		if (E.Emit)
		{
			E.Emit->SetScalarParameterValue(TEXT("EmissionForce"), E.EmitBase * On);
		}
	}
}
