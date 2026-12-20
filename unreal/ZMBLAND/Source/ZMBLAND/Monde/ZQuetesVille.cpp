#include "Monde/ZQuetesVille.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Zombies/ZZombie.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Core/ZCoord.h"
#include "ZMBLAND.h"
#include "Components/PointLightComponent.h"
#include "Components/SceneComponent.h"
#include "Components/SpotLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/TextRenderComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "NavigationSystem.h"

namespace
{
	// campagne.gd et quetes.gd (repère carte, m)
	const FVector CoolerMap(64.6, 0.78, 60.55);
	const FVector2D HouseMin(61.7, 59.7);            // HOUSE [61, 59, 75, 70], 0,7 m en dedans des murs
	const FVector2D HouseMax(74.3, 69.3);
	const FVector2D HouseZombies[2] = {FVector2D(69.5, 61.6), FVector2D(72.6, 62.4)};
	const FVector MachineMap(50.38, 0.0, 100.9);
	const FBox2D Lab(FVector2D(41.0, 98.0), FVector2D(51.0, 103.0));
	const FVector StabMap(13.4, 0.5, 60.1);
	const FVector PlanMap(-17.45, 0.79, 64.2);
	const FVector JerryMap(-31.2, 0.0, 98.2);
	const FVector2D HatchAt(19.5, 140.1);
	const FVector HatchLamp(20.0, 1.7, 140.95);
	const FVector2D GeneAt(23.4, 146.0);
	const FVector2D PharmaAt(9.0, 65.5);
	const FVector2D PharmaSpots[6] = {FVector2D(9.0, 79.0), FVector2D(2.5, 80.0), FVector2D(16.5, 79.5), FVector2D(-1.0, 76.5),
		FVector2D(20.5, 76.0), FVector2D(9.0, 52.5)};
	constexpr double BarrageZ = 116.0;               // act2.gd BARRAGE_Z : le grillage de l'armée
	// les projecteurs du camp : pied, point visé
	const FVector2D FloodDefs[3][2] = {{FVector2D(5.0, 139.5), FVector2D(17.0, 135.5)}, {FVector2D(31.5, 144.5), FVector2D(22.0, 136.0)},
		{FVector2D(43.5, 132.5), FVector2D(28.0, 135.0)}};
	constexpr float FloodCd = 9000.f;

	const FLinearColor Gold = FLinearColor(FColor(255, 216, 74));
	const FLinearColor Green = FLinearColor(FColor(140, 255, 92));
	const FLinearColor Blue = FLinearColor(FColor(111, 208, 255));

	/** Repère local de Godot (x, y en haut, z) -> repère local de l'acteur (m). */
	FVector Gd(double X, double Y, double Z) { return FVector(X, Z, Y); }

	AZPlayerCharacter* ThePlayer(const UObject* Ctx)
	{
		const UWorld* W = Ctx ? Ctx->GetWorld() : nullptr;
		const APlayerController* Pc = W ? W->GetFirstPlayerController() : nullptr;
		return Pc ? Cast<AZPlayerCharacter>(Pc->GetPawn()) : nullptr;
	}

	UStaticMesh* Sphere() { return LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Sphere.Sphere")); }

	/** Un maillage de base (cube, cylindre, sphère : 1 m) de taille S, en P (m, repère du parent), sans collision. */
	UStaticMeshComponent* Shape(AActor* Owner, USceneComponent* Parent, const TCHAR* Name, UStaticMesh* Sm, const FVector& S, const FVector& P, UMaterialInterface* M)
	{
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Owner, Name);
		C->SetStaticMesh(Sm);
		C->SetupAttachment(Parent);
		C->SetRelativeScale3D(S);
		C->SetRelativeLocation(P * 100.f);
		C->SetMaterial(0, M);
		C->SetCollisionProfileName(TEXT("NoCollision"));
		C->SetCanEverAffectNavigation(false);
		C->SetCastShadow(S.GetMin() > 0.05f);
		C->RegisterComponent();
		return C;
	}

	/** Un modèle du registre mis à la taille voulue (m, repère Unreal) sans le déformer, posé par le bas en P. */
	UStaticMeshComponent* Fit(AActor* Owner, USceneComponent* Parent, const TCHAR* Name, UStaticMesh* Sm, const FVector& Size, const FVector& P, const FRotator& R)
	{
		const FBox B = Sm->GetBoundingBox();
		const FVector E = B.GetSize();
		float K = 1.f;
		if (E.X > 0.1 && E.Y > 0.1 && E.Z > 0.1)
		{
			K = FMath::Min3(Size.X * 100.f / E.X, Size.Y * 100.f / E.Y, Size.Z * 100.f / E.Z);
		}
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Owner, Name);
		C->SetStaticMesh(Sm);
		C->SetupAttachment(Parent);
		C->SetRelativeScale3D(FVector(K));
		C->SetRelativeRotation(R);
		const FVector Off = R.RotateVector(FVector(-B.GetCenter().X, -B.GetCenter().Y, -B.Min.Z) * K);
		C->SetRelativeLocation(P * 100.f + Off);
		C->SetCollisionProfileName(TEXT("NoCollision"));
		C->SetCanEverAffectNavigation(false);
		C->RegisterComponent();
		return C;
	}

	UPointLightComponent* MakeGlow(AActor* Owner, USceneComponent* Parent, const TCHAR* Name, const FLinearColor& Col, float Cd, float RadiusM, const FVector& P)
	{
		UPointLightComponent* L = NewObject<UPointLightComponent>(Owner, Name);
		L->SetupAttachment(Parent);
		L->SetRelativeLocation(P * 100.f);
		L->SetLightColor(Col);
		L->SetIntensityUnits(ELightUnits::Candelas);
		L->SetIntensity(Cd);
		L->SetAttenuationRadius(RadiusM * 100.f);
		L->SetCastShadows(false);
		L->RegisterComponent();
		return L;
	}

	/** Un texte (il regarde +X ; Pitch 90 : couché, tourné vers le haut). */
	UTextRenderComponent* MakeText(AActor* Owner, USceneComponent* Parent, const TCHAR* Name, const FString& Txt, float SizeCm, const FColor& Col, const FVector& P, const FRotator& R)
	{
		UTextRenderComponent* T = NewObject<UTextRenderComponent>(Owner, Name);
		T->SetupAttachment(Parent);
		T->SetText(FText::FromString(Txt));
		T->SetHorizontalAlignment(EHTA_Center);
		T->SetVerticalAlignment(EVRTA_TextCenter);
		T->SetWorldSize(SizeCm);
		T->SetTextRenderColor(Col);
		T->SetRelativeLocation(P * 100.f);
		T->SetRelativeRotation(R);
		T->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		T->RegisterComponent();
		return T;
	}

	void Snd(const UObject* Ctx, FName N, float Db)
	{
		if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(Ctx)) Au->Play(N, Db);
	}

	void SndAt(const UObject* Ctx, FName N, const FVector& Where, float Db)
	{
		if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(Ctx)) Au->PlayAt(N, Where, Db);
	}

	/** Le sol sous (x, z) (repère carte), en Unreal. */
	FVector GroundAt(UWorld* W, double X, double Z, double Y = 0.0)
	{
		FVector At = ZCoord::ToUE(X, Y, Z);
		FHitResult H;
		FCollisionQueryParams Q(SCENE_QUERY_STAT(ZQueteSol), false);
		if (W && W->LineTraceSingleByChannel(H, At + FVector(0, 0, 150.f), At - FVector(0, 0, 300.f), ECC_Visibility, Q))
		{
			At.Z = H.ImpactPoint.Z;
		}
		return At;
	}

	/** Un zombie de quête (civil par défaut) posé en (x, z) de la carte. */
	FZZombieSpawn Zed(const FVector2D& At, FName Type, FName Kind, float Speed, float Hp)
	{
		FZZombieSpawn S;
		S.X = At.X;
		S.Z = At.Y;
		S.Yaw = FMath::FRandRange(0.f, 2.f * PI);
		S.Type = Type;
		S.Kind = Kind;
		S.Speed = Speed;
		S.Hp = Hp;
		S.Quartier = TEXT("quete");
		return S;
	}
}

