#include "Joueur/ZPlayerCharacter.h"
#include "Net/UnrealNetwork.h"
#include "Progression/ZProgressionSubsystem.h"
#include "Progression/ZSaveSubsystem.h"
#include "Core/ZPartieSubsystem.h"
#include "Core/ZPlayerController.h"
#include "Interface/ZMenuWidget.h"
#include "Core/ZCoord.h"
#include "Armes/ZWeaponComponent.h"
#include "Interface/ZHUD.h"
#include "Audio/ZAudioSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Zombies/ZZombie.h"
#include "ZSurvie.h"
#include "Sac/ZInventoryComponent.h"
#include "Sac/ZSacWidget.h"
#include "Blessures/ZWoundsComponent.h"
#include "Zombies/ZZombie.h"
#include "Monde/ZMondeSubsystem.h"
#include "Armes/ZWeaponTypes.h"
#include "Blueprint/UserWidget.h"
#include "Perception/AISense_Hearing.h"
#include "Engine/World.h"
#include "CollisionQueryParams.h"
#include "ZMBLAND.h"
#include "Camera/CameraComponent.h"
#include "Monde/ZLeurre.h"
#include "Components/CapsuleComponent.h"
#include "Components/SpotLightComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "Engine/LocalPlayer.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "InputMappingContext.h"
#include "InputAction.h"
#include "InputModifiers.h"
#include "InputActionValue.h"
#include "Engine/DamageEvents.h"
#include "Monde/ZDoor.h"
#include "Components/TextRenderComponent.h"
#include "GameFramework/GameModeBase.h"

AZPlayerCharacter::AZPlayerCharacter()
{
    bReplicates = true;
    SetReplicateMovement(true);
	PrimaryActorTick.bCanEverTick = true;

	// Capsule : 1,80 m de haut, 0,34 m de rayon (comme le cercle de collision d'origine).
	GetCapsuleComponent()->InitCapsuleSize(34.f, 90.f);

	bUseControllerRotationYaw = true;
	bUseControllerRotationPitch = false;
	bUseControllerRotationRoll = false;

	UCharacterMovementComponent* Move = GetCharacterMovement();
	Move->MaxWalkSpeed = WalkSpeed;
	Move->MaxAcceleration = 2600.f;
	Move->BrakingDecelerationWalking = 2600.f;
	Move->GroundFriction = 9.f;
	Move->JumpZVelocity = 420.f;
	Move->AirControl = 0.15f;
	Move->MaxStepHeight = 30.f;            // bordures de trottoir, marches
	Move->SetWalkableFloorAngle(46.f);
	Move->bOrientRotationToMovement = false;

	Camera = CreateDefaultSubobject<UCameraComponent>(TEXT("Camera"));
	Camera->SetupAttachment(GetCapsuleComponent());
	// Les yeux à 1,62 m du sol ; la capsule est centrée à 0,90 m.
	Camera->SetRelativeLocation(FVector(0.f, 0.f, EyeHeight - 90.f));
	Camera->bUsePawnControlRotation = true;
	Camera->SetFieldOfView(HipFov);

	// Lampe torche : faisceau chaud de 33°, portée 34 m, ombres.
	Torch = CreateDefaultSubobject<USpotLightComponent>(TEXT("Torch"));
	Torch->SetupAttachment(Camera);
	// Décaler le faisceau à gauche pour ne pas surexposer la culasse dans la vue FPS.
	Torch->SetRelativeLocation(FVector(10.f, -19.f, 2.f));
	Torch->SetIntensityUnits(ELightUnits::Candelas);
	Torch->SetIntensity(TorchIntensity);
	Torch->SetLightColor(FLinearColor(1.f, 0.88f, 0.72f));
	Torch->SetAttenuationRadius(3400.f);
	Torch->SetOuterConeAngle(33.f);
	Torch->SetInnerConeAngle(16.f);
	Torch->SetCastShadows(true);
	Torch->bUseInverseSquaredFalloff = true;

	Weapons = CreateDefaultSubobject<UZWeaponComponent>(TEXT("Armes"));
	Sac = CreateDefaultSubobject<UZInventoryComponent>(TEXT("Sac"));
	Wounds = CreateDefaultSubobject<UZWoundsComponent>(TEXT("Blessures"));
}

