#include "Armes/ZWeaponComponent.h"
#include "Net/UnrealNetwork.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Monde/ZMondeOutils.h"
#include "ZEntraide.h"
#include "Donnees/ZDataSubsystem.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Audio/ZAudioSubsystem.h"
#include "ZMBLAND.h"
#include "Camera/CameraComponent.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Components/StaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/CapsuleComponent.h"
#include "Engine/World.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/Character.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/Controller.h"
#include "Kismet/GameplayStatics.h"
#include "Perception/AISense_Hearing.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"

namespace
{
	constexpr float HoldReload = 0.4f;   // R tenu plus longtemps : garnir les chargeurs
	constexpr float GarnirT = 0.34f;     // une cartouche glissée dans un chargeur
	constexpr float JamClear = 1.15f;
	constexpr float FirstShot = 0.28f;   // sans tirer ce temps-là, en visée, la balle repart pile au centre
	constexpr ECollisionChannel BalleChannel = ECC_GameTraceChannel1;   // « Balle » (DefaultEngine.ini)

	/** Tête touchée ? L'os « head » d'un squelette, sinon le haut de la capsule (zombies provisoires). */
	bool IsHead(const FHitResult& H)
	{
		if (H.BoneName.ToString().Contains(TEXT("head"), ESearchCase::IgnoreCase))
		{
			return true;
		}
		if (const UCapsuleComponent* C = Cast<UCapsuleComponent>(H.GetComponent()))
		{
			const float Top = C->GetComponentLocation().Z + C->GetScaledCapsuleHalfHeight();
			return H.ImpactPoint.Z > Top - 26.f;
		}
		return false;
	}
}

UZWeaponComponent::UZWeaponComponent()
{
    SetIsReplicatedByDefault(true);
	PrimaryComponentTick.bCanEverTick = true;
}

void UZWeaponComponent::LoadDefs()
{
	Defs.Reset();
	UZDataSubsystem* Data = UZDataSubsystem::Get(this);
	const TSharedPtr<FJsonObject> W = Data ? Data->Object(TEXT("armes"), TEXT("WEAPONS")) : nullptr;
	if (!W.IsValid())
	{
		UE_LOG(LogZMB, Error, TEXT("Armes : armes.json illisible"));
		return;
	}
	for (const TPair<FString, TSharedPtr<FJsonValue>>& E : W->Values)
	{
		const TSharedPtr<FJsonObject>* O = nullptr;
		if (!E.Value.IsValid() || !E.Value->TryGetObject(O))
		{
			continue;
		}
		const TSharedPtr<FJsonObject>& J = *O;
		auto Num = [&J](const TCHAR* K, double D) { double V = D; J->TryGetNumberField(K, V); return V; };
		auto Str = [&J](const TCHAR* K, const FString& D) { FString V = D; J->TryGetStringField(K, V); return V; };
		FZWeaponDef D;
		D.Id = FName(*E.Key);
		D.Name = Str(TEXT("name"), E.Key);
		D.Cal = FName(*Str(TEXT("cal"), TEXT("")));
		D.bCraft = J->HasField(TEXT("craft"));
		D.Feed = J->HasField(TEXT("energy")) ? FName("energy") : (Num(TEXT("melee"), 0) != 0 ? FName("melee") : FName(*Str(TEXT("feed"), TEXT("mag"))));
		D.bAuto = Num(TEXT("auto"), 0) != 0;
		D.bPistol = Num(TEXT("pistol"), 0) != 0;
		D.bZoom = Num(TEXT("zoom"), 0) != 0;
		D.Rpm = Num(TEXT("rpm"), 400);
		D.Dmg = Num(TEXT("dmg"), 50);
		D.Head = Num(TEXT("head"), 3);
		D.Mag = (int32)Num(TEXT("mag"), 10);
		D.Mags = (int32)Num(TEXT("mags"), 3);
		D.Start = (int32)Num(TEXT("start"), 1);
		D.Rel = Num(TEXT("rel"), 2);
		D.Spr = Num(TEXT("spr"), 0.02);
		D.Ads = Num(TEXT("ads"), 0.004);
		D.Rec = Num(TEXT("rec"), 0.02);
		D.Pen = (int32)Num(TEXT("pen"), 1);
		D.Range = Num(TEXT("range"), 25);
		D.Pel = FMath::Max(1, (int32)Num(TEXT("pel"), 1));
		D.Bruit = Num(TEXT("bruit"), 35);
		D.Usure = Num(TEXT("usure"), 0);
		D.Fiab = Num(TEXT("fiab"), 1);
		D.Snd = FName(*Str(TEXT("snd"), TEXT("")));
		Defs.Add(D.Id, D);
	}
	UE_LOG(LogZMB, Log, TEXT("Armes : %d armes lues dans armes.json"), Defs.Num());
}