// ================================================================================================= base
AZQueteActeur::AZQueteActeur()
{
	PrimaryActorTick.bCanEverTick = false;
	Base = CreateDefaultSubobject<USceneComponent>(TEXT("Base"));
	SetRootComponent(Base);
}

void AZQueteActeur::BeginPlay()
{
	Super::BeginPlay();
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Register(this);
	}
}

void AZQueteActeur::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

float AZQueteActeur::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P || !Active())
	{
		return -1.f;
	}
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	const FVector Here = ZCoord::ToMap(GetActorLocation());
	if (FMath::Abs(Me.Y - Here.Y) > 2.5)
	{
		return -1.f;                     // un autre étage (ou le souterrain)
	}
	const float D = FVector2D::Distance(FVector2D(Me.X, Me.Z), UseAt);
	return D < Reach ? D : -1.f;
}

bool AZQueteActeur::Marker(FVector& Where) const
{
	if (!bMarker || !Active())
	{
		return false;
	}
	Where = GetActorLocation() + FVector(0.f, 0.f, 15.f);
	return true;
}

// ================================================================================================= objets ramassés
void AZObjetQuete::Setup(FName InKind, const FVector& MapAt, float Yaw)
{
	Kind = InKind;
	SetActorLocation(ZCoord::ToUE(MapAt.X, MapAt.Y, MapAt.Z));
	SetActorRotation(FRotator(0.f, ZCoord::ObjectYaw(Yaw), 0.f));
	UseAt = FVector2D(MapAt.X, MapAt.Z);
	Reach = Kind == "jerrican" ? 1.4f : 1.5f;
	bMarker = true;
	Build();
}