void AZPlayerCharacter::BeginPlay()
{
	Super::BeginPlay();
	Torch->SetIntensity(TorchIntensity);
	Camera->SetFieldOfView(HipFov);
	if (HasAuthority()) Health = HealthMax;
	Weapons->HipFov = HipFov;
	Weapons->Init(Camera);
    if (GetNetMode() != NM_Standalone)
    {
        auto* Label = NewObject<UTextRenderComponent>(this);
        Label->SetupAttachment(GetCapsuleComponent());
        Label->SetText(FText::FromString(TEXT("COEQUIPIER")));
        Label->SetTextRenderColor(FColor(90,235,210));
        Label->SetHorizontalAlignment(EHTA_Center);
        Label->SetWorldSize(18.f);
        Label->SetRelativeLocation(FVector(0,0,110));
        Label->SetOwnerNoSee(true);
        Label->RegisterComponent();
        LanLabel = Label;
    }
	BindHud();
	// les tirs et les pas s'entendent : le bruit va aux zombies
	if (UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
	{
		Weapons->OnNoise.AddUniqueDynamic(Pop, &UZPopulationSubsystem::Noise);
	}
	// réglages : champ de vision, luminosité (lot U10)
	if (const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(this))
	{
		Pa->ApplyToPlayer(this);
	}
	// partie reprise : armes, sac, blessures, vie (lot U9)
	if (UZSaveSubsystem* Save = UZSaveSubsystem::Get(this))
	{
		Save->RestorePlayer(this);
	}
}

void AZPlayerCharacter::PossessedBy(AController* NewController)
{
	Super::PossessedBy(NewController);
    if (GetNetMode()==NM_ListenServer && NewController && !NewController->IsLocalController())
        if (auto* Save=UZSaveSubsystem::Get(this)) Save->RestoreGuest(this);
	BindHud();   // à l'apparition, BeginPlay passe avant la prise de contrôle : on relie le HUD ici
}

void AZPlayerCharacter::BindHud()
{
	// Les messages des armes (« Chargeur entamé laissé par terre », « Enrayée ! »…) vont au HUD.
	if (const APlayerController* PC = Cast<APlayerController>(Controller))
	{
		if (AZHUD* Hud = Cast<AZHUD>(PC->GetHUD()))
		{
			Weapons->OnSay.AddUniqueDynamic(Hud, &AZHUD::Say);
			Wounds->OnSay.AddUniqueDynamic(Hud, &AZHUD::Say);
		}
	}
}

float AZPlayerCharacter::TakeDamage(float Damage, const FDamageEvent& DamageEvent, AController* EventInstigator, AActor* DamageCauser)
{
	if (!CanBeDamaged() || !IsAlive() || UZWoundsComponent::God())
	{
		return 0.f;
	}
	const float D = Super::TakeDamage(Damage, DamageEvent, EventInstigator, DamageCauser);
	Health = FMath::Max(0.f, Health - D);
	LastHurt = GetWorld()->GetTimeSeconds();
	Snd(TEXT("hurt"), -2.f);
	// H6 : un coup de zombie ouvre parfois une plaie, mord, ou touche la jambe
	if (Cast<AZZombie>(DamageCauser))
	{
		Wounds->OnHit(false);
	}
	if (Health <= 0.f)
	{
		Die();
	}
	return D;
}

void AZPlayerCharacter::Die()
{
    if (GetNetMode()==NM_ListenServer)
    {
        Health=0.f;
        Weapons->SetFire(false);
        Weapons->SetAim(false);
        Weapons->ReloadInput(false);
        HealLeft=0.f;
        UseEnd();
        GetCharacterMovement()->DisableMovement();
        return;
    }
	if (DeadT >= 0.f)
	{
		return;
	}
	Health = 0.f;
	UE_LOG(LogZMB, Log, TEXT("Joueur : mort"));
	Weapons->SetFire(false);
	Weapons->SetAim(false);
	if (APlayerController* PC = Cast<APlayerController>(Controller))
	{
		DisableInput(PC);
	}
	GetCharacterMovement()->DisableMovement();
	DeadT = 0.f;   // la vue tombe au sol (Tick)
	// Retour au dernier refuge (lot U9) quelques secondes après la chute (Tick) ; l'écran de mort : lot U10.
}

void AZPlayerCharacter::PlaceAtMap(double X, double Z, double YawRad, double Y)
{
	const FVector At = ZCoord::Ground(X, Z, Y) + FVector(0, 0, GetCapsuleComponent()->GetScaledCapsuleHalfHeight() + 2.0);
	SetActorLocation(At, false, nullptr, ETeleportType::TeleportPhysics);
	const FRotator R(0.0, ZCoord::FacingYaw(YawRad), 0.0);
	SetActorRotation(R);
	if (Controller)
	{
		Controller->SetControlRotation(R);
	}
}

void AZPlayerCharacter::BuildInput()
{
	auto MakeAction = [this](const TCHAR* Name, EInputActionValueType Type)
	{
		UInputAction* A = NewObject<UInputAction>(this, Name);
		A->ValueType = Type;
		return A;
	};
	ActForward = MakeAction(TEXT("IA_Avancer"), EInputActionValueType::Axis1D);
	ActRight = MakeAction(TEXT("IA_Cote"), EInputActionValueType::Axis1D);
	ActLook = MakeAction(TEXT("IA_Regard"), EInputActionValueType::Axis2D);
	ActLookPad = MakeAction(TEXT("IA_RegardManette"), EInputActionValueType::Axis2D);
	ActSprint = MakeAction(TEXT("IA_Sprint"), EInputActionValueType::Boolean);
	ActJump = MakeAction(TEXT("IA_Saut"), EInputActionValueType::Boolean);
	ActTorch = MakeAction(TEXT("IA_Lampe"), EInputActionValueType::Boolean);
	ActShake = MakeAction(TEXT("IA_SecouerLampe"), EInputActionValueType::Boolean);
	ActSac = MakeAction(TEXT("IA_Sac"), EInputActionValueType::Boolean);
	ActLancer = MakeAction(TEXT("IA_Lancer"), EInputActionValueType::Boolean);
	ActHeal = MakeAction(TEXT("IA_Soin"), EInputActionValueType::Boolean);
	ActFire = MakeAction(TEXT("IA_Tir"), EInputActionValueType::Boolean);
	ActAim = MakeAction(TEXT("IA_Visee"), EInputActionValueType::Boolean);
	ActReload = MakeAction(TEXT("IA_Recharger"), EInputActionValueType::Boolean);
	ActNext = MakeAction(TEXT("IA_ArmeSuivante"), EInputActionValueType::Boolean);
	ActSlot1 = MakeAction(TEXT("IA_Arme1"), EInputActionValueType::Boolean);
	ActSlot2 = MakeAction(TEXT("IA_Arme2"), EInputActionValueType::Boolean);
	ActSlot3 = MakeAction(TEXT("IA_Arme3"), EInputActionValueType::Boolean);
	ActUse = MakeAction(TEXT("IA_Utiliser"), EInputActionValueType::Boolean);
	ActPadX = MakeAction(TEXT("IA_ManetteX"), EInputActionValueType::Boolean);
	ActPause = MakeAction(TEXT("IA_Pause"), EInputActionValueType::Boolean);
	BuildMapping();
}

void AZPlayerCharacter::BuildMapping()
{
	Mapping = NewObject<UInputMappingContext>(this, MakeUniqueObjectName(this, UInputMappingContext::StaticClass(), TEXT("IMC_Joueur")));

	auto Negated = [this](FEnhancedActionKeyMapping& M)
	{
		M.Modifiers.Add(NewObject<UInputModifierNegate>(this));
	};
	// Le clavier et la souris : les touches des Options (lot U10d), sinon celles d'origine (AZERTY et QWERTY en même
	// temps : ZQSD et WASD). La manette ne change pas.
	const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(this);
	auto Keys = [Pa](const TCHAR* Id)
	{
		if (Pa)
		{
			return Pa->KeysFor(Id);
		}
		const FZAction* A = UZPartieSubsystem::FindAction(Id);
		return A ? A->Default : TArray<FKey>();
	};
	auto Map = [&](UInputAction* Act, const TCHAR* Id, bool bNeg = false)
	{
		for (const FKey& K : Keys(Id))
		{
			FEnhancedActionKeyMapping& M = Mapping->MapKey(Act, K);
			if (bNeg)
			{
				Negated(M);
			}
		}
	};

	Map(ActForward, TEXT("avancer"));
	Map(ActForward, TEXT("reculer"), true);
	Mapping->MapKey(ActForward, EKeys::Gamepad_LeftY);
	Map(ActRight, TEXT("droite"));
	Map(ActRight, TEXT("gauche"), true);
	Mapping->MapKey(ActRight, EKeys::Gamepad_LeftX);

	Mapping->MapKey(ActLook, EKeys::Mouse2D);
	Mapping->MapKey(ActLookPad, EKeys::Gamepad_Right2D);

	Map(ActSprint, TEXT("courir"));
	Mapping->MapKey(ActSprint, EKeys::Gamepad_LeftThumbstick);
	Map(ActJump, TEXT("sauter"));
	Mapping->MapKey(ActJump, EKeys::Gamepad_FaceButton_Bottom);
	Map(ActTorch, TEXT("lampe"));
	Mapping->MapKey(ActTorch, EKeys::Gamepad_DPad_Up);

	Map(ActSac, TEXT("sac"));
	Mapping->MapKey(ActSac, EKeys::Gamepad_Special_Left);
	Map(ActLancer, TEXT("lancer"));
	Mapping->MapKey(ActLancer, EKeys::Gamepad_RightShoulder);
	Map(ActHeal, TEXT("soigner"));
	Mapping->MapKey(ActHeal, EKeys::Gamepad_DPad_Down);
	Map(ActShake, TEXT("secouer"));
	Mapping->MapKey(ActShake, EKeys::Gamepad_DPad_Left);
	Map(ActFire, TEXT("tirer"));
	Mapping->MapKey(ActFire, EKeys::Gamepad_RightTriggerAxis);
	Map(ActAim, TEXT("viser"));
	Mapping->MapKey(ActAim, EKeys::Gamepad_LeftTriggerAxis);
	Map(ActReload, TEXT("recharger"));
	Map(ActUse, TEXT("utiliser"));
	Mapping->MapKey(ActPadX, EKeys::Gamepad_FaceButton_Left);   // X : utiliser s'il y a quelque chose devant, sinon recharger
	Mapping->MapKey(ActNext, EKeys::MouseScrollDown);
	Mapping->MapKey(ActNext, EKeys::MouseScrollUp);
	Mapping->MapKey(ActNext, EKeys::Gamepad_FaceButton_Top);
	Map(ActSlot1, TEXT("arme1"));        // AZERTY : la touche « 1 » sans Maj donne « & »
	Map(ActSlot2, TEXT("arme2"));        // « é »
	Map(ActSlot3, TEXT("arme3"));        // « " »
	// la pause (lot U10) ; dans l'éditeur, Échap arrête le jeu : P fait la même chose (ces deux-là ne changent pas)
	Mapping->MapKey(ActPause, EKeys::Escape);
	Mapping->MapKey(ActPause, EKeys::P);
	Mapping->MapKey(ActPause, EKeys::Gamepad_Special_Right);
}

void AZPlayerCharacter::RebuildKeys()
{
	if (!ActForward)
	{
		return;                 // pas encore de touches (le joueur n'est pas encore possédé)
	}
	BuildMapping();
	if (const APlayerController* PC = Cast<APlayerController>(Controller))
	{
		if (UEnhancedInputLocalPlayerSubsystem* Sub = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
		{
			Sub->ClearAllMappings();
			Sub->AddMappingContext(Mapping, 0);
		}
	}
	UE_LOG(LogZMB, Log, TEXT("Touches : refaites d'après les Options (%d changées)"), UZPartieSubsystem::Get(this) ? UZPartieSubsystem::Get(this)->R.Keys.Num() : 0);
}

void AZPlayerCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);
	BuildInput();

	if (const APlayerController* PC = Cast<APlayerController>(Controller))
	{
		if (UEnhancedInputLocalPlayerSubsystem* Sub = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
		{
			Sub->ClearAllMappings();
			Sub->AddMappingContext(Mapping, 0);
		}
	}

	UEnhancedInputComponent* EIC = Cast<UEnhancedInputComponent>(PlayerInputComponent);
	if (!EIC)
	{
		UE_LOG(LogZMB, Error, TEXT("Joueur : le composant d'entrée n'est pas Enhanced Input (voir Config/DefaultInput.ini)"));
		return;
	}
	EIC->BindAction(ActForward, ETriggerEvent::Triggered, this, &AZPlayerCharacter::OnMoveForward);
	EIC->BindAction(ActRight, ETriggerEvent::Triggered, this, &AZPlayerCharacter::OnMoveRight);
	EIC->BindAction(ActLook, ETriggerEvent::Triggered, this, &AZPlayerCharacter::OnLook);
	EIC->BindAction(ActLookPad, ETriggerEvent::Triggered, this, &AZPlayerCharacter::OnLookPad);
	EIC->BindAction(ActPause, ETriggerEvent::Started, this, &AZPlayerCharacter::OnPause);
	EIC->BindAction(ActSprint, ETriggerEvent::Started, this, &AZPlayerCharacter::OnSprintStart);
	EIC->BindAction(ActSprint, ETriggerEvent::Completed, this, &AZPlayerCharacter::OnSprintStop);
	EIC->BindAction(ActJump, ETriggerEvent::Started, this, &AZPlayerCharacter::OnJump);
	EIC->BindAction(ActTorch, ETriggerEvent::Started, this, &AZPlayerCharacter::OnTorch);
	EIC->BindAction(ActShake, ETriggerEvent::Started, this, &AZPlayerCharacter::OnShakeLamp);
	EIC->BindAction(ActSac, ETriggerEvent::Started, this, &AZPlayerCharacter::OnSac);
	EIC->BindAction(ActLancer, ETriggerEvent::Started, this, &AZPlayerCharacter::OnLancer);
	EIC->BindAction(ActHeal, ETriggerEvent::Started, this, &AZPlayerCharacter::OnHeal);
	EIC->BindAction(ActFire, ETriggerEvent::Started, this, &AZPlayerCharacter::OnFireStart);
	EIC->BindAction(ActFire, ETriggerEvent::Completed, this, &AZPlayerCharacter::OnFireStop);
	EIC->BindAction(ActAim, ETriggerEvent::Started, this, &AZPlayerCharacter::OnAimStart);
	EIC->BindAction(ActAim, ETriggerEvent::Completed, this, &AZPlayerCharacter::OnAimStop);
	EIC->BindAction(ActReload, ETriggerEvent::Started, this, &AZPlayerCharacter::OnReloadStart);
	EIC->BindAction(ActReload, ETriggerEvent::Completed, this, &AZPlayerCharacter::OnReloadStop);
	EIC->BindAction(ActNext, ETriggerEvent::Started, this, &AZPlayerCharacter::OnNextWeapon);
	EIC->BindAction(ActSlot1, ETriggerEvent::Started, this, &AZPlayerCharacter::OnSlot1);
	EIC->BindAction(ActSlot2, ETriggerEvent::Started, this, &AZPlayerCharacter::OnSlot2);
	EIC->BindAction(ActSlot3, ETriggerEvent::Started, this, &AZPlayerCharacter::OnSlot3);
	EIC->BindAction(ActUse, ETriggerEvent::Started, this, &AZPlayerCharacter::OnUseStart);
	EIC->BindAction(ActUse, ETriggerEvent::Completed, this, &AZPlayerCharacter::OnUseStop);
	EIC->BindAction(ActUse, ETriggerEvent::Canceled, this, &AZPlayerCharacter::OnUseStop);
	EIC->BindAction(ActPadX, ETriggerEvent::Started, this, &AZPlayerCharacter::OnPadXStart);
	EIC->BindAction(ActPadX, ETriggerEvent::Completed, this, &AZPlayerCharacter::OnPadXStop);
	EIC->BindAction(ActPadX, ETriggerEvent::Canceled, this, &AZPlayerCharacter::OnPadXStop);
}

void AZPlayerCharacter::OnFireStart(const FInputActionValue&) { if (!HasAuthority()) { ServerSupport(0, true); return; } Weapons->SetFire(true); }
void AZPlayerCharacter::OnFireStop(const FInputActionValue&) { if (!HasAuthority()) { ServerSupport(0, false); return; } Weapons->SetFire(false); }
void AZPlayerCharacter::OnAimStart(const FInputActionValue&) { if (!HasAuthority()) { ServerSupport(2, true);  } Weapons->SetAim(true); }
void AZPlayerCharacter::OnAimStop(const FInputActionValue&) { if (!HasAuthority()) { ServerSupport(2, false);  } Weapons->SetAim(false); }
void AZPlayerCharacter::OnReloadStart(const FInputActionValue&) { if (!HasAuthority()) { ServerSupport(1, true); return; } Weapons->ReloadInput(true); }
void AZPlayerCharacter::OnReloadStop(const FInputActionValue&) { if (!HasAuthority()) { ServerSupport(1, false); return; } Weapons->ReloadInput(false); }
void AZPlayerCharacter::OnNextWeapon(const FInputActionValue&) { if (!HasAuthority()) ServerSupport(5, true); else Weapons->NextWeapon(); }
void AZPlayerCharacter::OnSlot1(const FInputActionValue&) { if (!HasAuthority()) ServerSupport(6, true); else Weapons->SelectSlot(0); }
void AZPlayerCharacter::OnSlot2(const FInputActionValue&) { if (!HasAuthority()) ServerSupport(7, true); else Weapons->SelectSlot(1); }
void AZPlayerCharacter::OnSlot3(const FInputActionValue&) { if (!HasAuthority()) ServerSupport(8, true); else Weapons->SelectSlot(2); }

void AZPlayerCharacter::OnUseStart(const FInputActionValue&)
{
	bPad = false;
	UseBegin();
}

void AZPlayerCharacter::OnUseStop(const FInputActionValue&)
{
	UseEnd();
}

void AZPlayerCharacter::OnPadXStart(const FInputActionValue& V)
{
    
    bPad = true;
	bPadXUse = Target.IsValid();
	if (bPadXUse)
	{
		UseBegin();
	}
	else
	{
		OnReloadStart(V);
	}
}

void AZPlayerCharacter::OnPadXStop(const FInputActionValue& V)
{
    
    if (bPadXUse)
	{
		UseEnd();
	}
	else
	{
		OnReloadStop(V);
	}
	bPadXUse = false;
}

void AZPlayerCharacter::UseBegin()
{
    if (!HasAuthority()) { ServerSupport(3, true); return; }
    AActor* A = Target.Get();
 if (A == this && IsAlive())
 {
  if (auto* Story = UZProgressionSubsystem::Get(this)) Story->CendresUse(this);
  return;
 }
	IZInteractable* I = Cast<IZInteractable>(A);
	if (!I || !IsAlive() || I->InteractScore(this) < 0.f)
	{
		return;
	}
	FZPrompt Pr;
	if (!I->Prompt(this, Pr) || !Pr.bCan)
	{
		const AZDoor* Door = Cast<AZDoor>(A);
		UZAudioSubsystem* Audio = UZAudioSubsystem::Get(this);
		if (Door && Door->Acces == "badge" && Audio && Audio->Has(TEXT("S_Badge_Refuse")))
			Audio->PlayAt(TEXT("S_Badge_Refuse"), Door->GetActorLocation() + FVector(0., 0., 130.), -6.f);
		else
			Snd(TEXT("deny"), -10.f);
		return;
	}
	if (Pr.Hold > 0.f)
	{
		HoldOn = A;
        HoldIntent = Pr.Text;
		HoldT = 0.f;
		I->HoldStart(this);
	}
	else
	{
		I->Interact(this);
	}
}

void AZPlayerCharacter::UseEnd()
{
    if (!HasAuthority() && IsLocallyControlled()) ServerSupport(3, false);
	HoldOn.Reset();
    HoldIntent.Reset();
	HoldT = -1.f;
}

void AZPlayerCharacter::TickUse(float Dt)
{
	// la chose la plus en face, la plus près (portes, meubles à fouiller, armes, documents)
	AActor* Best = nullptr;
	float BestS = TNumericLimits<float>::Max();
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (M && IsAlive() && !(SacWidget && SacWidget->IsInViewport()))
	{
		for (const TWeakObjectPtr<AActor>& W : M->Interactables())
		{
			const IZInteractable* I = Cast<IZInteractable>(W.Get());
			const float Sc = I ? I->InteractScore(this) : -1.f;
			// Ne pas interrompre une fouille valide si un autre objet passe au premier plan.
   if (Sc >= 0.f && HoldT >= 0.f && W.Get() == HoldOn.Get())
   {
    Best = W.Get();
    break;
   }
   if (Sc >= 0.f && Sc < BestS)
			{
				BestS = Sc;
				Best = W.Get();
			}
		}
	}
	if (HoldT >= 0.f && (!HoldOn.IsValid() || HoldOn.Get() != Best))
	{
		UseEnd();                        // on s'est éloigné ou détourné : l'action s'arrête
	}
	Target = Best;
 TargetPrompt = FZPrompt();
 if (IsAlive() && !(SacWidget && SacWidget->IsInViewport()))
 {
  if (auto* Story = UZProgressionSubsystem::Get(this))
  {
   const FString Hint = Story->CendresPrompt(this);
   if (!Hint.IsEmpty() && HoldT < 0.f)
   {
    Target = this;
    TargetPrompt.Text = Hint;
    TargetPrompt.bCan = true;
    return;
   }
  }
 }
	if (IZInteractable* I = Cast<IZInteractable>(Best))
	{
		if (!I->Prompt(this, TargetPrompt))
		{
			Target.Reset();
			TargetPrompt = FZPrompt();
		}
	}
	if (HoldT >= 0.f)
	{
		IZInteractable* I = Cast<IZInteractable>(HoldOn.Get());
		if (!I || !Target.IsValid() || !TargetPrompt.bCan || (GetNetMode()!=NM_Standalone && HoldIntent!=TargetPrompt.Text))
        {
			UseEnd();
			return;
		}
		HoldT += Dt;
		if (HoldT >= TargetPrompt.Hold)
		{
			UseEnd();
			I->Interact(this);
		}
	}
}

void AZPlayerCharacter::Say(const FString& Text, FLinearColor Color)
{
    if (HasAuthority() && !IsLocallyControlled()) { ClientNote(Text, Color); return; }
	if (const APlayerController* PC = Cast<APlayerController>(Controller))
	{
		if (AZHUD* Hud = Cast<AZHUD>(PC->GetHUD()))
		{
			Hud->Say(Text, Color);
		}
	}
}

bool AZPlayerCharacter::GiveLoot(FName Kind, FString& Msg)
{
	const FString Plein = bPad ? TEXT("SAC PLEIN (VUE)") : TEXT("SAC PLEIN (TAB)");
	if (Kind.IsNone())
	{
		Msg = Plein;
		return false;
	}
	if (Kind == "munitions")
	{
		// une boîte d'un calibre qu'on utilise (l'arme en main deux fois plus souvent), rangée dans le sac
		TArray<FName> Cals;
		for (int32 i = 0; i < Weapons->Guns.Num(); ++i)
		{
			const FZWeaponDef* D = Weapons->Def(Weapons->Guns[i].Id);
			if (!D || D->Cal.IsNone() || D->Feed == "energy" || D->Feed == "melee" || Sac->AmmoRoom(D->Cal) <= 0)
			{
				continue;
			}
			Cals.Add(D->Cal);
			if (i == Weapons->Cur)
			{
				Cals.Add(D->Cal);
			}
		}
		if (Cals.Num() == 0)
		{
			Msg = Plein;
			return false;
		}
		const FName C = Cals[FMath::RandRange(0, Cals.Num() - 1)];
		const int32 Want = FMath::Max(4, FMath::RoundToInt(ZCalibres::Boite(C) * FMath::FRandRange(0.4f, 0.8f)));
		const int32 Got = FMath::Min(Want, Sac->AmmoRoom(C));
		if (Got <= 0)
		{
			Msg = Plein;
			return false;
		}
		Weapons->Ammo.Add(C, Weapons->Loose(C) + Got);
		Snd(TEXT("pickup"), -6.f);
		Snd(TEXT("mag_in"), -12.f);
		Msg = FString::Printf(TEXT("%d CARTOUCHES DE %s · DANS LE SAC"), Got, *ZCalibres::Nom(C).ToUpper());
		return true;
	}
	if (Kind == "piles")
	{
		if (!AddBattery(60.f))
		{
			Msg = TEXT("LAMPE CHARGÉE");
			return false;
		}
		Snd(TEXT("pickup"), -6.f);
		Msg = FString::Printf(TEXT("PILES · LAMPE %d %%"), FMath::RoundToInt(Battery * 100.f));
		return true;
	}
	// le reste va dans la grille : trousse, bandage, attelle, dose, biens à troquer, bouteille, brique
	if (!Sac->Add(Kind))
	{
		Msg = Plein;
		return false;
	}
	Snd(TEXT("pickup"), -8.f);
	const FString Nom = Sac->Info(Kind).Nom.ToUpper();
	if (Kind == "trousse")
	{
		Msg = FString::Printf(TEXT("TROUSSE DE SOIN +1 · %s POUR SE SOIGNER"), bPad ? TEXT("CROIX BAS") : TEXT("H"));
	}
	else if (Kind == "bouteille" || Kind == "brique")
	{
		const auto* Partie=UZPartieSubsystem::Get(this);
		Msg = Nom + TEXT(" · lancer avec ") + (Partie ? Partie->KeyLabel("lancer") : FString(TEXT("B")));
	}
	else if (Kind == "conserve" || Kind == "cigarettes" || Kind == "alcool" || Kind == "cafe" || Kind == "antibio" || Kind == "entretien")
	{
		Msg = Nom + TEXT(" (TROC)");
	}
	else
	{
		Msg = Nom;
	}
	return true;
}

void AZPlayerCharacter::OnMoveForward(const FInputActionValue& V)
{
	const float A = V.Get<float>();
	MoveInput = FMath::Max(MoveInput, A);
	AddMovementInput(GetActorForwardVector(), A);
}

void AZPlayerCharacter::OnMoveRight(const FInputActionValue& V)
{
	AddMovementInput(GetActorRightVector(), V.Get<float>());
}

void AZPlayerCharacter::OnLook(const FInputActionValue& V)
{
	// réglages (lot U10) : sensibilité de la souris, axe vertical inversé
	const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(this);
	const float K = Pa ? Pa->R.SensMouse : 1.f;
	const FVector2D L = V.Get<FVector2D>() * K;
	AddControllerYawInput(L.X);
	AddControllerPitchInput(Pa && Pa->R.bInvert ? L.Y : -L.Y);
}

void AZPlayerCharacter::OnLookPad(const FInputActionValue& V)
{
	const UZPartieSubsystem* Pa = UZPartieSubsystem::Get(this);
	const float K = Pa ? Pa->R.SensPad : 1.f;
	const FVector2D L = V.Get<FVector2D>() * K;
	AddControllerYawInput(L.X);
	AddControllerPitchInput(Pa && Pa->R.bInvert ? L.Y : -L.Y);
}

void AZPlayerCharacter::OnPause(const FInputActionValue&)
{
	if (!IsAlive())
	{
		return;              // l'écran de fin arrive tout seul
	}
	if (SacWidget && SacWidget->IsInViewport())
	{
		SacWidget->Close();
		return;
	}
	UseEnd();
	Weapons->SetFire(false);
	Weapons->SetAim(false);
	bWantSprint = false;
	if (AZPlayerController* PC = Cast<AZPlayerController>(Controller))
	{
		PC->TogglePause();
	}
}

void AZPlayerCharacter::OnSprintStart(const FInputActionValue&) { if (!HasAuthority()) ServerSupport(9, true); bWantSprint = true; }
void AZPlayerCharacter::OnSprintStop(const FInputActionValue&) { if (!HasAuthority()) ServerSupport(9, false); bWantSprint = false; }
void AZPlayerCharacter::OnJump(const FInputActionValue&)
{
	if (GetCharacterMovement()->IsMovingOnGround())
	{
		Snd(TEXT("jump"), -14.f);
	}
	Jump();
}

void AZPlayerCharacter::OnTorch(const FInputActionValue&)
{
	bTorchOn = !bTorchOn;
    if (!HasAuthority()) ServerSupport(10, bTorchOn);     // vide, elle s'allume quand même : secouée, elle donne encore un peu de lumière
	Snd(TEXT("tick"), -10.f, bTorchOn ? 1.4f : 1.f);
}

void AZPlayerCharacter::OnShakeLamp(const FInputActionValue&)
{
    if (!HasAuthority()) ServerSupport(11, true);
	if (bTorchOn && ShakeCd <= 0.f)
	{
		ShakeLamp();
	}
}

void AZPlayerCharacter::OnSac(const FInputActionValue&)
{
	ToggleSac();
}

void AZPlayerCharacter::OnLancer(const FInputActionValue&)
{
	if (!IsAlive() || !Sac || !Camera || HoldT>=0.f || (SacWidget && SacWidget->IsInViewport())) return;
	const bool Verre=Sac->Count("bouteille")>0;
	const FName Objet=Verre ? "bouteille" : "brique";
	if (Sac->Count(Objet)<1) { Say(TEXT("Aucune bouteille ni brique")); return; }
	FActorSpawnParameters Sp;
	Sp.Owner=this;
	Sp.Instigator=this;
	auto* L=GetWorld()->SpawnActor<AZLeurre>(Camera->GetComponentLocation(),FRotator::ZeroRotator,Sp);
	if (!L) return;
	if (!Sac->Remove(Objet)) { L->Destroy(); return; }
	L->Lancer(Verre,Camera->GetForwardVector());
}

void AZPlayerCharacter::OnHeal(const FInputActionValue&)
{
    if (!HasAuthority()) { ServerSupport(4, true); return; }
    if (IsAlive())
	{
		Wounds->Urgent();
	}
}

void AZPlayerCharacter::ToggleSac()
{
    if (!HasAuthority()) ServerSupport(12, true);
    if (!IsLocallyControlled()) return;
    APlayerController* PC = Cast<APlayerController>(Controller);
	if (!PC || !IsAlive())
	{
		return;
	}
	if (SacWidget && SacWidget->IsInViewport())
	{
		SacWidget->Close();
		return;
	}
	UseEnd();
	Weapons->SetFire(false);
	Weapons->SetAim(false);
	bWantSprint = false;
	if (!SacWidget)
	{
		SacWidget = CreateWidget<UZSacWidget>(PC, UZSacWidget::StaticClass());
	}
	SacWidget->Open(this);
}

bool AZPlayerCharacter::UseMed()
{
	if (!IsAlive() || HealLeft > 0.f || (Health >= HealthMax - 0.5f && Wounds->Bleed == 0) || !Sac->Remove(TEXT("trousse")))
	{
		return false;
	}
	HealLeft = HealthMax * 0.55f;        // MED_HEAL
	Wounds->OnMed();                     // H6 : la trousse arrête les saignements
	Snd(TEXT("drink"), -6.f);
	return true;
}

void AZPlayerCharacter::ShakeLamp()
{
	ShakeCd = 1.f;
	ShakeBoost = Battery > 0.25f ? 1.f : (Battery > 0.f ? 6.f : 3.f);   // pleine : rien à ranimer, juste le geste
	Snd(TEXT("secouer"), -8.f);
}

bool AZPlayerCharacter::AddBattery(float Pct)
{
	if (Battery >= 0.995f)
	{
		return false;
	}
	Battery = FMath::Min(1.f, Battery + Pct / 100.f);
	return true;
}

void AZPlayerCharacter::Snd(FName Name, float Db, float Pitch)
{
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(this))
	{
		A->Play(Name, Db, Pitch);
	}
}

