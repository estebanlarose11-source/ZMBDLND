#include "Progression/ZSaveSubsystem.h"
#include "Progression/ZSaveGame.h"
#include "Core/ZPartieSubsystem.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Monde/ZMondeSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Sac/ZInventoryComponent.h"
#include "Blessures/ZWoundsComponent.h"
#include "ZMBLAND.h"
#include "Kismet/GameplayStatics.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "TimerManager.h"
#include "GameFramework/PlayerController.h"
#include "Serialization/MemoryWriter.h"
#include "Serialization/MemoryReader.h"
#include "Serialization/ObjectAndNameAsStringProxyArchive.h"
#include "HAL/IConsoleManager.h"

const TCHAR* UZSaveSubsystem::Slot = TEXT("ZMBLAND_partie");

namespace
{
	AZPlayerCharacter* FirstPlayer(UWorld* W)
	{
		APlayerController* PC = W ? W->GetFirstPlayerController() : nullptr;
		return PC ? Cast<AZPlayerCharacter>(PC->GetPawn()) : nullptr;
	}

	FAutoConsoleCommandWithWorld CmdCharger(
		TEXT("zmb.charger"),
		TEXT("Reprendre la partie sauvegardée au dernier refuge."),
		FConsoleCommandWithWorldDelegate::CreateLambda([](UWorld* W)
		{
			if (UZSaveSubsystem* S = UZSaveSubsystem::Get(W))
			{
				if (!S->LoadAndRestart(W))
				{
					UE_LOG(LogZMB, Warning, TEXT("Sauvegarde : rien à reprendre"));
				}
			}
		}));

	FAutoConsoleCommandWithWorld CmdSauver(
		TEXT("zmb.sauver"),
		TEXT("Écrire la partie ici (essais ; en jeu, on ne sauvegarde qu'aux refuges)."),
		FConsoleCommandWithWorldDelegate::CreateLambda([](UWorld* W)
		{
			UZSaveSubsystem* S = UZSaveSubsystem::Get(W);
			AZPlayerCharacter* P = FirstPlayer(W);
			if (S && P)
			{
				const bool bOk = S->Write(P, S->LastRefuge(), TEXT("console"));
				P->Say(bOk ? TEXT("PARTIE SAUVEGARDÉE · CONSOLE") : TEXT("SAUVEGARDE IMPOSSIBLE"),
					bOk ? FLinearColor(FColor(184, 216, 168)) : FLinearColor(FColor(255, 112, 96)));
			}
		}));
}

UZSaveSubsystem* UZSaveSubsystem::Get(const UObject* WorldContext)
{
	const UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	UGameInstance* GI = W ? W->GetGameInstance() : nullptr;
	return GI ? GI->GetSubsystem<UZSaveSubsystem>() : nullptr;
}

bool UZSaveSubsystem::Exists() const
{
	return UGameplayStatics::DoesSaveGameExist(ActiveSlot(), 0);
}

void UZSaveSubsystem::Erase()
{
    if (GetWorld() && GetWorld()->GetNetMode()==NM_Client) return;
	if (Exists())
	{
		UGameplayStatics::DeleteGameInSlot(ActiveSlot(), 0);
		UE_LOG(LogZMB, Log, TEXT("Sauvegarde : effacée"));
	}
}

UZSaveGame* UZSaveSubsystem::Read() const
{
	if (!Exists())
	{
		return nullptr;
	}
	UZSaveGame* S = Cast<UZSaveGame>(UGameplayStatics::LoadGameFromSlot(ActiveSlot(), 0));
	if (!S || S->Version != UZSaveGame::CurrentVersion)
	{
		UE_LOG(LogZMB, Warning, TEXT("Sauvegarde : illisible ou d'une autre version, ignorée"));
		return nullptr;
	}
	return S;
}

FString UZSaveSubsystem::Summary() const
{
	const UZSaveGame* S = Read();
	if (!S)
	{
		return FString();
	}
	return FString::Printf(TEXT("%s · %d min de jeu · %s"), *S->Quest, FMath::FloorToInt(S->PlayTime / 60.f), S->Diff == "hard" ? TEXT("Compliqué") : TEXT("Normal"));
}