void AZObjetQuete::Build()
{
	using ZMonde::Piece;
	using ZMonde::Solid;
	UZAssetsSubsystem* A = UZAssetsSubsystem::Get(this);
	if (Kind == "stab")
	{
		// une mallette isotherme blanche à bande bleue, « STABILISANT » sur le dessus
		Piece(this, Base, TEXT("Mallette"), Gd(0.32, 0.14, 0.22), Gd(0, 0.07, 0), Solid(this, FLinearColor(FColor(219, 222, 219)), 0.45f), false);
		Piece(this, Base, TEXT("Bande"), Gd(0.325, 0.03, 0.225), Gd(0, 0.08, 0), Solid(this, FLinearColor(FColor(31, 89, 191)), 0.5f), false);
		MakeText(this, Base, TEXT("Titre"), TEXT("STABILISANT"), 3.2f, FColor(18, 58, 122), Gd(0, 0.1415, 0), FRotator(90.f, 0.f, 0.f));
		Glow = MakeGlow(this, Base, TEXT("Lueur"), FLinearColor(0.6f, 0.8f, 1.f), 14.f, 1.3f, Gd(0, 0.25, 0));
	}
	else if (Kind == "plan")
	{
		// un tirage bleu plié en quatre, les galeries en blanc, le tampon rouge de la police ; la clé à béquille dessus
		USceneComponent* Sheet = NewObject<USceneComponent>(this, TEXT("Feuille"));
		Sheet->SetupAttachment(Base);
		Sheet->SetRelativeRotation(FRotator(0.f, ZCoord::ObjectYaw(0.25), 0.f));
		Sheet->RegisterComponent();
		UMaterialInterface* BlueP = Solid(this, FLinearColor(FColor(41, 77, 133)), 0.85f);
		UMaterialInterface* Ink = Solid(this, FLinearColor(FColor(217, 230, 242)), 0.8f);
		for (int32 f = 0; f < 4; ++f)
		{
			const double Fx = (f % 2) * 0.21 - 0.105;
			const double Fz = (f / 2) * 0.15 - 0.075;
			UStaticMeshComponent* C = Piece(this, Sheet, FName(*FString::Printf(TEXT("Pli%d"), f)), Gd(0.205, 0.004, 0.145), Gd(Fx, 0.002 + (f % 2) * 0.001, Fz), BlueP, false);
			C->SetRelativeRotation(FRotator(0.f, 0.f, (f % 2) ? -0.7f : 0.7f));
		}
		for (int32 k = 0; k < 5; ++k)
		{
			UStaticMeshComponent* C = Piece(this, Sheet, FName(*FString::Printf(TEXT("Galerie%d"), k)), Gd(0.3, 0.002, 0.005), Gd(-0.02, 0.0055, -0.04 + k * 0.035), Ink, false);
			C->SetRelativeRotation(FRotator(0.f, (k % 2) ? -34.4f : 0.f, 0.f));
		}
		Shape(this, Sheet, TEXT("Tampon"), ZMonde::Cylinder(), FVector(0.06f, 0.06f, 0.002f), Gd(0.13, 0.0055, 0.07), Solid(this, FLinearColor(FColor(179, 20, 13)), 0.6f));
		MakeText(this, Sheet, TEXT("Titre"), TEXT("PLAN DES ÉGOUTS · SECTEUR 4"), 1.6f, FColor(232, 240, 248), Gd(0, 0.0058, 0.11), FRotator(90.f, 0.f, 0.f));
		UMaterialInterface* Steel = Solid(this, FLinearColor(FColor(107, 110, 115)), 0.35f, 1.f);
		UStaticMeshComponent* K1 = Piece(this, Base, TEXT("CleTige"), Gd(0.2, 0.014, 0.016), Gd(0.05, 0.012, 0.11), Steel, false);
		K1->SetRelativeRotation(FRotator(0.f, ZCoord::ObjectYaw(-0.5), 0.f));
		UStaticMeshComponent* K2 = Piece(this, Base, TEXT("CleBequille"), Gd(0.016, 0.014, 0.09), Gd(-0.04, 0.012, 0.06), Steel, false);
		K2->SetRelativeRotation(FRotator(0.f, ZCoord::ObjectYaw(-0.5), 0.f));
		Glow = MakeGlow(this, Base, TEXT("Lueur"), FLinearColor(1.f, 0.9f, 0.7f), 12.f, 1.3f, Gd(0, 0.25, 0));
	}
	else if (Kind == "jerrican")
	{
		if (UStaticMesh* Sm = A ? Cast<UStaticMesh>(A->Asset("ph/metal_jerrycan", UStaticMesh::StaticClass())) : nullptr)
		{
			Fit(this, Base, TEXT("Jerrican"), Sm, Gd(0.35, 0.45, 0.2), FVector::ZeroVector, FRotator::ZeroRotator);
		}
		else
		{
			// jerrican d'acier rouge : corps, poignée triple, bec
			UMaterialInterface* Red = Solid(this, FLinearColor(FColor(150, 28, 22)), 0.5f, 0.6f);
			Piece(this, Base, TEXT("Corps"), Gd(0.35, 0.4, 0.17), Gd(0, 0.2, 0), Red, false);
			Piece(this, Base, TEXT("Poignee"), Gd(0.2, 0.05, 0.03), Gd(-0.05, 0.43, 0), Red, false);
			Shape(this, Base, TEXT("Bec"), ZMonde::Cylinder(), FVector(0.045f, 0.045f, 0.05f), Gd(0.13, 0.42, 0), Solid(this, FLinearColor(FColor(40, 40, 40)), 0.4f, 1.f));
		}
		Glow = MakeGlow(this, Base, TEXT("Lueur"), FLinearColor(1.f, 0.85f, 0.6f), 10.f, 1.3f, Gd(0, 0.25, 0));
	}
	else
	{
		// la clé de la réserve : le vrai trousseau couché par terre, sinon une grosse clé de laiton ; l'étiquette rouge
		if (UStaticMesh* Sm = A ? Cast<UStaticMesh>(A->Asset("butin/cles", UStaticMesh::StaticClass())) : nullptr)
		{
			Fit(this, Base, TEXT("Trousseau"), Sm, FVector(0.18f, 0.18f, 0.18f), FVector(0.f, 0.f, 0.f), FRotator(0.f, 0.f, -90.f));
		}
		else
		{
			UMaterialInterface* Brass = Solid(this, FLinearColor(FColor(184, 148, 77)), 0.3f, 1.f, 0.25f);
			Piece(this, Base, TEXT("Tige"), Gd(0.13, 0.012, 0.03), Gd(0, 0.009, 0), Brass, false);
			for (int32 t = 0; t < 3; ++t)
			{
				Piece(this, Base, FName(*FString::Printf(TEXT("Dent%d"), t)), Gd(0.012, 0.012, 0.018), Gd(0.03 + t * 0.027, 0.009, 0.021), Brass, false);
			}
			Shape(this, Base, TEXT("Anneau"), ZMonde::Cylinder(), FVector(0.066f, 0.066f, 0.012f), Gd(-0.083, 0.009, 0), Brass);
		}
		UStaticMeshComponent* Tag = Piece(this, Base, TEXT("Etiquette"), Gd(0.1, 0.006, 0.06), Gd(-0.2, 0.006, 0.018), Solid(this, FLinearColor(FColor(179, 20, 13)), 0.6f), false);
		Tag->SetRelativeRotation(FRotator(0.f, ZCoord::ObjectYaw(0.4), 0.f));
		MakeText(this, Base, TEXT("Reserve"), TEXT("RÉSERVE"), 1.4f, FColor(244, 232, 208), Gd(-0.2, 0.0105, 0.018), FRotator(90.f, ZCoord::ObjectYaw(0.4), 0.f));
		Glow = MakeGlow(this, Base, TEXT("Lueur"), FLinearColor(1.f, 0.85f, 0.45f), 9.f, 1.3f, Gd(0, 0.25, 0));
	}
}

bool AZObjetQuete::Active() const
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!Pr)
	{
		return false;
	}
	if (Kind == "stab") return Pr->Stab == 0 && M && M->OpenDoors.Contains("reserve");
	if (Kind == "plan") return !Pr->bPlan;
	if (Kind == "jerrican") return Pr->Jerrican == 0;
	return Pr->PharmKey == 2;
}

bool AZObjetQuete::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	if (Kind == "stab") Out.Text = TEXT("Prendre le stabilisant");
	else if (Kind == "plan") Out.Text = TEXT("Prendre le plan des égouts et la clé de la plaque");
	else if (Kind == "jerrican") Out.Text = TEXT("Prendre le jerrican de carburant");
	else Out.Text = TEXT("Ramasser la clé de la réserve");
	return true;
}

void AZObjetQuete::Interact(AZPlayerCharacter* P)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || !P || !Active())
	{
		return;
	}
	Snd(this, TEXT("pickup"), -2.f);
	if (Kind == "stab")
	{
		Pr->Stab = 1;
		Pr->Say("marc_appel");
		P->Say(TEXT("STABILISANT"), Blue);
	}
	else if (Kind == "plan")
	{
		Pr->bPlan = true;
		Pr->Say("registre");
		P->Say(TEXT("PLAN DES ÉGOUTS · CLÉ DE LA PLAQUE"), Gold);
	}
	else if (Kind == "jerrican")
	{
		Pr->Jerrican = 1;
		P->Say(TEXT("JERRICAN DE CARBURANT · POUR LE CAMP"), Gold);
		Pr->Event("jerrican");
	}
	else
	{
		Pr->PharmKey = 3;
		P->Say(TEXT("CLÉ DE LA RÉSERVE"), Gold);
	}
	Destroy();
}

// ================================================================================================= portes fermées
AZPorteVille::AZPorteVille()
{
	PrimaryActorTick.bCanEverTick = true;
}

