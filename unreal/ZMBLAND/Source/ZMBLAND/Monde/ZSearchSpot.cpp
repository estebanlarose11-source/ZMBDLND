#include "Monde/ZSearchSpot.h"
#include "GameFramework/PlayerController.h"
#include "Monde/ZAtelier.h"
#include "Engine/World.h"
#include "ZEntraide.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Sac/ZInventoryComponent.h"
#include "Blessures/ZWoundsComponent.h"
#include "Armes/ZWeaponComponent.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Core/ZCoord.h"
#include "Components/SkeletalMeshComponent.h"
#include "Animation/AnimSequenceBase.h"
#include "Engine/SkeletalMesh.h"

namespace
{
	const FLinearColor Sable(FColor(232, 216, 168));
}

AZSearchSpot::AZSearchSpot()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Racine")));
}

void AZSearchSpot::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

void AZSearchSpot::Setup(const TSharedPtr<FJsonObject>& E)
{
	using namespace ZMonde;
	Id = FName(Str(E, TEXT("id")));
	Kind = FName(Str(E, TEXT("sorte")));
	Nom = Str(E, TEXT("nom"));
	Duree = Num(E, TEXT("duree"), 1.2);
	Item = FName(Str(E, TEXT("objet")));
	DocId = FName(Str(E, TEXT("document")));
	bPadlock = Bool(E, TEXT("cadenas"));
	const double X = Num(E, TEXT("x")), Z = Num(E, TEXT("z")), Y = Num(E, TEXT("y")), Hm = Num(E, TEXT("h"));
	Look = ZCoord::Ground(X, Z, Y + Hm);
	Front = ZCoord::Ground(Num(E, TEXT("avant_x"), X), Num(E, TEXT("avant_z"), Z), Y);
	MarkAt = Look + FVector(0.f, 0.f, 12.f);
	SetActorLocation(Look);
	const FString Corps = Str(E, TEXT("corps"));
	if (!Corps.IsEmpty())
	{
		FActorSpawnParameters Sp;
		Sp.Owner = this;
		if (AZCorpse* C = GetWorld()->SpawnActor<AZCorpse>(AZCorpse::StaticClass(), FTransform::Identity, Sp))
		{
			C->Setup(FName(Corps), ZCoord::Ground(X, Z, Y), Num(E, TEXT("yaw")));
		}
	}
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		bDone = M->DoneSpots.Contains(Id);
		Bas = M->HautVide.Contains(Id);
		M->Register(this);
	}
}

bool AZSearchSpot::Locked() const
{
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	return bPadlock && M && !M->CutLocks.Contains(Id);
}

float AZSearchSpot::InteractScore(const AZPlayerCharacter* P) const
{
	if (bDone || !P || FMath::Abs(P->GetActorLocation().Z - Front.Z) > 200.)
	{
		return -1.f;
	}
	const FVector Me = P->GetActorLocation();
	const float D = FVector::Dist2D(Me, Front) / 100.f;
	if (D > Near || FMath::Abs(Me.Z - Front.Z) > 250.f)
	{
		return -1.f;
	}
	const FVector To = (Look - Me).GetSafeNormal2D();
	const float Face = To.IsNearlyZero() ? 1.f : FVector::DotProduct(P->GetControlRotation().Vector().GetSafeNormal2D(), To);
	if (Face < -0.2f)
	{
		return -1.f;
	}
	return FMath::Max(0.f, D - Face * 0.6f);
}

bool AZSearchSpot::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	Out = FZPrompt();
	if (Locked())
	{
		Out.bCan = P && P->Sac && P->Sac->HasTool(TEXT("pince"));
		Out.Hold = Out.bCan ? 1.8f : 0.f;
		Out.Text = Out.bCan ? TEXT("Couper le cadenas à la pince") : TEXT("Cadenas · il faut une pince coupante");
		return true;
	}
	if (const UZMondeSubsystem* Monde = UZMondeSubsystem::Get(this))
	{
		if (Monde->ResteFouille.Contains(Id))
		{
			Out.Hold = .35f;
			Out.Text = TEXT("Récupérer le reste · ") + Nom;
			return true;
		}
	}
	Out.Hold = Duree;
	Out.Text = DeuxTiroirs() ? (Bas ? TEXT("Fouiller le tiroir du bas") : TEXT("Fouiller le tiroir du haut")) : TEXT("Fouiller ") + Nom;
	return true;
}

