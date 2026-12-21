#include "Monde/ZRefuge.h"
#include "Progression/ZProgressionSubsystem.h"

#include "ZEntraide.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Progression/ZSaveSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Zombies/ZZombie.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Core/ZCoord.h"
#include "ZMBLAND.h"
#include "Components/StaticMeshComponent.h"
#include "Components/SceneComponent.h"
#include "Components/PointLightComponent.h"
#include "Camera/PlayerCameraManager.h"
#include "GameFramework/PlayerController.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"

namespace
{
	/** Repère local de la carte d'origine (x, y en haut, z vers l'avant) -> Unreal. */
	FVector Gd(double X, double Y, double Z) { return FVector(X, Z, Y); }

	struct FRefugeDef
	{
		const TCHAR* Id;
		const TCHAR* Name;
		const TCHAR* Kind;
		double X, Z, Yaw;
	};

	// refuges.gd LIST : id, nom, sorte, x, z, orientation
	const FRefugeDef Defs[] = {
		{ TEXT("forte"), TEXT("Lit de camp · salle forte"), TEXT("lit"), 35.5, -63.0, 0.0 },
		{ TEXT("maison"), TEXT("Lit de camp · maison de Valcourt"), TEXT("lit"), 70.0, 67.4, UE_DOUBLE_HALF_PI },
		{ TEXT("hopital"), TEXT("Lit de la salle de soins"), TEXT("lit_kit"), 69.4, 99.0, 0.0 },
		{ TEXT("camp"), TEXT("Radio du camp médical"), TEXT("radio"), 24.0, 142.5, 0.2 },
	};
}

AZRefuge::AZRefuge()
{
	PrimaryActorTick.bCanEverTick = false;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Refuge")));
}

void AZRefuge::SpawnAll(UWorld* W)
{
	if (!W)
	{
		return;
	}

	for (const FRefugeDef& D : Defs)
	{
		const double Hauteur = FName(D.Kind) == "radio" ? 1.2 : 0.;
		const FTransform Pose(FRotator(0., ZCoord::ObjectYaw(D.Yaw), 0.), ZCoord::Ground(D.X, D.Z, Hauteur));
		if (AZRefuge* R = W->SpawnActorDeferred<AZRefuge>(AZRefuge::StaticClass(), Pose, nullptr, nullptr, ESpawnActorCollisionHandlingMethod::AlwaysSpawn))
		{
			R->Setup(D.Id, D.Name, D.Kind, D.X, D.Z, D.Yaw);
			R->FinishSpawning(Pose);
		}
	}
}

void AZRefuge::Setup(FName InId, const FString& InName, FName InKind, double X, double Z, double Yaw)
{
	Id = InId;
	Name = InName;
	Kind = InKind;
	At = FVector2D(X, Z);
	MapYaw = Yaw;
}

void AZRefuge::BeginPlay()
{
	Super::BeginPlay();
	const FVector Localisation = ZCoord::ToMap(GetActorLocation());
	UE_LOG(LogZMB,Log,TEXT("Refuge %s : origine %.2f %.2f"),*Id.ToString(),Localisation.X,Localisation.Z);
	// le décor est là : on regarde si le lit tient avant de le poser (refuges.gd _free)
	if (Kind == "lit")
	{
		// Le mobilier importé occupe parfois l'emplacement prévu sur le plan.
		// Rester dans la même pièce, avec un sol et un accès dégagé.
		const FVector Origine = GetActorLocation();
		const FRotator Orientation = GetActorRotation();
		FCollisionQueryParams TestSol(TEXT("RefugeSol"), false, this);
		for (int32 I=0; I<50 && !Free(); ++I)
		{
			const int32 Pas = I/2;
			const double Angle = (Pas%8)*UE_DOUBLE_PI/4.;
			const double R = Pas==0 ? 0. : 55.*(1+(Pas-1)/8);
			const FVector Lieu = Origine + FVector(R*FMath::Cos(Angle),R*FMath::Sin(Angle),0.);
			const FVector Haut(0.,0.,100.);
			FHitResult Sol;
			if (GetWorld()->LineTraceTestByChannel(Origine+Haut,Lieu+Haut,ECC_Visibility,TestSol) ||
				!GetWorld()->LineTraceSingleByChannel(Sol,Lieu+Haut,Lieu-Haut,ECC_Visibility,TestSol) ||
				FMath::Abs(Sol.ImpactPoint.Z-Origine.Z)>12. || Sol.ImpactNormal.Z<.95) continue;
			SetActorLocationAndRotation(Sol.ImpactPoint,Orientation+FRotator(0.,I%2 ? 0. : 90.,0.));
		}
		if (!Free())
		{
			UE_LOG(LogZMB, Warning, TEXT("Refuge %s : pas la place pour le lit de camp, refuge retiré"), *Id.ToString());
			bShown = false;
			return;
		}
		const FVector PositionLit = ZCoord::ToMap(GetActorLocation());
		At = FVector2D(PositionLit.X,PositionLit.Z);
		UE_LOG(LogZMB,Log,TEXT("Refuge %s : lit installé %.2f %.2f"),*Id.ToString(),At.X,At.Y);
		BuildBed();
	}
	else if (Kind == "radio")
	{
		BuildRadio();
	}
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		Equiper(M->NiveauAbri.FindRef(Id));
		M->Register(this);
	}
}