void UZWeaponComponent::BeginPlay()
{
	Super::BeginPlay();
	LoadDefs();
	if (GetOwner()->HasAuthority() && Guns.Num() == 0)
	{
		// départ : le Springfield XD, un chargeur de 16 engagé, un chargeur de rechange plein, 18 en vrac
		FString StartId = TEXT("xd");
		if (UZDataSubsystem* Data = UZDataSubsystem::Get(this))
		{
			if (const TSharedPtr<FJsonObject> F = Data->File(TEXT("armes")))
			{
				F->TryGetStringField(TEXT("START_WEAPON"), StartId);
			}
		}
		if (Defs.Contains(FName(*StartId)))
		{
			FZGun G = NewGun(FName(*StartId), -1, 0.12f);
			G.Mags = { Defs[FName(*StartId)].Mag };
			Guns.Add(G);
			Ammo.Add(Defs[FName(*StartId)].Cal, 18);
		}
	}
}

void UZWeaponComponent::Init(UCameraComponent* InCamera)
{
	Camera = InCamera;
	if (!Camera)
	{
		return;
	}
	// Modèle statique attaché à la caméra locale, indépendant de la collision de tir.
	ViewModel = NewObject<UStaticMeshComponent>(GetOwner(), TEXT("ArmeEnMain"));
	ViewModel->SetupAttachment(Camera);
	ViewModel->RegisterComponent();
	ViewModel->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	ViewModel->SetCastShadow(false);
    ViewModel->SetOnlyOwnerSee(true);
	ViewModel->SetCanEverAffectNavigation(false);
	ViewModel->SetVisibility(false);

	MuzzleLight = NewObject<UPointLightComponent>(GetOwner(), TEXT("LueurDuCanon"));
	MuzzleLight->SetupAttachment(Camera);
	MuzzleLight->RegisterComponent();
	MuzzleLight->SetRelativeLocation(FVector(70.f, 13.f, -8.f));
	MuzzleLight->SetLightColor(FLinearColor(1.f, 0.69f, 0.38f));
	MuzzleLight->SetAttenuationRadius(900.f);
	MuzzleLight->SetCastShadows(false);
	MuzzleLight->SetIntensity(0.f);
}

FZGun UZWeaponComponent::NewGun(FName Id, int32 Mag, float Wear) const
{
	FZGun G;
	G.Id = Id;
	G.Wear = Wear;
	if (const FZWeaponDef* W = Defs.Find(Id))
	{
		G.Mag = Mag < 0 ? W->Mag : Mag;
		if (W->Feed == "mag")
		{
			for (int32 i = 0; i < W->Start; ++i)
			{
				G.Mags.Add(W->Mag);
			}
		}
	}
	return G;
}

int32 UZWeaponComponent::Spare(const FZGun& G) const
{
	const FZWeaponDef* W = Defs.Find(G.Id);
	if (!W)
	{
		return 0;
	}
	if (W->Feed == "mag")
	{
		int32 S = 0;
		for (int32 M : G.Mags)
		{
			S += M;
		}
		return S;
	}
	return W->Feed == "tube" ? Loose(W->Cal) : 0;
}

int32 UZWeaponComponent::BestMag(const FZGun& G) const
{
	int32 Bi = -1;
	for (int32 i = 0; i < G.Mags.Num(); ++i)
	{
		if (G.Mags[i] > 0 && (Bi < 0 || G.Mags[i] > G.Mags[Bi]))
		{
			Bi = i;
		}
	}
	return Bi;
}

bool UZWeaponComponent::CanReload(const FZGun& G) const
{
	if (G.bJam)
	{
		return true;
	}
	const FZWeaponDef* W = Defs.Find(G.Id);
	if (!W)
	{
		return false;
	}
	if (W->Feed == "mag")
	{
		const int32 B = BestMag(G);
		return B >= 0 && G.Mags[B] > G.Mag && G.Mag < W->Mag;
	}
	if (W->Feed == "tube")
	{
		return G.Mag < W->Mag && Loose(W->Cal) > 0;
	}
	return false;
}

void UZWeaponComponent::StartReload()
{
	FZGun* G = Gun();
	const FZWeaponDef* W = CurDef();
	if (!G || !W || ReloadT > 0.f || SwapT > 0.f || !CanReload(*G))
	{
		return;
	}
	bGarnish = false;
	if (G->bJam)
	{
		// désenrayer : on tire la culasse, la cartouche coincée tombe
		RelKind = "jam";
		ReloadT = ReloadDur = JamClear;
		Snd(TEXT("slide"), -6.f);
		return;
	}
	RelKind = W->Feed;
	float K = 1.f;
	if (RelKind == "tube" && W->Mag > 1)
	{
		const int32 Need = FMath::Min(W->Mag - G->Mag, Loose(W->Cal));
		K = 0.35f + 0.65f * float(Need) / float(W->Mag);
	}
	ReloadT = ReloadDur = W->Rel * K;
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
	{
		A->Reload(G->Id, ReloadDur);
	}
}