void AZSearchSpot::PreparerMeuble(AZPlayerCharacter* P)
{
	Pivotant = Kind == "casier" || Kind == "armoire";
	if (!Pivotant && Kind != "bureau" && Kind != "chevet" && Kind != "classeur" && Kind != "commode") return;
	FVector Axe = (Front - Look).GetSafeNormal2D();
	if (Axe.IsNearlyZero()) Axe = (P->GetActorLocation() - Look).GetSafeNormal2D();
	if (Axe.IsNearlyZero()) return;
	const FVector Centre = Look - FVector(0., 0., Pivotant ? 0. : 17.);
	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(ZMBMeuble), false, P);

	FVector Face = Centre + Axe * 28.;
	if (GetWorld()->LineTraceSingleByChannel(Hit, Centre + Axe * 65., Centre, ECC_Visibility, Params))
		Face = Hit.ImpactPoint;
	SetActorLocationAndRotation(Face + Axe * 2., Axe.Rotation());
	Battant = NewObject<USceneComponent>(this);
	Battant->SetupAttachment(GetRootComponent());
	Battant->RegisterComponent();
	const float Largeur = Kind == "chevet" ? .32f : .40f;
	auto* Metal = ZMonde::Solid(this, FLinearColor(.12f,.135f,.14f),.65f,.45f);
	auto* Clair = ZMonde::Solid(this, FLinearColor(.36f,.34f,.29f),.48f,.7f);
	const double Milieu = Pivotant ? Largeur / 2. : 0.;
	ZMonde::Piece(this, Battant, NAME_None, FVector(.025,Largeur,Pivotant ? 1.24 : .15), FVector(0.,Milieu,0.), Metal,false);
	ZMonde::Piece(this, Battant, NAME_None, FVector(.045,.09,.024), FVector(.032,Milieu*1.65,0.), Clair,false);
	if (!Pivotant)
	{
		ZMonde::Piece(this,Battant,NAME_None,FVector(.26,Largeur,.016),FVector(-.13,0.,-.068),Metal,false);
		for (int32 Signe : {-1,1})
			ZMonde::Piece(this,Battant,NAME_None,FVector(.26,.012,.12),FVector(-.13,Signe*(Largeur*.5-.01),0.),Metal,false);
	}
}

void AZSearchSpot::Tick(float Dt)
{
	Super::Tick(Dt);
	const AZPlayerCharacter* P = Fouilleur.Get();
	const float Cible = P && P->UseTarget() == this && !bDone ? FMath::Clamp(P->HoldProgress()*2.f,0.f,1.f) : 0.f;
	Ouverture = FMath::FInterpConstantTo(Ouverture,Cible,Dt,4.f);
	const float K = FMath::SmoothStep(0.f,1.f,Ouverture);
	Battant->SetRelativeLocation(FVector(Pivotant ? 0. : 25.*K,Pivotant ? -20. : 0.,Bas ? -18. : 0.));
	Battant->SetRelativeRotation(FRotator(0.,Pivotant ? -78.*K : 0.,0.));
	if (Ouverture <= 0.f && (!P || P->UseTarget()!=this || P->HoldProgress()<0.f || bDone))
	{
		SetActorTickEnabled(false);
		Battant->SetVisibility(false,true);
	}
}

void AZSearchSpot::HoldStart(AZPlayerCharacter* P)
{
	if (P && !Locked())
	{
		if (!Battant) PreparerMeuble(P);
		if (Battant)
		{
			Fouilleur = P;
			Battant->SetVisibility(true,true);
			SetActorTickEnabled(true);
		}
	}
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
	{
		A->PlayAt(Locked() ? FName(TEXT("horror_metal")) : FName(TEXT("fouille")), Look, Locked() ? -10.f : -4.f);
	}
}

void AZSearchSpot::Interact(AZPlayerCharacter* P)
{
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!M || !P)
	{
		return;
	}
	if (Locked())
	{
		M->CutLocks.Add(Id);
		if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
		{
			A->PlayAt(TEXT("clunk"), Look, -2.f);
		}
		M->Noise(P->GetActorLocation(), 6.f, TEXT("pas"));
		P->Say(TEXT("CADENAS COUPÉ"), Sable);
		return;
	}
	Search(P);
}

