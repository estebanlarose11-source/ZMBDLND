#include "Zombies/ZPopulationSubsystem.h"
#include "Zombies/ZZombie.h"
#include "Donnees/ZDataSubsystem.h"
#include "Monde/ZMondeSubsystem.h"
#include "Core/ZCoord.h"
#include "ZMBLAND.h"
#include "Engine/World.h"
#include "HAL/IConsoleManager.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"

namespace
{
	TAutoConsoleVariable<int32> CVarSansZombies(TEXT("zmb.sanszombies"), 0,
		TEXT("1 : la partie démarre sans zombies (pour visiter la carte)."));
}

bool UZPopulationSubsystem::ShouldCreateSubsystem(UObject* Outer) const
{
	const UWorld* W = Cast<UWorld>(Outer);
	return W && (W->WorldType == EWorldType::Game || W->WorldType == EWorldType::PIE);
}

UZPopulationSubsystem* UZPopulationSubsystem::Get(const UObject* WorldContext)
{
	const UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	return W ? W->GetSubsystem<UZPopulationSubsystem>() : nullptr;
}

void UZPopulationSubsystem::OnWorldBeginPlay(UWorld& World)
{
	Super::OnWorldBeginPlay(World);
	if (CVarSansZombies.GetValueOnGameThread() != 0)
	{
		UE_LOG(LogZMB, Log, TEXT("Population : zmb.sanszombies = 1, pas de zombies"));
		return;
	}
	SpawnAll();
}

void UZPopulationSubsystem::SpawnAll()
{
	UZDataSubsystem* Data = UZDataSubsystem::Get(GetWorld());
	const TSharedPtr<FJsonObject> F = Data ? Data->File(TEXT("population")) : nullptr;
	const TSharedPtr<FJsonObject> Game = Data ? Data->File(TEXT("game")) : nullptr;
	if (!F.IsValid())
	{
		UE_LOG(LogZMB, Warning, TEXT("Population : population.json illisible, pas de zombies"));
		return;
	}
	const TSharedPtr<FJsonObject>* ZTypes = nullptr;
	if (Game.IsValid())
	{
		Game->TryGetObjectField(TEXT("ZTYPES"), ZTypes);
	}
	double BaseDamage = 28.0;
	F->TryGetNumberField(TEXT("degats"), BaseDamage);
	const TArray<TSharedPtr<FJsonValue>>* Arr = nullptr;
	if (!F->TryGetArrayField(TEXT("zombies"), Arr))
	{
		return;
	}
	int32 N = 0;
	for (int32 i = 0; i < Arr->Num(); ++i)
	{
		const TSharedPtr<FJsonObject> E = (*Arr)[i]->AsObject();
		if (!E.IsValid())
		{
			continue;
		}
		FZZombieSpawn S;
		S.X = E->GetNumberField(TEXT("x"));
		S.Z = E->GetNumberField(TEXT("z"));
		E->TryGetNumberField(TEXT("y"), S.Y);
		E->TryGetNumberField(TEXT("yaw"), S.Yaw);
		S.Type = FName(*E->GetStringField(TEXT("type")));
		S.Kind = FName(*E->GetStringField(TEXT("kind")));
		S.Speed = E->GetNumberField(TEXT("speed"));
		S.Hp = E->GetNumberField(TEXT("hp"));
		S.DmgK = E->GetNumberField(TEXT("dmg"));
		FString Pose, Q;
		E->TryGetStringField(TEXT("pose"), Pose);
		E->TryGetStringField(TEXT("quartier"), Q);
		S.Pose = Pose.IsEmpty() ? FName() : FName(*Pose);
		S.Quartier = Q;
		if (ZTypes && ZTypes->IsValid())
		{
			const TSharedPtr<FJsonObject>* T = nullptr;
			if ((*ZTypes)->TryGetObjectField(S.Type.ToString(), T))
			{
				double H = 1.8;
				(*T)->TryGetNumberField(TEXT("h"), H);
				S.Height = H;
				bool b = false;
				S.bBrute = (*T)->TryGetBoolField(TEXT("brute"), b) && b;
				b = false;
				S.bSlow = (*T)->TryGetBoolField(TEXT("slow"), b) && b;
			}
		}
		// rayon du corps (MODELS « r »)
		static const TMap<FName, float> Radius = {{"femme", 0.23f}, {"employee", 0.23f}, {"blouse", 0.26f}, {"policier", 0.26f},
			{"soldat", 0.26f}, {"ouvrier", 0.27f}, {"hazmat", 0.3f}, {"brute", 0.34f}};
		const float* R = Radius.Find(S.Type);
		S.Radius = R ? *R : 0.25f;

		const float Half = S.Height * 50.f;
		const FVector At = ZCoord::ToUE(S.X, S.Y, S.Z) + FVector(0.f, 0.f, Half + 5.f);
		const FTransform Tr(FRotator::ZeroRotator, At);
		AZZombie* Z = GetWorld()->SpawnActorDeferred<AZZombie>(AZZombie::StaticClass(), Tr, nullptr, nullptr,
			ESpawnActorCollisionHandlingMethod::AdjustIfPossibleButAlwaysSpawn);
		if (!Z)
		{
			continue;
		}
		Z->Setup(S, BaseDamage);
		Z->FinishSpawning(Tr);
		List.Add(Z);
		Index.Add(Z, i);
		++N;
	}
	UE_LOG(LogZMB, Log, TEXT("Population : %d zombies posés (population.json)"), N);
}

void UZPopulationSubsystem::Noise(FVector Where, float Range, FName Kind)
{
	UWorld* W = GetWorld();
	if (!W || Range <= 0.f)
	{
		return;
	}
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZMBBruit), false);
	for (const TWeakObjectPtr<AZZombie>& Wz : List)
	{
		AZZombie* Z = Wz.Get();
		if (!Z || Z->IsDead())
		{
			continue;
		}
		const FVector Zp = Z->GetActorLocation();
		float Wd = FVector::Dist(Zp, Where) / 100.f;
		if (Wd > Range)
		{
			continue;
		}
		// derrière un mur, le son fait le tour : il porte moins loin
		FHitResult H;
		if (W->LineTraceSingleByObjectType(H, Where + FVector(0.f, 0.f, 50.f), Zp + FVector(0.f, 0.f, 50.f), FCollisionObjectQueryParams(ECC_WorldStatic), Q))
		{
			Wd *= 1.6f;
			if (Wd > Range)
			{
				continue;
			}
		}
		Z->Hear(Where, Wd, Range, Kind);
	}
}

void UZPopulationSubsystem::WakeNear(const FVector& Where, float R)
{
	for (const TWeakObjectPtr<AZZombie>& Wz : List)
	{
		if (AZZombie* Z = Wz.Get())
		{
			const float D = FVector::Dist2D(Z->GetActorLocation(), Where) / 100.f;
			if (D < R && Z->State == EZZombieState::Endormi)
			{
				Z->Wake(0.3f + D * 0.12f + FMath::FRandRange(0.f, 0.4f));
			}
		}
	}
}

void UZPopulationSubsystem::OnDeath(AZZombie* Z, bool bHead)
{
	++Kills;
	if (bHead)
	{
		++Heads;
	}
	if (const int32* I = Index.Find(Z))
	{
		Dead.AddUnique(*I);
	}
	if (UZMondeSubsystem* M = Z ? UZMondeSubsystem::Get(Z) : nullptr)
	{
		M->ZombieKilled(Z->GetActorLocation());        // parfois, il lâche quelque chose
	}
}