void UZWeaponComponent::EndReload()
{
	FZGun* G = Gun();
	const FZWeaponDef* W = CurDef();
	if (!G || !W)
	{
		return;
	}
	if (RelKind == "jam")
	{
		G->bJam = false;
		G->Mag = FMath::Max(0, G->Mag - 1);
	}
	else if (RelKind == "mag")
	{
		const int32 B = BestMag(*G);
		if (B >= 0)
		{
			const int32 Old = G->Mag;
			G->Mag = G->Mags[B];
			G->Mags.RemoveAt(B);
			if (Old > 0)
			{
				DropMag(G->Id, Old);     // chargeur entamé : il tombe par terre
			}
			else
			{
				G->Mags.Add(0);          // vide : dans la poche
			}
		}
	}
	else if (RelKind == "tube")
	{
		const int32 N = FMath::Min(W->Mag - G->Mag, Loose(W->Cal));
		G->Mag += N;
		Ammo.Add(W->Cal, Loose(W->Cal) - N);
	}
	RelKind = NAME_None;
}

void UZWeaponComponent::Snd(FName Name, float Db, float Pitch)
{
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
	{
		A->Play(Name, Db, Pitch);
	}
}

void UZWeaponComponent::DropMag(FName Id, int32 Rounds)
{
	// Le chargeur au sol (à ramasser) sera un acteur au lot U7 ; en attendant, on le signale.
	Say(FString::Printf(TEXT("CHARGEUR LÂCHÉ · %d CARTOUCHES"), Rounds), FLinearColor(0.9f, 0.85f, 0.7f));
	UE_LOG(LogZMB, Log, TEXT("Armes : chargeur de %s lâché (%d)"), *Id.ToString(), Rounds);
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
	{
		A->PlayAt(TEXT("casing"), GetOwner()->GetActorLocation() - FVector(0.f, 0.f, 85.f), -6.f, 0.7f);
	}
}

int32 UZWeaponComponent::GarnishTarget(const FZGun& G) const
{
	const FZWeaponDef* W = Defs.Find(G.Id);
	if (!W || W->Feed != "mag" || Loose(W->Cal) <= 0 || G.bJam)
	{
		return -2;
	}
	int32 Bi = -2;
	for (int32 i = 0; i < G.Mags.Num(); ++i)
	{
		if (G.Mags[i] < W->Mag && (Bi < 0 || G.Mags[i] > G.Mags[Bi]))
		{
			Bi = i;
		}
	}
	if (Bi >= 0)
	{
		return Bi;
	}
	return G.Mag < W->Mag ? -1 : -2;
}

void UZWeaponComponent::ReloadInput(bool bDown)
{
	FZGun* G = Gun();
	if (!G)
	{
		return;
	}
	if (bDown && !bRDown)
	{
		bRDown = true;
		if (G->bJam)
		{
			StartReload();
			HoldR = -2.f;
			return;
		}
		HoldR = 0.f;
	}
	else if (!bDown && bRDown)
	{
		bRDown = false;
		if (HoldR >= 0.f && HoldR < HoldReload)
		{
			StartReload();
		}
		HoldR = -1.f;
		bGarnish = false;
	}
}

void UZWeaponComponent::TickGarnish(float Dt)
{
	FZGun* G = Gun();
	if (!G)
	{
		return;
	}
	if (bRDown && HoldR >= 0.f)
	{
		HoldR += Dt;
		if (HoldR >= HoldReload && !bGarnish && GarnishTarget(*G) != -2)
		{
			bGarnish = true;
			GarnT = GarnirT;
		}
	}
	if (!bGarnish || ReloadT > 0.f || SwapT > 0.f)
	{
		return;
	}
	if (const ACharacter* C = Cast<ACharacter>(GetOwner()))
	{
		if (C->GetVelocity().Size2D() > 500.f)
		{
			return;    // on ne garnit pas en courant
		}
	}
	GarnT -= Dt;
	if (GarnT > 0.f)
	{
		return;
	}
	GarnT = GarnirT;
	const int32 T = GarnishTarget(*G);
	if (T == -2)
	{
		bGarnish = false;
		return;
	}
	const FZWeaponDef* W = CurDef();
	Ammo.Add(W->Cal, Loose(W->Cal) - 1);
	if (T == -1)
	{
		G->Mag += 1;
	}
	else
	{
		G->Mags[T] += 1;
	}
	Snd(TEXT("shell"), -20.f, FMath::FRandRange(1.15f, 1.35f));
}

