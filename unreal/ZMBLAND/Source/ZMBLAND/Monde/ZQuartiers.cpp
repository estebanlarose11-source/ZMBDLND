#include "Monde/ZQuartiers.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Audio/ZAudioSubsystem.h"
#include "Core/ZCoord.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/TextRenderComponent.h"

namespace
{
	struct FElementQ { const TCHAR* Type; double X,Z,Y,L,P,H; int32 Collision,Detail; };
	struct FNomQ { const TCHAR* Texte; double X,Z,H,Angle; };
	#include "ZPlan.inl"
	FIntPoint CaseQ(double X,double Z) { return FIntPoint(FMath::FloorToInt(X/48.),FMath::FloorToInt(Z/48.)); }
	UMaterialInterface* SurfaceQ(UObject* Outer,FName Type)
	{
		if (Type=="beton" || Type=="barrage") return ZMonde::Mat(TEXT("ville_beton"));
		if (Type=="acier") return ZMonde::Mat(TEXT("complexe_metal"));
		if (Type=="bois") return ZMonde::Mat(TEXT("maison_bois"));
		if (Type=="brique") return ZMonde::Mat(TEXT("maison_brique"));
		if (Type=="toit") return ZMonde::Mat(TEXT("maison_ardoise"));
		if (Type=="enduit") return ZMonde::Mat(TEXT("maison_enduit_use"));
		if (Type=="route") return ZMonde::Mat(TEXT("ville_sol"));
		static const TMap<FName,FColor> Teintes={
			{TEXT("verre"),FColor(48,65,68)}, {TEXT("toit"),FColor(64,68,65)},
			{TEXT("terrain"),FColor(86,89,66)}, {TEXT("route"),FColor(63,63,59)},
			{TEXT("brique"),FColor(129,79,61)}, {TEXT("kaki"),FColor(104,107,79)},
			{TEXT("haie"),FColor(39,66,42)}, {TEXT("green"),FColor(48,109,70)},
			{TEXT("trou"),FColor(9,12,10)}, {TEXT("drapeau"),FColor(232,55,29)},
			{TEXT("blanc"),FColor::White}};
		const FColor* C=Teintes.Find(Type);
		return ZMonde::Solid(Outer,FLinearColor(C ? *C : FColor(172,162,136)));
	}
}

AZQuartiers::AZQuartiers()
{
	PrimaryActorTick.bCanEverTick=true;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Quartiers")));
	Balle=CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BalleGolf"));
	Balle->SetupAttachment(GetRootComponent());
	Balle->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Balle->SetCanEverAffectNavigation(false);
}

void AZQuartiers::BeginPlay()
{
	Super::BeginPlay();
	Construire(FIntPoint::ZeroValue,false);
	Balle->SetStaticMesh(LoadObject<UStaticMesh>(nullptr,TEXT("/Engine/BasicShapes/Sphere.Sphere")));
	Balle->SetMaterial(0,ZMonde::Solid(this,FLinearColor(1.f,.85f,.08f),.5f,0.f,.5f));
	Balle->SetWorldScale3D(FVector(.115));
	Balle->SetWorldLocation(Position());
	if (UZMondeSubsystem* M=UZMondeSubsystem::Get(this)) M->Register(this);
}

void AZQuartiers::Construire(FIntPoint Cellule,bool Detail)
{
	TMap<FString,UInstancedStaticMeshComponent*> Lots;
	UStaticMesh* Cube=ZMonde::Cube();
	UStaticMesh* Arbre=nullptr;
	if (!Detail)
		if (UZAssetsSubsystem* A=UZAssetsSubsystem::Get(this))
			Arbre=Cast<UStaticMesh>(A->Asset(TEXT("nature/sapin"),UStaticMesh::StaticClass()));
	for (const FElementQ& E : Elements)
	{
		if (bool(E.Detail)!=Detail || (Detail && CaseQ(E.X,E.Z)!=Cellule)) continue;
		const FName Type(E.Type);
		const bool Pin=Type=="sapin";
		if (Pin)
		{
			if (!Arbre) continue;
			// Les deux matériaux glTF du sapin ne prennent pas en charge les instances.
			auto* Sapin=NewObject<UStaticMeshComponent>(this);
			Sapin->SetupAttachment(GetRootComponent());
			Sapin->SetStaticMesh(Arbre);
			Sapin->SetRelativeLocation(ZCoord::Ground(E.X,E.Z,E.Y));
			Sapin->SetRelativeScale3D(FVector(E.H * 50./FMath::Max(1.,double(Arbre->GetBounds().BoxExtent.Z))));
			Sapin->SetCollisionProfileName(E.Collision ? TEXT("BlockAll") : TEXT("NoCollision"));
			Sapin->SetCanEverAffectNavigation(E.Collision!=0);
			Sapin->SetCastShadow(E.Collision!=0);
			Sapin->SetCullDistance(Detail ? 6500.f : 14500.f);
			Sapin->RegisterComponent();
			continue;
		}
		const FString Cle=FString::Printf(TEXT("%s%d"),E.Type,E.Collision);
		auto*& Lot=Lots.FindOrAdd(Cle);
		if (!Lot)
		{
			Lot=NewObject<UInstancedStaticMeshComponent>(this);
			Lot->SetupAttachment(GetRootComponent());
			Lot->SetStaticMesh(Cube);
			Lot->SetMaterial(0,SurfaceQ(this,Type));
			Lot->SetCollisionProfileName(E.Collision ? TEXT("BlockAll") : TEXT("NoCollision"));
			Lot->SetCanEverAffectNavigation(E.Collision!=0);
			Lot->SetCastShadow(E.Collision!=0);
			if (Detail) Lot->SetCullDistances(4500,6500);
			Lot->RegisterComponent();
		}
		FVector Taille(E.L,E.P,E.H);
		if (Type=="route")
		{
			// Éviter d'étirer un seul exemplaire de la texture sur plusieurs centaines de mètres.
			const int32 Nx=FMath::Max(1,FMath::RoundToInt(E.L/6.));
			const int32 Nz=FMath::Max(1,FMath::RoundToInt(E.P/6.));
			Taille.X/=Nx;
			Taille.Y/=Nz;
			for (int32 I=0;I<Nx;++I) for (int32 J=0;J<Nz;++J)
			{
				const FVector Pos=ZCoord::Ground(E.X-E.L*.5+(I+.5)*Taille.X,E.Z-E.P*.5+(J+.5)*Taille.Y,E.Y);
				Lot->AddInstance(FTransform(FRotator::ZeroRotator,Pos,Taille));
			}
			continue;
		}
		Lot->AddInstance(FTransform(FRotator::ZeroRotator,ZCoord::Ground(E.X,E.Z,E.Y),Taille));
	}
	if (!Detail) return;
	for (const FNomQ& N : Panneaux)
	{
		if (CaseQ(N.X,N.Z)!=Cellule) continue;
		UTextRenderComponent* T=NewObject<UTextRenderComponent>(this);
		T->SetupAttachment(GetRootComponent());
		T->SetText(FText::FromString(N.Texte));
		T->SetHorizontalAlignment(EHTA_Center);
		T->SetWorldSize(21.f);
		T->SetRelativeLocation(ZCoord::Ground(N.X,N.Z,N.H));
		T->SetRelativeRotation(FRotator(0.,N.Angle,0.));
		T->SetCullDistance(4300.f);
		T->SetCastShadow(false);
		T->RegisterComponent();
	}
}