bool AZPlayerCharacter::Enclosed() const
{
	// Dans une pièce fermée le souffle résonne plus : un plafond à moins de 6 m au-dessus de la tête.
	FHitResult H;
	const FVector E = Camera->GetComponentLocation();
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZMBPlafond), false, this);
	return GetWorld()->LineTraceSingleByChannel(H, E, E + FVector(0.f, 0.f, 600.f), ECC_Visibility, Q);
}

FVector2D AZPlayerCharacter::AimSway() const
{
	float K = Puff * 0.9f;
	if (HeldBreath > 0.f)
	{
		K *= 0.08f;
	}
	else if (HoldCool > 0.f)
	{
		K = FMath::Max(K, 0.5f * HoldCool / 2.5f);
	}
	const float T = GetWorld()->GetTimeSeconds();
	const FVector2D V(FMath::Sin(T * 2.3f) + 0.5f * FMath::Sin(T * 5.1f + 1.7f), FMath::Sin(T * 1.7f + 0.6f) + 0.5f * FMath::Sin(T * 4.3f));
	return V * FMath::RadiansToDegrees(0.009f) * K * Weapons->AdsK;
}

void AZPlayerCharacter::Landed(const FHitResult& Hit)
{
	Super::Landed(Hit);
	Snd(TEXT("land"), -8.f);
	// H6 : une chute de plus de 11 m/s (environ 6 m) touche la jambe ; la vitesse est encore celle de la chute ici
	Wounds->OnFall(GetCharacterMovement()->Velocity.Z / 100.f);
}

