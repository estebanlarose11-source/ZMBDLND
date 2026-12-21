#include "Monde/ZDoor.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Zombies/ZZombie.h"
#include "Kismet/GameplayStatics.h"
#include "CollisionShape.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZMondeOutils.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Sac/ZInventoryComponent.h"
#include "Audio/ZAudioSubsystem.h"
#include "Core/ZCoord.h"
#include "Components/TextRenderComponent.h"
#include "Engine/World.h"

AZDoor::AZDoor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;
	Root = CreateDefaultSubobject<USceneComponent>(TEXT("Racine"));
	SetRootComponent(Root);
	Frame = CreateDefaultSubobject<USceneComponent>(TEXT("Cadre"));
	Frame->SetupAttachment(Root);
	Slab = CreateDefaultSubobject<USceneComponent>(TEXT("Vantail"));
	Slab->SetupAttachment(Frame);
	Patch = CreateDefaultSubobject<USceneComponent>(TEXT("PanDeMur"));
	Patch->SetupAttachment(Root);
}

void AZDoor::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Unregister(this);
	}
	Super::EndPlay(Reason);
}

void AZDoor::Setup(const TSharedPtr<FJsonObject>& E)
{
	using namespace ZMonde;
	Id = FName(Str(E, TEXT("id")));
	Label = Str(E, TEXT("label"));
	const TArray<TSharedPtr<FJsonValue>>* Zs = nullptr;
	if (E->TryGetArrayField(TEXT("zones"), Zs))
	{
		for (const TSharedPtr<FJsonValue>& V : *Zs)
		{
			Zones.Add(FName(V->AsString()));
		}
	}
	Acces = FName(Str(E, TEXT("acces")));
	Item = FName(Str(E, TEXT("objet")));
	CodeId = FName(Str(E, TEXT("code")));
	bLocked = Bool(E, TEXT("locked"));
	bPortal = Bool(E, TEXT("portal"));
	bSealed = Bool(E, TEXT("sealed"));
	bSecret = Bool(E, TEXT("secret"));
	bNeedsPower = Bool(E, TEXT("needs_power"));
	Width = Num(E, TEXT("largeur"), 2.0);
	H = Num(E, TEXT("h"), 3.0);
	OpenTime = Num(E, TEXT("ouverture"), 1.6);
	const bool bAlongX = Bool(E, TEXT("le_long_de_x"));

	// le repère de la porte : X le long de l'ouverture, Y à travers, Z en haut
	SetActorLocation(ZCoord::Ground(Num(E, TEXT("x")), Num(E, TEXT("z")), Num(E, TEXT("y"))));
	SetActorRotation(FRotator(0.f, bAlongX ? 0.f : 90.f, 0.f));

	UMaterialInterface* DoorM = Mat(TEXT("complexe_door"));
	UMaterialInterface* Dark = Mat(TEXT("complexe_dark"));
	UMaterialInstanceDynamic* Stripes = Solid(this, FLinearColor(0.75f, 0.55f, 0.05f), 0.7f, 0.3f);   // bandes jaunes (texture : direction artistique)

	// cadre : montants et linteau
	for (int32 Sx = -1; Sx <= 1; Sx += 2)
	{
		Piece(this, Frame, *FString::Printf(TEXT("Montant%d"), Sx), FVector(0.18f, 0.5f, H), FVector(Sx * (Width / 2.f - 0.09f), 0.f, H / 2.f), Dark, true);
		Piece(this, Frame, *FString::Printf(TEXT("Bande%d"), Sx), FVector(0.06f, 0.52f, H - 0.3f), FVector(Sx * (Width / 2.f - 0.2f), 0.f, H / 2.f - 0.15f), Stripes, false);
	}
	Piece(this, Frame, TEXT("Linteau"), FVector(Width, 0.5f, 0.22f), FVector(0.f, 0.f, H - 0.11f), Dark, true);

	// vantail : la tôle, ses renforts, la bande de danger, le panneau
	Slab->SetRelativeLocation(FVector(0.f, 0.f, H / 2.f * 100.f));
	SlabMesh = Piece(this, Slab, TEXT("Tole"), FVector(Width - 0.3f, 0.22f, H), FVector::ZeroVector, DoorM, true);
	const FString Sub = bPortal ? TEXT("S'OUVRE AVEC LA TURBINE") : (bSealed ? TEXT("CONDAMNÉE") : (bLocked ? TEXT("ACCÈS VERROUILLÉ") : Sign()));
	const bool bRed = bLocked;
	LedMat = Solid(this, bRed ? FLinearColor(1.f, 0.12f, 0.06f) : FLinearColor(1.f, 0.69f, 0.13f), 0.4f, 0.f, 6.f);
	for (int32 S = -1; S <= 1; S += 2)
	{
		for (float Y : {-H / 2.f + 0.5f, 0.f, H / 2.f - 0.45f})
		{
			Piece(this, Slab, NAME_None, FVector(Width - 0.36f, 0.04f, 0.12f), FVector(0.f, S * 0.13f, Y), Dark, false);
		}
		Piece(this, Slab, NAME_None, FVector(Width - 0.36f, 0.02f, 0.28f), FVector(0.f, S * 0.115f, -H / 2.f + 0.2f), Stripes, false);
		const float Pw = FMath::Min(1.9f, Width * 0.85f);
		Piece(this, Slab, NAME_None, FVector(Pw, 0.03f, 0.62f), FVector(0.f, S * 0.13f, 1.62f - H / 2.f), Dark, false);
		for (int32 L = 0; L < 2; ++L)
		{
			UTextRenderComponent* T = NewObject<UTextRenderComponent>(this);
			T->SetupAttachment(Slab);
			T->SetText(FText::FromString(L == 0 ? Label : Sub));
			T->SetHorizontalAlignment(EHTA_Center);
			T->SetVerticalAlignment(EVRTA_TextCenter);
			T->SetWorldSize(L == 0 ? 15.f : 10.f);
			T->SetTextRenderColor(L == 0 ? (bRed ? FColor(255, 90, 74) : FColor(236, 230, 214)) : (bRed ? FColor(255, 138, 122) : FColor(255, 216, 74)));
			T->SetRelativeLocation(FVector(0.f, S * 15.8f, ((L == 0 ? 1.72f : 1.5f) - H / 2.f) * 100.f));
			T->SetRelativeRotation(FRotator(0.f, S > 0 ? 90.f : -90.f, 0.f));    // le texte regarde le couloir de son côté
			T->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			T->RegisterComponent();
		}
		// voyant au-dessus (sur le cadre : il reste quand le vantail est monté)
		Leds.Add(Piece(this, Frame, NAME_None, FVector(0.3f, 0.05f, 0.08f), FVector(0.f, S * 0.27f, H - 0.12f), LedMat, false));
	}

	// lecteur de badge ou digicode, de chaque côté, sur le mur à côté de l'ouverture
	if (Acces == "badge" || Acces == "code")
	{
		UMaterialInstanceDynamic* Body = Solid(this, FLinearColor(0.09f, 0.09f, 0.1f), 0.45f, 0.2f);
		UMaterialInstanceDynamic* Face = Solid(this, FLinearColor(0.6f, 0.6f, 0.6f), 0.3f, 0.9f);
		ReaderMat = Solid(this, FLinearColor(1.f, 0.16f, 0.06f), 0.4f, 0.f, 5.f);
		const float Bh = Acces == "code" ? 0.15f : 0.12f;
		for (int32 S = -1; S <= 1; S += 2)
		{
			const FVector C(Width / 2.f + 0.25f, S * 0.27f, 1.3f);
			Piece(this, Frame, NAME_None, FVector(0.09f, 0.03f, Bh), C, Body, false);
			if (Acces == "code")
			{
				for (int32 i = 0; i < 12; ++i)       // 12 touches
				{
					Piece(this, Frame, NAME_None, FVector(0.018f, 0.006f, 0.014f), C + FVector(-0.024f + (i % 3) * 0.024f, S * 0.018f, -0.05f + (i / 3) * 0.022f), Face, false);
				}
			}
			else
			{
				Piece(this, Frame, NAME_None, FVector(0.06f, 0.004f, 0.06f), C + FVector(0.f, S * 0.016f, -0.015f), Face, false);
			}
			ReaderLeds.Add(Piece(this, Frame, NAME_None, FVector(0.012f, 0.006f, 0.012f), C + FVector(0.f, S * 0.018f, Bh / 2.f - 0.018f), ReaderMat, false));
		}
	}

	// porte secrète : un pan de mur (mêmes matières que le mur autour) bouche l'ouverture
	if (bSecret)
	{
		const TSharedPtr<FJsonObject>* Pan = nullptr;
		if (E->TryGetObjectField(TEXT("pan"), Pan))
		{
			const float Top = Num(*Pan, TEXT("haut"), 4.0);
			PatchDrop = Top + 0.4f;
			Piece(this, Patch, TEXT("PanBas"), FVector(Width, 0.3f, 1.1f), FVector(0.f, 0.f, 0.55f), Mat(Str(*Pan, TEXT("bas"))), true);
			Piece(this, Patch, TEXT("PanHaut"), FVector(Width, 0.3f, Top - 1.1f), FVector(0.f, 0.f, 1.1f + (Top - 1.1f) / 2.f), Mat(Str(*Pan, TEXT("mur"))), true);
		}
		bShown = false;
		RevealK = 0.f;
		Frame->SetVisibility(false, true);
		Frame->SetHiddenInGame(true, true);
		for (USceneComponent* C : Frame->GetAttachChildren())
		{
			if (UPrimitiveComponent* Pc = Cast<UPrimitiveComponent>(C))
			{
				Pc->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			}
		}
	}
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Register(this);
	}
}

