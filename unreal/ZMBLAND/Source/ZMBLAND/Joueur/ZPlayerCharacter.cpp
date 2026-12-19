#include "Joueur/ZPlayerCharacter.h"
#include "Core/ZCoord.h"
#include "ZMBLAND.h"
#include "Camera/CameraComponent.h"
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

AZPlayerCharacter::AZPlayerCharacter()
{
	PrimaryActorTick.bCanEverTick = true;

	// Capsule : 1,80 m de haut, 0,34 m de rayon (comme le cercle de collision de grid.gd).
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

	// Lampe torche (player.gd) : faisceau chaud de 33°, portée 34 m, ombres.
	Torch = CreateDefaultSubobject<USpotLightComponent>(TEXT("Torch"));
	Torch->SetupAttachment(Camera);
	Torch->SetRelativeLocation(FVector(10.f, 18.f, -14.f));
	Torch->SetIntensityUnits(ELightUnits::Candelas);
	Torch->SetIntensity(TorchIntensity);
	Torch->SetLightColor(FLinearColor(1.f, 0.88f, 0.72f));
	Torch->SetAttenuationRadius(3400.f);
	Torch->SetOuterConeAngle(33.f);
	Torch->SetInnerConeAngle(16.f);
	Torch->SetCastShadows(true);
	Torch->bUseInverseSquaredFalloff = true;
}

void AZPlayerCharacter::BeginPlay()
{
	Super::BeginPlay();
	Torch->SetIntensity(TorchIntensity);
	Camera->SetFieldOfView(HipFov);
}

void AZPlayerCharacter::PlaceAtGodot(double X, double Z, double YawRad)
{
	const FVector At = ZCoord::Ground(X, Z) + FVector(0, 0, GetCapsuleComponent()->GetScaledCapsuleHalfHeight() + 2.0);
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
	Mapping = NewObject<UInputMappingContext>(this, TEXT("IMC_Joueur"));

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

	auto Negated = [this](FEnhancedActionKeyMapping& M)
	{
		M.Modifiers.Add(NewObject<UInputModifierNegate>(this));
	};

	// Clavier AZERTY (ZQSD) et QWERTY (WASD) en même temps.
	Mapping->MapKey(ActForward, EKeys::Z);
	Mapping->MapKey(ActForward, EKeys::W);
	Mapping->MapKey(ActForward, EKeys::Up);
	Negated(Mapping->MapKey(ActForward, EKeys::S));
	Negated(Mapping->MapKey(ActForward, EKeys::Down));
	Mapping->MapKey(ActForward, EKeys::Gamepad_LeftY);

	Mapping->MapKey(ActRight, EKeys::D);
	Mapping->MapKey(ActRight, EKeys::Right);
	Negated(Mapping->MapKey(ActRight, EKeys::Q));
	Negated(Mapping->MapKey(ActRight, EKeys::A));
	Negated(Mapping->MapKey(ActRight, EKeys::Left));
	Mapping->MapKey(ActRight, EKeys::Gamepad_LeftX);

	Mapping->MapKey(ActLook, EKeys::Mouse2D);
	Mapping->MapKey(ActLookPad, EKeys::Gamepad_Right2D);

	Mapping->MapKey(ActSprint, EKeys::LeftShift);
	Mapping->MapKey(ActSprint, EKeys::Gamepad_LeftThumbstick);
	Mapping->MapKey(ActJump, EKeys::SpaceBar);
	Mapping->MapKey(ActJump, EKeys::Gamepad_FaceButton_Bottom);
	Mapping->MapKey(ActTorch, EKeys::F);
	Mapping->MapKey(ActTorch, EKeys::Gamepad_DPad_Up);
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
	EIC->BindAction(ActLookPad, ETriggerEvent::Triggered, this, &AZPlayerCharacter::OnLook);
	EIC->BindAction(ActSprint, ETriggerEvent::Started, this, &AZPlayerCharacter::OnSprintStart);
	EIC->BindAction(ActSprint, ETriggerEvent::Completed, this, &AZPlayerCharacter::OnSprintStop);
	EIC->BindAction(ActJump, ETriggerEvent::Started, this, &AZPlayerCharacter::OnJump);
	EIC->BindAction(ActTorch, ETriggerEvent::Started, this, &AZPlayerCharacter::OnTorch);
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
	const FVector2D L = V.Get<FVector2D>();
	AddControllerYawInput(L.X);
	AddControllerPitchInput(-L.Y);
}

void AZPlayerCharacter::OnSprintStart(const FInputActionValue&) { bWantSprint = true; }
void AZPlayerCharacter::OnSprintStop(const FInputActionValue&) { bWantSprint = false; }
void AZPlayerCharacter::OnJump(const FInputActionValue&) { Jump(); }

void AZPlayerCharacter::OnTorch(const FInputActionValue&)
{
	bTorchOn = !bTorchOn && Battery > 0.f;
}

void AZPlayerCharacter::Tick(float Dt)
{
	Super::Tick(Dt);

	// Endurance : le sprint ne marche qu'en avançant, au sol, et pas quand on est à bout (il faut revenir à 30 %).
	const bool bMoving = GetVelocity().Size2D() > 50.f;
	bSprinting = bWantSprint && !bExhausted && MoveInput > 0.5f && GetCharacterMovement()->IsMovingOnGround();
	if (bSprinting && bMoving)
	{
		Stamina = FMath::Max(0.f, Stamina - Dt / StaminaRun);
		if (Stamina <= 0.f)
		{
			bExhausted = true;
		}
	}
	else
	{
		Stamina = FMath::Min(1.f, Stamina + Dt / StaminaBack * (bMoving ? 1.f : 1.5f));
		if (Stamina >= 0.3f)
		{
			bExhausted = false;
		}
	}
	GetCharacterMovement()->MaxWalkSpeed = bSprinting ? SprintSpeed : WalkSpeed;
	MoveInput = 0.f;

	// Lampe : les piles s'usent allumée, elle faiblit et clignote sous 25 %.
	if (bTorchOn)
	{
		Battery = FMath::Max(0.f, Battery - Dt / BatterySeconds);
		if (Battery <= 0.f)
		{
			bTorchOn = false;
		}
	}
	float K = bTorchOn ? 1.f : 0.f;
	if (bTorchOn && Battery < 0.25f)
	{
		TorchFlicker -= Dt;
		K = 0.45f + 0.55f * (Battery / 0.25f);
		if (TorchFlicker <= 0.f)
		{
			TorchFlicker = FMath::FRandRange(0.4f, 3.f);
		}
		else if (TorchFlicker < 0.12f)
		{
			K *= 0.15f;
		}
	}
	Torch->SetIntensity(TorchIntensity * K);
	Torch->SetVisibility(K > 0.f);
}
