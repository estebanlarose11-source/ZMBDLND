#include "Audio/ZAudioSubsystem.h"
#include "ZMBLAND.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Core/ZPartieSubsystem.h"
#include "AssetRegistry/AssetRegistryModule.h"
#include "AssetRegistry/IAssetRegistry.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Kismet/GameplayStatics.h"
#include "Sound/SoundAttenuation.h"
#include "Sound/SoundBase.h"
#include "Components/AudioComponent.h"

namespace
{
	const TCHAR* SonsDir = TEXT("/Game/ZMB/Sons");

	float Lin(float Db) { return FMath::Pow(10.f, Db / 20.f); }

	/** « step_2 » -> « step » ; « flesh_head » reste « flesh_head ». */
	FName GroupOf(const FString& Base)
	{
		int32 K = INDEX_NONE;
		if (Base.FindLastChar(TEXT('_'), K) && K > 0)
		{
			const FString Tail = Base.Mid(K + 1);
			if (!Tail.IsEmpty() && Tail.IsNumeric())
			{
				return FName(*Base.Left(K));
			}
		}
		return FName(*Base);
	}

	/** Volume des tirs par arme (SHOT_DB). */
	float ShotDb(FName Id)
	{
		static const TMap<FName, float> T = {
			{"xd", -3.f}, {"deagle", 0.f}, {"kdw", -2.5f}, {"scorpion", -3.5f}, {"m4a1", -2.f}, {"ak74", -1.5f},
			{"m134", -4.f}, {"sniper", 0.f}, {"spas12", 0.f}, {"saiga", 0.f}, {"fulg", -2.f}, {"souffleur", -1.f}};
		const float* V = T.Find(Id);
		return V ? *V : -2.f;
	}
}

void UZAudioSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	// unit_size 4 m, max_distance 60 m, distance inverse, aigus coupés au loin ; derrière un mur : étouffé.
	Attenuation = NewObject<USoundAttenuation>(this, TEXT("ZMB_Attenuation"));
	FSoundAttenuationSettings& A = Attenuation->Attenuation;
	A.bAttenuate = true;
	A.bSpatialize = true;
	A.AttenuationShape = EAttenuationShape::Sphere;
	A.AttenuationShapeExtents = FVector(400.f, 0.f, 0.f);
	A.FalloffDistance = 5600.f;
	A.DistanceAlgorithm = EAttenuationDistanceModel::NaturalSound;
	A.dBAttenuationAtMax = -48.f;
	A.bAttenuateWithLPF = true;
	A.LPFRadiusMin = 400.f;
	A.LPFRadiusMax = 6000.f;
	A.LPFFrequencyAtMin = 20000.f;
	A.LPFFrequencyAtMax = 7000.f;
	A.bEnableOcclusion = true;
	A.OcclusionTraceChannel = ECC_Visibility;
	A.OcclusionLowPassFilterFrequency = 900.f;
	A.OcclusionVolumeAttenuation = 0.35f;
	A.OcclusionInterpolationTime = 0.1f;
}

TStatId UZAudioSubsystem::GetStatId() const
{
	RETURN_QUICK_DECLARE_CYCLE_STAT(UZAudioSubsystem, STATGROUP_Tickables);
}

UZAudioSubsystem* UZAudioSubsystem::Get(const UObject* WorldContext)
{
	const UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	return W ? W->GetSubsystem<UZAudioSubsystem>() : nullptr;
}

void UZAudioSubsystem::Scan()
{
	bScanned = true;
	IAssetRegistry& Reg = FModuleManager::LoadModuleChecked<FAssetRegistryModule>(TEXT("AssetRegistry")).Get();
	TArray<FAssetData> Assets;
	Reg.GetAssetsByPath(FName(SonsDir), Assets, true);
	for (const FAssetData& D : Assets)
	{
		Groups.FindOrAdd(GroupOf(D.AssetName.ToString())).Add(D.GetSoftObjectPath());
	}
	for (TPair<FName, TArray<FSoftObjectPath>>& G : Groups)
	{
		G.Value.Sort([](const FSoftObjectPath& A, const FSoftObjectPath& B) { return A.ToString() < B.ToString(); });
	}
	UE_LOG(LogZMB, Log, TEXT("Sons : %d groupes trouvés dans %s"), Groups.Num(), SonsDir);
	if (Groups.Num() == 0)
	{
		UE_LOG(LogZMB, Warning, TEXT("Sons : aucun son importé. Lancer Content/Python/zmb_import_sons.py (voir unreal/README.md)."));
	}
}