void AZPorteVille::Setup(FName InId, const FString& InLabel, bool bAlongX, double Mid, double S0, double S1, const FVector2D& InUseAt, const FString& LeafMat)
{
	Id = InId;
	Label = InLabel;
	UseAt = InUseAt;
	Reach = 1.6f;
	const double C = (S0 + S1) / 2.0;
	const FVector Center = bAlongX ? ZCoord::ToUE(C, 0.0, Mid) : ZCoord::ToUE(Mid, 0.0, C);
	SetActorLocation(Center);
	const float Lw = float(S1 - S0 - 0.16) / 2.f;
	UMaterialInterface* LeafM = ZMonde::Mat(LeafMat);
	UMaterialInterface* Inox = ZMonde::Mat(TEXT("kit_inox"));
	for (int32 i = 0; i < 2; ++i)
	{
		const double Sd = i == 0 ? 1.0 : -1.0;
		const double Along = i == 0 ? S0 + 0.08 : S1 - 0.08;
		const FVector Hinge = bAlongX ? ZCoord::ToUE(Along, 0.0, Mid) : ZCoord::ToUE(Mid, 0.0, Along);
		// sens du battant fermé (vers le milieu), puis ouvert : batiments.gd, rotation.y = ±1,65 (même côté)
		const FVector2D Xv = bAlongX ? FVector2D(Sd, 0.0) : FVector2D(0.0, Sd);
		const double A = i == 0 ? 1.65 : -1.65;
		const FVector2D Ov(Xv.X * FMath::Cos(A) + Xv.Y * FMath::Sin(A), -Xv.X * FMath::Sin(A) + Xv.Y * FMath::Cos(A));
		Closed[i] = FMath::RadiansToDegrees(FMath::Atan2(Xv.Y, Xv.X));
		Opened[i] = FMath::RadiansToDegrees(FMath::Atan2(Ov.Y, Ov.X));

		USceneComponent* Pv = NewObject<USceneComponent>(this, FName(*FString::Printf(TEXT("Gond%d"), i)));
		Pv->SetupAttachment(Base);
		Pv->SetRelativeLocation(Hinge - Center);
		Pv->SetRelativeRotation(FRotator(0.f, Closed[i], 0.f));
		Pv->RegisterComponent();
		UStaticMeshComponent* Leaf = ZMonde::Piece(this, Pv, FName(*FString::Printf(TEXT("Battant%d"), i)), FVector(Lw, 0.04f, 2.22f), FVector(Lw / 2.f, 0.f, 1.11f), LeafM, true);
		Leaf->SetCanEverAffectNavigation(false);
		// béquilles en inox des deux côtés : rosace et levier tourné vers le gond
		for (int32 s = 0; s < 2; ++s)
		{
			const float Y = s == 0 ? 0.034f : -0.034f;
			ZMonde::Piece(this, Pv, FName(*FString::Printf(TEXT("Rosace%d_%d"), i, s)), FVector(0.05f, 0.012f, 0.07f), FVector(Lw - 0.065f, Y * 0.75f, 1.05f), Inox, false);
			ZMonde::Piece(this, Pv, FName(*FString::Printf(TEXT("Levier%d_%d"), i, s)), FVector(0.13f, 0.022f, 0.022f), FVector(Lw - 0.115f, Y, 1.05f), Inox, false);
		}
		if (i == 0)
		{
			for (int32 s = 0; s < 2; ++s)
			{
				MakeText(this, Pv, *FString::Printf(TEXT("Nom%d"), s), Label, 6.f, FColor(230, 224, 207), FVector(Lw / 2.f, s == 0 ? 0.026f : -0.026f, 1.62f),
					FRotator(0.f, s == 0 ? 90.f : -90.f, 0.f));
			}
		}
		Leaves.Add(Pv);
	}
	if (IsOpen())
	{
		Open(true);
	}
}

bool AZPorteVille::IsOpen() const
{
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	return M && M->OpenDoors.Contains(Id);
}

void AZPorteVille::Open(bool bInstant)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->OpenDoors.Add(Id);
	}
	if (bInstant)
	{
		for (int32 i = 0; i < Leaves.Num(); ++i)
		{
			Leaves[i]->SetRelativeRotation(FRotator(0.f, Opened[i], 0.f));
		}
		Anim = -1.f;
		return;
	}
	Anim = 0.f;
	SndAt(this, TEXT("door"), GetActorLocation() + FVector(0.f, 0.f, 100.f), -2.f);
}

void AZPorteVille::Tick(float Dt)
{
	Super::Tick(Dt);
	if (Anim < 0.f)
	{
		return;
	}
	Anim += Dt;
	bool bDone = true;
	for (int32 i = 0; i < Leaves.Num(); ++i)
	{
		const float Dur = 1.3f + 0.15f * i;
		const float U = FMath::Clamp(Anim / Dur, 0.f, 1.f);
		bDone &= U >= 1.f;
		const float E = FMath::Sin(U * PI / 2.f);           // sinus, freiné à la fin
		const float Delta = FMath::FindDeltaAngleDegrees(Closed[i], Opened[i]);
		Leaves[i]->SetRelativeRotation(FRotator(0.f, Closed[i] + Delta * E, 0.f));
	}
	if (bDone)
	{
		Anim = -1.f;
	}
}

bool AZPorteVille::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!Pr || !M)
	{
		return false;
	}
	if (Id == "reserve")
	{
		Out.bCan = Pr->PharmKey >= 3;
		Out.Text = Out.bCan ? TEXT("Ouvrir la réserve avec la clé") : TEXT("Réserve de la pharmacie : fermée à clé");
	}
	else
	{
		Out.bCan = M->Survivant >= 1;
		Out.Text = Out.bCan ? FString::Printf(TEXT("Taper le code %s · ouvrir l'armurerie"), *M->Code("armurerie"))
			: FString(TEXT("Armurerie : porte blindée, il faut le code"));
	}
	return true;
}

void AZPorteVille::Interact(AZPlayerCharacter* P)
{
	FZPrompt Pp;
	if (!P || IsOpen() || !Prompt(P, Pp) || !Pp.bCan)
	{
		return;
	}
	if (Id == "armurerie")
	{
		Snd(this, TEXT("tick"), -6.f);
	}
	Open(false);
	P->Say(Id == "reserve" ? TEXT("RÉSERVE OUVERTE") : TEXT("ARMURERIE OUVERTE"), Green);
}

// ================================================================================================= maison Valcourt
AZGlaciere::AZGlaciere()
{
	PrimaryActorTick.bCanEverTick = true;
}