float UZSaveSubsystem::PlayTime(const UWorld* World) const
{
	return PlayBase + (World ? World->GetTimeSeconds() : 0.f);
}

// ------------------------------------------------------------------------------------------------ écrire

void UZSaveSubsystem::Store(UObject* Obj, TArray<uint8>& Out)
{
	// seulement les propriétés marquées SaveGame (les noms et les objets passent en texte)
	FMemoryWriter Mw(Out, true);
	FObjectAndNameAsStringProxyArchive Ar(Mw, false);
	Ar.ArIsSaveGame = true;
	Obj->Serialize(Ar);
}

void UZSaveSubsystem::Load(UObject* Obj, const TArray<uint8>& In)
{
	FMemoryReader Mr(In, true);
	FObjectAndNameAsStringProxyArchive Ar(Mr, true);
	Ar.ArIsSaveGame = true;
	Obj->Serialize(Ar);
}

bool UZSaveSubsystem::Write(AZPlayerCharacter* P, FName InRefuge, const FString& Why)
{
	UWorld* W = P ? P->GetWorld() : nullptr;
    if (!W || W->GetNetMode()==NM_Client) return false;
    if (W->GetNetMode()==NM_ListenServer)
    {
        P=FirstPlayer(W);
        if (!P) return false;
        for (auto It=W->GetPlayerControllerIterator(); It; ++It)
            if (auto* PC=It->Get(); PC && !PC->IsLocalController())
                RememberGuest(Cast<AZPlayerCharacter>(PC->GetPawn()));
    }
	if (const auto* Pr = UZProgressionSubsystem::Get(P); Pr && (Pr->Final == 1 || Pr->Extraction == 4))
 {
  // Le boss et la file de dialogues ne sont pas sérialisés. Garder la sauvegarde du refuge.
  return false;
 }
 if (!W || !P->IsAlive())
	{
		return false;
	}
	UZSaveGame* S = Cast<UZSaveGame>(UGameplayStatics::CreateSaveGameObject(UZSaveGame::StaticClass()));
	if (!S)
	{
		return false;
	}
	S->Why = Why;
	S->Date = FDateTime::Now();
	S->PlayTime = PlayTime(W);
	S->Refuge = InRefuge;
	S->Where = P->GetActorLocation();
	S->Yaw = P->GetControlRotation().Yaw;
	S->Health = P->Health;
	if (const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(P))
	{
		S->Diff = Pa->Diff;
	}
	S->Battery = P->Battery;
	UZProgressionSubsystem* Pr = UZProgressionSubsystem::Get(P);
	if (Pr)
	{
		S->Quest = Pr->QuestTitle();
	}
	auto Put = [S](FName Key, UObject* Obj)
	{
		if (Obj)
		{
			Store(Obj, S->Blobs.Add(Key).Bytes);
		}
	};
	Put(TEXT("monde"), UZMondeSubsystem::Get(P));
	Put(TEXT("progression"), Pr);
	Put(TEXT("population"), UZPopulationSubsystem::Get(P));
	Put(TEXT("armes"), P->Weapons);
	Put(TEXT("sac"), P->Sac);
	Put(TEXT("blessures"), P->Wounds);
    if (W->GetNetMode()==NM_ListenServer && GuestSave)
    {
        S->GuestHealth=GuestSave->GuestHealth;
        S->GuestBattery=GuestSave->GuestBattery;
        for (const auto& Entry : GuestSave->Blobs)
            if (Entry.Key.ToString().StartsWith(TEXT("duo_"))) S->Blobs.Add(Entry.Key,Entry.Value);
    }
	const bool bOk = UGameplayStatics::SaveGameToSlot(S, ActiveSlot(), 0);
	if (bOk && !InRefuge.IsNone())
	{
		Refuge = InRefuge;
	}
	UE_LOG(LogZMB, Log, TEXT("Sauvegarde : %s (%s, %.0f s de jeu)"), bOk ? TEXT("écrite") : TEXT("ÉCHEC"), *Why, S->PlayTime);
	return bOk;
}