void AZPlayerCharacter::Tick(float Dt)
{
	Super::Tick(Dt);
	if (const auto* Local = Cast<AZPlayerController>(Controller); Local && Local->InFilm()) return;
    if (GetNetMode() != NM_Standalone)
    {
        SupportTick(Dt);
    if (HasAuthority() && !IsAlive() && DeadT<0.f) return;
        if (!HasAuthority())
        {
            TickTorch(Dt);
            if (IsLocallyControlled())
            {
                bSprinting = bWantSprint && Stamina > 0.f && MoveInput > .5f && Weapons->AdsK < .5f && Wounds->CanSprint();
                GetCharacterMovement()->MaxWalkSpeed = (bSprinting ? SprintSpeed : WalkSpeed) * Wounds->SpeedK();
                MoveInput = 0.f;
            }
            return;
        }
        if (!IsLocallyControlled())
        {
            if (!IsAlive()) return;
            MoveInput = GetVelocity().Size2D() > 5. ? 1.f : 0.f;
        }
    }

	if (DeadT >= 0.f)
	{
		// mort : la vue tombe au sol en 1,5 s (la seule chose, avec le recul, qui fait bouger la caméra)
		DeadT += Dt;
		const float K = FMath::SmoothStep(0.f, 1.f, FMath::Min(1.f, DeadT / 1.5f));
		Camera->SetRelativeLocation(FVector(0.f, 0.f, FMath::Lerp(EyeHeight - 90.f, 35.f - 90.f, K)));
		Camera->bUsePawnControlRotation = false;
		Camera->SetRelativeRotation(FRotator(-K * 34.f, 0.f, K * 52.f));
		TickTorch(Dt);
		if (DeadT > 2.8f && !bDeathHandled)
		{
			// l'écran de fin (lot U10) : reprendre au dernier refuge, nouvelle partie, écran titre
			bDeathHandled = true;
			if (!UZMenuWidget::Show(Cast<APlayerController>(Controller), EZEcran::Fin, false))
			{
				if (UZSaveSubsystem* Save = UZSaveSubsystem::Get(this))
				{
					Save->AfterDeath(this);
				}
			}
		}
		return;
	}

	if (auto* Story = UZProgressionSubsystem::Get(this); Story && Story->Extraction == 4)
 {
  GetCharacterMovement()->StopMovementImmediately();
  return;
 }
 bSprinting = bWantSprint && !bExhausted && MoveInput > 0.5f && GetCharacterMovement()->IsMovingOnGround() && Weapons->AdsK < 0.5f
		&& Wounds->CanSprint();
	TickStamina(Dt);
	GetCharacterMovement()->MaxWalkSpeed = (bSprinting ? SprintSpeed : WalkSpeed) * Wounds->SpeedK();
 // Le piège bloque les déplacements au comptoir, sans bloquer la caméra, le tir ou la poignée.
 if (const auto* Story = UZProgressionSubsystem::Get(this);
     Story && Story->Final == 1 && !Story->bExitOpen &&
     FVector2D::Distance(FVector2D(ZCoord::ToMap(GetActorLocation()).X, ZCoord::ToMap(GetActorLocation()).Z), FVector2D(19.5,140.1)) < 2.5)
 {
  GetCharacterMovement()->MaxWalkSpeed = 0.f;
  GetCharacterMovement()->StopMovementImmediately();
 }
	if (HoldT >= 0.f)
	{
		bSprinting = false;
		GetCharacterMovement()->MaxWalkSpeed = FMath::Min(115.f, GetCharacterMovement()->MaxWalkSpeed);
	}
	Weapons->bNoAds = bSprinting;
	MoveInput = 0.f;
	TickSteps(Dt);
	TickTorch(Dt);
	TickUse(Dt);

	if (HealLeft > 0.f)
	{
		const float Hh = FMath::Min(HealLeft, HealthMax * 0.55f / 1.4f * Dt);
		Health = FMath::Min(HealthMax, Health + Hh);
		HealLeft = Health >= HealthMax ? 0.f : HealLeft - Hh;
	}
	Wounds->Step(Dt);                    // plaies qui saignent, infection, attelle
	if (Health <= 0.f)
	{
		Die();
		return;
	}
	if (Health < 50.f)
	{
		HeartT -= Dt;
		if (HeartT <= 0.f)
		{
			HeartT = 0.9f;
			Snd(TEXT("heart"), -6.f);
		}
	}
}