bool UZAudioSubsystem::Has(FName Name)
{
	if (!bScanned)
	{
		Scan();
	}
	return Groups.Contains(Name);
}

USoundBase* UZAudioSubsystem::Pick(FName Name)
{
	if (!bScanned)
	{
		Scan();
	}
	const TArray<FSoftObjectPath>* Paths = Groups.Find(Name);
	if (!Paths || Paths->Num() == 0)
	{
		if (!Missing.Contains(Name))
		{
			Missing.Add(Name);
			UE_LOG(LogZMB, Verbose, TEXT("Sons : « %s » absent"), *Name.ToString());
		}
		return nullptr;
	}
	TArray<TObjectPtr<USoundBase>>& L = Loaded.FindOrAdd(Name);
	if (L.Num() == 0)
	{
		for (const FSoftObjectPath& P : *Paths)
		{
			if (USoundBase* S = Cast<USoundBase>(P.TryLoad()))
			{
				L.Add(S);
				Keep.Add(S);
			}
		}
		if (L.Num() == 0)
		{
			return nullptr;
		}
	}
	int32 I = FMath::RandRange(0, L.Num() - 1);
	if (L.Num() > 1)
	{
		int32& Prev = Last.FindOrAdd(Name, -1);
		if (I == Prev)
		{
			I = (I + 1) % L.Num();
		}
		Prev = I;
	}
	return L[I];
}

void UZAudioSubsystem::Play(FName Name, float Db, float Pitch)
{
	if (Name == "swap")
	{
		CancelReload();   // changer d'arme coupe les bruits du rechargement en cours
	}
	if (USoundBase* S = Pick(Name))
	{
		UGameplayStatics::PlaySound2D(this, S, Lin(Db), Pitch * FMath::FRandRange(0.97f, 1.03f));
	}
}

UAudioComponent* UZAudioSubsystem::Voice(FName Name, float Db)
{
	USoundBase* S = Pick(Name);
	return S ? UGameplayStatics::SpawnSound2D(this, S, Lin(Db) * UZPartieSubsystem::VoixK(this), 1.f, 0.f, nullptr, false, true) : nullptr;
}

void UZAudioSubsystem::PlayVoice(FName Name, float Db)
{
	if (USoundBase* S = Pick(Name))
	{
		UGameplayStatics::PlaySound2D(this, S, Lin(Db) * UZPartieSubsystem::VoixK(this));
	}
}

UAudioComponent* UZAudioSubsystem::Ambiance(FName Name, float Db)
{
	USoundBase* S = Pick(Name);
	return S ? UGameplayStatics::SpawnSound2D(this, S, Lin(Db) * UZPartieSubsystem::AmbK(this), 1.f, 0.f, nullptr, false, true) : nullptr;
}

void UZAudioSubsystem::PlayAmbAt(FName Name, const FVector& Where, float Db)
{
	const float K = UZPartieSubsystem::AmbK(this);
	if (K > 0.001f)
	{
		PlayAt(Name, Where, Db + 20.f * FMath::LogX(10.f, K));
	}
}

UAudioComponent* UZAudioSubsystem::LoopAt(FName Name, const FVector& Where, float Db)
{
	USoundBase* S = Pick(Name);
	return S ? UGameplayStatics::SpawnSoundAtLocation(this, S, Where, FRotator::ZeroRotator, Lin(Db), 1.f, 0.f, Attenuation, nullptr, false) : nullptr;
}

void UZAudioSubsystem::PlayAt(FName Name, const FVector& Where, float Db, float Pitch)
{
    if (GetWorld() && GetWorld()->GetNetMode()==NM_ListenServer && Name!="door" && Name!="S_Porte_Coulissante")
    {
        for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
            if (auto* PC=It->Get(); PC && !PC->IsLocalController())
                if (auto* Other=Cast<AZPlayerCharacter>(PC->GetPawn()); Other && FVector::DistSquared(Where,Other->GetActorLocation())<36000000.)
                    Other->ClientSound(Name,Where,Db,Pitch);
    }
	if (USoundBase* S = Pick(Name))
	{
		UGameplayStatics::PlaySoundAtLocation(this, S, Where, Lin(Db), Pitch * FMath::FRandRange(0.95f, 1.05f), 0.f, Attenuation);
	}
}

