#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "Armes/ZWeaponTypes.h"
#include "ZWeaponComponent.generated.h"

class UCameraComponent;
class UStaticMeshComponent;
class UPointLightComponent;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_ThreeParams(FZOnNoise, FVector, Where, float, RangeMeters, FName, Kind);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FZOnSay, const FString&, Text, FLinearColor, Color);

/**
 * Les armes du joueur (refonte H5) :
 *  - chargeurs : on recharge avec le chargeur de rechange le plus plein ; un chargeur entamé qu'on retire tombe par
 *    terre (à ramasser), un vide reste dans la poche ; R maintenu = garnir les chargeurs une cartouche à la fois
 *    (0,34 s) avec les cartouches en vrac du sac ; fusil à pompe : cartouche par cartouche ;
 *  - usure à chaque tir ; enrayement (plus fréquent sur une arme usée), R pour désenrayer (une cartouche perdue) ;
 *  - tir : balles qui traversent (pen), dispersion à la hanche / en visée (1re balle au centre en visée), dégâts qui
 *    baissent au-delà de la portée, plus à la tête ; recul qui monte et revient seul ;
 *  - 2 armes longues + 1 arme de poing.
 * Le bruit de chaque tir est signalé (OnNoise + perception auditive d'Unreal) : les zombies l'entendent (lot U4).
 */
