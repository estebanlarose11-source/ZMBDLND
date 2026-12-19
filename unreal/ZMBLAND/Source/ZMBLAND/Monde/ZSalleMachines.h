#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZSalleMachines.generated.h"

class UAudioComponent;
class UMaterialInstanceDynamic;
class USpotLightComponent;
class UStaticMeshComponent;

/**
 * Une des 3 vannes de purge rouges de la salle des machines (lot U8c, act2.gd). La conduite et le support sont dans
 * le décor ; le volant (retiré du décor par unreal/Outils/retirer_mobiles_carte.py) et la lampe témoin sont ici.
 * E à moins de 1,7 m : le volant fait deux tours, la vapeur siffle, la lampe passe au vert. Les 3 ouvertes : la turbine
 * démarre (AZSalleMachines). État : bits de UZProgressionSubsystem::Valves.
 */
UCLASS()
class ZMBLAND_API AZVanne : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZVanne();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void Tick(float Dt) override;

	/** Numéro (0..2), place contre le mur et normale vers la salle (repère carte). */
	void Setup(int32 InIndex, const FVector2D& At, const FVector2D& N);
	bool IsOpen() const;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;

	TFunction<void(int32)> OnOpened;

private:
	int32 Index = 0;
	FVector2D UseAt = FVector2D::ZeroVector;    // devant la vanne (0,9 m), là où l'on se tient
	float Anim = 0.f;                           // 0 fermée, montée jusqu'à 1 (deux tours en 1,4 s)
	UPROPERTY() TObjectPtr<USceneComponent> Wheel;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Lamp;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LampRed;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LampGreen;
};

/**
 * La salle des machines (lot U8c, act2.gd) : les 3 vannes, la turbine et le grand portail. Les 3 vannes ouvertes, la
 * turbine monte en pression pendant 60 s (volant d'inertie de plus en plus rapide, aiguilles des manomètres, gyrophares
 * rouges, sifflement qui monte) et son bruit attire les infectés du complexe : il faut tenir. Puis le grand portail
 * s'ouvre sur la ville (AZDoor « portail »). La première sortie en ville est notée (UZProgressionSubsystem::bCitySeen).
 */
UCLASS()
class ZMBLAND_API AZSalleMachines : public AActor
{
	GENERATED_BODY()

public:
	AZSalleMachines();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;

	static constexpr float Hold = 60.f;

private:
	void Opened(int32 I);
	void Start();
	void Done(bool bInstant);
	void Beacons(int32 State);           // 0 éteints, 1 rouges qui tournent, 2 verts

	UPROPERTY(Transient) TArray<TObjectPtr<AZVanne>> Vannes;
	UPROPERTY() TObjectPtr<USceneComponent> Flywheel;
	UPROPERTY(Transient) TArray<TObjectPtr<USceneComponent>> Needles;
	UPROPERTY(Transient) TArray<TObjectPtr<USceneComponent>> BeaconHeads;
	UPROPERTY(Transient) TArray<TObjectPtr<USpotLightComponent>> BeaconLights;
	UPROPERTY(Transient) TArray<TObjectPtr<UStaticMeshComponent>> BeaconBulbs;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> BulbRed;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> BulbGreen;
	UPROPERTY(Transient) TObjectPtr<UAudioComponent> TurbSnd;
	float SpikeT = 0.f;
};