// ------------------------------------------------------------------------------------------------ reprendre

void UZSaveSubsystem::Reopen(const UObject* WorldContext)
{
    if (WorldContext && WorldContext->GetWorld() && WorldContext->GetWorld()->GetNetMode()!=NM_Standalone) return;
	UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	if (!W)
	{
		return;
	}
	const FString Map = UGameplayStatics::GetCurrentLevelName(W, true);
	UGameplayStatics::OpenLevel(W, FName(*Map));
}

bool UZSaveSubsystem::LoadAndRestart(const UObject* WorldContext)
{
    if (WorldContext && WorldContext->GetWorld() && WorldContext->GetWorld()->GetNetMode()!=NM_Standalone) return false;
	UZSaveGame* S = Read();
	if (!S)
	{
		return false;
	}
	Pending = S;
	if (UZPartieSubsystem* Pa = UZPartieSubsystem::Get(WorldContext))
	{
		Pa->Diff = S->Diff;
		Pa->bTitle = false;
	}
	bWorldPending = true;
	bPlayerPending = true;
	UE_LOG(LogZMB, Log, TEXT("Sauvegarde : reprise (%s, %s)"), *S->Why, *S->Date.ToString());
	Reopen(WorldContext);
	return true;
}

void UZSaveSubsystem::NewGame(const UObject* WorldContext)
{
    if (WorldContext && WorldContext->GetWorld() && WorldContext->GetWorld()->GetNetMode()!=NM_Standalone) return;
	Pending = nullptr;
	bWorldPending = false;
	bPlayerPending = false;
	Reopen(WorldContext);
}

void UZSaveSubsystem::AfterDeath(AZPlayerCharacter* P)
{
	if (!P)
	{
		return;
	}
	// sans écran (essais) : on reprend tout de suite ; en jeu, l'écran de fin propose le choix (UZMenuWidget)
	if (!LoadAndRestart(P))
	{
		UE_LOG(LogZMB, Log, TEXT("Sauvegarde : aucune, la partie recommence"));
		NewGame(P);
	}
}

void UZSaveSubsystem::LoadBlob(UObject* Obj, FName Key) const
{
	const FZSaveBlob* B = Pending ? Pending->Blobs.Find(Key) : nullptr;
	if (Obj && B && B->Bytes.Num() > 0)
	{
		Load(Obj, B->Bytes);
	}
}

void UZSaveSubsystem::RestoreWorld(UWorld* World)
{
	if (!World || RestoredWorld.Get() == World)
	{
		return;
	}
	RestoredWorld = World;
	if (!Pending || !bWorldPending)
	{
		// partie neuve
		PlayBase = 0.f;
		Refuge = NAME_None;
		return;
	}
	bWorldPending = false;
	PlayBase = Pending->PlayTime;
	Refuge = Pending->Refuge;
	LoadBlob(World->GetSubsystem<UZMondeSubsystem>(), TEXT("monde"));
	LoadBlob(World->GetSubsystem<UZProgressionSubsystem>(), TEXT("progression"));
	LoadBlob(World->GetSubsystem<UZPopulationSubsystem>(), TEXT("population"));
	if (UZProgressionSubsystem* Pr = World->GetSubsystem<UZProgressionSubsystem>())
	{
		Pr->Resumed();
	}
	UE_LOG(LogZMB, Log, TEXT("Sauvegarde : monde, progression et population remis en place"));
}

bool UZSaveSubsystem::PendingPlayer(FVector& Where, float& Yaw) const
{
	if (!Pending || !bPlayerPending)
	{
		return false;
	}
	Where = Pending->Where;
	Yaw = Pending->Yaw;
	return true;
}

