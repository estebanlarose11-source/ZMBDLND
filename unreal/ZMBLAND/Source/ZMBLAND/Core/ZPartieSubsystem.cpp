#include "Core/ZPartieSubsystem.h"
#include "Donnees/ZDataSubsystem.h"
#include "Progression/ZSaveSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Blessures/ZWoundsComponent.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "ZMBLAND.h"
#include "AudioDevice.h"
#include "Camera/CameraComponent.h"
#include "Engine/World.h"
#include "Engine/GameInstance.h"
#include "GameFramework/PlayerController.h"
#include "HAL/IConsoleManager.h"
#include "Kismet/GameplayStatics.h"

const TCHAR* UZPartieSubsystem::Slot = TEXT("ZMBLAND_reglages");

void UZPartieSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	if (UGameplayStatics::DoesSaveGameExist(Slot, 0))
	{
		if (const UZReglagesSave* S = Cast<UZReglagesSave>(UGameplayStatics::LoadGameFromSlot(Slot, 0)))
		{
			R = S->R;
			Records = S->Records;
		}
	}
}

UZPartieSubsystem* UZPartieSubsystem::Get(const UObject* WorldContext)
{
	const UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	UGameInstance* GI = W ? W->GetGameInstance() : nullptr;
	return GI ? GI->GetSubsystem<UZPartieSubsystem>() : nullptr;
}

void UZPartieSubsystem::SaveReglages()
{
	UZReglagesSave* S = Cast<UZReglagesSave>(UGameplayStatics::CreateSaveGameObject(UZReglagesSave::StaticClass()));
	if (S)
	{
		S->R = R;
		S->Records = Records;
		UGameplayStatics::SaveGameToSlot(S, Slot, 0);
	}
}

FZMode UZPartieSubsystem::Mode(const UObject* WorldContext, FName Id)
{
	FZMode M;
	M.Id = Id.IsNone() ? Diff : Id;
	M.Name = M.Id == "hard" ? TEXT("COMPLIQUÉ") : TEXT("NORMAL");
	// les textes de game.json parlent encore d'acheter des armes (avant H2) : réécrits ici
	M.Desc = M.Id == "hard"
		? TEXT("Les zombies sont plus coriaces, plus rapides et frappent plus fort. Chaque balle compte.")
		: TEXT("Le temps d'explorer, de fouiller et de suivre l'histoire jusqu'à l'extraction.");
	UZDataSubsystem* Data = UZDataSubsystem::Get(WorldContext);
	const TSharedPtr<FJsonObject> Ms = Data ? Data->Object(TEXT("game"), TEXT("MODES")) : nullptr;
	const TSharedPtr<FJsonObject>* N = nullptr;
	const TSharedPtr<FJsonObject>* Me = nullptr;
	if (Ms.IsValid() && Ms->TryGetObjectField(TEXT("normal"), N) && Ms->TryGetObjectField(M.Id.ToString(), Me))
	{
		auto First = [](const TSharedPtr<FJsonObject>& O, const TCHAR* K, double Def)
		{
			const TArray<TSharedPtr<FJsonValue>>* A = nullptr;
			return O->TryGetArrayField(K, A) && A->Num() > 0 ? (*A)[0]->AsNumber() : Def;
		};
		auto Num = [](const TSharedPtr<FJsonObject>& O, const TCHAR* K, double Def)
		{
			double V = Def;
			O->TryGetNumberField(K, V);
			return V;
		};
		M.HpK = float(First(*Me, TEXT("hp"), 110.0) / FMath::Max(1.0, First(*N, TEXT("hp"), 110.0)));
		M.DmgK = float(Num(*Me, TEXT("damage"), 28.0) / FMath::Max(1.0, Num(*N, TEXT("damage"), 28.0)));
		M.SpeedK = float(Num(*Me, TEXT("speed"), 1.0) / FMath::Max(0.1, Num(*N, TEXT("speed"), 1.0)));
	}
	return M;
}

void UZPartieSubsystem::Apply(const UObject* WorldContext)
{
	UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	if (!W)
	{
		return;
	}
	FAudioDeviceHandle Dev = W->GetAudioDevice();
	if (Dev.IsValid())
	{
		Dev->SetTransientPrimaryVolume(FMath::Clamp(R.Vol, 0.f, 1.f));
	}
	if (APlayerController* PC = W->GetFirstPlayerController())
	{
		ApplyToPlayer(Cast<AZPlayerCharacter>(PC->GetPawn()));
	}
}

void UZPartieSubsystem::ApplyToPlayer(AZPlayerCharacter* P) const
{
	if (!P)
	{
		return;
	}
	P->HipFov = R.Fov;
	P->Weapons->HipFov = R.Fov;
	if (P->Weapons->AdsK < 0.01f)
	{
		P->Camera->SetFieldOfView(R.Fov);
	}
	P->Camera->PostProcessSettings.bOverride_AutoExposureBias = true;
	P->Camera->PostProcessSettings.AutoExposureBias = FMath::Log2(FMath::Clamp(R.Bright, 0.3f, 3.f));
}

bool UZPartieSubsystem::Cheated() const
{
	const IConsoleVariable* NoZ = IConsoleManager::Get().FindConsoleVariable(TEXT("zmb.sanszombies"));
	return UZWoundsComponent::God() || (NoZ && NoZ->GetInt() != 0);
}

int32 UZPartieSubsystem::Score(const UObject* WorldContext, bool bWin) const
{
	const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(WorldContext);
	int32 S = Pop ? Pop->Kills * 10 + Pop->Heads * 15 : 0;
	if (bWin)
	{
		const UZSaveSubsystem* Save = UZSaveSubsystem::Get(WorldContext);
		const float T = Save ? Save->PlayTime(WorldContext->GetWorld()) : 0.f;
		S += FMath::RoundToInt(5000.f * (Diff == "normal" ? 1.f : 1.6f)) + FMath::Max(0, FMath::RoundToInt((5400.f - T) * 2.f));
	}
	return S;
}

FZFin UZPartieSubsystem::End(const UObject* WorldContext, bool bWin)
{
	FZFin F;
	F.Score = Score(WorldContext, bWin);
	F.bOk = !Cheated();
	if (!F.bOk)
	{
		return F;
	}
	FZRecord& Rc = Records.FindOrAdd(Diff);
	if (F.Score > Rc.Score)
	{
		Rc.Score = F.Score;
		F.bNewScore = true;
	}
	if (bWin)
	{
		const UZSaveSubsystem* Save = UZSaveSubsystem::Get(WorldContext);
		const float T = Save ? Save->PlayTime(WorldContext->GetWorld()) : 0.f;
		if (Rc.Time <= 0.f || T < Rc.Time)
		{
			Rc.Time = T;
			F.bNewTime = true;
		}
	}
	SaveReglages();
	return F;
}

FString UZPartieSubsystem::FmtTime(float Seconds)
{
	const int32 T = FMath::Max(0, FMath::FloorToInt(Seconds));
	return T >= 3600 ? FString::Printf(TEXT("%d h %02d min"), T / 3600, (T / 60) % 60) : FString::Printf(TEXT("%d min %02d s"), T / 60, T % 60);
}

FString UZPartieSubsystem::Thousands(int32 N)
{
	// 18450 -> « 18 450 » (espace insécable)
	FString D = FString::FromInt(FMath::Abs(N));
	FString Out;
	for (int32 i = 0; i < D.Len(); ++i)
	{
		if (i > 0 && (D.Len() - i) % 3 == 0)
		{
			Out += TEXT("\u00A0");
		}
		Out += D[i];
	}
	return N < 0 ? TEXT("-") + Out : Out;
}
