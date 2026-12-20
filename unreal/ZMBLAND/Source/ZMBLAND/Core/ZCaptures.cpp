#include "Core/ZCaptures.h"
#include "Core/ZCoord.h"
#include "Core/ZPartieSubsystem.h"
#include "Core/ZPlayerController.h"
#include "Interface/ZMenuWidget.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Sac/ZSacWidget.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Zombies/ZZombie.h"
#include "ZMBLAND.h"
#include "Components/CapsuleComponent.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/HUD.h"
#include "HAL/FileManager.h"
#include "HAL/IConsoleManager.h"
#include "HAL/PlatformTime.h"
#include "Kismet/GameplayStatics.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Misc/Paths.h"
#include "TimerManager.h"
#include "UnrealClient.h"

namespace
{
	constexpr double Sous = -40.0;       // AZSouterrain::SousY : les égouts et le métro, 40 m sous la ville

	using FShot = AZCaptures::FShot;
	using EKind = AZCaptures::EKind;

	FShot World(const TCHAR* Name, double X, double Y, double Z, double Lx, double Lz, float Pitch = -4.f)
	{
		FShot S;
		S.Name = Name;
		S.From = FVector(X, Y, Z);
		S.Look = FVector2D(Lx, Lz);
		S.Pitch = Pitch;
		return S;
	}

	FShot Screen(const TCHAR* Name, EKind K, FName Tab = NAME_None)
	{
		FShot S;
		S.Name = Name;
		S.Kind = K;
		S.Tab = Tab;
		return S;
	}

	AZPlayerCharacter* Player(UWorld* W)
	{
		APlayerController* PC = W ? W->GetFirstPlayerController() : nullptr;
		return PC ? Cast<AZPlayerCharacter>(PC->GetPawn()) : nullptr;
	}

	FAutoConsoleCommandWithWorld CmdCaptures(
		TEXT("zmb.captures"),
		TEXT("Tour de captures : le joueur est posé aux endroits clés, une image par endroit, puis les écrans (Saved/Screenshots/ZMB_Captures)."),
		FConsoleCommandWithWorldDelegate::CreateLambda([](UWorld* W) { AZCaptures::Start(W, false); }));
}

AZCaptures::AZCaptures()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bTickEvenWhenPaused = true;      // les écrans (pause, options, sac) arrêtent le jeu
	SetActorTickEnabled(true);

	// la ville : les rues et les lieux de quête, vus depuis la chaussée (repère carte : x, hauteur, z ; puis le point regardé)
	Shots.Add(World(TEXT("01_rue_nord"), 29, 0, 88, 29, 40));
	Shots.Add(World(TEXT("02_carrefour_est"), 89, 0, 28, 40, 28));
	Shots.Add(World(TEXT("03_maison_valcourt"), 86, 0, 74, 70, 70, -2.f));
	Shots.Add(World(TEXT("04_ecole"), 52, 0, 30, 58, 45, -2.f));
	Shots.Add(World(TEXT("05_pharmacie"), 20, 0, 86, 10, 76, -2.f));
	Shots.Add(World(TEXT("06_commissariat"), -28, 0, 62, -12, 58, -2.f));
	Shots.Add(World(TEXT("07_supermarche"), 8, 0, 88, -1, 101, -2.f));
	Shots.Add(World(TEXT("08_hopital"), 60, 0, 90, 59, 105, -2.f));
	Shots.Add(World(TEXT("09_station_service"), -31, 0, 100, -33, 113));
	Shots.Add(World(TEXT("10_barrage_armee"), 29, 0, 100, 29, 125));
	Shots.Add(World(TEXT("11_camp_medical"), 29, 0, 138, 24, 150));
	Shots.Add(World(TEXT("12_rue_sud"), -31, 0, 145, 40, 145));
	// le complexe (game.json ROOMS)
	Shots.Add(World(TEXT("13_sas"), 9.5, 0, 11.5, 9.5, 0));
	Shots.Add(World(TEXT("14_galeries"), 9, 0, -2, 9, -24));
	Shots.Add(World(TEXT("15_labo"), 37, 0, -14, 50, -30));
	Shots.Add(World(TEXT("16_salle_plan"), 47, 0, -57, 60, -66));
	Shots.Add(World(TEXT("17_salle_forte"), 35, 0, -59, 44, -67));
	// sous la ville (AZSouterrain : points d'arrivée des passages, chambre des vannes, quai)
	Shots.Add(World(TEXT("18_egouts"), -17, Sous, 5.0, -45, 3));
	Shots.Add(World(TEXT("19_chambre_vannes"), -42, Sous, -30.5, -42, -37, -10.f));
	Shots.Add(World(TEXT("20_metro_quai"), -46.5, Sous, -58.6, -40, -52));
	Shots.Add(World(TEXT("21_metro_rame"), -30, Sous, -56, -55, -55));
	// un zombie, de face, à 4,5 m
	Shots.Add(Screen(TEXT("22_zombie"), EKind::Zombie));
	// les écrans
	Shots.Add(Screen(TEXT("23_ecran_titre"), EKind::Titre));
	Shots.Add(Screen(TEXT("24_pause"), EKind::Pause));
	Shots.Add(Screen(TEXT("25_options"), EKind::Options));
	Shots.Add(Screen(TEXT("26_touches"), EKind::Touches));
	Shots.Add(Screen(TEXT("27_sac_inventaire"), EKind::Sac, TEXT("inv")));
	Shots.Add(Screen(TEXT("28_sac_carte"), EKind::Sac, TEXT("carte")));
	Shots.Add(Screen(TEXT("29_sac_quetes"), EKind::Sac, TEXT("quetes")));
}