void UZSaveSubsystem::RestorePlayer(AZPlayerCharacter* P)
{
	if (!P || !Pending || !bPlayerPending)
	{
		return;
	}
	// BeginPlay du personnage peut précéder OnWorldBeginPlay des sous-systèmes.
 RestoreWorld(P->GetWorld());
 bPlayerPending = false;
 P->Health = FMath::Clamp(Pending->Health, 1.f, P->HealthMax);
	P->Battery = FMath::Clamp(Pending->Battery, 0.f, 1.f);
	LoadBlob(P->Weapons, TEXT("armes"));
	LoadBlob(P->Sac, TEXT("sac"));
	LoadBlob(P->Wounds, TEXT("blessures"));
	P->Weapons->Cur = P->Weapons->Guns.Num() > 0 ? FMath::Clamp(P->Weapons->Cur, 0, P->Weapons->Guns.Num() - 1) : 0;
	Pending = nullptr;
	// le HUD n'est relié qu'à la prise de contrôle : le message attend un instant
	FTimerHandle H;
	TWeakObjectPtr<AZPlayerCharacter> Wp(P);
	P->GetWorldTimerManager().SetTimer(H, FTimerDelegate::CreateLambda([Wp]()
	{
		if (AZPlayerCharacter* Pc = Wp.Get())
		{
			Pc->Say(TEXT("PARTIE REPRISE"), FLinearColor(FColor(140, 255, 92)));
		}
	}), 0.6f, false);
	UE_LOG(LogZMB, Log, TEXT("Sauvegarde : joueur remis en place (vie %.0f, %d armes)"), P->Health, P->Weapons->Guns.Num());
}

const TCHAR* UZSaveSubsystem::ActiveSlot() const
{
    return GetWorld() && GetWorld()->GetNetMode()!=NM_Standalone ? TEXT("ZMBLAND_duo_v1") : Slot;
}

void UZSaveSubsystem::BeginDuo(bool bResume)
{
    GuestSave=nullptr;
    Pending=nullptr;
    bWorldPending=bPlayerPending=false;
    if (!bResume) return;
    auto* Data=Cast<UZSaveGame>(UGameplayStatics::LoadGameFromSlot(TEXT("ZMBLAND_duo_v1"),0));
    if (!Data || Data->Version!=UZSaveGame::CurrentVersion)
    {
        UE_LOG(LogZMB, Warning, TEXT("Aucun refuge duo compatible. Nouvelle partie."));
        return;
    }
    Pending=Data;
    GuestSave=Data;
    bWorldPending=bPlayerPending=true;
    if (auto* Pa=UZPartieSubsystem::Get(this)) Pa->Diff=Data->Diff;
}

void UZSaveSubsystem::RememberGuest(AZPlayerCharacter* Guest)
{
    if (!IsValid(Guest) || Guest->IsLocallyControlled() || !Guest->HasActorBegunPlay()) return;
    GuestSave=NewObject<UZSaveGame>(this);
    GuestSave->GuestHealth=FMath::Max(1.f,Guest->Health);
    GuestSave->GuestBattery=Guest->Battery;
    Store(Guest->Sac,GuestSave->Blobs.Add(TEXT("duo_sac")).Bytes);
    Store(Guest->Weapons,GuestSave->Blobs.Add(TEXT("duo_armes")).Bytes);
    Store(Guest->Wounds,GuestSave->Blobs.Add(TEXT("duo_blessures")).Bytes);
}

void UZSaveSubsystem::RestoreGuest(AZPlayerCharacter* Guest)
{
    if (!GuestSave || !Guest || !GuestSave->Blobs.Contains(TEXT("duo_sac"))) return;
    auto Restore=[this](UObject* Obj,FName Key)
    {
        if (const auto* Blob=GuestSave->Blobs.Find(Key); Blob && Blob->Bytes.Num()) Load(Obj,Blob->Bytes);
    };
    Restore(Guest->Sac,TEXT("duo_sac"));
    Restore(Guest->Weapons,TEXT("duo_armes"));
    Restore(Guest->Wounds,TEXT("duo_blessures"));
    Guest->Health=FMath::Clamp(GuestSave->GuestHealth,1.f,Guest->HealthMax);
    Guest->Battery=FMath::Clamp(GuestSave->GuestBattery,0.f,1.f);
    Guest->Weapons->Cur=FMath::Clamp(Guest->Weapons->Cur,0,FMath::Max(0,Guest->Weapons->Guns.Num()-1));
}
