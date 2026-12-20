#include "Core/ZPlayerController.h"
#include "Core/ZPartieSubsystem.h"
#include "Interface/ZMenuWidget.h"
#include "Core/ZCaptures.h"
#include "TimerManager.h"
#include "Engine/World.h"

void AZPlayerController::BeginPlay()
{
	Super::BeginPlay();
    if (!IsLocalController()) return;
	AZCaptures::CheckCommandLine(GetWorld());     // option -zmbcaptures : le tour de captures part tout seul
	FInputModeGameOnly Mode;
	SetInputMode(Mode);
	bShowMouseCursor = false;
	if (UZPartieSubsystem* Pa = UZPartieSubsystem::Get(this))
	{
		Pa->Apply(this);
        if (GetNetMode() != NM_Standalone) Pa->bTitle = false;
		if (Pa->bTitle)
		{
			// l'écran titre, la carte arrêtée derrière (un instant d'attente : le joueur et le HUD sont posés)
			FTimerHandle H;
			GetWorldTimerManager().SetTimer(H, FTimerDelegate::CreateWeakLambda(this, [this]()
			{
				UZMenuWidget::Show(this, EZEcran::Titre);
			}), 0.1f, false);
		}
	}
}

void AZPlayerController::TogglePause()
{
    if (GetNetMode() != NM_Standalone) { ClientMessage(TEXT("LAN en direct - Alt+F4 pour quitter")); return; }
	if (UZMenuWidget::IsOpen(this))
	{
		return;              // le widget reçoit lui-même les touches quand il est ouvert
	}
	UZMenuWidget::Show(this, EZEcran::Pause);
}
