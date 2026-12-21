#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "Monde/ZInteractable.h"
#include "Joueur/ZDuo.h"
#include "ZPlayerCharacter.generated.h"

class UCameraComponent;
class USpotLightComponent;
class UInputMappingContext;
class UInputAction;
class UZWeaponComponent;
struct FInputActionValue;

/**
 * Le joueur : regard, marche 4,2 m/s, sprint 6,4 m/s limité par l'endurance
 * (8 s de course, 7 s pour la refaire), saut, lampe torche à piles (6 min de 100 à 0 %).
 *
 * Les touches sont créées dans le code (Enhanced Input), sans asset à fabriquer dans l'éditeur :
 * ZQSD et WASD, souris, Maj (sprint ; à la lunette : retenir son souffle), Espace (saut), F (lampe), T (secouer la
 * lampe) ; manette : sticks, A (saut), L3 (sprint / souffle), croix haut (lampe), croix gauche (secouer).
 * Demande du propriétaire (18 décembre 2026, reprise ici) : la caméra ne tremble jamais (ni secousse, ni balancement
 * de la marche, ni respiration) ; seuls le recul et la chute à la mort la font bouger. L'arme, elle, suit le pas.
 * Armes (lot U3, UZWeaponComponent) : clic gauche / RT tir, clic droit / LT visée, R / X recharger (maintenu :
 * garnir les chargeurs), molette / Y arme suivante, 1-2-3 emplacements.
 * Sac (lot U5) : Tab / I. Blessures (lot U6, UZWoundsComponent) : H / croix bas soigne le plus urgent.
 * Utiliser (lot U7) : E / X de la manette devant une porte, un meuble à fouiller, une arme, un document (X recharge
 * quand il n'y a rien devant soi) ; certaines actions se maintiennent (fouille, pied-de-biche, pince).
 */