void AZGlaciere::BeginPlay()
{
	using ZMonde::Piece;
	using ZMonde::Solid;
	SetActorLocation(ZCoord::ToUE(CoolerMap));
	SetActorRotation(FRotator(0.f, ZCoord::ObjectYaw(0.12), 0.f));
	UseAt = FVector2D(CoolerMap.X, CoolerMap.Z);
	Reach = 1.7f;
	bMarker = true;
	// coque blanche, bande bleue, croix rouge, afficheur, voyant ; « VX-26 · +4 °C » ; le flacon dedans
	UMaterialInterface* Cool = Solid(this, FLinearColor(FColor(201, 205, 207)), 0.5f);
	UMaterialInterface* Red = Solid(this, FLinearColor(FColor(181, 29, 23)), 0.5f);
	Piece(this, Base, TEXT("Coque"), Gd(0.56, 0.36, 0.38), Gd(0, 0.18, 0), Cool, true);
	Piece(this, Base, TEXT("Bande"), Gd(0.565, 0.07, 0.385), Gd(0, 0.25, 0), Solid(this, FLinearColor(FColor(31, 95, 168)), 0.45f), false);
	Piece(this, Base, TEXT("CroixH"), Gd(0.16, 0.04, 0.02), Gd(-0.15, 0.14, 0.195), Red, false);
	Piece(this, Base, TEXT("CroixV"), Gd(0.04, 0.16, 0.02), Gd(-0.15, 0.14, 0.195), Red, false);
	Piece(this, Base, TEXT("Afficheur"), Gd(0.2, 0.06, 0.04), Gd(0, 0.33, 0.21), Solid(this, FLinearColor(FColor(5, 6, 6)), 0.9f), false);
	Led = Piece(this, Base, TEXT("Voyant"), Gd(0.12, 0.03, 0.01), Gd(0.12, 0.14, 0.195), Solid(this, FLinearColor(FColor(85, 200, 255)), 0.4f, 0.f, 6.f), false);
	LedRed = Solid(this, FLinearColor(FColor(255, 64, 48)), 0.4f, 0.f, 5.f);
	MakeText(this, Base, TEXT("Marque"), TEXT("VX-26 · +4 °C"), 2.2f, FColor(32, 50, 74), Gd(0.12, 0.08, 0.197), FRotator(0.f, 90.f, 0.f));
	Lid = NewObject<USceneComponent>(this, TEXT("Couvercle"));
	Lid->SetupAttachment(Base);
	Lid->SetRelativeLocation(Gd(0, 0.36, -0.19) * 100.f);
	Lid->RegisterComponent();
	Piece(this, Lid, TEXT("CouvercleCoque"), Gd(0.58, 0.06, 0.4), Gd(0, 0.03, 0.19), Cool, false);
	Vial = Shape(this, Base, TEXT("Flacon"), ZMonde::Cylinder(), FVector(0.05f, 0.05f, 0.12f), Gd(0, 0.3, 0), Solid(this, FLinearColor(FColor(85, 200, 255)), 0.4f, 0.f, 6.f));
	Light = MakeGlow(this, Base, TEXT("Lueur"), FLinearColor(0.4f, 0.75f, 1.f), 25.f, 2.4f, Gd(0, 0.5, 0.3));
	Super::BeginPlay();
	if (const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this))
	{
		if (Pr->Vaccine >= 1)
		{
			Taken(true);
		}
	}
}

bool AZGlaciere::Active() const
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	return Pr && Pr->Vaccine == 0;
}

void AZGlaciere::Tick(float Dt)
{
	Super::Tick(Dt);
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (Pr && !Pr->bHouseIn)
	{
		const AZPlayerCharacter* P = ThePlayer(this);
		const FVector Me = P ? ZCoord::ToMap(P->GetActorLocation()) : FVector::ZeroVector;
		if (P && Me.X > HouseMin.X && Me.X < HouseMax.X && Me.Z > HouseMin.Y && Me.Z < HouseMax.Y && Me.Y > -1.0 && Me.Y < 3.0)
		{
			// deux habitants de la maison attendaient dans le bureau du fond
			Pr->bHouseIn = true;
			if (UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
			{
				Pop->SpawnExtra(Zed(HouseZombies[0], "civil", "walk", 1.35f, 190.f), true);
				Pop->SpawnExtra(Zed(HouseZombies[1], "femme", "walk", 1.3f, 180.f), true);
			}
		}
	}
	if (LidAnim >= 0.f)
	{
		LidAnim = FMath::Min(1.f, LidAnim + Dt / 0.5f);
		Lid->SetRelativeRotation(FRotator(0.f, 0.f, -97.4f * FMath::Sin(LidAnim * PI / 2.f)));
		if (LidAnim >= 1.f)
		{
			LidAnim = -1.f;
		}
	}
}

void AZGlaciere::Taken(bool bInstant)
{
	Vial->SetVisibility(false);
	Led->SetMaterial(0, LedRed);
	Light->SetLightColor(FLinearColor(1.f, 0.35f, 0.25f));
	if (bInstant)
	{
		Lid->SetRelativeRotation(FRotator(0.f, 0.f, -97.4f));
	}
	else
	{
		LidAnim = 0.f;
	}
}

bool AZGlaciere::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	Out.Text = TEXT("Prendre le vaccin dans la glacière");
	return true;
}

void AZGlaciere::Interact(AZPlayerCharacter* P)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || !P || Pr->Vaccine != 0)
	{
		return;
	}
	Pr->Vaccine = 1;
	Taken(false);
	Snd(this, TEXT("pickup"), -2.f);
	P->Say(TEXT("PREMIÈRE DOSE DU VACCIN · IL MANQUE LE STABILISANT"), Blue);
}

// ================================================================================================= machine de synthèse
AZMachineSynthese::AZMachineSynthese()
{
	PrimaryActorTick.bCanEverTick = true;
}

void AZMachineSynthese::BeginPlay()
{
	using ZMonde::Solid;
	SetActorLocation(ZCoord::ToUE(MachineMap));
	UseAt = FVector2D(MachineMap.X - 0.6, MachineMap.Z);
	Reach = 1.6f;
	// l'écran regarde le labo (côté -x) : il éclaire, lisible même à la lampe
	Screen = MakeText(this, Base, TEXT("Ecran"), TEXT("PRÊTE"), 9.f, FColor(127, 224, 255), Gd(-0.041, 1.3, -0.3), FRotator(0.f, 180.f, 0.f));
	MakeText(this, Base, TEXT("Sous"), TEXT("VX-26 · SYNTHÈSE ASSISTÉE"), 3.2f, FColor(74, 143, 168), Gd(-0.041, 1.14, -0.3), FRotator(0.f, 180.f, 0.f));
	LedR = Solid(this, FLinearColor(1.f, 0.15f, 0.1f), 0.4f, 0.f, 3.f);
	LedO = Solid(this, FLinearColor(1.f, 0.6f, 0.1f), 0.4f, 0.f, 3.f);
	LedG = Solid(this, FLinearColor(0.25f, 1.f, 0.35f), 0.4f, 0.f, 3.f);
	Led = Shape(this, Base, TEXT("Voyant"), Sphere(), FVector(0.035f), Gd(-0.03, 1.55, -0.55), LedR);
	VialNode = NewObject<USceneComponent>(this, TEXT("Flacon"));
	VialNode->SetupAttachment(Base);
	VialNode->SetRelativeLocation(Gd(0.15, 0.5, 0.48) * 100.f);
	VialNode->RegisterComponent();
	Shape(this, VialNode, TEXT("FlaconVerre"), ZMonde::Cylinder(), FVector(0.044f, 0.044f, 0.1f), FVector(0.f, 0.f, 0.05f), Solid(this, FLinearColor(0.35f, 0.75f, 1.f), 0.15f, 0.f, 1.2f));
	Shape(this, VialNode, TEXT("FlaconBouchon"), ZMonde::Cylinder(), FVector(0.048f, 0.048f, 0.025f), FVector(0.f, 0.f, 0.11f), Solid(this, FLinearColor(0.12f, 0.35f, 0.75f), 0.5f));
	Super::BeginPlay();
	if (UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this))
	{
		if (Pr->Machine == 1)
		{
			Pr->MachineT = FMath::Max(10.f, Pr->MachineT);      // une partie chargée en pleine synthèse
			WaveLeft = 8;
			WaveT = 4.f;
		}
	}
	Show();
}

