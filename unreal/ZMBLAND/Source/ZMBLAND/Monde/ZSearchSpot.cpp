#include "Monde/ZSearchSpot.h"
#include "GameFramework/PlayerController.h"
#include "Engine/World.h"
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
	PrimaryActorTick.bCanEverTick = false;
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
	if (bDone || !P)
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
	Out.Hold = Duree;
	Out.Text = TEXT("Fouiller ") + Nom;
	return true;
}

void AZSearchSpot::HoldStart(AZPlayerCharacter* P)
{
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
	M->RevealGun(Id);                                      // l'arme de la cache apparaît dessus
	const TArray<FName> Got = Roll(P);
	if (!DocId.IsNone() && !M->FoundDocs.Contains(DocId))
	{
		M->ReadDoc(DocId, P);                              // un document rangé là
		return;
	}
	TArray<FString> Txt;
	for (const FName& G : Got)
	{
		FString Msg;
		FName Give = G;
		if (G == "trousse")
		{
			Give = UZWoundsComponent::RollMed(Kind);
		}
		else if (G == "jet")
		{
			const bool bBrique = Kind == "outils" || Kind == "corps_ouvrier" || Kind == "caisse" || Id.ToString().StartsWith(TEXT("egout"));
			Give = bBrique ? FName(TEXT("brique")) : FName(TEXT("bouteille"));
		}
		else if (G == "zd")
		{
			Give = M->TrocFind(Kind);
		}
		if (P->GiveLoot(Give, Msg) || !Msg.IsEmpty())
		{
			Txt.Add(Msg);
		}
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
	USkeletalMesh* Sk = A ? A->Skeletal(FName(*(TEXT("zombies3d/") + Type.ToString()))) : nullptr;
	UAnimSequenceBase* Death = (A && Sk) ? A->ZombieAnim(Type, TEXT("death"), Sk) : nullptr;
	if (Sk)
	{
		Body->SetSkeletalMesh(Sk);
		if (Death)
		{
			// la dernière image de la chute : couché par terre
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