FString UZWeaponComponent::Status() const
{
	const FZGun* G = Gun();
	const FZWeaponDef* W = CurDef();
	if (!G || !W)
	{
		return FString();
	}
	if (G->bJam)
	{
		return TEXT("ENRAYÉE · R POUR DÉSENRAYER");
	}
	if (bGarnish)
	{
		const int32 T = GarnishTarget(*G);
		const int32 N = T == -1 ? G->Mag : (T >= 0 ? G->Mags[T] : 0);
		return FString::Printf(TEXT("GARNIT UN CHARGEUR · %d/%d"), N, W->Mag);
	}
	TArray<FString> Parts;
	if (W->Feed == "mag")
	{
		Parts.Add(FString::Printf(TEXT("%d CHARGEUR%s"), G->Mags.Num(), G->Mags.Num() > 1 ? TEXT("S") : TEXT("")));
		const int32 L = Loose(W->Cal);
		if (L > 0)
		{
			Parts.Add(FString::Printf(TEXT("%d EN VRAC"), L));
		}
	}
	if (G->Wear >= 0.35f)
	{
		Parts.Add(G->Wear >= 0.7f ? TEXT("ARME TRÈS USÉE") : TEXT("ARME USÉE"));
	}
	return FString::Join(Parts, TEXT(" · "));
}

void UZWeaponComponent::WearShot(const FZWeaponDef& W, FZGun& G)
{
	if (W.Usure <= 0.f)
	{
		return;
	}
	G.Wear = FMath::Min(1.f, G.Wear + W.Usure);
	if (FMath::FRand() < JamChance(W, G.Wear))
	{
		G.bJam = true;
		Snd(TEXT("dry"), -4.f, 0.8f);
		Say(TEXT("ARME ENRAYÉE"), FLinearColor(1.f, 0.54f, 0.35f));
	}
}

bool UZWeaponComponent::Maintain(int32 Index)
{
	if (!Guns.IsValidIndex(Index) || Guns[Index].Wear < 0.05f)
	{
		return false;
	}
	Guns[Index].Wear = FMath::Max(0.f, Guns[Index].Wear - 0.6f);
	Guns[Index].bJam = false;
	Snd(TEXT("clunk"), -8.f);
	return true;
}

bool UZWeaponComponent::DropGun(int32 Index, FZGun* Found)
{
	if (!Guns.IsValidIndex(Index) || Guns.Num() < 2)
	{
		return false;
	}
	if (Found)
	{
		*Found = Guns[Index];
	}
	Guns.RemoveAt(Index);
	if (Index < Cur)
	{
		--Cur;
	}
	Cur = FMath::Clamp(Cur, 0, Guns.Num() - 1);
	SwapTo = -1;
	ReloadT = 0.f;
	RelKind = NAME_None;
	bGarnish = false;
	Snd(TEXT("swap"), -6.f);
	return true;
}

int32 UZWeaponComponent::Replaced(FName Id) const
{
	const FZWeaponDef* W = Defs.Find(Id);
	const bool bPist = W && W->bPistol;
	TArray<int32> Same;
	for (int32 i = 0; i < Guns.Num(); ++i)
	{
		if (Guns[i].Id == Id)
		{
			return i;
		}
		const FZWeaponDef* O = Defs.Find(Guns[i].Id);
		if (O && O->bPistol == bPist)
		{
			Same.Add(i);
		}
	}
	if (Same.Num() < (bPist ? 1 : 2))
	{
		return -1;
	}
	return Same.Contains(Cur) ? Cur : Same[0];
}

void UZWeaponComponent::TakeGun(FName Id, const FZGun* Found)
{
	const FZWeaponDef* W = Defs.Find(Id);
	if (!W)
	{
		return;
	}
	for (FZGun& H : Guns)
	{
		if (H.Id == Id)
		{
			if (W->Feed == "mag" && H.Mags.Num() < W->Mags)
			{
				H.Mags.Add(Found ? Found->Mag : W->Mag);
			}
			else
			{
				Ammo.Add(W->Cal, Loose(W->Cal) + W->Mag);
			}
			return;
		}
	}
	FZGun G = Found ? *Found : NewGun(Id);
	if (!Found && W->Feed == "tube")
	{
		Ammo.Add(W->Cal, Loose(W->Cal) + W->Mag * 2);
	}
	const int32 At = Replaced(Id);
	if (At < 0)
	{
		Guns.Add(G);
		SwapTo = Guns.Num() - 1;
	}
	else
	{
		Guns[At] = G;
		SwapTo = At;
	}
	SwapT = 0.5f;
	ReloadT = 0.f;
}