void AZPlayerCharacter::TickStamina(float Dt)
{
	const bool bMoving = GetVelocity().Size2D() > 100.f;
	if (bSprinting && bMoving)
	{
		Stamina = FMath::Max(0.f, Stamina - Dt / StaminaRun * Wounds->StaminaK());   // la fièvre essouffle
		StamWait = 0.6f;
		if (Stamina <= 0.f && !bExhausted)
		{
			bExhausted = true;
			BreathT = 0.f;
		}
	}
	else
	{
		StamWait = FMath::Max(0.f, StamWait - Dt);
		if (StamWait <= 0.f)
		{
			Stamina = FMath::Min(1.f, Stamina + Dt / (bMoving ? StaminaBack : StaminaBack * 0.6f));
		}
	}
	if (bExhausted && Stamina >= 0.35f)
	{
		bExhausted = false;
	}
	// l'essoufflement suit l'endurance, avec du retard (on souffle encore un peu après s'être arrêté)
	const float Want = bExhausted ? 1.f : FMath::Clamp((0.85f - Stamina) / 0.85f, 0.f, 1.f);
	Puff = FMath::FInterpTo(Puff, Want, Dt, Want > Puff ? 1.6f : 0.35f);

	// souffle retenu à la lunette (Maj ou L3 en visée, armes à lunette)
	HoldCool = FMath::Max(0.f, HoldCool - Dt);
	const FZWeaponDef* W = Weapons->CurDef();
	const bool bWantHold = Weapons->AdsK > 0.6f && W && W->bZoom && bWantSprint && HoldCool <= 0.f;
	if (bWantHold)
	{
		HeldBreath += Dt;
		if (HeldBreath >= HoldMax)
		{
			ReleaseBreath();
		}
	}
	else if (HeldBreath > 0.f)
	{
		ReleaseBreath();
	}

	// Stress purement sonore. Ne touche ni la caméra ni la stabilité de la visée.
	ProchaineMenace -= Dt;
	if (ProchaineMenace <= 0.f)
	{
		ProchaineMenace = .25f;
		double Best2 = 1400. * 1400.;
		if (const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(this))
		{
			for (const auto& Ref : Pop->Zombies())
			{
				const AZZombie* Z = Ref.Get();
				if (!Z || Z->IsDead() || Z->IsCalm()) continue;
				Best2 = FMath::Min(Best2, FVector::DistSquared(GetActorLocation(), Z->GetActorLocation()));
			}
		}
		MenaceMetres = FMath::Sqrt(Best2) * .01;
	}
	StressAudio = ZSurvie::Souffle(StressAudio, MenaceMetres, Health / FMath::Max(1.f, HealthMax),
		GetWorld()->GetTimeSeconds() - LastHurt, Dt);
	const float Intensite = FMath::Max(Puff, StressAudio);

	// les souffles qu'on entend (plus forts dans une pièce fermée)
	BreathT -= Dt;
	if (HeldBreath > 0.f)
	{
		return;
	}
	if (Intensite > 0.3f)
	{
		CalmLeft = 3;
		if (BreathT <= 0.f)
		{
			BreathT = FMath::Lerp(1.5f, 0.78f, Intensite) * FMath::FRandRange(0.92f, 1.08f);
			Snd(TEXT("souffle_fort"), FMath::Lerp(-24.f, -11.f, Intensite) + (Enclosed() ? 3.5f : 0.f), FMath::FRandRange(0.96f, 1.04f));
		}
	}
	else if (CalmLeft > 0 && BreathT <= 0.f)
	{
		--CalmLeft;
		BreathT = FMath::FRandRange(2.6f, 3.2f);
		Snd(TEXT("souffle_calme"), -22.f + (Enclosed() ? 3.5f : 0.f) - (3 - CalmLeft) * 2.f);
	}
}

