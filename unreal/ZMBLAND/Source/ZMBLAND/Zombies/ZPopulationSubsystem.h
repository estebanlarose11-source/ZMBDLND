#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "Zombies/ZZombie.h"
#include "Dom/JsonObject.h"
#include "ZPopulationSubsystem.generated.h"


/**
 * La population fixe des zombies (H8, lot U4) : plus de vagues ni de menace affichée. Au lancement de la partie,
 * les zombies de Content/Data/population.json (relevés sur la carte d'origine :
 * 89 zombies par quartier, moins nombreux et plus coriaces) sont posés une fois pour toutes. Un zombie tué ne
 * revient pas (la sauvegarde gardera la liste des morts, lot U9).
 * C'est aussi le relais du bruit : tirs, pas, cris -> les zombies qui l'entendent vont voir.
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

	/**
	 * Un zombie de plus, posé en cours de partie par une quête (lot U8d : le pharmacien, les deux du bureau de la maison
	 * Valcourt, la vague de la machine de synthèse). Taille et rayon viennent de game.json ZTYPES ; il ne compte pas dans
	 * la population fixe (pas dans Dead). bHunt : il chasse tout de suite. Nul si on joue sans zombies.
	 */
	AZZombie* SpawnExtra(FZZombieSpawn S, bool bHunt);
	/** Une place pour un zombie de renfort : sur le navmesh, entre RMin et RMax m du joueur, hors de sa vue. */
	bool PickSpawn(float RMin, float RMax, FVector& Out, bool bBoss=false) const;
	/** Zombies vivants (population et renforts). */
	int32 AliveCount() const;
	bool DisabledForTest() const { return bOff; }


	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") int32 Kills = 0;
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") int32 Heads = 0;

	/** Indices (dans population.json) des zombies tués : pour la sauvegarde (U9). */
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") TArray<int32> Dead;

	const TArray<TWeakObjectPtr<AZZombie>>& Zombies() const { return List; }

private:
	void SpawnAll();
	void ReadTypes();
	AZZombie* SpawnOne(FZZombieSpawn& S, int32 I);

	TSharedPtr<FJsonObject> ZTypes;
	float BaseDamage = 28.f;
	bool bOff = false;

	TArray<TWeakObjectPtr<AZZombie>> List;
	TMap<TWeakObjectPtr<AZZombie>, int32> Index;
};
