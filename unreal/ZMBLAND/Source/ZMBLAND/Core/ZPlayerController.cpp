#include "Core/ZPlayerController.h"
#include "Core/ZPartieSubsystem.h"
#include "Interface/ZMenuWidget.h"
#include "Core/ZCaptures.h"
#include "TimerManager.h"
#include "Audio/ZAudioSubsystem.h"
#include "Camera/CameraActor.h"
#include "Camera/CameraComponent.h"
#include "Core/ZCoord.h"
#include "Donnees/ZAssetsSubsystem.h"
#include "Engine/SkeletalMesh.h"
#include "Animation/AnimSequence.h"
#include "Animation/SkeletalMeshActor.h"
#include "Components/SkeletalMeshComponent.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Joueur/ZPlayerCharacter.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "ZMBLAND.h"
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
	if (InFilm()) { if (!bEnding) EndFilm(); return; }
	if (UZMenuWidget::IsOpen(this))
	{
		return;              // le widget reçoit lui-même les touches quand il est ouvert
	}
	UZMenuWidget::Show(this, EZEcran::Pause);
}

void AZPlayerController::PlayerTick(float DeltaSeconds)
{
	Super::PlayerTick(DeltaSeconds);
	if (!IsLocalController() || GetNetMode()!=NM_Standalone || !GetPawn() || GetWorld()->IsPaused()) return;
	auto* Pa = UZPartieSubsystem::Get(this);
	auto* Pr = UZProgressionSubsystem::Get(this);
	if (!Pa || !Pr || Pa->bTitle) return;
	if (Pa->bStartChapter)
	{
		Pa->bStartChapter = false;
		StartFilm(false);
	}
	if (Pr->Extraction == 4 && !bPlayedEnding)
	{
		bPlayedEnding = true;
		StartFilm(true);
	}
	if (!ShotCamera) return;
	FilmTime += DeltaSeconds;
	if (!bEnding && (FilmTime >= 16.4f || (FilmTime > .4f && (WasInputKeyJustPressed(EKeys::SpaceBar) ||
		WasInputKeyJustPressed(EKeys::Gamepad_FaceButton_Bottom) || WasInputKeyJustPressed(EKeys::Escape)))))
	{
		EndFilm();
		return;
	}
	FrameFilm();
}

void AZPlayerController::StartFilm(bool bEpilogue)
{
	auto* Hero = Cast<AZPlayerCharacter>(GetPawn());
	if (!Hero || ShotCamera) return;
	ShotCamera = GetWorld()->SpawnActor<ACameraActor>();
	if (!ShotCamera) return;
	FilmTime = 0.f;
	bEnding = bEpilogue;
	Hero->DisableInput(this);
	Hero->GetCharacterMovement()->StopMovementImmediately();
	UCameraComponent* Lens = ShotCamera->GetCameraComponent();
	Lens->bConstrainAspectRatio = false;
	Lens->PostProcessSettings.bOverride_VignetteIntensity = true;
	Lens->PostProcessSettings.VignetteIntensity = .52f;
	Lens->PostProcessSettings.bOverride_ColorSaturation = true;
	Lens->PostProcessSettings.ColorSaturation = FVector4(1., .99, .95, .82);
	if (!bEnding)
	{
		if (auto* A = UZAssetsSubsystem::Get(this))
		{
			if (USkeletalMesh* Sk = A->Skeletal("pnj/roussel"))
			{
				Officer = GetWorld()->SpawnActor<ASkeletalMeshActor>(ZCoord::Ground(29., 99., .03),FRotator(0.,-9.,0.));
				if (Officer)
				{
					auto* Mesh = Officer->GetSkeletalMeshComponent();
					Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
					Mesh->SetSkeletalMesh(Sk);
					if (auto* Talk = A->PersonClip("roussel","parler")) Mesh->PlayAnimation(Talk,true);
				}
			}
		}
		if (auto* Pr = UZProgressionSubsystem::Get(this))
		{
			Pr->Resumed();
			Pr->PlayNow("intro");
		}
	}
	if (auto* Au = UZAudioSubsystem::Get(this)) Au->Play(bEnding ? "helico" : "vent", -13.f);
	FrameFilm();
	SetViewTarget(ShotCamera);
	UE_LOG(LogZMB, Log, TEXT("Cinématique : %s"), bEnding ? TEXT("Extraction") : TEXT("La Brèche"));
}

void AZPlayerController::FrameFilm()
{
	// Déplacements en mètres dans le repère du scénario. Aucun mouvement de la caméra du joueur.
	auto Shot = [this](FVector Start, FVector End, FVector Target, float T0, float Duration, float Fov)
	{
		const float K = FMath::SmoothStep(0.f, 1.f, (FilmTime-T0)/Duration);
		const FVector At = ZCoord::ToUE(FMath::Lerp(Start, End, double(K)));
		ShotCamera->SetActorLocationAndRotation(At, (ZCoord::ToUE(Target) - At).Rotation());
		ShotCamera->GetCameraComponent()->SetFieldOfView(Fov - 3.f*K);
	};
	if (bEnding)
	{
		Shot({70.,3.8,142.},{65.,39.,151.},{29.,1.,95.},0.f,11.f,68.f);
	}
	else if (FilmTime < 4.7f)
	{
		Shot({27.9,1.72,96.3},{29.25,1.62,96.85},{29.,1.56,99.},0.f,4.7f,44.f);
	}
	else if (FilmTime < 9.5f)
	{
		Shot({25.,15.,104.},{31.,12.,94.},{29.,1.,30.},4.7f,4.8f,64.f);
	}
	else if (FilmTime < 12.9f)
	{
		Shot({8.1,1.17,10.7},{9.5,1.41,10.2},{9.5,1.7,1.},9.5f,3.4f,48.f);
	}
	else
	{
		Shot({11.7,2.4,9.75},{12.3,1.99,9.5},{13.55,.18,8.},12.9f,3.5f,67.f);
	}
}

void AZPlayerController::EndFilm()
{
	if (!ShotCamera) return;
	if (APawn* Hero = GetPawn())
	{
		SetViewTarget(Hero);
		Hero->EnableInput(this);
	}
	if (Officer) Officer->Destroy();
	Officer = nullptr;
	ShotCamera->Destroy();
	ShotCamera = nullptr;
	UE_LOG(LogZMB, Log, TEXT("Fin cinématique à %.2f s"), FilmTime);
}