void AZRefuge::Equiper(int32 Nouveau)
{
	const float Sol = Kind == "radio" ? -1.2f : 0.f;
	if (Niveau < 1 && Nouveau >= 1)
	{
		auto* Vert = ZMonde::Solid(this,FLinearColor(.07f,.6f,.37f),.5f,.2f,2.f);
		ZMonde::Piece(this,GetRootComponent(),NAME_None,FVector(.12,.12,.70),FVector(.52,0.,Sol+.35),ZMonde::Mat(TEXT("complexe_dark")),false);
		ZMonde::Piece(this,GetRootComponent(),NAME_None,FVector(.13,.13,.08),FVector(.52,0.,Sol+.74),Vert,false);
		UPointLightComponent* Lampe = NewObject<UPointLightComponent>(this);
		Lampe->SetupAttachment(GetRootComponent());
		Lampe->SetRelativeLocation(FVector(52.,0.,Sol*100.+85.));
		Lampe->SetCastShadows(false);
		Lampe->SetLightColor(FLinearColor(.70f,1.f,.82f));
		Lampe->SetAttenuationRadius(210.f);
		Lampe->SetIntensity(90.f);
		Lampe->RegisterComponent();
	}
	if (Niveau < 2 && Nouveau >= 2)
	{
		auto* Boite = ZMonde::Solid(this,FLinearColor(.04f,.22f,.13f));
		auto* Blanc = ZMonde::Solid(this,FLinearColor(.85f,.85f,.8f));
		ZMonde::Piece(this,GetRootComponent(),NAME_None,FVector(.32,.23,.26),FVector(.56,.30,Sol+.13),Boite,false);
		ZMonde::Piece(this,GetRootComponent(),NAME_None,FVector(.15,.04,.01),FVector(.56,.30,Sol+.264),Blanc,false);
		ZMonde::Piece(this,GetRootComponent(),NAME_None,FVector(.04,.15,.01),FVector(.56,.30,Sol+.266),Blanc,false);
	}
	Niveau = Nouveau;
}

void AZRefuge::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

bool AZRefuge::Free() const
{
	// 0,7 × 1,9 m, de 10 à 90 cm du sol : ni mur, ni meuble (les zombies et le joueur ne comptent pas)
	const FVector C = GetActorLocation() + FVector(0.f, 0.f, 50.f);
	const FCollisionShape Box = FCollisionShape::MakeBox(FVector(35.f, 95.f, 40.f));   // X large, Y le long du lit
	FCollisionObjectQueryParams Obj;
	Obj.AddObjectTypesToQuery(ECC_WorldStatic);
	Obj.AddObjectTypesToQuery(ECC_WorldDynamic);
	FCollisionQueryParams Q(TEXT("RefugeLibre"), false, this);
	return !GetWorld()->OverlapAnyTestByObjectType(C, GetActorQuat(), Obj, Box, Q);
}

