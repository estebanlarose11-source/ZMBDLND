#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "ZAudioSubsystem.generated.h"

class USoundBase;
class USoundAttenuation;

/**
 * Les sons du jeu (port de scripts/sfx.gd). Les sons sont ceux fabriqués par godot/tools/sfx.py, importés dans
 * /Game/ZMB/Sons par Content/Python/zmb_import_sons.py (un asset par fichier : « step_0 », « step_1 »…).
 * Comme dans Godot, « step_0 », « step_1 »… forment le groupe « step » : Play("step") en joue un au hasard
 * (jamais deux fois de suite le même).
 *  - Play : son « dans la tête » (arme, souffle, interface), volume en dB comme dans sfx.gd ;
 *  - PlayAt : son placé dans le monde (atténuation 4 m -> 60 m, étouffé derrière un mur) ;
 *  - Shot : tir d'une arme (volume par arme, SHOT_DB) ;
 *  - Reload : bruits du rechargement placés dans sa durée ; changer d'arme les coupe (CancelReload).
 * Ambiances, musique et réverbération par lieu : lot U11.
 */
UCLASS()
class ZMBLAND_API UZAudioSubsystem : public UTickableWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Tick(float DeltaTime) override;
	virtual TStatId GetStatId() const override;

	static UZAudioSubsystem* Get(const UObject* WorldContext);

	void Play(FName Name, float Db = 0.f, float Pitch = 1.f);
	void PlayAt(FName Name, const FVector& Where, float Db = 0.f, float Pitch = 1.f);
	void Shot(FName WeaponId);
	void Reload(FName WeaponId, float Duration);
	void CancelReload() { ++RelToken; }

	/** Le son existe-t-il (au moins une version) ? */
	bool Has(FName Name);

private:
	USoundBase* Pick(FName Name);
	void Scan();

	bool bScanned = false;
	TMap<FName, TArray<FSoftObjectPath>> Groups;
	TMap<FName, TArray<TObjectPtr<USoundBase>>> Loaded;
	TMap<FName, int32> Last;
	TSet<FName> Missing;

	struct FQueued { float At; FName Name; float Db; int32 Token; };
	TArray<FQueued> Queue;
	int32 RelToken = 0;
	float Clock = 0.f;

	UPROPERTY(Transient) TObjectPtr<USoundAttenuation> Attenuation;
	UPROPERTY(Transient) TArray<TObjectPtr<USoundBase>> Keep;
};