UCLASS()
class ZMBLAND_API AZPlayerCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	AZPlayerCharacter();
    UPROPERTY(Replicated) TArray<FName> LanDoors;
    UPROPERTY(Replicated) FString LanObjective;
    UPROPERTY(Replicated) FZDuo Duo;
    UFUNCTION(Client, Reliable) void ClientNote(const FString& Message, FLinearColor Tint);
    UFUNCTION(Client, Reliable) void ClientPage(FName Id, const FString& Head, const FString& Body);
    UFUNCTION(Client, Reliable) void ClientTrade(FName Merchant);
    UFUNCTION(Server, Reliable) void ServerBag(uint8 Request, FName Item, int32 Index, const FString& Key);
    UFUNCTION(Server, Reliable) void ServerTrade(int32 Index);
    UFUNCTION(Client, Reliable) void ClientLine(FName SoundId, const FString& Speaker, const FString& Line, float Duration);
    void MirrorDuo();
    void ApplyDuo();
    bool bSawVictory = false;
    UPROPERTY(Transient) TArray<TObjectPtr<class UStaticMeshComponent>> Nearby;
    void GatherProps();
    void ApplyProps();
    float NextProps = 0.f;
    float NextTrade = 0.f;
    int32 LastAllyHP = -1;
    TWeakObjectPtr<class AZTroc> Trader;
    TWeakObjectPtr<AActor> ActivePhone;
    UFUNCTION(Client, Unreliable) void ClientSound(FName SoundId, FVector Where, float Db, float Pitch);
    UPROPERTY(Transient) TObjectPtr<class UZTrocWidget> TradeUI;
    UFUNCTION(Server, Reliable) void ServerSupport(uint8 Action, bool bDown);
    void SupportTick(float Dt);
    float LanCountdown = 0.f;
    float LanReturn = 0.f;
    UPROPERTY(Transient) TObjectPtr<class UTextRenderComponent> LanLabel;
    virtual void GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const override;
    virtual void UnPossessed() override;

	virtual void Tick(float DeltaSeconds) override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;
	virtual float TakeDamage(float Damage, const FDamageEvent& DamageEvent, AController* EventInstigator, AActor* DamageCauser) override;

	UFUNCTION(BlueprintPure, Category = "ZMB") bool IsAlive() const { return Health > 0.f; }

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "ZMB")
	TObjectPtr<UCameraComponent> Camera;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "ZMB")
	TObjectPtr<USpotLightComponent> Torch;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "ZMB")
	TObjectPtr<UZWeaponComponent> Weapons;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "ZMB")
	TObjectPtr<class UZInventoryComponent> Sac;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "ZMB")
	TObjectPtr<class UZWoundsComponent> Wounds;

	/** Refait les touches du clavier d'après les Options (lot U10d), tout de suite. */
	void RebuildKeys();

	/** Ouvre / ferme l'écran du sac (Tab, I, bouton Vue de la manette). */
	void ToggleSac();
	class UZSacWidget* GetSacWidget() const { return SacWidget; }

	// Réglages du joueur (mètres -> centimètres).
	UPROPERTY(EditAnywhere, Category = "ZMB|Deplacement") float WalkSpeed = 420.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Deplacement") float SprintSpeed = 640.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Deplacement") float EyeHeight = 162.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Deplacement") float HipFov = 75.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Endurance") float StaminaRun = 8.f;   // s de sprint, endurance pleine
	UPROPERTY(EditAnywhere, Category = "ZMB|Endurance") float StaminaBack = 7.f;  // s pour la refaire en marchant
	UPROPERTY(EditAnywhere, Category = "ZMB|Endurance") float HoldMax = 4.f;      // souffle retenu à la lunette
	UPROPERTY(EditAnywhere, Category = "ZMB|Lampe") float BatterySeconds = 360.f;
	UPROPERTY(EditAnywhere, Category = "ZMB|Lampe") float TorchIntensity = 660.f; // candelas

	UPROPERTY(EditAnywhere, Category = "ZMB|Vie") float HealthMax = 100.f;
	UPROPERTY(Replicated, BlueprintReadOnly, SaveGame, Category = "ZMB") float Health = 100.f;
	UPROPERTY(Replicated, BlueprintReadOnly, Category = "ZMB") float Stamina = 1.f;   // 0..1
	UPROPERTY(Replicated, BlueprintReadOnly, Category = "ZMB") float Battery = 1.f;   // 0..1
	UPROPERTY(Replicated, BlueprintReadOnly, Category = "ZMB") bool bTorchOn = true;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") bool bSprinting = false;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float Puff = 0.f;      // essoufflement ressenti 0..1
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float HeldBreath = 0.f; // s de souffle retenu
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float LastHurt = -99.f; // pour le voile rouge du HUD

	/** Lampe secouée (T) : les piles se recalent, elle repart un moment. */
	void ShakeLamp();
	/** Tremblement de la visée (degrés) après une course ; presque rien en retenant son souffle. */
	FVector2D AimSway() const;
	/** Trousse de soin : rend 55 % de la vie en 1,4 s ; faux si on n'en a pas besoin (ou déjà en cours). */
	bool UseMed();
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float HealLeft = 0.f;

	/** Piles trouvées : +pct % ; faux si la lampe est déjà pleine. */
	bool AddBattery(float Pct);

	/** Message au milieu de l'écran (HUD). */
	void Say(const FString& Text, FLinearColor Color = FLinearColor(0.91f, 0.85f, 0.66f));
	/**
	 * Une trouvaille de fouille : munitions, piles, trousse, bandage, attelle, dose, bien à troquer, bouteille, brique.
	 * Vrai si on l'a prise ; Msg dit ce qu'on a eu (ou « SAC PLEIN… »).
	 */
	bool GiveLoot(FName Kind, FString& Msg);

	/** Ce qu'on a devant soi pour E (HUD : la ligne d'aide, la barre de maintien). */
	AActor* UseTarget() const { return Target.Get(); }
	const FZPrompt& UsePrompt() const { return TargetPrompt; }
	/** 0..1 pendant une action maintenue, < 0 sinon. */
	float HoldProgress() const { return HoldT >= 0.f && TargetPrompt.Hold > 0.f ? FMath::Clamp(HoldT / TargetPrompt.Hold, 0.f, 1.f) : -1.f; }
	/** La dernière entrée utilisée était la manette (pour écrire « X » au lieu de « E »). */
	bool bPad = false;

	/** Place le joueur au point (x, z) du repère carte avec son yaw (radians). */
	void PlaceAtMap(double X, double Z, double YawRad, double Y = 0.0);
	/** Une nuit au refuge (AZRefuge) : le souffle revient. */
	void Rested() { Stamina = 1.f; bExhausted = false; }

