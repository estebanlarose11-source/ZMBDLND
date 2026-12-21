#include "Core/ZCaptures.h"
#include "PipelineStateCache.h"
#include "Sac/ZInventoryComponent.h"
#include "Armes/ZWeaponComponent.h"
#include "Monde/ZSecours.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZSearchSpot.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Components/SkeletalMeshComponent.h"
#include "Engine/SkeletalMesh.h"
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
	if (bQuitAtEnd && W->GetNetMode()==NM_Standalone && FParse::Param(FCommandLine::Get(), TEXT("zmbchapitre")))
	{
		C->Shots.Reset();
		for (const TCHAR* Name : {TEXT("prologue_radio"),TEXT("prologue_ville"),TEXT("prologue_porte"),
			TEXT("prologue_badge"),TEXT("depart"),TEXT("visee"),TEXT("recharger"),TEXT("fouiller"),
			TEXT("badge"),TEXT("camille"),TEXT("marc"),TEXT("soins"),TEXT("veille"),TEXT("galeries"),TEXT("casier")})
			C->Shots.Add(Screen(Name,EKind::Fin));
		C->Checkpoint = 1;
		C->NextAction = W->GetTimeSeconds()+.65f;
	}
	if (bQuitAtEnd && W->GetNetMode()==NM_Standalone && FParse::Param(FCommandLine::Get(), TEXT("zmbfinale")))
	{
		C->Shots.Reset();
		C->Shots.Add(World(TEXT("test_colosse"), 70., 0., 142., 60., 142.));
		C->EtapeFinale = 1;
	}
	if (FParse::Param(FCommandLine::Get(), TEXT("zmbsas")))
	{
		C->Shots.Reset();
		C->Shots.Add(World(TEXT("test_sas"), 9.5, 0, 11.5, 9.5, 1));
		C->Shots.Add(Screen(TEXT("test_zombie"), EKind::Zombie));
	}
	// rien ne blesse pendant le tour (zmb.dieu 1), remis comme avant à la fin
	if (IConsoleVariable* God = IConsoleManager::Get().FindConsoleVariable(TEXT("zmb.dieu")))
	{
		C->OldGod = God->GetInt();
		God->Set(1, ECVF_SetByConsole);
	}
	IFileManager::Get().MakeDirectory(*C->Dir(), true);
	UE_LOG(LogZMB, Log, TEXT("Captures : %d images vers %s"), C->Shots.Num(), *C->Dir());
	// Attendre le premier rendu complet du paquet Windows avant de mesurer les scènes.
	C->T0 = FPlatformTime::Seconds();
	C->Cur = -2;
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
	const float Delay = (FParse::Param(FCommandLine::Get(), TEXT("zmbsas")) ||
		FParse::Param(FCommandLine::Get(), TEXT("zmbchapitre"))) ? 1.f : 8.f;
	W->GetTimerManager().SetTimer(H, FTimerDelegate::CreateWeakLambda(W, [W]() { AZCaptures::Start(W, true); }), Delay, false);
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
		FVector At = Zl + Best->GetActorForwardVector().GetSafeNormal2D() * 360.f + FVector(0, 0, 10.f);
		FCollisionQueryParams Q(SCENE_QUERY_STAT(ZTestZombie),false,P);
		Q.AddIgnoredActor(Best);
		for (int32 K=0;K<24;++K)
		{
			const FVector Delta=Best->GetActorForwardVector().GetSafeNormal2D().RotateAngleAxis(K*30.,FVector::UpVector);
			const FVector Try=Zl+Delta*(K<12 ? 375. : 245.)+FVector(0,0,12);
			if (!W->OverlapBlockingTestByChannel(Try,FQuat::Identity,ECC_Pawn,FCollisionShape::MakeCapsule(36,84),Q) &&
				!W->LineTraceTestByChannel(Try,Zl,ECC_Visibility,Q) &&
				W->LineTraceTestByChannel(Try,Try-FVector(0,0,160),ECC_Visibility,Q)) { At=Try; break; }
		}
		Place(At, Zl + FVector(0, 0, 40.f), -7.f);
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
	if (Cur == -2)
	{
		if (PipelineStateCache::NumActivePrecacheRequests() > 0 && FPlatformTime::Seconds()-T0 < 150.) return;
		if (Checkpoint)
		{
			if (auto* Pa = UZPartieSubsystem::Get(this)) Pa->bStartChapter = true;
			NextAction=GetWorld()->GetTimeSeconds()+.65f;
		}
		Begin(0);
		if (EtapeFinale)
		{
			if (auto* Story = UZProgressionSubsystem::Get(this))
			{
				Story->bOrder = Story->bElise = Story->bExitOpen = true;
				Story->Vaccine = 2;
				Story->Final = 1;
			}
		}
		return;
	}
	if (!Shots.IsValidIndex(Cur))
	{
		return;
	}
	// le temps réel (le jeu est arrêté derrière les écrans) ; plus long au premier endroit et en changeant de lieu
	const double Since = FPlatformTime::Seconds() - T0;
	if (Checkpoint) { TestChapitre(); return; }
	if (EtapeFinale)
	{
		auto* Story = UZProgressionSubsystem::Get(this);
		auto* P = Player(GetWorld());
		if (Since > 150. || !Story || !P)
		{
			UE_LOG(LogZMB, Error, TEXT("Test Cendres interrompu étape %d"), EtapeFinale);
			Finish();
			return;
		}
		if (EtapeFinale <= 2)
		{
			for (TActorIterator<AZZombie> It(GetWorld()); It; ++It)
			{
				if (It->Spawn.Type != "colosse" || It->IsDead()) continue;
				if (EtapeFinale == 1)
				{
					if (!bShot)
					{
						const FVector Center=It->GetActorLocation();
						FCollisionQueryParams Q(SCENE_QUERY_STAT(ZTestColosse),false,P);
						Q.AddIgnoredActor(*It);
						for (int32 K=0;K<12;++K)
						{
							const FVector Try=Center+FVector(520,0,0).RotateAngleAxis(K*30.,FVector::UpVector);
							if (GetWorld()->OverlapBlockingTestByChannel(Try,FQuat::Identity,ECC_Pawn,FCollisionShape::MakeCapsule(36,84),Q) ||
								GetWorld()->LineTraceTestByChannel(Try,Center,ECC_Visibility,Q) ||
								!GetWorld()->LineTraceTestByChannel(Try,Try-FVector(0,0,180),ECC_Visibility,Q)) continue;
							P->SetActorLocation(Try,false,nullptr,ETeleportType::TeleportPhysics);
							break;
						}
						bShot=true;
						NextAction=GetWorld()->GetTimeSeconds()+.85f;
					}
					P->GetController()->SetControlRotation((It->GetActorLocation()-P->GetActorLocation()).Rotation());
					if (GetWorld()->GetTimeSeconds()<NextAction) break;
					UE_LOG(LogZMB, Log, TEXT("Test Cendres : %s %.0f PV"), *GetNameSafe(It->GetMesh()->GetSkeletalMeshAsset()), It->Hp);
					Shoot(0);
					UGameplayStatics::ApplyDamage(*It, It->MaxHp*.6f, P->GetController(), P, nullptr);
					EtapeFinale = 2;
				}
				else if (Story->bPhaseTwo)
				{
					UE_LOG(LogZMB, Log, TEXT("Test Cendres : phase 2"));
					UGameplayStatics::ApplyDamage(*It, It->MaxHp*2.f, P->GetController(), P, nullptr);
					P->SetActorLocation(ZCoord::Ground(70.,142.,1.15),false,nullptr,ETeleportType::TeleportPhysics);
					EtapeFinale = 3;
				}
				break;
			}
		}
		if (Story->Final==2 && Story->Extraction==3 && EtapeFinale==3)
		{
			UE_LOG(LogZMB, Log, TEXT("Test Cendres : Colosse vaincu, hélicoptère posé"));
			Story->CendresUse(P);
			EtapeFinale=4;
		}
		else if (EtapeFinale==4 && Story->Extraction==4)
		{
			if (auto* PC = Cast<AZPlayerController>(P->GetController()); PC && PC->InFilm() && PC->Elapsed()>2.f)
			{
				Shoot(Shots.Add(Screen(TEXT("extraction"), EKind::Fin)));
				EtapeFinale=5;
			}
		}
		else if (EtapeFinale==5 && UZMenuWidget::IsOpen(GetWorld()->GetFirstPlayerController()))
		{
			UE_LOG(LogZMB, Log, TEXT("Test Cendres OK : embarquement et bilan"));
			Shoot(Shots.Add(Screen(TEXT("bilan"), EKind::Fin)));
			EtapeFinale=6;
			T0=FPlatformTime::Seconds();
		}
		else if (EtapeFinale==6 && Since>.8)
		{
			Finish();
		}
		return;
	}
	const EKind K = Shots[Cur].Kind;
	const double Wait = FParse::Param(FCommandLine::Get(), TEXT("zmbsas")) ? 1.0 :
		((K == EKind::Monde || K == EKind::Zombie) ? (Cur == 0 ? 6.0 : 3.5) : 1.2);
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