void UZWeaponComponent::NextWeapon()
{
	if (Guns.Num() < 2 || SwapT > 0.f)
	{
		return;
	}
	SelectSlot((Cur + 1) % Guns.Num());
}

void UZWeaponComponent::SelectSlot(int32 Index)
{
	if (!Guns.IsValidIndex(Index) || Index == Cur || SwapT > 0.f)
	{
		return;
	}
	SwapT = 0.5f;
	SwapTo = Index;
	ReloadT = 0.f;
	RelKind = NAME_None;
	bGarnish = false;
	Snd(TEXT("swap"), -8.f);     // coupe aussi les bruits du rechargement en cours
}

void UZWeaponComponent::SetFire(bool bDown)
{
	if (GetWorld()->GetNetMode() == NM_Standalone) bFirePressed = bDown && !bFireDown;
    else if (bDown && !bFireDown) bFirePressed = true;
	bFireDown = bDown;
}

void UZWeaponComponent::SetAim(bool bDown)
{
	if (bDown && !bAimDown)
	{
		Snd(TEXT("ads"), -18.f);
	}
	bAimDown = bDown;
}

float UZWeaponComponent::SpreadNow(const FZWeaponDef& W) const
{
	const ACharacter* C = Cast<ACharacter>(GetOwner());
	const bool bMoving = C && C->GetVelocity().Size2D() > 100.f;
	const bool bGround = !C || C->GetCharacterMovement()->IsMovingOnGround();
	const float Since = GetWorld()->GetTimeSeconds() - LastFire;
	if (AdsK > 0.9f && bGround && W.Pel == 1)
	{
		if (Since > FirstShot)
		{
			return 0.f;
		}
		return W.Ads * (bMoving ? 1.1f : 0.7f) + SpreadBoost * 0.4f;
	}
	float S = FMath::Lerp(W.Spr, W.Ads, AdsK);
	if (bMoving)
	{
		S *= FMath::Lerp(1.35f, 1.1f, AdsK);
	}
	if (!bGround)
	{
		S *= 2.f;
	}
	return S + SpreadBoost * (1.f - 0.6f * AdsK);
}

void UZWeaponComponent::MarquerSurface(const FHitResult& H)
{
	if (!H.bBlockingHit || !H.GetComponent() || H.GetComponent()->Mobility != EComponentMobility::Static ||
		H.ImpactNormal.IsNearlyZero() || !GetOwner()) return;
	if (!ImpactsFixes)
	{
		ImpactsFixes = NewObject<UInstancedStaticMeshComponent>(GetOwner());
		ImpactsFixes->SetStaticMesh(ZMonde::Cylinder());
		ImpactsFixes->SetMaterial(0, ZMonde::Solid(this,FLinearColor(.009f,.007f,.005f),.97f));
		ImpactsFixes->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		ImpactsFixes->SetCanEverAffectNavigation(false);
		ImpactsFixes->SetCastShadow(false);
		ImpactsFixes->SetAbsolute(true,true,true);
		ImpactsFixes->RegisterComponent();
	}
	const double Diametre = FMath::FRandRange(.018f,.033f);
	const FTransform Pose(FRotationMatrix::MakeFromZ(H.ImpactNormal).ToQuat(),
		H.ImpactPoint + H.ImpactNormal*.09, FVector(Diametre,Diametre*.91,.0015));
	if (ImpactsFixes->GetInstanceCount() < ZEntraide::MaxTraces) ImpactsFixes->AddInstance(Pose,true);
	else
	{
		ImpactsFixes->UpdateInstanceTransform(IndexImpact,Pose,true,true,true);
		IndexImpact = (IndexImpact + 1) % ZEntraide::MaxTraces;
	}
}