void AZMachineSynthese::Show()
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	const int32 M = Pr ? Pr->Machine : 0;
	Led->SetMaterial(0, M == 0 ? LedR : (M == 1 ? LedO : LedG));
	Led->SetVisibility(true);
	VialNode->SetVisibility(M == 2, true);
	if (M == 0) { Screen->SetText(FText::FromString(TEXT("PRÊTE"))); Screen->SetTextRenderColor(FColor(127, 224, 255)); }
	else if (M >= 2) { Screen->SetText(FText::FromString(M == 2 ? TEXT("TERMINÉ") : TEXT("VIDE"))); Screen->SetTextRenderColor(FColor(140, 255, 92)); }
}

bool AZMachineSynthese::Active() const
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	return Pr && (Pr->Machine == 0 || Pr->Machine == 2);
}

bool AZMachineSynthese::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr)
	{
		return false;
	}
	if (Pr->Machine == 2)
	{
		Out.Text = TEXT("Prendre le vaccin fini");
		return true;
	}
	if (Pr->Vaccine == 1 && Pr->Stab == 1)
	{
		Out.Text = TEXT("Mettre la dose et le stabilisant, lancer la machine");
		return true;
	}
	Out.bCan = false;
	Out.Text = FString(TEXT("Machine de synthèse · il manque ")) + (Pr->Vaccine != 1 ? TEXT("la première dose") : TEXT("le stabilisant"));
	return true;
}

void AZMachineSynthese::Interact(AZPlayerCharacter* P)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || !P)
	{
		return;
	}
	const FVector Here = GetActorLocation() + FVector(0.f, 0.f, 120.f);
	if (Pr->Machine == 0 && Pr->Vaccine == 1 && Pr->Stab == 1)
	{
		Pr->Stab = 2;
		Pr->Machine = 1;
		Pr->MachineT = Duration;
		WaveLeft = 12;
		WaveT = 4.f;
		NoiseT = 0.f;
		SndAt(this, TEXT("power"), Here, 2.f);
		P->Say(TEXT("SYNTHÈSE EN COURS"), Blue);
		if (UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
		{
			Pop->Noise(Here, 40.f, TEXT("machine"));      // la horde l'entend comme un coup de feu
		}
		Show();
	}
	else if (Pr->Machine == 2)
	{
		Pr->Machine = 3;
		Snd(this, TEXT("pickup"), -2.f);
		P->Say(TEXT("VACCIN VX-26 TERMINÉ · À LIVRER AU CAMP"), Blue);
		Show();
	}
}

void AZMachineSynthese::Tick(float Dt)
{
	Super::Tick(Dt);
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr)
	{
		return;
	}
	T += Dt;
	if (Pr->Machine == 2)
	{
		VialNode->AddRelativeRotation(FRotator(0.f, FMath::RadiansToDegrees(Dt * 0.6f), 0.f));   // le flacon fini brille derrière la vitre
	}
	if (Pr->Machine != 1)
	{
		return;
	}
	Pr->MachineT -= Dt;
	const int32 Pct = FMath::Clamp(FMath::RoundToInt((1.f - Pr->MachineT / Duration) * 100.f), 0, 99);
	Screen->SetText(FText::FromString(FString::Printf(TEXT("SYNTHÈSE  %d %%"), Pct)));
	Led->SetVisibility(FMath::Fmod(T, 0.6f) < 0.35f);
	const FVector Here = GetActorLocation() + FVector(0.f, 0.f, 120.f);
	UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this);
	NoiseT += Dt;
	if (NoiseT >= 9.f && Pop)
	{
		NoiseT = 0.f;
		Pop->Noise(Here, 40.f, TEXT("machine"));
	}
	// la vague de renfort : par petits groupes, jamais plus de 14 autour
	WaveT -= Dt;
	if (WaveLeft > 0 && WaveT <= 0.f && Pop)
	{
		WaveT = FMath::FRandRange(3.f, 6.f);
		int32 Near = 0;
		for (const TWeakObjectPtr<AZZombie>& Wz : Pop->Zombies())
		{
			const AZZombie* Z = Wz.Get();
			Near += (Z && !Z->IsDead() && FVector::Dist(Z->GetActorLocation(), Here) < 3500.f) ? 1 : 0;
		}
		FVector At;
		if (Near < 14 && Pop->PickSpawn(14.f, 30.f, At))
		{
			const FVector M = ZCoord::ToMap(At);
			static const FName Types[4] = {"blouse", "civil", "civil", "femme"};
			const bool bRun = FMath::FRand() < 0.4f;
			FZZombieSpawn S = Zed(FVector2D(M.X, M.Z), Types[FMath::RandRange(0, 3)], bRun ? FName("run") : FName("walk"),
				bRun ? FMath::FRandRange(3.1f, 3.5f) : FMath::FRandRange(1.2f, 1.5f), bRun ? 210.f : 200.f);
			S.Y = M.Y;
			if (Pop->SpawnExtra(S, true))
			{
				--WaveLeft;
			}
		}
	}
	if (Pr->MachineT <= 0.f)
	{
		Pr->MachineT = 0.f;
		Pr->Machine = 2;
		Show();
		SndAt(this, TEXT("relay"), Here, 2.f);
		if (AZPlayerCharacter* P = ThePlayer(this))
		{
			P->Say(TEXT("LE VACCIN EST PRÊT"), Green);
		}
	}
}

// ================================================================================================= camp médical
AZDepot::AZDepot()
{
	PrimaryActorTick.bCanEverTick = true;
}