void AZPlayerCharacter::ReleaseBreath()
{
	const float Held = HeldBreath;
	HeldBreath = 0.f;
	if (Held > 0.4f)
	{
		HoldCool = 2.5f;
		Puff = FMath::Max(Puff, FMath::Min(0.75f, Held / HoldMax));   // on souffle après l'avoir retenu
		BreathT = 1.4f;
		Snd(TEXT("souffle_relache"), -13.f + (Enclosed() ? 3.f : 0.f));
	}
}

void AZPlayerCharacter::TickSteps(float Dt)
{
	// balancement de la marche : l'arme suit le pas ; un pas à chaque demi-balancement (pas de la caméra)
	const bool bGround = GetCharacterMovement()->IsMovingOnGround();
	const float Hs = GetVelocity().Size2D() / 100.f;
	const float Was = Bob;
	Bob += Dt * Hs * (bSprinting ? 1.55f : 1.9f);
	const float Stride = bGround ? FMath::Clamp(Hs / 4.2f, 0.f, 1.35f) : 0.f;
	const float Ease = 1.f - FMath::Exp(-14.f * Dt);
	Weapons->BobX = FMath::Lerp(Weapons->BobX, FMath::Cos(Bob) * .013f * Stride, Ease);
	Weapons->BobY = FMath::Lerp(Weapons->BobY, (.5f - .5f * FMath::Cos(2.f*Bob)) * .019f * Stride, Ease);
	if (bGround && Hs > 0.8f && FMath::FloorToInt(Was / UE_PI) != FMath::FloorToInt(Bob / UE_PI))
	{
		const float Ads = Weapons->AdsK;
		Snd(TEXT("step"), -16.f + (bSprinting ? 4.f : 0.f) - Ads * 4.f);
		// on s'entend marcher : sprint ~ 8 m, marche ~ 3 m, presque rien en visée (les zombies aussi : lot U4)
		const float Range = bSprinting ? 8.f : FMath::Lerp(3.f, 1.f, Ads);
		const FVector Me = GetActorLocation();
		Weapons->OnNoise.Broadcast(Me, Range, TEXT("pas"));
		UAISense_Hearing::ReportNoiseEvent(GetWorld(), Me, 1.f, this, Range * 100.f, TEXT("pas"));
	}
}