void UZWeaponComponent::Fire(const FZWeaponDef& W, FZGun& G)
{
	if (W.Feed!="melee") G.Mag -= 1;
	AActor* Owner = GetOwner();
	const FVector Me = Owner->GetActorLocation();
	OnNoise.Broadcast(Me, W.Bruit, TEXT("tir"));
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		Au->Shot(G.Id);
	}
    if (GetWorld()->GetNetMode() == NM_ListenServer)
    {
        ClientShot(G.Id);
    }
	UAISense_Hearing::ReportNoiseEvent(GetWorld(), Me, 1.f, Owner, W.Bruit * 100.f, TEXT("tir"));

	const FVector O = Camera ? Camera->GetComponentLocation() : Me;
	const APawn* Shooter = Cast<APawn>(Owner);
    const FVector Base = Shooter && !Shooter->IsLocallyControlled() ? Shooter->GetBaseAimRotation().Vector() : Camera ? Camera->GetForwardVector() : Owner->GetActorForwardVector();
	const float Spread = SpreadNow(W);
	LastFire = GetWorld()->GetTimeSeconds();

	struct FAcc { float Dmg = 0.f; bool bHead = false; FHitResult Hit; };
	TMap<AActor*, TMap<FName, FAcc>> Acc;
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZMBTir), true, Owner);
	Q.bReturnPhysicalMaterial = true;
	for (int32 p = 0; p < W.Pel; ++p)
	{
		const FVector D = Spread > 0.f ? FMath::VRandCone(Base, Spread) : Base;
		TArray<FHitResult> Hits;
		GetWorld()->LineTraceMultiByChannel(Hits, O, O + D * (W.bCraft ? (W.Id=="baton" ? 240.f : W.Range*100.f) : 15000.f), BalleChannel, Q);
		int32 Pen = W.Pen;
		TSet<AActor*> Seen;                 // un corps touché par plusieurs de ses composants ne compte qu'une fois
		for (const FHitResult& H : Hits)
		{
			AActor* A = H.GetActor();
            if (A && A->IsA<AZPlayerCharacter>()) break;
			if (A && Seen.Contains(A))
			{
				continue;
			}
			if (A)
			{
				Seen.Add(A);
			}
			const bool bBody = A && A->CanBeDamaged() && A->IsA<APawn>();
			if (!bBody)
			{
				if (!W.bCraft || W.Id=="riveteuse") MarquerSurface(H);
				break;
			}
			if (Pen <= 0)
			{
				break;
			}
			const bool bHead = IsHead(H);
			float Dm = W.Dmg * (bHead ? W.Head : 1.f) * (Pen < W.Pen ? 0.7f : 1.f);
			const float Dist = H.Distance / 100.f;
			Dm *= FMath::Clamp(1.f - (Dist - W.Range) / (W.Range * 2.5f), W.Pel > 1 ? 0.15f : 0.6f, 1.f);
			FAcc& E = Acc.FindOrAdd(A).FindOrAdd(H.BoneName);
			E.Dmg += Dm;
			E.bHead = E.bHead || bHead;
			E.Hit = H;
			--Pen;
		}
	}
	AController* Inst = Owner->GetInstigatorController();
	for (const auto& Cible : Acc)
	{
		for (const auto& Os : Cible.Value)
		{
			if (!IsValid(Cible.Key)) break;
			UGameplayStatics::ApplyPointDamage(Cible.Key, Os.Value.Dmg, Base, Os.Value.Hit, Inst, Owner, nullptr);
		}
	}

	// recul : la visée monte et revient seule ; le petit écart sur le côté revient aussi
	const float Rk = FMath::RadiansToDegrees(W.Rec) * (1.f - AdsK * 0.45f);
	RecoilPitch += Rk;
	RecoilYaw += FMath::FRandRange(-1.f, 1.f) * Rk * 0.3f * (1.f - AdsK * 0.5f);
	if (APawn* P = Cast<APawn>(Owner))
	{
		if (AController* C = P->GetController())
		{
			FRotator R = C->GetControlRotation();
			R.Pitch += Rk;
			C->SetControlRotation(R);
		}
	}
	SpreadBoost = FMath::Min(0.04f, SpreadBoost + W.Rec * 0.35f);
	Kick = FMath::Min(1.f, Kick + (W.Pel > 1 ? 1.f : (W.bAuto ? 0.4f : 0.75f)));
	FlashT = W.Feed=="melee" || W.Id=="arbalete" ? 0.f : 0.05f;
}

