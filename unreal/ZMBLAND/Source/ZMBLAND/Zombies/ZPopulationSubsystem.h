#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "ZPopulationSubsystem.generated.h"

class AZZombie;

/**
 * La population fixe des zombies (H8, lot U4) : plus de vagues ni de menace affichée. Au lancement de la partie,
 * les zombies de Content/Data/population.json (tirés de la version Godot par godot/tools/population_ue5.gd :
 * 89 zombies par quartier, moins nombreux et plus coriaces) sont posés une fois pour toutes. Un zombie tué ne
 * revient pas (la sauvegarde gardera la liste des morts, lot U9).
 * C'est aussi le relais du bruit (port de G.noise) : tirs, pas, cris -> les zombies qui l'entendent vont voir.
 */
UCLASS()
class ZMBLAND_API UZPopulationSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual bool ShouldCreateSubsystem(UObject* Outer) const override;
	virtual void OnWorldBeginPlay(UWorld& World) override;

	static UZPopulationSubsystem* Get(const UObject* WorldContext);

	/** Un bruit de portée Range m (tir 32–45, pas 1–8, cri 9…). Derrière un mur, il porte moins loin. */
	UFUNCTION(BlueprintCallable, Category = "ZMB")
	void Noise(FVector Where, float Range, FName Kind);

	/** Les endormis autour (R m) se réveillent l'un après l'autre. */
	void WakeNear(const FVector& Where, float R);

	void OnDeath(AZZombie* Z, bool bHead);

	UPROPERTY(BlueprintReadOnly, Category = "ZMB") int32 Kills = 0;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") int32 Heads = 0;
	/** Indices (dans population.json) des zombies tués : pour la sauvegarde (U9). */
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") TArray<int32> Dead;

	const TArray<TWeakObjectPtr<AZZombie>>& Zombies() const { return List; }

private:
	void SpawnAll();

	TArray<TWeakObjectPtr<AZZombie>> List;
	TMap<TWeakObjectPtr<AZZombie>, int32> Index;
};