void AZPlayerCharacter::TickTorch(float Dt)
{
	ShakeCd = FMath::Max(0.f, ShakeCd - Dt);
	ShakeBoost = FMath::Max(0.f, ShakeBoost - Dt);
	if (bTorchOn)
	{
		Battery = FMath::Max(0.f, Battery - Dt / BatterySeconds);
	}
	float Want = 0.f;
	if (bTorchOn)
	{
		const float Pct = Battery * 100.f;
		if (Pct > 25.f)
		{
			Want = 1.f;
		}
		else if (Pct > 0.f)
		{
			// piles faibles : plus faible, et elle clignote de temps en temps (plus souvent quand c'est presque fini)
			Want = FMath::Lerp(0.35f, 1.f, Pct / 25.f);
			const float T = GetWorld()->GetTimeSeconds();
			const float F = FMath::Sin(T * 23.f) + FMath::Sin(T * 3.7f + 1.3f) + FMath::Sin(T * 0.9f);
			if (ShakeBoost > 0.f)
			{
				Want = FMath::Max(Want, FMath::Lerp(0.5f, 0.85f, FMath::Min(1.f, ShakeBoost / 3.f)));
			}
			else if (F > 2.35f - (1.f - Pct / 25.f) * 0.9f)
			{
				Want *= 0.08f;
			}
		}
		else
		{
			// vide : secouée, elle donne encore une faible lumière quelques secondes
			Want = ShakeBoost <= 0.f ? 0.12f : FMath::Lerp(0.12f, 0.4f, FMath::Min(1.f, ShakeBoost / 2.f));
		}
	}
	TorchK = FMath::FInterpTo(TorchK, Want, Dt, 30.f);
	// contre un mur proche, la tache ne « brûle » pas (moins forte à moins de 3 m)
	FHitResult H;
	const FVector E = Camera->GetComponentLocation();
	FCollisionQueryParams Q(SCENE_QUERY_STAT(ZMBLampe), false, this);
	const float Wd = GetWorld()->LineTraceSingleByChannel(H, E, E + Camera->GetForwardVector() * 600.f, ECC_Visibility, Q) ? H.Distance / 100.f : 6.f;
	TorchNear = FMath::FInterpTo(TorchNear, FMath::Clamp(FMath::Square(Wd / 9.f), 0.006f, 1.f), Dt, 8.f);
	Torch->SetIntensity(TorchIntensity * TorchK * TorchNear);
	Torch->SetVisibility(TorchK > 0.01f);
}