void UZWeaponComponent::TickComponent(float Dt, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(Dt, TickType, ThisTickFunction);
	FZGun* G = Gun();
	const FZWeaponDef* W = CurDef();
	const float Now = GetWorld()->GetTimeSeconds();
	if (G && W && W->Feed=="energy" && G->Mag<W->Mag && Now-LastFire>=1.1f)
	{
		RechargeCellule+=Dt;
		if (RechargeCellule>=1.1f) { ++G->Mag; RechargeCellule=0.f; }
	}
	else RechargeCellule=0.f;

	if (SwapT > 0.f)
	{
		SwapT -= Dt;
		if (SwapTo >= 0 && SwapT < 0.25f)
		{
			Cur = SwapTo;
			SwapTo = -1;
		}
	}
	if (GetOwner()->HasAuthority() && ReloadT > 0.f)
    {
        ReloadT -= Dt;
		if (ReloadT <= 0.f)
		{
			EndReload();
		}
	}
    if (GetOwner()->HasAuthority()) TickGarnish(Dt);
	if (AutoReload >= 0.f)
	{
		AutoReload -= Dt;
		if (AutoReload < 0.f)
		{
			StartReload();
		}
	}

	// visée
	const bool bBusy = SwapT > 0.f || ReloadT > 0.f;
	AdsK = FMath::FInterpTo(AdsK, (bAimDown && !bBusy && !bNoAds) ? 1.f : 0.f, Dt, 14.f);
	if (Camera && W)
	{
		Camera->SetFieldOfView(HipFov - AdsK * (W->bZoom ? 55.f : 16.f));
	}

	// le recul revient (la visée redescend d'elle-même)
	if (RecoilPitch > 0.01f)
	{
		const float Back = RecoilPitch * (1.f - FMath::Exp(-Dt * 7.f));
		RecoilPitch -= Back;
		if (APawn* P = Cast<APawn>(GetOwner()))
		{
			if (AController* C = P->GetController())
			{
				FRotator R = C->GetControlRotation();
				R.Pitch -= Back;
				C->SetControlRotation(R);
			}
		}
	}
	SpreadBoost = FMath::Max(0.f, SpreadBoost - Dt * 0.06f);
	UpdateViewModel(Dt);
    if (!GetOwner()->HasAuthority()) return;
    if (const auto* User = Cast<AZPlayerCharacter>(GetOwner()); User && !User->IsAlive()) return;

	const bool bPressed = bFirePressed;
	bFirePressed = false;
	if (!G || !W)
	{
		return;
	}
	const float Interval = 60.f / FMath::Max(1.f, W->Rpm);
	const bool bWant = W->bAuto ? bFireDown : bPressed;
	if (bBusy || !bWant)
	{
		NextShot = FMath::Max(NextShot, Now);
		return;
	}
	bGarnish = false;
	if (G->bJam)
	{
		if (bPressed)
		{
			Snd(TEXT("dry"), -6.f);
			Say(TEXT("ARME ENRAYÉE · R"), FLinearColor(1.f, 0.54f, 0.35f));
		}
		return;
	}
	if (G->Mag <= 0)
	{
		if (bPressed)
		{
			if (CanReload(*G))
			{
				StartReload();
			}
			else
			{
				Snd(TEXT("dry"), -6.f);
			}
		}
		return;
	}
	if (NextShot < Now - Interval)
	{
		NextShot = Now;
	}
	int32 N = 0;
	while (NextShot <= Now && G->Mag > 0 && N < 4)
	{
		Fire(*W, *G);
		NextShot += Interval;
		++N;
		WearShot(*W, *G);
		if (!W->bAuto || G->bJam)
		{
			break;
		}
	}
	if (G->Mag == 0 && CanReload(*G))
	{
		AutoReload = 0.25f;
	}
}

void UZWeaponComponent::EquipViewModel(FName Id)
{
	DisplayedGun = Id;
	ViewModel->SetStaticMesh(nullptr);
	GripRotation = FQuat::Identity;
	GripOffset = FVector::ZeroVector;
	BarrelReach = 0.f;
	UZAssetsSubsystem* Assets = UZAssetsSubsystem::Get(this);
	if (!Assets || Id.IsNone()) return;

	const FName Key(*(TEXT("profil/") + Id.ToString()));
	UStaticMesh* Model = Cast<UStaticMesh>(Assets->Asset(Key, UStaticMesh::StaticClass()));
	UZDataSubsystem* Data = UZDataSubsystem::Get(this);
	const auto Axes = Data ? Data->Object(TEXT("assets_ue"), TEXT("_axes_glb")) : nullptr;
	if (!Model || !Axes.IsValid() || !Assets->PathOf(Key).StartsWith(TEXT("/Game/ZMB/_Import/Ramassage/")))
	{
		// Respecter les modèles de vue dédiés, sans charger le cube de secours.
		const FName Custom(*(TEXT("vue/") + Id.ToString()));
		ViewModel->SetStaticMesh(Cast<UStaticMesh>(Assets->Asset(Custom, UStaticMesh::StaticClass())));
		return;
	}
	auto Axis = [](int32 N)
	{
		FVector V = FVector::ZeroVector;
		if (N >= -3 && N <= 3 && N != 0) V[FMath::Abs(N) - 1] = N < 0 ? -1. : 1.;
		return V;
	};
	const FVector Along = Axis(static_cast<int32>(Axes->GetNumberField(TEXT("longueur"))));
	const FVector Down = Axis(static_cast<int32>(Axes->GetNumberField(TEXT("bas"))));
	if (FVector::CrossProduct(Along, Down).IsNearlyZero()) return;
	const double Direction = (Id == "masse" || Id == "chalumeau") ? -1. : 1.;
	// Inclinaison du canon dans les poses au sol, en degrés.
	const double Slope = Id == "xd" ? 22. : Id == "deagle" ? 14. : Id == "kdw" ? 10. :
		Id == "saiga" ? 6. : Id == "sniper" ? 7. : Id == "spas12" ? 3. : 0.;
	const double Angle = FMath::DegreesToRadians(Slope);
	const FVector Forward = Along * (Direction * FMath::Cos(Angle)) + Down * FMath::Sin(Angle);
	const FVector Up = Along * (Direction * FMath::Sin(Angle)) - Down * FMath::Cos(Angle);
	GripRotation = FRotationMatrix::MakeFromXZ(Forward, Up).ToQuat().Inverse();
	const FBoxSphereBounds Bounds = Model->GetBounds();
	const double Half = FVector::DotProduct(Bounds.BoxExtent, Along.GetAbs());
	const double Height = FVector::DotProduct(Bounds.BoxExtent, Down.GetAbs());
	const bool Pistol = Id == "xd" || Id == "deagle";
	// Ancrer la culasse, laisser la crosse des armes longues derrière le plan proche.
	BarrelReach = static_cast<float>(Pistol ? Half : FMath::Min(42., Half * 1.15));
	GripOffset = FVector(BarrelReach - Half, 0., 4. - Height * (Pistol ? .65 : .82))
		- GripRotation.RotateVector(Bounds.Origin);
	ViewModel->SetStaticMesh(Model);
}