void AZCaptures::Start(UWorld* W, bool bQuitAtEnd)
{
	if (!W || !Player(W))
	{
		UE_LOG(LogZMB, Warning, TEXT("Captures : pas de joueur (lancer d'abord la partie)"));
		return;
	}
	for (TActorIterator<AZCaptures> It(W); It; ++It)
	{
		UE_LOG(LogZMB, Warning, TEXT("Captures : un tour est déjà en cours"));
		return;
	}
	AZCaptures* C = W->SpawnActor<AZCaptures>();
	if (!C)
	{
		return;
	}
	C->bQuit = bQuitAtEnd;
	// rien ne blesse pendant le tour (zmb.dieu 1), remis comme avant à la fin
	if (IConsoleVariable* God = IConsoleManager::Get().FindConsoleVariable(TEXT("zmb.dieu")))
	{
		C->OldGod = God->GetInt();
		God->Set(1, ECVF_SetByConsole);
	}
	IFileManager::Get().MakeDirectory(*C->Dir(), true);
	UE_LOG(LogZMB, Log, TEXT("Captures : %d images vers %s"), C->Shots.Num(), *C->Dir());
	C->Begin(0);
}

void AZCaptures::CheckCommandLine(UWorld* W)
{
	static bool bDone = false;
	if (bDone || !W || !W->IsGameWorld() || !FParse::Param(FCommandLine::Get(), TEXT("zmbcaptures")))
	{
		return;
	}
	bDone = true;
	if (UZPartieSubsystem* Pa = UZPartieSubsystem::Get(W))
	{
		Pa->bTitle = false;         // l'écran titre est pris pendant le tour
	}
	// quelques secondes : la carte, les zombies et la lumière se posent
	FTimerHandle H;
	W->GetTimerManager().SetTimer(H, FTimerDelegate::CreateWeakLambda(W, [W]() { AZCaptures::Start(W, true); }), 8.f, false);
}

FString AZCaptures::Dir() const
{
	return FPaths::ConvertRelativePathToFull(FPaths::ScreenShotDir() / TEXT("ZMB_Captures"));
}

void AZCaptures::CloseScreens()
{
	APlayerController* PC = GetWorld()->GetFirstPlayerController();
	if (AZPlayerController* Zp = Cast<AZPlayerController>(PC))
	{
		if (Zp->Menu && Zp->Menu->IsInViewport())
		{
			Zp->Menu->Close();
		}
	}
	if (AZPlayerCharacter* P = Player(GetWorld()))
	{
		if (UZSacWidget* Sw = P->GetSacWidget(); Sw && Sw->IsInViewport())
		{
			Sw->Close();
		}
	}
	if (PC && PC->GetHUD())
	{
		PC->GetHUD()->bShowHUD = true;
	}
	UGameplayStatics::SetGamePaused(this, false);
}