void AZSearchSpot::Search(AZPlayerCharacter* P)
{
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (bDone)
	{
		return;
	}
	if (!M || !P || !P->Sac) return;
	const bool Suite = M->ResteFouille.Contains(Id);
	bDone = true;
	M->DoneSpots.Add(Id);
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
	{
		A->PlayAt(TEXT("casier"), Look, -6.f);
	}
	M->Noise(Look, 2.5f, TEXT("pas"));                    // on fait un peu de bruit en fouillant
	if (!Item.IsNone() && !P->Sac->HasTool(Item))
	{
		// le badge, l'outil qu'on vient chercher
		P->Sac->Tools.Add(Item);
        if (GetNetMode()==NM_ListenServer)
            for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
                if (auto* Other=It->Get() ? Cast<AZPlayerCharacter>(It->Get()->GetPawn()) : nullptr; Other && Other!=P)
                {
                    Other->Sac->Tools.Add(Item);
                    Other->Say(M->ToolName(Item,false),Sable);
                }
		if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
		{
			A->Play(TEXT("pickup"), -6.f);
		}
		P->Say(M->ToolName(Item, false), Sable);
		return;
	}
	if (!Suite && !Bas) M->RevealGun(Id);                                      // l'arme de la cache apparaît dessus
	TArray<FName> Got;
	if (Suite)
	{
		TArray<FString> Noms;
		M->ResteFouille.FindRef(Id).ParseIntoArray(Noms, TEXT("|"), true);
		for (const FString& Valeur : Noms) Got.Add(FName(*Valeur));
	}
	else if (Bas)
	{
		const FName Reserve = M->TiroirBas.FindRef(Id);
		if (!Reserve.IsNone()) Got.Add(Reserve);
	}
	else Got = Roll(P);
	const bool Haut = DeuxTiroirs() && !Bas;
	FName ReserveBas = NAME_None;
	if (Haut && !Suite && Got.Num() && (Got.Num()>1 || FMath::FRand()<.45f))
	{
		ReserveBas = Got.Last();
		Got.SetNum(Got.Num()-1);
	}
	TArray<FString> Refuses;
	TArray<FString> Txt;
	for (const FName& G : Got)
	{
		FString Msg;
		FName Give = G;
		if (!Suite && G == "trousse")
		{
			Give = UZWoundsComponent::RollMed(Kind);
		}
		else if (!Suite && G == "jet")
		{
			const bool bBrique = Kind == "outils" || Kind == "corps_ouvrier" || Kind == "caisse" || Id.ToString().StartsWith(TEXT("egout"));
			Give = bBrique ? FName(TEXT("brique")) : FName(TEXT("bouteille"));
		}
		else if (!Suite && G == "zd")
		{
			Give = M->TrocFind(Kind);
		}
		const bool Pris = P->GiveLoot(Give, Msg);
		if (!Pris && !Give.IsNone()) Refuses.Add(Give.ToString());
		if (Pris || !Msg.IsEmpty())
		{
			Txt.Add(Msg);
		}
	}
	if (Haut && !Suite)
	{
		M->TiroirBas.Add(Id,ReserveBas);
	}
	if (Refuses.Num())
	{
		M->ResteFouille.Add(Id,FString::Join(Refuses,TEXT("|")));
		Txt.Add(TEXT("RESTE SUR PLACE"));
	}
	else M->ResteFouille.Remove(Id);
	const auto Etat = ZEntraide::ApresFouille(Haut,Refuses.Num());
	if (Etat != ZEntraide::ESuite::Fini)
	{
		bDone = false;
		M->DoneSpots.Remove(Id);
	}
	if (Etat == ZEntraide::ESuite::Bas)
	{
		M->HautVide.Add(Id);
		Bas = true;
		if (Battant) Battant->SetVisibility(false,true);
		Ouverture = 0.f;
		SetActorTickEnabled(false);
	}
	if (bDone)
	{
		const FString ObjetAtelier=AZAtelier::Trouvaille(Id);
		if (!ObjetAtelier.IsEmpty()) Txt.Add(TEXT("ÉTABLI · ")+ObjetAtelier);
	}
	if (bDone) { M->TiroirBas.Remove(Id); M->HautVide.Remove(Id); }
	if (!Suite && !Haut && !DocId.IsNone() && !M->FoundDocs.Contains(DocId))
	{
		M->ReadDoc(DocId,P);
		return;
	}
	P->Say(Txt.Num() ? FString::Join(Txt, TEXT(" · ")) : FString(TEXT("RIEN")), Txt.Num() ? Sable : FLinearColor(0.72f, 0.7f, 0.66f));
}