void UZWeaponComponent::UpdateViewModel(float Dt)
{
	Kick = FMath::Max(0.f, Kick - Dt * 6.f);
	FlashT = FMath::Max(0.f, FlashT - Dt);
	if (MuzzleLight)
	{
		MuzzleLight->SetIntensity(FlashT > 0.f ? 6000.f : 0.f);
	}
	if (!ViewModel)
	{
		return;
	}
	const FName Id = Gun() ? Gun()->Id : NAME_None;
	if (DisplayedGun != Id) EquipViewModel(Id);
	Lowered = FMath::FInterpTo(Lowered, SwapT > 0.f ? 1.f : ReloadT > 0.f ? .6f : 0.f, Dt, 12.f);
	const float B = 1.f - AdsK * .85f;
	const FVector Anchor = FMath::Lerp(FVector(37., 13., -13.), FVector(39., 0., -7.), AdsK)
		+ FVector(-Kick * 3.f, BobX * 100.f * B, -Lowered * 14.f - BobY * 100.f * B);
	const FQuat Pose = FRotator(Kick * 5.f - Lowered * 24.f, -5.f * (1.f - AdsK), Lowered * 17.f).Quaternion();
	ViewModel->SetRelativeLocationAndRotation(Anchor + Pose.RotateVector(GripOffset), Pose * GripRotation);
	ViewModel->SetVisibility(ViewModel->GetStaticMesh() != nullptr);
	if (MuzzleLight && FlashT > 0.f)
		MuzzleLight->SetRelativeLocation(Anchor + Pose.RotateVector(FVector(BarrelReach, 0., 2.)));
}

float UZWeaponComponent::Hunger() const
{
	float Worst = 0.f;
	for (int32 i = 0; i < Guns.Num(); ++i)
	{
		const FZGun& G = Guns[i];
		const FZWeaponDef* W = Defs.Find(G.Id);
		if (!W || W->Feed == "energy" || W->Feed == "melee")
		{
			continue;
		}
		const float Full = float(W->Mag) * (1.f + float(W->Mags));
		const float Have = float(G.Mag + Spare(G) + (W->Feed == "mag" ? Loose(W->Cal) : 0)) / FMath::Max(1.f, Full);
		float H = FMath::Clamp(1.f - Have * 1.6f, 0.f, 1.f);
		if (i != Cur)
		{
			H *= 0.6f;
		}
		Worst = FMath::Max(Worst, H);
	}
	return Worst;
}

void UZWeaponComponent::GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const
{
    Super::GetLifetimeReplicatedProps(OutLifetimeProps);
    DOREPLIFETIME(UZWeaponComponent, Guns);
    DOREPLIFETIME(UZWeaponComponent, Cur);
    DOREPLIFETIME(UZWeaponComponent, ReloadT);
}

void UZWeaponComponent::ClientShot_Implementation(FName WeaponId)
{
    if (GetOwner()->HasAuthority()) return;
    if (auto* Sound = UZAudioSubsystem::Get(this)) Sound->Shot(WeaponId);
    FlashT = 0.05f;
    Kick = 0.75f;
}