// Parcours de contrôle hors sauvegarde. Les déplacements entre sites sont des téléportations de test.
void AZCaptures::TestChapitre()
{
	const float Now = GetWorld()->GetTimeSeconds();
	if (Now < NextAction) return;
	auto* P = Player(GetWorld());
	auto* Story = UZProgressionSubsystem::Get(this);
	auto* PC = Cast<AZPlayerController>(GetWorld()->GetFirstPlayerController());
	auto Stop = [this](const TCHAR* Why)
	{
		UE_LOG(LogZMB, Error, TEXT("Test chapitre interrompu %d : %s"), Checkpoint, Why);
		Finish();
	};
	if (!Story || !P || !PC || !P->Weapons || !P->Weapons->Gun() || !P->Sac) return Stop(TEXT("initialisation"));
	if (FPlatformTime::Seconds()-T0 > 120.) return Stop(TEXT("délai"));
	auto Move = [&](FVector At, FVector Target)
	{
		P->SetActorLocation(At,false,nullptr,ETeleportType::TeleportPhysics);
		P->GetCharacterMovement()->StopMovementImmediately();
		PC->SetControlRotation((Target - (At+FVector(0,0,65))).Rotation());
	};
	auto Next = [&](float Wait) { ++Checkpoint; NextAction = Now+Wait; };
	if (Checkpoint<=4)
	{
		const float Mark[] = {2.8f,6.8f,11.3f,14.6f};
		if (!PC->IsPrologue()) return Stop(TEXT("prologue"));
		if (PC->Elapsed() < Mark[Checkpoint-1]) return;
		Shoot(Checkpoint-1);
		Next(.1f);
		return;
	}
	switch (Checkpoint)
	{
	case 5:
		if (PC->InFilm()) return;
		if (PC->GetViewTarget()!=P) return Stop(TEXT("caméra"));
		Next(.7f); return;
	case 6: Shoot(4); P->Weapons->SetAim(true); Next(.55f); return;
	case 7:
		if (P->Weapons->AdsK < .9f) return Stop(TEXT("visée"));
		Shoot(5); Next(.35f); return;
	case 8: P->Weapons->SetAim(false); P->Weapons->SetFire(true); Next(.16f); return;
	case 9:
		P->Weapons->SetFire(false);
		if (P->Weapons->Gun()->Mag!=15) return Stop(TEXT("tir"));
		P->Weapons->ReloadInput(true); P->Weapons->ReloadInput(false); Next(.55f); return;
	case 10: Shoot(6); Next(3.f); return;
	case 11:
		if (P->Weapons->Gun()->Mag!=16) return Stop(TEXT("rechargement"));
		Move(ZCoord::Ground(13.45,9.12,.93),ZCoord::Ground(13.5,8.,.3));
		Next(.55f); return;
	case 12:
		if (!P->UsePrompt().Text.Contains(TEXT("technicien"))) return Stop(*P->UsePrompt().Text);
		P->UseBegin(); Next(.42f); return;
	case 13:
		if (P->HoldProgress()<=0.f) return Stop(TEXT("maintien"));
		P->UseEnd(); Next(.4f); return;
	case 14:
		if (P->Sac->HasTool("badge_service") || P->HoldProgress()>=0.f) return Stop(TEXT("annulation"));
		P->UseBegin(); Next(.75f); return;
	case 15: Shoot(7); Next(1.25f); return;
	case 16:
		if (!P->Sac->HasTool("badge_service")) return Stop(TEXT("badge"));
		UE_LOG(LogZMB,Log,TEXT("Test sas OK : caméra, tir, recharge, annulation et badge"));
		Shoot(8); Next(.4f); return;
	case 17:
		Move(ZCoord::Ground(9.,.75,.93),ZCoord::Ground(9.,-.5,1.3));
		Next(.65f); return;
	case 18:
		if (!P->UsePrompt().bCan || !P->UsePrompt().Text.Contains(TEXT("badge"))) return Stop(TEXT("lecteur"));
		P->UseBegin(); Next(1.95f); return;
	case 19:
		P->UseEnd();
		if (!UZMondeSubsystem::Get(this)->ZoneOpen("galeries")) return Stop(TEXT("porte"));
		Shoot(13); Next(.45f); return;
	case 20:
		Move(ZCoord::Ground(32.75,-24,.93),ZCoord::Ground(33.74,-24,1.1));
		Next(.75f); return;
	case 21:
		if (!P->UsePrompt().Text.Contains(TEXT("casier"))) return Stop(*P->UsePrompt().Text);
		P->UseBegin(); Next(.65f); return;
	case 22:
		if (P->HoldProgress()<=0.f) return Stop(TEXT("ouverture casier"));
		Shoot(14); P->UseEnd();
		UE_LOG(LogZMB,Log,TEXT("Test galeries OK : lecteur, porte et casier"));
		Story->bCamille=Story->bMarc=true; Next(2.5f); return;
	default:
		const int32 Index = (Checkpoint-23)/2;
		const FName Roles[] = {"camille","marc","soins_hopital","veille_ecole"};
		if (Index>=UE_ARRAY_COUNT(Roles))
		{
			UE_LOG(LogZMB,Log,TEXT("Test chapitre OK : sas et quatre survivants"));
			Finish(); return;
		}
		if (Checkpoint%2==0) { Shoot(9+Index); Next(.4f); return; }
		for (TActorIterator<AZSecours> It(GetWorld()); It; ++It)
		{
			if (It->Identite()!=Roles[Index]) continue;
			if (It->IsHidden() || !It->GetMesh()->GetSkeletalMeshAsset()) return Stop(*Roles[Index].ToString());
			const FVector Center = It->GetActorLocation();
			const USkeletalMeshComponent* Model = It->GetMesh();
			FBox Bones(ForceInit);
			for (int32 B=0;B<Model->GetNumBones();++B) Bones+=Model->GetBoneLocation(Model->GetBoneName(B));
			UE_LOG(LogZMB, Log, TEXT("Test %s : squelette %s, rendu %s, écart %s"),*Roles[Index].ToString(),
				*Bones.GetSize().ToString(), *Model->Bounds.BoxExtent.ToString(), *(Bones.GetCenter()-Center).ToString());
			FVector Eye = Center+FVector(0,220,10);
			for (int32 I=0; I<12; ++I)
			{
				const FVector Test = Center+FVector(235,0,10).RotateAngleAxis(30.*I,FVector::UpVector);
				const FVector Head(0,0,60);
				FCollisionQueryParams Check(SCENE_QUERY_STAT(ZQA),false,P);
				if (!GetWorld()->OverlapBlockingTestByChannel(Test, FQuat::Identity, ECC_Pawn, FCollisionShape::MakeCapsule(35.f,83.f),Check) &&
					!GetWorld()->LineTraceTestByChannel(Center+Head,Test+Head,ECC_Visibility,Check) &&
					!GetWorld()->LineTraceTestByChannel(Center,Test,ECC_Visibility,Check) &&
					GetWorld()->LineTraceTestByChannel(Test,Test-FVector(0,0,155),ECC_Visibility))
				{ Eye=Test; break; }
			}
			Move(Eye,Center+FVector(0,0,28));
			Next(1.65f); return;
		}
		return Stop(TEXT("personnage absent"));
	}
}