FString AZDoor::Sign() const
{
	if (Acces == "badge") return FString::Printf(TEXT("BADGE NIVEAU %d"), Item == "badge_service" ? 1 : 2);
	if (Acces == "code") return TEXT("DIGICODE");
	if (Acces == "pied") return TEXT("PORTE BLOQUÉE");
	if (Acces == "pince") return TEXT("CHAÎNE ET CADENAS");
	return TEXT("ACCÈS LIBRE");
}

FVector AZDoor::At() const
{
	return GetActorLocation() + FVector(0.f, 0.f, 130.f);
}

void AZDoor::Lit(const FLinearColor& C)
{
	if (LedMat)
	{
		LedMat->SetVectorParameterValue(TEXT("Teinte"), C);
		LedMat->SetVectorParameterValue(TEXT("Emission"), C);
	}
}

void AZDoor::Open(bool bInstant)
{
	if (bOpen)
	{
		return;
	}
	bOpen = true;
	Anim = bInstant ? 1.f : 0.f;
	Lit(FLinearColor(0.19f, 1.f, 0.38f));
	if (ReaderMat)
	{
		ReaderMat->SetVectorParameterValue(TEXT("Teinte"), FLinearColor(0.19f, 1.f, 0.38f));
		ReaderMat->SetVectorParameterValue(TEXT("Emission"), FLinearColor(0.19f, 1.f, 0.38f));
	}
	if (UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->OpenDoors.Add(Id);
		for (const FName& Z : Zones)
		{
			M->OpenZone(Z);
		}
	}
	if (!bInstant)
	{
		if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
		{
			if (Id == "d1" && A->Has(TEXT("S_Porte_Coulissante")))
				A->PlayAt(TEXT("S_Porte_Coulissante"), At(), -4.f);
			else
				A->PlayAt(TEXT("door"), GetActorLocation() + FVector(0.f, 0.f, 150.f), 2.f);
		}
	}
	// Retirer l'obstacle du navmesh une seule fois. La collision physique suit la tôle
	// pendant la montée, pour empêcher de traverser une porte encore fermée.
	SlabMesh->SetCanEverAffectNavigation(false);
	if (bInstant) SlabMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	SetActorTickEnabled(true);
	if (bInstant)
	{
		Tick(0.f);
	}
}

