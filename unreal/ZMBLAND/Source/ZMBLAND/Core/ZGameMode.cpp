#include "Core/ZGameMode.h"
#include "Engine/World.h"
#include "Core/ZCoord.h"
#include "Core/ZPlayerController.h"
#include "Progression/ZSaveSubsystem.h"
#include "Donnees/ZDataSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Interface/ZHUD.h"
#include "ZMBLAND.h"
#include "GameFramework/PlayerStart.h"
#include "EngineUtils.h"
#include "GameFramework/GameSession.h"
#include "Kismet/GameplayStatics.h"

void AZGameMode::InitGame(const FString& MapName, const FString& Options, FString& ErrorMessage)
{
    Super::InitGame(MapName,Options,ErrorMessage);
    if (UGameplayStatics::HasOption(Options,TEXT("listen")) || GetNetMode()==NM_ListenServer)
        if (auto* Save=UZSaveSubsystem::Get(this))
            Save->BeginDuo(UGameplayStatics::HasOption(Options,TEXT("DuoResume")));
}

void AZGameMode::Logout(AController* Exiting)
{
    if (Exiting && !Exiting->IsLocalController())
        if (auto* Save=UZSaveSubsystem::Get(this))
            Save->RememberGuest(Cast<AZPlayerCharacter>(Exiting->GetPawn()));
    Super::Logout(Exiting);
}

void AZGameMode::PreLogin(const FString& Options, const FString& Address, const FUniqueNetIdRepl& UniqueId, FString& ErrorMessage)
{
    Super::PreLogin(Options, Address, UniqueId, ErrorMessage);
    if (GetWorld()->GetNumPlayerControllers() >= 2) ErrorMessage = TEXT("Duo complet");
}

void AZGameMode::PostLogin(APlayerController* NewPlayer)
{
    Super::PostLogin(NewPlayer);
    if (GetWorld()->GetNumPlayerControllers() > 2 && GameSession && !NewPlayer->IsLocalController())
        GameSession->KickPlayer(NewPlayer, FText::FromString(TEXT("Duo complet")));
}

AZGameMode::AZGameMode()
{
	DefaultPawnClass = AZPlayerCharacter::StaticClass();
	PlayerControllerClass = AZPlayerController::StaticClass();
	HUDClass = AZHUD::StaticClass();
}

bool AZGameMode::StartPoint(double& X, double& Z, double& Yaw) const
{
	UZDataSubsystem* Data = UZDataSubsystem::Get(this);
	const TSharedPtr<FJsonObject> S = Data ? Data->Object(TEXT("game"), TEXT("START")) : nullptr;
	if (!S.IsValid())
	{
		return false;
	}
	X = S->GetNumberField(TEXT("x"));
	Z = S->GetNumberField(TEXT("z"));
	Yaw = S->GetNumberField(TEXT("yaw"));
	return true;
}

void AZGameMode::RestartPlayer(AController* NewPlayer)
{
    if (NewPlayer && !NewPlayer->IsLocalController() && GetNetMode() == NM_ListenServer)
    {
        APlayerController* Lead = GetWorld()->GetFirstPlayerController();
        if (APawn* Anchor = Lead ? Lead->GetPawn() : nullptr)
        {
            FVector Loc = Anchor->GetActorLocation() + Anchor->GetActorRightVector() * 95.;
            FRotator Rot = Anchor->GetActorRotation();
            if (GetWorld()->FindTeleportSpot(Anchor, Loc, Rot))
            {
                RestartPlayerAtTransform(NewPlayer, FTransform(Rot, Loc));
                if (NewPlayer->GetPawn()) return;
            }
        }
    }
	// Partie reprise (lot U9) : à l'endroit de la sauvegarde, au refuge
	if (UZSaveSubsystem* Save = UZSaveSubsystem::Get(this))
	{
		FVector Where;
		float Yaw = 0.f;
		if (Save->PendingPlayer(Where, Yaw))
		{
			RestartPlayerAtTransform(NewPlayer, FTransform(FRotator(0.0, Yaw, 0.0), Where + FVector(0.0, 0.0, 5.0)));
			UE_LOG(LogZMB, Log, TEXT("Départ : partie reprise -> %s Unreal"), *Where.ToString());
			return;
		}
	}
	// Un PlayerStart posé à la main dans la carte garde la priorité (essais dans l'éditeur).
	if (TActorIterator<APlayerStart>(GetWorld()))
	{
		Super::RestartPlayer(NewPlayer);
		return;
	}
	double X = 0.0, Z = 0.0, Yaw = 0.0;
	if (!StartPoint(X, Z, Yaw))
	{
		UE_LOG(LogZMB, Warning, TEXT("Départ : START absent de game.json, joueur à l'origine"));
	}
	const FRotator R(0.0, ZCoord::FacingYaw(Yaw), 0.0);
	const FVector At = ZCoord::Ground(X, Z) + FVector(0.0, 0.0, 100.0);
	RestartPlayerAtTransform(NewPlayer, FTransform(R, At));
	UE_LOG(LogZMB, Log, TEXT("Départ : sas d'entrée (%.1f, %.1f) carte -> %s Unreal"), X, Z, *At.ToString());
}