UCLASS(ClassGroup = (ZMB), meta = (BlueprintSpawnableComponent))
class ZMBLAND_API UZWeaponComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UZWeaponComponent();
    virtual void GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const override;

	virtual void BeginPlay() override;
	virtual void TickComponent(float Dt, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	/** La caméra d'où partent les balles (le joueur la donne). */
	void Init(UCameraComponent* InCamera);

	// --- entrées
	void SetFire(bool bDown);
    UFUNCTION(NetMulticast, Unreliable) void ClientShot(FName WeaponId);
	void SetAim(bool bDown);
	void ReloadInput(bool bDown);
	void NextWeapon();
	void SelectSlot(int32 Index);

	// --- état
	UPROPERTY(Replicated, BlueprintReadOnly, SaveGame, Category = "ZMB") TArray<FZGun> Guns;
	UPROPERTY(Replicated, BlueprintReadOnly, SaveGame, Category = "ZMB") int32 Cur = 0;
	/** Cartouches en vrac dans le sac, par calibre (le sac limitera la place au lot U5). */
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") TMap<FName, int32> Ammo;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float AdsK = 0.f;          // 0 hanche -> 1 visée
	UPROPERTY(Replicated, BlueprintReadOnly, Category = "ZMB") float ReloadT = 0.f;       // reste du rechargement
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") bool bGarnish = false;

	// --- donnés par le joueur chaque image
	float BobX = 0.f;              // balancement de la marche (m), l'arme suit le pas
	float BobY = 0.f;
	bool bNoAds = false;           // en sprint : pas de visée
	float HipFov = 75.f;

	UPROPERTY(BlueprintAssignable, Category = "ZMB") FZOnNoise OnNoise;
	UPROPERTY(BlueprintAssignable, Category = "ZMB") FZOnSay OnSay;

	const FZWeaponDef* Def(FName Id) const { return Defs.Find(Id); }
	FZGun* Gun() { return Guns.IsValidIndex(Cur) ? &Guns[Cur] : nullptr; }
	const FZGun* Gun() const { return Guns.IsValidIndex(Cur) ? &Guns[Cur] : nullptr; }
	const FZWeaponDef* CurDef() const { const FZGun* G = Gun(); return G ? Defs.Find(G->Id) : nullptr; }

	/** Une arme neuve : chargeur plein + chargeurs de départ (armes.json « start »). */
	FZGun NewGun(FName Id, int32 Mag = -1, float Wear = 0.f) const;
	/** Prendre une arme (trouvée sur un corps, dans une caisse) ; une qu'on a déjà : on prend son chargeur. */
	void TakeGun(FName Id, const FZGun* Found = nullptr);
	int32 Spare(const FZGun& G) const;
	int32 Loose(FName Cal) const { const int32* N = Ammo.Find(Cal); return N ? *N : 0; }
	bool CanReload(const FZGun& G) const;
	/** Ligne d'état sous les munitions (« 2 CHARGEURS · 18 EN VRAC · ARME USÉE », « ENRAYÉE · R… »). */
	FString Status() const;
	/** Entretien (kit) : l'arme retrouve l'essentiel de son état. */
	bool Maintain(int32 Index);
	/** Poser une arme (écran du sac) ; faux si c'est la dernière. Found reçoit l'arme posée (à reprendre : lot U7). */
	bool DropGun(int32 Index, FZGun* Found = nullptr);

	/** L'emplacement qu'une arme prendrait (2 longues + 1 de poing) s'il est déjà pris, sinon -1. */
	int32 ReplacedSlot(FName Id) const { return Replaced(Id); }
	/** Manque-t-on de munitions ? 0 plein, 1 presque vide (l'arme en main compte plus). */
	float Hunger() const;

	/** Chance d'enrayement d'un tir pour une arme (pour les vérifications). */
	static float JamChance(const FZWeaponDef& W, float Wear) { return W.Fiab * (0.0004f + 0.025f * FMath::Pow(Wear, 2.2f)); }

private:
	void LoadDefs();
	int32 BestMag(const FZGun& G) const;
	int32 GarnishTarget(const FZGun& G) const;
	int32 Replaced(FName Id) const;
	void StartReload();
	void EndReload();
	void TickGarnish(float Dt);
	void Fire(const FZWeaponDef& W, FZGun& G);
	void WearShot(const FZWeaponDef& W, FZGun& G);
	float SpreadNow(const FZWeaponDef& W) const;
	void DropMag(FName Id, int32 Rounds);
	void Snd(FName Name, float Db, float Pitch = 1.f);
	void Say(const FString& Text, const FLinearColor& Color) { OnSay.Broadcast(Text, Color); }
	void UpdateViewModel(float Dt);

	TMap<FName, FZWeaponDef> Defs;

	UPROPERTY(Transient) TObjectPtr<UCameraComponent> Camera;
	UPROPERTY(Transient) TObjectPtr<UStaticMeshComponent> ViewModel;
	FName DisplayedGun;
	UPROPERTY(Transient) TObjectPtr<class USkeletalMeshComponent> Hands;
	UPROPERTY(Transient) TObjectPtr<class UAnimSequence> ReloadClip;
	UPROPERTY(Transient) TObjectPtr<class UAnimSequence> ShotClip;
	UPROPERTY(Transient) TObjectPtr<class UAnimSequence> Gesture;
	float ShotElapsed = 1.f;
	float ViewLength = 21.f;
	float ReachAction = 0.f;
	float SprintPose = 0.f;
	float Shoulder = 0.f;
	UPROPERTY(Transient) TObjectPtr<UPointLightComponent> MuzzleLight;

	bool bFireDown = false;
	bool bFirePressed = false;     // front montant (coup par coup)
	bool bAimDown = false;
	float HoldR = -1.f;            // depuis quand R est tenu (-1 relâché, -2 déjà utilisé)
	bool bRDown = false;
	float GarnT = 0.f;
	float ReloadDur = 0.f;
	FName RelKind;                 // mag | tube | jam
	float SwapT = 0.f;
	int32 SwapTo = -1;
	float NextShot = 0.f;
	float RechargeCellule=0.f;
	float LastFire = -9.f;
	float AutoReload = -1.f;
	float RecoilPitch = 0.f;       // degrés de visée montés par le recul (reviennent seuls)
	float RecoilYaw = 0.f;
	float SpreadBoost = 0.f;
	float FlashT = 0.f;
	float Kick = 0.f;
	UPROPERTY(Transient) TObjectPtr<class UInstancedStaticMeshComponent> ImpactsFixes;
	int32 IndexImpact = 0;
	void MarquerSurface(const FHitResult& H);
};