void AZDoor::Reveal(bool bInstant)
{
	if (!bSecret || bShown)
	{
		return;
	}
	bShown = true;
	RevealK = bInstant ? 1.f : 0.f;
	Frame->SetHiddenInGame(false, true);
	Frame->SetVisibility(true, true);
	for (USceneComponent* C : Frame->GetAttachChildren())
	{
		if (UStaticMeshComponent* Pc = Cast<UStaticMeshComponent>(C))
		{
			// seules les pièces qui bloquaient à la construction (cadre, vantail) reprennent leur collision
			if (Pc->CanEverAffectNavigation())
			{
				Pc->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
			}
		}
	}
	SlabMesh->SetCollisionEnabled(bOpen ? ECollisionEnabled::NoCollision : ECollisionEnabled::QueryAndPhysics);
	SetActorTickEnabled(true);
	if (bInstant)
	{
		Tick(0.f);
	}
}

bool AZDoor::PassageLibre() const
{
	const FVector Centre = GetActorLocation() + FVector(0., 0., H * 50.);
	return !GetWorld()->OverlapAnyTestByObjectType(Centre, GetActorQuat(),
		FCollisionObjectQueryParams(ECC_Pawn),
		FCollisionShape::MakeBox(FVector(Width * 50., 32., H * 50.)),
		FCollisionQueryParams(SCENE_QUERY_STAT(ZMBPassage), false, this));
}