TArray<FName> AZSearchSpot::Roll(AZPlayerCharacter* P) const
{
	// un tirage dans la table de la sorte (les munitions pèsent plus quand on en manque) ; parfois un 2e objet
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	TArray<float> W = M->LootTable(Kind);
	TArray<FName> Out;
	if (W.Num() < 6)
	{
		return Out;
	}
	W[1] *= 0.35f + 1.5f * P->Weapons->Hunger();
	if (P->Battery > 0.85f)
	{
		W[4] *= 0.3f;
	}
	if (!P->Sac->Room(TEXT("brique")))
	{
		W[3] = 0.f;
	}
	static const FName Names[] = {NAME_None, TEXT("munitions"), TEXT("zd"), TEXT("jet"), TEXT("piles"), TEXT("trousse")};
	for (int32 n = 0; n < 2; ++n)
	{
		float Tot = 0.f;
		for (float V : W) Tot += V;
		float R = FMath::FRand() * Tot;
		int32 Pick = 0;
		for (int32 i = 0; i < W.Num(); ++i)
		{
			R -= W[i];
			if (R <= 0.f)
			{
				Pick = i;
				break;
			}
		}
		if (Pick == 0)
		{
			break;
		}
		Out.Add(Names[Pick]);
		W[Pick] = 0.f;
		W[0] = W[0] * 4.f + 40.f;                          // un 2e objet : rare
	}
	return Out;
}

bool AZSearchSpot::Marker(FVector& Where) const
{
	if (bDone)
	{
		return false;
	}
	Where = MarkAt;
	return true;
}

// ------------------------------------------------------------------------------------------------ corps
AZCorpse::AZCorpse()
{
	PrimaryActorTick.bCanEverTick = false;
	Body = CreateDefaultSubobject<USkeletalMeshComponent>(TEXT("Corps"));
	SetRootComponent(Body);
	Body->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Body->SetCanEverAffectNavigation(false);
	Shape = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Forme"));
	Shape->SetupAttachment(Body);
	Shape->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Shape->SetCanEverAffectNavigation(false);
}

void AZCorpse::Setup(FName Type, const FVector& Where, float MapYaw)
{
	SetActorLocation(Where);
	SetActorRotation(FRotator(0.f, ZCoord::ObjectYaw(MapYaw), 0.f));
	UZAssetsSubsystem* A = UZAssetsSubsystem::Get(this);
	const FName Pose(*(TEXT("corps/")+Type.ToString()));
	if (A && !A->PathOf(Pose).IsEmpty())
	{
		if (auto* SolMesh=Cast<UStaticMesh>(A->Asset(Pose,UStaticMesh::StaticClass())))
		{
			FHitResult Hit;
			if (GetWorld()->LineTraceSingleByChannel(Hit,Where+FVector(0,0,35),Where-FVector(0,0,45),
				ECC_Visibility, FCollisionQueryParams(SCENE_QUERY_STAT(ZPose),false,this)) && Hit.ImpactNormal.Z>.8)
				SetActorLocation(Hit.ImpactPoint);
			Shape->SetStaticMesh(SolMesh);
			return;
		}
	}
	USkeletalMesh* Sk = A ? A->Skeletal(FName(*(TEXT("zombies3d/") + Type.ToString()))) : nullptr;
	UAnimSequenceBase* Death = (A && Sk) ? A->ZombieAnim(Type, TEXT("death"), Sk) : nullptr;
	if (Sk)
	{
		Body->SetSkeletalMesh(Sk);
		if (Death)
		{
			// Recaler les poses glTF sur le sol. La fin de la chute descend sous le pivot
			// des pieds, d'une hauteur différente suivant le squelette.
			static const TMap<FName,float> Hauteur = {{"ouvrier",22.f},{"civil",15.f},{"blouse",17.f},
				{"employee",22.f},{"femme",12.f},{"soldat",9.f},{"policier",8.f},{"costume",18.f},
				{"brute",17.f},{"colosse",15.f}};
			FVector Pied = Where;
			FHitResult Sol;
			if (GetWorld()->LineTraceSingleByChannel(Sol, Where+FVector(0,0,35),Where-FVector(0,0,45),
				ECC_Visibility, FCollisionQueryParams(SCENE_QUERY_STAT(ZCorps), false, this)) && Sol.ImpactNormal.Z>.8)
				Pied.Z=Sol.ImpactPoint.Z;
			SetActorLocation(Pied+FVector(0,0,Hauteur.FindRef(Type)));
			Body->PlayAnimation(Death, false);
			Body->SetPosition(FMath::Max(0.f, Death->GetPlayLength() - 0.02f), false);
			Body->Stop();
		}
		Shape->SetVisibility(false);
		return;
	}
	// en attendant le modèle : une forme grise couchée de 1,75 m
	Shape->SetStaticMesh(ZMonde::Cylinder());
	Shape->SetRelativeScale3D(FVector(0.34f, 0.26f, 1.75f));
	Shape->SetRelativeRotation(FRotator(90.f, 0.f, 0.f));
	Shape->SetRelativeLocation(FVector(0.f, 0.f, 13.f));
	Shape->SetMaterial(0, ZMonde::Solid(this, FLinearColor(0.32f, 0.3f, 0.28f), 0.9f));
}