void AZPlayerCharacter::GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const
{
    Super::GetLifetimeReplicatedProps(OutLifetimeProps);
    DOREPLIFETIME(AZPlayerCharacter, Health);
    DOREPLIFETIME(AZPlayerCharacter, LanDoors);
    DOREPLIFETIME(AZPlayerCharacter, LanObjective);
    DOREPLIFETIME_CONDITION(AZPlayerCharacter, Duo, COND_OwnerOnly);
    DOREPLIFETIME(AZPlayerCharacter, Battery);
    DOREPLIFETIME(AZPlayerCharacter, bTorchOn);
    DOREPLIFETIME(AZPlayerCharacter, Stamina);
}

void AZPlayerCharacter::ServerSupport_Implementation(uint8 Action, bool bDown)
{
    if (!IsAlive() || !Weapons) return;
    if (const auto* Story=UZProgressionSubsystem::Get(this); Story && Story->Extraction==4) return;
    switch (Action)
    {
    case 0: Weapons->SetFire(bDown); break;
    case 1: Weapons->ReloadInput(bDown); break;
    case 2: Weapons->SetAim(bDown); break;
    case 3:
        if (!bDown) UseEnd();
        else if (HoldT < 0.f) { TickUse(0.f); UseBegin(); }
        break;
    case 4: Wounds->Urgent(); break;
    case 5: Weapons->NextWeapon(); break;
    case 6: case 7: case 8: Weapons->SelectSlot(Action - 6); break;
    case 9: bWantSprint = bDown; break;
    case 10: bTorchOn = bDown; break;
    case 11: if (bTorchOn && ShakeCd <= 0.f) ShakeLamp(); break;
    case 12: Weapons->SetFire(false); Weapons->SetAim(false); bWantSprint = false; UseEnd(); break;
    default: break;
    }
}

void AZPlayerCharacter::SupportTick(float Dt)
{
    if (LanLabel && !IsLocallyControlled())
    {
        if (auto* Local = GetWorld()->GetFirstPlayerController())
        {
            FVector Eye; FRotator View;
            Local->GetPlayerViewPoint(Eye, View);
            LanLabel->SetWorldRotation((Eye - LanLabel->GetComponentLocation()).Rotation());
            const int32 CurrentHP=FMath::CeilToInt(Health);
            if (CurrentHP!=LastAllyHP)
            {
                LastAllyHP=CurrentHP;
                LanLabel->SetText(FText::FromString(FString::Printf(TEXT("ÉQUIPE · %d PV"),CurrentHP)));
            }
        }
    }
    if (HasAuthority() && !IsAlive() && DeadT<0.f)
    {
        LanReturn+=Dt;
        if (LanReturn>=5.f)
        {
            for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
            {
                auto* Ally=It->Get() ? Cast<AZPlayerCharacter>(It->Get()->GetPawn()) : nullptr;
                if (!Ally || Ally==this || !Ally->IsAlive()) continue;
                const FVector Center=Ally->GetActorLocation();
                const FVector Side=Ally->GetActorRightVector()*95.;
                if (!TeleportTo(Center+Side,Ally->GetActorRotation())) TeleportTo(Center-Side,Ally->GetActorRotation());
                break;
            }
            Wounds->Reset();
            Health=HealthMax*0.5f;
            LanReturn=0.f;
            GetCharacterMovement()->SetMovementMode(MOVE_Walking);
            ForceNetUpdate();
        }
        return;
    }
    if (HasAuthority() && IsLocallyControlled()) return;
    if (!HasAuthority() && !IsLocallyControlled()) return;
    LanCountdown -= Dt;
    if (LanCountdown > 0) return;
    LanCountdown = 0.1f;
    auto* WorldState = UZMondeSubsystem::Get(this);
    if (!WorldState) return;
    if (HasAuthority())
    {
        if (WorldState->OpenDoors.Num() != LanDoors.Num()) LanDoors = WorldState->OpenDoors.Array();
        MirrorDuo();
    }
    else
    {
        ApplyDuo();
        for (FName Key : LanDoors)
            if (auto* Door = WorldState->FindDoor(Key); Door && !Door->bOpen)
            {
                if (Door->bSecret) Door->Reveal(true);
                Door->Open();
            }
    }
}

void AZPlayerCharacter::UnPossessed()
{
    if (GetNetMode()==NM_ListenServer && Controller && !Controller->IsLocalController())
        if (auto* Save=UZSaveSubsystem::Get(this)) Save->RememberGuest(this);
    Super::UnPossessed();
}