void AZDepot::BeginPlay()
{
	using ZMonde::Solid;
	SetActorLocation(ZCoord::ToUE(HatchAt.X, 0.0, HatchAt.Y));
	UseAt = HatchAt;
	// le voyant de la trappe (rouge, vert quand le vaccin est livré)
	Lamp = Shape(this, Base, TEXT("Voyant"), Sphere(), FVector(0.08f), FVector::ZeroVector, Solid(this, FLinearColor(FColor(255, 64, 48)), 0.4f, 0.f, 5.f));
	Lamp->SetWorldLocation(ZCoord::ToUE(HatchLamp));
	LampGreen = Solid(this, FLinearColor(FColor(64, 255, 112)), 0.4f, 0.f, 5.f);
	// les 3 projecteurs du camp (les mâts et les têtes sont dans le décor) : éteints sans carburant
	for (int32 k = 0; k < 3; ++k)
	{
		USpotLightComponent* L = NewObject<USpotLightComponent>(this, FName(*FString::Printf(TEXT("Projecteur%d"), k)));
		L->SetupAttachment(Base);
		L->SetLightColor(FLinearColor(1.f, 0.96f, 0.88f));
		L->SetIntensityUnits(ELightUnits::Candelas);
		L->SetIntensity(0.f);
		L->SetAttenuationRadius(3800.f);
		L->SetOuterConeAngle(42.f);
		L->SetInnerConeAngle(28.f);
		L->SetCastShadows(false);
		L->RegisterComponent();
		const FVector From = ZCoord::ToUE(FloodDefs[k][0].X, 3.7, FloodDefs[k][0].Y);
		const FVector To = ZCoord::ToUE(FloodDefs[k][1].X, 0.0, FloodDefs[k][1].Y);
		L->SetWorldLocationAndRotation(From, (To - From).Rotation());
		L->SetVisibility(false);
		Spots.Add(L);
	}
	Super::BeginPlay();
	if (const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this))
	{
		if (Pr->Vaccine >= 2) Lamp->SetMaterial(0, LampGreen);
		if (Pr->Jerrican >= 2) Floods(true);
	}
}

bool AZDepot::AtHatch(const AZPlayerCharacter* P) const
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!P || !Pr || Pr->Vaccine != 1) return false;
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	return FVector2D::Distance(FVector2D(Me.X, Me.Z), HatchAt) < 1.9;
}

bool AZDepot::AtGene(const AZPlayerCharacter* P) const
{
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!P || !Pr || Pr->Jerrican != 1) return false;
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	return FVector2D::Distance(FVector2D(Me.X, Me.Z), GeneAt) < 1.9;
}

float AZDepot::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P) return -1.f;
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	const FVector2D M2(Me.X, Me.Z);
	if (AtHatch(P)) return FVector2D::Distance(M2, HatchAt);
	if (AtGene(P)) return FVector2D::Distance(M2, GeneAt);
	return -1.f;
}

bool AZDepot::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr) return false;
	if (AtHatch(P))
	{
		if (Pr->bElise && Pr->RadioBusy()) { Out.bCan = false; Out.Text = TEXT("Attendre la fin du message avant le dépôt"); return true; }
  if (Pr->Machine >= 3 && !Pr->bElise) { Out.bCan = false; Out.Text = TEXT("Libérer Élise à la radio du camp avant le dépôt"); return true; }
		Out.bCan = Pr->Machine >= 3;
		Out.Text = Out.bCan ? TEXT("Déposer le vaccin dans le sas") : TEXT("Sas de dépôt · la première dose ne suffit pas : il faut le vaccin fini");
		return true;
	}
	if (AtGene(P))
	{
		Out.Text = TEXT("Verser le carburant dans le groupe électrogène");
		return true;
	}
	return false;
}

void AZDepot::Interact(AZPlayerCharacter* P)
{
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr || !P) return;
	if (AtHatch(P) && Pr->Machine >= 3 && Pr->bElise && !Pr->RadioBusy())
	{
		// le vaccin est livré : la dernière bataille commence (le Colosse et une dernière vague : lot U13)
		Pr->Vaccine = 2;
		Pr->Final = 1;
		Pr->FinalLeft = Pr->bCamille ? 3 : 6;
		Lamp->SetMaterial(0, LampGreen);
		Snd(this, TEXT("pickup"), -2.f);
		P->Say(TEXT("VACCIN LIVRÉ"), Green);
		Pr->Betrayal();
	}
	else if (AtGene(P))
	{
		Pr->Jerrican = 2;
		Floods(false);
		P->Say(TEXT("LES PROJECTEURS DU CAMP S'ALLUMENT"), Green);
		Pr->Event("projecteurs");
	}
}

void AZDepot::Floods(bool bInstant)
{
	for (USpotLightComponent* L : Spots)
	{
		L->SetVisibility(true);
		L->SetIntensity(bInstant ? FloodCd : 0.f);
	}
	if (!bInstant)
	{
		FloodAnim = 0.f;
		SndAt(this, TEXT("power"), ZCoord::ToUE(GeneAt.X, 1.0, GeneAt.Y), 0.f);
	}
}

void AZDepot::Tick(float Dt)
{
	Super::Tick(Dt);
	if (FloodAnim < 0.f) return;
	FloodAnim = FMath::Min(1.f, FloodAnim + Dt / 1.5f);
	for (USpotLightComponent* L : Spots)
	{
		L->SetIntensity(FloodCd * FloodAnim);
	}
	if (FloodAnim >= 1.f) FloodAnim = -1.f;
}

// ================================================================================================= chef d'orchestre
AZQuetesVille::AZQuetesVille()
{
	PrimaryActorTick.bCanEverTick = true;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Quetes")));
}

AZObjetQuete* AZQuetesVille::Objet(FName Kind, const FVector& MapAt, float Yaw)
{
	FActorSpawnParameters Sp;
	Sp.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	AZObjetQuete* O = GetWorld()->SpawnActor<AZObjetQuete>(AZObjetQuete::StaticClass(), FTransform::Identity, Sp);
	if (O) O->Setup(Kind, MapAt, Yaw);
	return O;
}