void AZRefuge::BuildBed()
{
	using ZMonde::Piece;
	using ZMonde::Solid;
	USceneComponent* Base = GetRootComponent();
	UZAssetsSubsystem* A = UZAssetsSubsystem::Get(this);
	if (UStaticMesh* Sm = A ? Cast<UStaticMesh>(A->Asset("camp/lit_camp", UStaticMesh::StaticClass())) : nullptr)
	{
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this, TEXT("LitDeCamp"));
		C->SetStaticMesh(Sm);
		C->SetupAttachment(Base);
		C->SetCollisionProfileName(TEXT("BlockAll"));
		C->RegisterComponent();
	}
	else
	{
		Piece(this, Base, TEXT("LitDeCamp"), Gd(0.7, 0.45, 1.9), Gd(0, 0.225, 0), Solid(this, FLinearColor(0.24f, 0.28f, 0.2f), 0.9f), true);
	}
	// le sac de couchage roulé dessus
	Piece(this, Base, TEXT("SacDeCouchage"), Gd(0.62, 0.1, 1.5), Gd(0, 0.57, 0.15), Solid(this, FLinearColor(FColor(62, 77, 44)), 0.95f), false);
}

void AZRefuge::BuildRadio()
{
	using ZMonde::Piece;
	using ZMonde::Solid;
	USceneComponent* Base = GetRootComponent();
	Piece(this, Base, TEXT("Poste"), Gd(0.42, 0.24, 0.26), Gd(0, 0.12, 0), Solid(this, FLinearColor(FColor(59, 66, 50)), 0.7f, 0.2f), true);
	Piece(this, Base, TEXT("Facade"), Gd(0.36, 0.16, 0.01), Gd(0, 0.13, 0.131), Solid(this, FLinearColor(FColor(27, 29, 25)), 0.5f, 0.3f), false);
	Piece(this, Base, TEXT("Voyant"), Gd(0.025, 0.025, 0.01), Gd(0.14, 0.18, 0.137), Solid(this, FLinearColor(0.3f, 1.f, 0.4f), 0.4f, 0.f, 8.f), false);
	// l'antenne, un peu penchée
	UStaticMeshComponent* Ant = NewObject<UStaticMeshComponent>(this, TEXT("Antenne"));
	Ant->SetStaticMesh(ZMonde::Cylinder());
	Ant->SetupAttachment(Base);
	Ant->SetRelativeLocation(Gd(-0.16, 0.6, -0.08) * 100.f);
	Ant->SetRelativeRotation(FRotator(FMath::RadiansToDegrees(0.12f), 0.f, 0.f));
	Ant->SetRelativeScale3D(FVector(0.014f, 0.014f, 0.7f));
	Ant->SetMaterial(0, Solid(this, FLinearColor(0.1f, 0.1f, 0.1f), 0.5f, 0.6f));
	Ant->SetCollisionProfileName(TEXT("NoCollision"));
	Ant->SetCastShadow(false);
	Ant->RegisterComponent();
	// la petite lueur verte du voyant
	UPointLightComponent* L = NewObject<UPointLightComponent>(this, TEXT("LueurVoyant"));
	L->SetupAttachment(Base);
	L->SetRelativeLocation(Gd(0.14, 0.18, 0.2) * 100.f);
	L->SetIntensityUnits(ELightUnits::Candelas);
	L->SetIntensity(0.6f);
	L->SetLightColor(FLinearColor(0.3f, 1.f, 0.4f));
	L->SetAttenuationRadius(60.f);
	L->SetCastShadows(false);
	L->RegisterComponent();
}

bool AZRefuge::Zombies(const AZPlayerCharacter* P) const
{
	const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this);
	if (!Pop || !P)
	{
		return false;
	}
	const FVector Me = P->GetActorLocation();
	for (const TWeakObjectPtr<AZZombie>& Wz : Pop->Zombies())
	{
		const AZZombie* Z = Wz.Get();
		if (!Z || Z->IsDead())
		{
			continue;
		}
		const FVector D = Z->GetActorLocation() - Me;
		if (FVector2D(D.X, D.Y).Size() < Danger * 100.f && FMath::Abs(D.Z) < 800.f)
		{
			return true;
		}
	}
	return false;
}

