#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "ZPlayerCharacter.generated.h"

class UCameraComponent;
class USpotLightComponent;
class UInputMappingContext;
class UInputAction;
struct FInputActionValue;

/**
 * Le joueur (port de scripts/player.gd) : regard, marche 4,2 m/s, sprint 6,4 m/s limité par l'endurance
 * (8 s de course, 7 s pour la refaire), saut, lampe torche à piles (6 min de 100 à 0 %).
 *
 * Les touches sont créées dans le code (Enhanced Input), sans asset à fabriquer dans l'éditeur :
 * ZQSD et WASD, souris, Maj (sprint), Espace (saut), F (lampe) ; manette : sticks, A (saut), L3 (sprint), haut (lampe).
 * Les autres systèmes (armes, sac, blessures, interaction) arrivent aux lots suivants (voir MIGRATION.md).
 */
UCLASS()
class ZMBLAND_API AZPlayerCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	AZPlayerCharacter();

	virtual void Tick(float DeltaSeconds) override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "ZMB")
	TObjectPtr<UCameraComponent> Camera;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "ZMB")
	TObjectPtr<USpotLightComponent> Torch;

	// Réglages repris de player.gd (mètres -> centimètres).
	UPROPERTY(EditAnywhere, Category = "ZMB|Deplacement") float WalkSpeed = 420.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Deplacement") float SprintSpeed = 640.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Deplacement") float EyeHeight = 162.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Deplacement") float HipFov = 75.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Endurance") float StaminaRun = 8.f;   // s de sprint, endurance pleine
	UPROPERTY(EditAnywhere, Category = "ZMB|Endurance") float StaminaBack = 7.f;  // s pour la refaire en marchant
	UPROPERTY(EditAnywhere, Category = "ZMB|Lampe") float BatterySeconds = 360.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Lampe") float TorchIntensity = 2500.f; // candelas

	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float Stamina = 1.f;   // 0..1
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float Battery = 1.f;   // 0..1
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") bool bTorchOn = true;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") bool bSprinting = false;

	/** Place le joueur au point Godot (x, z) avec le yaw Godot (radians). */
	void PlaceAtGodot(double X, double Z, double YawRad);

protected:
	virtual void BeginPlay() override;

private:
	void BuildInput();
	void OnMoveForward(const FInputActionValue& V);
	void OnMoveRight(const FInputActionValue& V);
	void OnLook(const FInputActionValue& V);
	void OnSprintStart(const FInputActionValue& V);
	void OnSprintStop(const FInputActionValue& V);
	void OnJump(const FInputActionValue& V);
	void OnTorch(const FInputActionValue& V);

	UPROPERTY(Transient) TObjectPtr<UInputMappingContext> Mapping;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActForward;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActRight;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActLook;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActLookPad;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActSprint;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActJump;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActTorch;

	bool bWantSprint = false;
	bool bExhausted = false;   // endurance vidée : pas de sprint avant 30 %
	float MoveInput = 0.f;     // avance demandée cette image (le sprint ne compte qu'en avançant)
	float TorchFlicker = 0.f;
};