void AZDoor::AppliquerRenforts()
{
	if (Traverses.IsEmpty() && Renforts.Pose)
	{
		for (int32 I = 0; I < 3; ++I)
		{
			Traverses.Add(ZMonde::Piece(this, Frame, NAME_None, FVector(Width, .22, .26),
				FVector(0., 0., .44 + .55 * I), ZMonde::Mat(TEXT("complexe_door")), false));
		}
	}
	for (int32 I = 0; I < Traverses.Num(); ++I)
	{
		Traverses[I]->SetVisibility(Renforts.Pose && I < Renforts.Restants);
	}
	// Le vantail est déjà rentré. Les traverses bloquent les pions mais laissent passer les tirs.
	for (UStaticMeshComponent* Barre : Traverses)
	{
		Barre->SetCollisionResponseToAllChannels(ECR_Ignore);
		Barre->SetCollisionResponseToChannel(ECC_Pawn, ECR_Block);
		Barre->SetCollisionEnabled(Barre->IsVisible() ? ECollisionEnabled::QueryOnly : ECollisionEnabled::NoCollision);
	}
	if (Renforts.Pose) SetActorTickEnabled(true);
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this)) A->PlayAt(TEXT("clunk"), At(), 0.f);
}

void AZDoor::Assaut(float Dt)
{
	ProchainCoup -= Dt;
	if (ProchainCoup > 0.f) return;
	ProchainCoup = .25f;
	const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this);
	const APawn* Joueur = UGameplayStatics::GetPlayerPawn(this, 0);
	if (!Pop || !Joueur) return;
	const auto Tr = GetActorTransform();
	const double Cote = Tr.InverseTransformPosition(Joueur->GetActorLocation()).Y;
	int32 ForceCoup = 0;
	for (const auto& Ref : Pop->Zombies())
	{
		const AZZombie* Z = Ref.Get();
		if (!Z || Z->IsDead() || Z->IsCalm()) continue;
		const FVector L = Tr.InverseTransformPosition(Z->GetActorLocation());
		if (L.Y * Cote >= 0. || FMath::Abs(L.Y) > 115. || FMath::Abs(L.X) > Width * 50.
			|| L.Z < 0. || L.Z > H * 100.) continue;
		const FVector Dest = Tr.TransformPosition(FVector(L.X, 0., L.Z));
		if (GetWorld()->LineTraceTestByChannel(Z->GetActorLocation(), Dest, ECC_Visibility,
			FCollisionQueryParams(SCENE_QUERY_STAT(ZMBAssaut), false, Z))) continue;
		ForceCoup += Z->Spawn.bBrute ? 2 : 1;
		if (ForceCoup >= 2) break;
	}
	if (ForceCoup > 0)
	{
		ProchainCoup = 1.8f;
		Renforts.Frapper(FMath::Min(2, ForceCoup));
		AppliquerRenforts();
		if (const UZMondeSubsystem* M = UZMondeSubsystem::Get(this)) M->Noise(At(), 12.f, TEXT("porte"));
	}
}