float AZRefuge::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P || !bShown)
	{
		return -1.f;
	}
	const FVector Me = ZCoord::ToMap(P->GetActorLocation());
	const FVector Here = ZCoord::ToMap(GetActorLocation());
	if (FMath::Abs(Me.Y - Here.Y) > 2.5)
	{
		return -1.f;            // un autre étage
	}
	const float D = FVector2D::Distance(FVector2D(Me.X, Me.Z), At);
	return D < (Kind == "radio" ? 1.5f : 1.7f) ? D : -1.f;
}

bool AZRefuge::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	if (const auto* Story = UZProgressionSubsystem::Get(this); Story && Story->Final == 1)
 {
  Out.bCan = false;
  Out.Text = TEXT("Radio occupée · piège de Roussel");
  return true;
 }
 if (Zombies(P))
	{
		Out.bCan = false;
		Out.Text = TEXT("Trop dangereux · des zombies rôdent");
		return true;
	}
	if (Kind == "radio")
 {
  const auto* Story = UZProgressionSubsystem::Get(this);
  if (Story && !Story->bElise && Story->Machine >= 3)
  {
   Out.bCan = true;
   Out.Text = TEXT("Déverrouiller l’infirmerie · libérer Élise et sauvegarder");
   return true;
  }
 }
	if (const UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		const int32 Possible = ZEntraide::Niveau(Niveau,M->Secourus.Num(),M->DoneSpots.Num());
		if (Possible > Niveau)
		{
			Out.Text = Possible == 2 ? TEXT("Installer le poste de soins et sauvegarder") : TEXT("Installer le chargeur et sauvegarder");
			return true;
		}
	}
	Out.Text = FString::Printf(TEXT("%s · %s"), Kind == "radio" ? TEXT("Appeler le camp · sauvegarder") : TEXT("Dormir · sauvegarder"), *Name);
	return true;
}

void AZRefuge::Interact(AZPlayerCharacter* P)
{
	if (const auto* Story = UZProgressionSubsystem::Get(this); Story && Story->Final == 1) return;
 if (!P || Zombies(P))
	{
		return;
	}
	
 if (GetNetMode()==NM_ListenServer)
 {
    for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
    {
        auto* Ally=It->Get() ? Cast<AZPlayerCharacter>(It->Get()->GetPawn()) : nullptr;
        if (!Ally || !Ally->IsAlive() || FVector::DistSquared(Ally->GetActorLocation(),P->GetActorLocation())>1000000.)
        { P->Say(TEXT("Regroupez-vous au refuge pour sauvegarder")); return; }
    }
 }
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		Equiper(ZEntraide::Niveau(Niveau,M->Secourus.Num(),M->DoneSpots.Num()));
		M->NiveauAbri.Add(Id,Niveau);
		if (Niveau >= 1) P->AddBattery(100.f);
		if (Niveau >= 2) P->Health = FMath::Max(P->Health,P->HealthMax*.75f);
	}
	P->Rested();

 if (Kind == "radio") if (auto* Story = UZProgressionSubsystem::Get(this)) Story->FreeElise();
	UZSaveSubsystem* S = UZSaveSubsystem::Get(this);
	const bool bOk = S && S->Write(P, Id, FString::Printf(TEXT("refuge %s"), *Id.ToString()));
	// l'écran s'éteint et revient doucement
	if (APlayerController* PC = Cast<APlayerController>(P->GetController()))
	{
		if (PC->PlayerCameraManager)
		{
			PC->PlayerCameraManager->StartCameraFade(1.f, 0.f, 1.6f, FLinearColor::Black, false, false);
		}
	}
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->Play(TEXT("pickup"), -8.f, 0.6f);
	}
	P->Say((bOk ? TEXT("PARTIE SAUVEGARDÉE · ") : TEXT("SAUVEGARDE IMPOSSIBLE · ")) + Name.ToUpper(),
		bOk ? FLinearColor(FColor(184, 216, 168)) : FLinearColor(FColor(255, 112, 96)));
}

bool AZRefuge::Marker(FVector& Where) const
{
	if (!bShown)
	{
		return false;
	}
	Where = GetActorLocation() + FVector(0.f, 0.f, Kind == "radio" ? 30.f : 70.f);
	return true;
}