void AZQuetesVille::BeginPlay()
{
	Super::BeginPlay();
	UWorld* W = GetWorld();
	const UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!W || !Pr)
	{
		return;
	}
	FActorSpawnParameters Sp;
	Sp.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	// les portes fermées : réserve (mur z = 63, cases x 12–13), armurerie (mur x = -9, cases z 67–68)
	if (AZPorteVille* D = W->SpawnActor<AZPorteVille>(AZPorteVille::StaticClass(), FTransform::Identity, Sp))
	{
		D->Setup("reserve", TEXT("RÉSERVE"), true, 63.5, 12.0, 14.0, FVector2D(13.0, 64.4), TEXT("kit_peinture"));
	}
	if (AZPorteVille* D = W->SpawnActor<AZPorteVille>(AZPorteVille::StaticClass(), FTransform::Identity, Sp))
	{
		D->Setup("armurerie", TEXT("ARMURERIE"), false, -8.5, 67.0, 69.0, FVector2D(-9.9, 68.0), TEXT("kit_porte_acier"));
	}
	if (Pr->Stab == 0) Objet("stab", StabMap, 0.f);
	if (!Pr->bPlan) Objet("plan", PlanMap, 0.f);
	if (Pr->Jerrican == 0) Objet("jerrican", JerryMap, 0.6f);
	if (Pr->PharmKey == 2) DropKey(GroundAt(W, Pr->KeyAt.X, Pr->KeyAt.Y));
	W->SpawnActor<AZGlaciere>(AZGlaciere::StaticClass(), FTransform::Identity, Sp);
	W->SpawnActor<AZMachineSynthese>(AZMachineSynthese::StaticClass(), FTransform::Identity, Sp);
	W->SpawnActor<AZDepot>(AZDepot::StaticClass(), FTransform::Identity, Sp);
	UE_LOG(LogZMB, Log, TEXT("Quêtes de la ville : maison Valcourt, pharmacie, hôpital, commissariat, camp"));
}

void AZQuetesVille::DropKey(const FVector& At)
{
	const FVector M = ZCoord::ToMap(At);
	if (UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this))
	{
		Pr->KeyAt = FVector2D(M.X, M.Z);
	}
	Objet("cle", M, FMath::FRandRange(0.f, 2.f * PI));
}

void AZQuetesVille::SpawnPharmacist()
{
	UWorld* W = GetWorld();
	UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this);
	UNavigationSystemV1* Nav = W ? FNavigationSystem::GetCurrent<UNavigationSystemV1>(W) : nullptr;
	const AZPlayerCharacter* P = ThePlayer(this);
	if (!Pop || !Nav || !P)
	{
		return;
	}
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	// d'abord les coins de rue préparés, puis n'importe où dans le quartier (côté ville du barrage, à l'air libre)
	TArray<FVector2D> Spots(PharmaSpots, 6);
	for (int32 i = Spots.Num() - 1; i > 0; --i)
	{
		Spots.Swap(i, FMath::RandRange(0, i));
	}
	for (int32 k = 0; k < 40; ++k)
	{
		const float A = FMath::FRandRange(0.f, 2.f * PI);
		const float R = FMath::FRandRange(9.f, 28.f);
		Spots.Add(PharmaAt + FVector2D(FMath::Cos(A), FMath::Sin(A)) * R);
	}
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZPharmacien), false);
	for (const FVector2D& S : Spots)
	{
		if (S.Y > BarrageZ - 2.0 || S.Y < 17.0 || FVector2D::Distance(S, FVector2D(Me.X, Me.Z)) < 14.0)
		{
			continue;
		}
		FNavLocation L;
		if (!Nav->ProjectPointToNavigation(ZCoord::ToUE(S.X, 0.0, S.Y), L, FVector(80.f, 80.f, 300.f)))
		{
			continue;
		}
		FHitResult H;
		if (W->LineTraceSingleByChannel(H, L.Location + FVector(0, 0, 50.f), L.Location + FVector(0, 0, 1500.f), ECC_Visibility, Q))
		{
			continue;                    // sous un toit : il erre dehors
		}
		const FVector M = ZCoord::ToMap(L.Location);
		FZZombieSpawn Zs = Zed(FVector2D(M.X, M.Z), "blouse", "walk", 1.15f, 540.f);
		Zs.Y = M.Y;
		Pharmacist = Pop->SpawnExtra(Zs, false);
		if (Pharmacist.IsValid())
		{
			UE_LOG(LogZMB, Log, TEXT("Quêtes : le pharmacien erre en (%.1f, %.1f)"), M.X, M.Z);
		}
		return;
	}
}

void AZQuetesVille::Tick(float Dt)
{
	Super::Tick(Dt);
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(this);
	if (!Pr)
	{
		return;
	}
	const FVector2D Me = Pr->PlayerMap();
	if (Lab.IsInside(Me) && Pr->InCity())
	{
		Pr->bLabSeen = true;
	}
	// le pharmacien : il erre dans le quartier dès que la première dose est prise
	if (Pr->PharmKey == 0 && Pr->Vaccine == 1 && Pr->Stab == 0)
	{
		Pr->PharmKey = 1;
	}
	if (Pr->PharmKey != 1)
	{
		Pr->PharmacistAt.Reset();
		return;
	}
	if (AZZombie* Z = Pharmacist.Get())
	{
		if (!Z->IsDead())
		{
			const FVector M = ZCoord::ToMap(Z->GetActorLocation());
			Pr->PharmacistAt = FVector2D(M.X, M.Z);
			return;
		}
		// abattu : il lâche la clé à côté de lui, du côté du joueur (le corps s'étale en tombant)
		Pr->PharmKey = 2;
		Pr->PharmacistAt.Reset();
		const FVector Zl = Z->GetActorLocation();
		const FVector M = ZCoord::ToMap(Zl);
		const double ToP = FMath::Atan2(Me.Y - M.Z, Me.X - M.X);
		FVector Drop = GroundAt(GetWorld(), M.X, M.Z, M.Y);
		if (UNavigationSystemV1* Nav = FNavigationSystem::GetCurrent<UNavigationSystemV1>(GetWorld()))
		{
			for (int32 k = 0; k < 12; ++k)
			{
				const double A = ToP + FMath::FRandRange(-0.7f, 0.7f) * (1.0 + k * 0.3);
				const double R = FMath::FRandRange(1.3f, 1.6f);
				FNavLocation L;
				if (Nav->ProjectPointToNavigation(ZCoord::ToUE(M.X + FMath::Cos(A) * R, M.Y, M.Z + FMath::Sin(A) * R), L, FVector(30.f, 30.f, 200.f)))
				{
					const FVector Lm = ZCoord::ToMap(L.Location);
					Drop = GroundAt(GetWorld(), Lm.X, Lm.Z, Lm.Y + 0.3);
					break;
				}
			}
		}
		DropKey(Drop);
		if (AZPlayerCharacter* P = ThePlayer(this))
		{
			P->Say(TEXT("LE PHARMACIEN A LÂCHÉ UNE CLÉ"), Gold);
		}
		Pr->Event("cle_tombee");
		return;
	}
	SpawnCd -= Dt;
	if (SpawnCd <= 0.f && Pr->InCity())
	{
		SpawnCd = 2.f;
		// Le mode de test sans zombies doit permettre de finir la quête.
  const auto* Pop = UZPopulationSubsystem::Get(this);
  if (Pop && Pop->DisabledForTest())
  {
   Pr->PharmKey = 2;
   DropKey(GroundAt(GetWorld(), PharmaAt.X, PharmaAt.Y));
  }
  else SpawnPharmacist();
	}
}