void AZQuartiers::EndPlay(const EEndPlayReason::Type R)
{
	if (UZMondeSubsystem* M=UZMondeSubsystem::Get(this)) M->Unregister(this);
	Super::EndPlay(R);
}

FVector AZQuartiers::Position() const { return ZCoord::Ground(-169.+Partie.X,Partie.Ligne()+Partie.Y,.123); }

double AZQuartiers::ForceTir(const AZPlayerCharacter* P)
{
	const double Inclinaison=FMath::Abs(FRotator::NormalizeAxis(P->GetControlRotation().Pitch));
	return FMath::Clamp(8.-Inclinaison*.085,1.,8.);
}

float AZQuartiers::InteractScore(const AZPlayerCharacter* P) const
{
	if (!P || Partie.Roule() || FVector::DistSquared(P->GetActorLocation(),Position())>260.*260.) return -1.f;
	return .25f;
}

bool AZQuartiers::Prompt(const AZPlayerCharacter* P,FZPrompt& Out) const
{
	if (!P) return false;
	Out=FZPrompt();
	Out.Text=Partie.Fin ? FString::Printf(TEXT("Rejouer · %d coups"),Partie.Coups)
		: FString::Printf(TEXT("Trou %d/3 · %d coups · puissance %.0f %% · baisser la vue pour doser"),Partie.Piste+1,Partie.Coups,ForceTir(P)*12.5);
	return true;
}

void AZQuartiers::Interact(AZPlayerCharacter* P)
{
	if (InteractScore(P)<0.f) return;
	if (Partie.Fin)
	{
		Partie={};
		Balle->SetWorldLocation(Position());
		P->Say(TEXT("Retour au premier départ"));
		return;
	}
	const FVector Dir=P->GetControlRotation().Vector().GetSafeNormal2D();
	if (Partie.Frapper(Dir.X,Dir.Y,ForceTir(P)))
		if (UZAudioSubsystem* A=UZAudioSubsystem::Get(this)) A->PlayAt(TEXT("tick"),Position(),-7.f);
}

void AZQuartiers::Tick(float Dt)
{
	Super::Tick(Dt);
	Attente-=Dt;
	if (!Partie.Roule() && Attente>0.f) return;
	AZPlayerCharacter* P=Cast<AZPlayerCharacter>(UGameplayStatics::GetPlayerPawn(this,0));
	if (!P) return;
	if (Attente<=0.f)
	{
		Attente=.5f;
		const FVector L=P->GetActorLocation();
		const FIntPoint Centre=CaseQ(L.X*.01,L.Y*.01);
		for (int32 I=-1;I<=1;++I) for (int32 J=-1;J<=1;++J)
		{
			const FIntPoint C=Centre+FIntPoint(I,J);
			if (!Cellules.Contains(C)) { Cellules.Add(C); Construire(C,true); }
		}
	}
	if (!Partie.Roule()) return;
	const int32 Avant=Partie.Piste;
	Partie.Pas(Dt);
	Balle->SetWorldLocation(Position());
	if (Partie.Fin) P->Say(FString::Printf(TEXT("Parcours terminé · %d coups · E pour rejouer au départ du 3"),Partie.Coups));
	else if (Avant!=Partie.Piste) P->Say(FString::Printf(TEXT("Trou réussi · départ %d à 14 m au sud du précédent"),Partie.Piste+1));
}