void AZDoor::Tick(float Dt)
{
	Super::Tick(Dt);
	if (Renforts.Pose) Assaut(Dt);
	bool bBusy = Renforts.Pose;
	if (bSecret && bShown && Patch->IsVisible())
	{
		RevealK = FMath::Min(1.f, RevealK + Dt / 2.4f);
		Patch->SetRelativeLocation(FVector(0.f, 0.f, -RevealK * RevealK * PatchDrop * 100.f));
		if (RevealK >= 1.f)
		{
			Patch->SetVisibility(false, true);
			for (USceneComponent* C : Patch->GetAttachChildren())
			{
				if (UPrimitiveComponent* Pc = Cast<UPrimitiveComponent>(C))
				{
					Pc->SetCollisionEnabled(ECollisionEnabled::NoCollision);
					Pc->SetCanEverAffectNavigation(false);
				}
			}
		}
		else
		{
			bBusy = true;
		}
	}
	if (bOpen && Slab->IsVisible())
	{
		Anim = FMath::Min(1.f, Anim + (OpenTime > 0.f ? Dt / OpenTime : 1.f));
		const float K = FMath::SmoothStep(0.f, 1.f, Anim);
		Slab->SetRelativeLocation(FVector(0.f, 0.f, (H / 2.f + K * (H - 0.2f)) * 100.f));
		if (Anim >= 1.f)
		{
			SlabMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			Slab->SetVisibility(false, true);     // rentré dans le linteau
		}
		else
		{
			bBusy = true;
		}
	}
	if (!bBusy)
	{
		SetActorTickEnabled(false);
	}
}

// ------------------------------------------------------------------------------------------------ devant la porte
float AZDoor::InteractScore(const AZPlayerCharacter* P) const
{
	if (!bShown || !P || (bOpen && (Anim < 1.f || bPortal || bSecret || bSealed || !Renforts.Restants)))
	{
		return -1.f;
	}
	// devant l'ouverture : moins de la demi-largeur + 0,6 m le long, 1,9 m à travers
	const FVector L = GetActorTransform().InverseTransformPosition(P->GetActorLocation()) / 100.f;
	if (FMath::Abs(L.Z) > 3.0 || FMath::Abs(L.X) > Width / 2.f + 0.6f || FMath::Abs(L.Y) > 1.9f)
	{
		return -1.f;
	}
	if (bOpen)
	{
		if (FMath::Abs(L.Y) < .55 || FMath::Abs(L.Z) > 2. ||
			FVector::DotProduct(P->GetControlRotation().Vector(), (At() - P->GetPawnViewLocation()).GetSafeNormal()) < .7) return -1.f;
	}
	return FMath::Abs(L.Y) + 0.5f;
}