void UZAudioSubsystem::Shot(FName WeaponId)
{
	++RelToken;
	if (USoundBase* S = Pick(FName(*(TEXT("shot_") + WeaponId.ToString()))))
	{
		UGameplayStatics::PlaySound2D(this, S, Lin(ShotDb(WeaponId) + FMath::FRandRange(-0.8f, 0.4f)), FMath::FRandRange(0.965f, 1.03f));
	}
}

void UZAudioSubsystem::Reload(FName Id, float Dur)
{
	++RelToken;
	TArray<TPair<float, FName>> Ev;
	if (Id == "xd" || Id == "deagle")
	{
		Ev = {{0.12f, "mag_out"}, {0.52f, "mag_in"}, {0.78f, "slide"}};
	}
	else if (Id == "sniper")
	{
		Ev = {{0.1f, "bolt"}, {0.3f, "mag_out"}, {0.6f, "mag_in"}, {0.85f, "bolt"}};
	}
	else if (Id == "spas12")
	{
		Ev = {{0.41f, "shell"}, {0.73f, "shell"}, {0.9f, "charge"}};   // cartouches glissées dans le tube
	}
	else if (Id == "m134")
	{
		Ev = {{0.05f, "belt"}};
	}
	else
	{
		Ev = {{0.12f, "mag_out"}, {0.55f, "mag_in"}, {0.8f, "charge"}};
	}
	for (const TPair<float, FName>& E : Ev)
	{
		Queue.Add({Clock + E.Key * Dur, E.Value, -6.f, RelToken});
	}
}

void UZAudioSubsystem::TickSas(float Dt)
{
	// Une ambiance par auditeur, sans retransmettre les gouttes au second joueur.
	UWorld* World = GetWorld();
	if (!World || !World->IsGameWorld() || World->GetNetMode() == NM_DedicatedServer) return;
	const APawn* Listener = UGameplayStatics::GetPlayerPawn(this, 0);
	const FVector Pos = Listener ? Listener->GetActorLocation() : FVector::ZeroVector;
	const bool Inside = Listener && Pos.X >= 0. && Pos.X <= 1800. && Pos.Y >= -120.
		&& Pos.Y <= 1400. && Pos.Z > -30. && Pos.Z < 425.;
	if (!Inside && !Ventilation) return;
	const float Ambient = UZPartieSubsystem::AmbK(this);
	const auto* Story = UZProgressionSubsystem::Get(this);
	const bool Talking = Story && Story->Speaking();
	const float Gain = Inside ? Ambient * (Talking ? .5f : 1.f) : 0.f;
	SasVolume = FMath::FInterpTo(SasVolume, Gain, Dt, Talking ? 6.f : 3.f);
	if (!IsValid(Ventilation) && Inside && Clock >= NextVentAttempt && Gain > 0.f)
	{
		NextVentAttempt = Clock + 5.f;
		Ventilation = LoopAt(TEXT("S_Ventilation"), FVector(620., 185., 368.), -36.f);
	}
	if (IsValid(Ventilation))
	{
		Ventilation->SetVolumeMultiplier(FMath::Max(.0001f, SasVolume * Lin(-10.f)));
		if (SasVolume < .001f && Gain <= 0.f)
		{
			Ventilation->Stop();
			Ventilation->DestroyComponent();
			Ventilation = nullptr;
		}
	}
	if (!Inside || Gain <= 0.f) return;
	NextDrip -= Dt;
	if (NextDrip <= 0.f && !Talking)
	{
		NextDrip = FMath::FRandRange(6.f, 17.f);
		if (USoundBase* S = Pick(TEXT("S_Goutte")))
			UGameplayStatics::PlaySoundAtLocation(this, S, FVector(1450., 52., 30.),
				Gain * Lin(-9.f), 1.f, 0.f, Attenuation);
	}
}

void UZAudioSubsystem::Tick(float Dt)
{
	Super::Tick(Dt);
	Clock += Dt;
	TickSas(Dt);
	for (int32 i = Queue.Num() - 1; i >= 0; --i)
	{
		const FQueued Q = Queue[i];
		if (Q.Token != RelToken)
		{
			Queue.RemoveAt(i);
		}
		else if (Clock >= Q.At)
		{
			Queue.RemoveAt(i);
			if (USoundBase* S = Pick(Q.Name))
			{
				UGameplayStatics::PlaySound2D(this, S, Lin(Q.Db), FMath::FRandRange(0.97f, 1.03f));
			}
		}
	}
}
