#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "ZAudioSubsystem.generated.h"

class USoundBase;
class USoundAttenuation;

/**
 * Les sons du jeu. Les sons (synthèse faite pour le jeu) sont dans unreal/Import/Sons, importés dans
 * /Game/ZMB/Sons par Content/Python/zmb_import_sons.py (un asset par fichier : « step_0 », « step_1 »…).
 * « step_0 », « step_1 »… forment le groupe « step » : Play("step") en joue un au hasard
 * (jamais deux fois de suite le même).
 *  - Play : son « dans la tête » (arme, souffle, interface), volume en dB ;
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

	/**
	 * Une voix (radio, interphone) qu'on peut couper : le composant qui la joue, ou nullptr si le son manque.
	 * Réglée par le volume des voix (Options).
	 */
	class UAudioComponent* Voice(FName Name, float Db = 0.f);
	/** Une voix jouée d'un coup (dictaphone) : Play réglé par le volume des voix. */
	void PlayVoice(FName Name, float Db = 0.f);
	/**
	 * Une ambiance « autour de soi » (eau des égouts, tunnel, vent…) qu'on garde : jouée sans atténuation ; son
	 * volume se règle sur le composant, multiplié par AmbK (volume des ambiances des Options).
	 */
	class UAudioComponent* Ambiance(FName Name, float Db = 0.f);
	/** Une ambiance d'un coup placée dans le monde (goutte, grincement) : PlayAt réglé par le volume des ambiances. */
	void PlayAmbAt(FName Name, const FVector& Where, float Db = 0.f);

	/** Un son placé dans le monde qu'on garde (boucle de machine) : volume et hauteur se règlent sur le composant. */
	class UAudioComponent* LoopAt(FName Name, const FVector& Where, float Db = 0.f);

	/** Le son existe-t-il (au moins une version) ? */
	bool Has(FName Name);

private:
	USoundBase* Pick(FName Name);
	void Scan();
	void TickSas(float Dt);
	UPROPERTY(Transient) TObjectPtr<UAudioComponent> Ventilation;
	float SasVolume = 0.f;
	float NextDrip = 7.f;
	float NextVentAttempt = 0.f;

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