bool AZDoor::Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const
{
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	const UZInventoryComponent* S = P ? P->Sac.Get() : nullptr;
	if (!M || !S)
	{
		return false;
	}
	Out = FZPrompt();
	if (bOpen)
	{
		if (!Renforts.Restants) return false;
		Out.Hold = Renforts.Pose ? .8f : 1.6f;
		Out.Text = FString::Printf(TEXT("%s la barricade · %d/3"),
			Renforts.Pose ? TEXT("Retirer") : TEXT("Poser"), Renforts.Restants);
		return true;
	}
	if (bLocked)
	{
		Out.bCan = false;
		Out.Text = bPortal ? TEXT("Le portail s'ouvrira quand la turbine tournera · ") + Label
			: FString(bSealed ? TEXT("Sortie condamnée · ") : TEXT("Accès verrouillé · ")) + Label;
		return true;
	}
	if (bNeedsPower && M->Power < 2)
	{
		Out.bCan = false;
		Out.Text = TEXT("Pas de courant · ") + Label + TEXT(" · rétablissez le courant d'abord");
		return true;
	}
	if (Acces == "badge")
	{
		Out.bCan = S->HasTool(Item);
		Out.Text = Out.bCan ? TEXT("Passer ") + M->ToolName(Item, true) + TEXT(" · ") + Label
			: TEXT("Lecteur de badge · ") + Label + TEXT(" · il faut ") + M->ToolName(Item, true);
	}
	else if (Acces == "code")
	{
		Out.bCan = M->KnowsCode(CodeId);
		Out.Text = Out.bCan ? TEXT("Taper le code ") + M->Code(CodeId) + TEXT(" · ") + Label : TEXT("Digicode · ") + Label + TEXT(" · il faut le code");
	}
	else if (Acces == "pied")
	{
		Out.bCan = S->HasTool(TEXT("pied_de_biche"));
		Out.Hold = ForceS;
		Out.Text = Out.bCan ? TEXT("Forcer la porte au pied-de-biche · ") + Label : TEXT("Porte bloquée · ") + Label + TEXT(" · il faut un pied-de-biche");
	}
	else if (Acces == "pince")
	{
		Out.bCan = S->HasTool(TEXT("pince"));
		Out.Hold = CutS;
		Out.Text = Out.bCan ? TEXT("Couper la chaîne · ") + Label : TEXT("Chaîne et cadenas · ") + Label + TEXT(" · il faut une pince coupante");
	}
	else
	{
		Out.Text = TEXT("Ouvrir · ") + Label;
	}
	return true;
}

void AZDoor::HoldStart(AZPlayerCharacter* P)
{
	RetraitEnCours = Renforts.Pose;
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
	{
		A->PlayAt(TEXT("horror_metal"), At(), -6.f);
	}
	if (const UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
	{
		M->Noise(At(), 9.f, TEXT("pas"));
	}
}

void AZDoor::Interact(AZPlayerCharacter* P)
{
	if (bOpen)
	{
		if (InteractScore(P) < 0.f || RetraitEnCours != Renforts.Pose) return;
		if (Renforts.Pose) Renforts.Pose = false;
		else
		{
			if (!Renforts.Poser(PassageLibre()))
			{
				P->Say(TEXT("Passage occupé"), FLinearColor::White);
				return;
			}
			ProchainCoup = 1.8f;
		}
		AppliquerRenforts();
		return;
	}
	UZAudioSubsystem* A = UZAudioSubsystem::Get(this);
	if (Acces == "badge" && A)
	{
		A->PlayAt(A->Has(TEXT("S_Badge_Accorde")) ? FName("S_Badge_Accorde") : FName("tick"), At(), -4.f);
	}
	else if (Acces == "code" && A)
	{
		A->PlayAt(TEXT("ui_move"), At(), -6.f);
	}
	else if (Acces == "pied" || Acces == "pince")
	{
		// forcée : un grand bruit de métal (ceux qui sont à 24 m viennent voir)
		if (A)
		{
			A->PlayAt(TEXT("clunk"), At(), 2.f);
		}
		if (const UZMondeSubsystem* M = UZMondeSubsystem::Get(this))
		{
			M->Noise(At(), 24.f, TEXT("porte"));
		}
		if (P)
		{
			P->Say(Acces == "pied" ? TEXT("PORTE FORCÉE · ÇA A FAIT DU BRUIT") : TEXT("CHAÎNE COUPÉE · ÇA A FAIT DU BRUIT"), FLinearColor(FColor(232, 216, 168)));
		}
	}
	Open();
}