void AZCaptures::Begin(int32 I)
{
	Cur = I;
	bShot = false;
	T0 = FPlatformTime::Seconds();
	if (!Shots.IsValidIndex(I))
	{
		Finish();
		return;
	}
	const FShot& S = Shots[I];
	UWorld* W = GetWorld();
	APlayerController* PC = W->GetFirstPlayerController();
	AZPlayerCharacter* P = Player(W);
	if (!PC || !P)
	{
		Finish();
		return;
	}
	auto Place = [&](const FVector& At, const FVector& LookAt, float Pitch)
	{
		P->SetActorLocation(At, false, nullptr, ETeleportType::TeleportPhysics);
		P->GetCharacterMovement()->StopMovementImmediately();
		const FRotator R(Pitch, (LookAt - At).Rotation().Yaw, 0.f);
		P->SetActorRotation(FRotator(0.f, R.Yaw, 0.f));
		PC->SetControlRotation(R);
	};
	switch (S.Kind)
	{
	case EKind::Monde:
	{
		CloseScreens();
		// un demi-mètre au-dessus du sol prévu : le joueur se pose tout seul pendant l'attente
		const double Half = P->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
		const FVector At = ZCoord::ToUE(S.From.X, S.From.Y + 0.5, S.From.Z) + FVector(0, 0, Half);
		const FVector Look = ZCoord::ToUE(S.Look.X, S.From.Y + 1.6, S.Look.Y);
		Place(At, Look, S.Pitch);
		break;
	}
	case EKind::Zombie:
	{
		CloseScreens();
		const AZZombie* Best = nullptr;
		double BestD = 1e18;
		if (const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(W))
		{
			for (const TWeakObjectPtr<AZZombie>& Z : Pop->Zombies())
			{
				if (Z.IsValid() && !Z->IsDead())
				{
					const double D = FVector::DistSquared(Z->GetActorLocation(), P->GetActorLocation());
					if (D < BestD)
					{
						Best = Z.Get();
						BestD = D;
					}
				}
			}
		}
		if (!Best)
		{
			UE_LOG(LogZMB, Warning, TEXT("Captures : pas de zombie vivant (zmb.sanszombies ?) : image sautée"));
			Begin(I + 1);
			return;
		}
		const FVector Zl = Best->GetActorLocation();
		const FVector At = Zl + Best->GetActorForwardVector().GetSafeNormal2D() * 450.f + FVector(0, 0, 10.f);
		Place(At, Zl + FVector(0, 0, 40.f), 0.f);
		break;
	}
	case EKind::Titre:
		CloseScreens();
		UZMenuWidget::Show(PC, EZEcran::Titre);
		break;
	case EKind::Pause:
		CloseScreens();
		UZMenuWidget::Show(PC, EZEcran::Pause);
		break;
	case EKind::Options:
	case EKind::Touches:
		CloseScreens();
		if (UZMenuWidget* M = UZMenuWidget::Show(PC, EZEcran::Pause))
		{
			M->ShowOptions();
			if (S.Kind == EKind::Touches)
			{
				M->ShowKeys();
			}
		}
		break;
	case EKind::Sac:
		if (!P->GetSacWidget() || !P->GetSacWidget()->IsInViewport())
		{
			CloseScreens();
			P->ToggleSac();
		}
		if (UZSacWidget* Sw = P->GetSacWidget())
		{
			Sw->ShowTab(S.Tab);
		}
		break;
	case EKind::Fin:
		break;
	}
}

void AZCaptures::Shoot(int32 I)
{
	const FString File = Dir() / FString(Shots[I].Name) + TEXT(".png");
	// l'image du jeu avec ce qui est dessiné par-dessus (HUD, écrans), écrite à la prochaine image
	FScreenshotRequest::RequestScreenshot(File, true, false);
	++Written;
	UE_LOG(LogZMB, Log, TEXT("Captures : %s"), *File);
}

void AZCaptures::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!Shots.IsValidIndex(Cur))
	{
		return;
	}
	// le temps réel (le jeu est arrêté derrière les écrans) ; plus long au premier endroit et en changeant de lieu
	const double Since = FPlatformTime::Seconds() - T0;
	const EKind K = Shots[Cur].Kind;
	const double Wait = (K == EKind::Monde || K == EKind::Zombie) ? (Cur == 0 ? 6.0 : 3.5) : 1.2;
	if (!bShot && Since >= Wait)
	{
		Shoot(Cur);
		bShot = true;
	}
	else if (bShot && Since >= Wait + 0.6)
	{
		Begin(Cur + 1);
	}
}

void AZCaptures::Finish()
{
	Cur = -1;
	CloseScreens();
	if (IConsoleVariable* God = IConsoleManager::Get().FindConsoleVariable(TEXT("zmb.dieu")))
	{
		God->Set(OldGod, ECVF_SetByConsole);
	}
	UE_LOG(LogZMB, Log, TEXT("Captures : terminé, %d images dans %s"), Written, *Dir());
	if (AZPlayerCharacter* P = Player(GetWorld()))
	{
		P->Say(FString::Printf(TEXT("CAPTURES FAITES · %d IMAGES · Saved/Screenshots/ZMB_Captures"), Written), FLinearColor(FColor(184, 216, 168)));
	}
	if (bQuit)
	{
		APlayerController* PC = GetWorld()->GetFirstPlayerController();
		FTimerHandle H;
		GetWorldTimerManager().SetTimer(H, FTimerDelegate::CreateWeakLambda(this, [this, PC]()
		{
			UKismetSystemLibrary::QuitGame(this, PC, EQuitPreference::Quit, false);
		}), 1.5f, false);
	}
	SetLifeSpan(3.f);
}