protected:
	virtual void BeginPlay() override;
	virtual void PossessedBy(AController* NewController) override;
	virtual void Landed(const FHitResult& Hit) override;

private:
	float StressAudio = 0.f;
	float ProchaineMenace = 0.f;
	float MenaceMetres = 14.f;
	void BuildInput();
	void BuildMapping();
	void OnMoveForward(const FInputActionValue& V);
	void OnMoveRight(const FInputActionValue& V);
	void OnLook(const FInputActionValue& V);
	void OnLookPad(const FInputActionValue& V);
	void OnPause(const FInputActionValue& V);
	void OnSprintStart(const FInputActionValue& V);
	void OnSprintStop(const FInputActionValue& V);
	void OnJump(const FInputActionValue& V);
	void OnTorch(const FInputActionValue& V);
	void OnShakeLamp(const FInputActionValue& V);
	void OnSac(const FInputActionValue& V);
	void OnLancer(const FInputActionValue& V);
	void OnHeal(const FInputActionValue& V);
	void OnFireStart(const FInputActionValue& V);
	void OnFireStop(const FInputActionValue& V);
	void OnAimStart(const FInputActionValue& V);
	void OnAimStop(const FInputActionValue& V);
	void OnReloadStart(const FInputActionValue& V);
	void OnReloadStop(const FInputActionValue& V);
	void OnNextWeapon(const FInputActionValue& V);
	void OnSlot1(const FInputActionValue& V);
	void OnSlot2(const FInputActionValue& V);
	void OnSlot3(const FInputActionValue& V);
	void OnUseStart(const FInputActionValue& V);
	void OnUseStop(const FInputActionValue& V);
	void OnPadXStart(const FInputActionValue& V);
	void OnPadXStop(const FInputActionValue& V);
	friend class AZCaptures;
	void TickUse(float Dt);
	void UseBegin();
	void UseEnd();
	void Die();
	void BindHud();
	void TickStamina(float Dt);
	void TickTorch(float Dt);
	void TickSteps(float Dt);
	void ReleaseBreath();
	void Snd(FName Name, float Db, float Pitch = 1.f);
	bool Enclosed() const;

	UPROPERTY(Transient) TObjectPtr<UInputMappingContext> Mapping;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActForward;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActRight;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActLook;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActLookPad;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActSprint;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActJump;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActTorch;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActShake;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActSac;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActLancer;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActHeal;
	UPROPERTY(Transient) TObjectPtr<class UZSacWidget> SacWidget;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActFire;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActAim;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActReload;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActNext;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActSlot1;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActSlot2;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActSlot3;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActUse;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActPadX;
	UPROPERTY(Transient) TObjectPtr<UInputAction> ActPause;

	TWeakObjectPtr<AActor> Target;     // la chose qu'on utiliserait avec E
	FZPrompt TargetPrompt;
	TWeakObjectPtr<AActor> HoldOn;
    FString HoldIntent;     // action maintenue en cours sur cette chose
	float HoldT = -1.f;
	bool bPadXUse = false;             // X de la manette pressé pour utiliser (pas pour recharger)
	float LootMsgCd = 0.f;

	bool bWantSprint = false;
	bool bExhausted = false;   // endurance vidée : pas de sprint avant 35 %
	float MoveInput = 0.f;     // avance demandée cette image (le sprint ne compte qu'en avançant)
	float StamWait = 0.f;      // l'endurance ne remonte que 0,6 s après la course
	float HoldCool = 0.f;      // souffle relâché : il faut le reprendre avant de le retenir encore
	float BreathT = 0.f;       // prochain souffle qu'on entend
	int32 CalmLeft = 0;        // souffles calmes après une course
	float ShakeBoost = 0.f;    // lampe secouée : elle repart un moment
	float ShakeCd = 0.f;
	float TorchK = 1.f;
	float TorchNear = 1.f;
	float Bob = 0.f;
	float HeartT = 0.f;
	float DeadT = -1.f;
	bool bDeathHandled = false;   // l'écran de fin est montré (une fois)
};
