#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "Zombies/ZFurtivite.h"
#include "ZZombie.generated.h"

class UStaticMeshComponent;
class UAnimSequenceBase;

/** Une place de population.json (repère carte, voir ZCoord.h). */
USTRUCT(BlueprintType)
struct FZZombieSpawn
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadWrite, Category = "ZMB") double X = 0.0;     // mètres, repère carte
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") double Y = 0.0;
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") double Z = 0.0;
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") double Yaw = 0.0;   // radians, repère carte
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") FName Type = "civil";
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") FName Kind = "walk"; // walk | jog | run
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") float Speed = 1.2f;  // m/s
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") float Hp = 180.f;
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") float DmgK = 1.f;
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") float Height = 1.8f; // m (ZTYPES « h »)
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") float Radius = 0.26f;
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") bool bBrute = false;
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") bool bSlow = false;  // combinaison étanche : ne court jamais
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") FName Pose;          // « » | mur | endormi
	UPROPERTY(BlueprintReadWrite, Category = "ZMB") FString Quartier;
	FName Variante;
	int32 Rang=0;
};

UENUM(BlueprintType)
enum class EZZombieState : uint8
{
	Erre,      // il traîne (pas encore vu le joueur) ; avec AlertT > 0 : il va voir un bruit
	Endormi,   // debout, immobile, jusqu'à ce qu'on le réveille
	Chasse,
	Attaque,
	Mort
};

/**
 * Un zombie (avec la population fixe H8) :
 *  - il erre autour de sa place (petits trajets, longues pauses) ou reste tourné vers un mur, ou dort debout ;
 *  - il voit le joueur dans un cône de ±60° jusqu'à 13 m (×1,7 si la lampe est allumée), mur entre eux = rien ;
 *  - il entend les bruits (UZPopulationSubsystem::Noise : tirs, pas, cris) et va voir ; un tir tout près : il chasse ;
 *  - il chasse par le navmesh, frappe de près (le coup porte au milieu du geste) ;
 *  - sous les balles : il bronche, titube après un gros coup (animation « coup »), boite si on vise les jambes, et
 *    s'effondre puis rampe quand elles sont brisées (« chute », « ramper ») ;
 *  - il frappe (« attack ») ou agrippe (« saisie », plus lent) ; près d'un corps, il peut être penché dessus à manger
 *    (« devorer », pose « repas » : il remarque moins ce qui l'entoure) ;
 *  - à la mort : ragdoll (si le modèle a son physics asset), sinon il bascule ; le corps reste 25 s.
 * Modèle : registre « zombies3d/<type> » (squelette) et animations « zombies3d/<type>/anim_<clé> » (sinon
 * « zombies3d/anim_<clé> ») : idle, walk, run, attack, death, coup, saisie, chute, ramper, devorer — chacune peut
 * manquer (zmb_import_zombies.py les importe) ; sans modèle : un repère gris de sa taille (ASSETS-UE5.md).
 */
UCLASS()
class ZMBLAND_API AZZombie : public ACharacter
{
	GENERATED_BODY()

public:
	AZZombie();
    virtual void GetLifetimeReplicatedProps(TArray<FLifetimeProperty>& OutLifetimeProps) const override;

	/** À appeler avant FinishSpawning (UZPopulationSubsystem). */
	void Setup(const FZZombieSpawn& S, float BaseDamage);

	virtual void Tick(float Dt) override;
	virtual float TakeDamage(float Damage, const FDamageEvent& DamageEvent, AController* EventInstigator, AActor* DamageCauser) override;

	/** Un bruit à Wd m (distance de marche estimée), de portée Range m. */
	void Hear(const FVector& Where, float Wd, float Range, FName Kind);
	/** Réveil (endormi) dans Delay s. */
	void Wake(float Delay);
	/** Il a vu le joueur : il chasse tout de suite (zombies posés par une quête). */
	void Hunt() { Spot(); }

	UFUNCTION(BlueprintPure, Category = "ZMB") bool IsDead() const { return State == EZZombieState::Mort; }
	UFUNCTION(BlueprintPure, Category = "ZMB") bool IsCalm() const { return State == EZZombieState::Erre || State == EZZombieState::Endormi; }

	UPROPERTY(Replicated, BlueprintReadOnly, Category = "ZMB") EZZombieState State = EZZombieState::Erre;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float Hp = 180.f;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float MaxHp = 180.f;
	UPROPERTY(Replicated, BlueprintReadOnly, Category = "ZMB") FZZombieSpawn Spawn;

protected:
	virtual void BeginPlay() override;

private:
	void TickErre(float Dt, float D, const FVector& ToPlayer);
	void TickChasse(float Dt, float D, const FVector& ToPlayer);
	void TickMort(float Dt);
	void Spot();
	void Alert(const FVector& Where, float Dur);
	bool LibreVers(const APawn* Cible) const;
	bool EclairePar(const APawn* Cible) const;
	ZFurtivite::FSuivi Suivi;
	FVector DerniereVue = FVector::ZeroVector;
	float ControleVue = 0.f;
	bool ContactVisuel = false;
	bool Sees(float D, const FVector& ToPlayer) const;
	void MoveTo(const FVector& Target, float SpeedMs, float Dt);
	void FaceYaw(float WantDeg, float Rate, float Dt);
	void Die(bool bHead, const FVector& Dir, const FHitResult* Hit);
	void Voice(FName Name, float Db = 0.f);
	void PlayAnim(FName Key, bool bLoop, float Rate = 1.f);
	/** Une animation jouée une fois en Dur s (coup reçu, chute) ; la marche ne la coupe pas avant la fin. Faux si absente. */
	bool PlayOnce(FName Key, float Dur);
	/** Jambes brisées : il s'effondre, puis rampe (si le modèle a les animations « chute » et « ramper »). */
	void StartCrawl();
	void EndFall();
	FName ClipMort() const;
	float Scale() const { return Spawn.Height / 1.8f; }
	APawn* Player() const;

	UPROPERTY(Transient) TObjectPtr<UStaticMeshComponent> Placeholder;
	UPROPERTY(Transient) TMap<FName, TObjectPtr<UAnimSequenceBase>> Anims;
	FName CurAnim;
	bool bHasSkeleton = false;

	float BaseDamage = 28.f;
	float T = 0.f;
	float LookT = 0.f;
	float GroanT = 2.f;
	float CriPret=0.f;
	float ProchaineToux=0.f;
	float RotationChoc = 0.f;
	float HitCd = 0.f;
	float Flinch = 0.f;
	float Atk = 0.f;
	bool bAtkHit = false;
	float AtkAt = 0.6f;      // modèles 3D : le coup porte à 0,6 s
	float AtkLen = 1.15f;
	float Stag = 0.f;
	float StagT = 0.f;
	float StagDur = 0.7f;
	float StagCd = 0.f;
	FVector StagDir = FVector::ZeroVector;
	float StagSide = 1.f;
	TMap<FName, float> ImpactsMembres;
	bool BrasPerdu = false;
	float LegDmg = 0.f;
	bool bLame = false;
	bool bCrawl = false;     // il rampe (jambes brisées)
	float FallT = -1.f;      // > 0 : il est en train de s'effondrer
	float LockT = 0.f;       // > 0 : une animation jouée une fois (coup reçu, chute) n'est pas finie
	float CurAtkLen = 1.15f; // le geste en cours : coup (AtkLen) ou saisie, plus lente
	float CurAtkAt = 0.6f;
	float CurAtkK = 1.f;
	bool bEatChecked = false;
	FVector EatAt = FVector::ZeroVector;   // pose « repas » : le corps sur lequel il est penché
	float ZStep = 0.f;
	float GaitPhase = 0.f;
	float SmoothedSpeed = 0.f;
	float StrideScale = 1.f;
	float SideStep = 0.f;
	float WakeT = -1.f;
	float DeadT = -1.f;
	float FallSign = 1.f;

	// errer
	FVector Home = FVector::ZeroVector;
	FVector ErreTo = FVector::ZeroVector;
	float ErreWait = 0.f;
	float ErreGo = 0.f;
	FVector AlertP = FVector::ZeroVector;
	float AlertT = 0.f;

	// chemin (navmesh)
	TArray<FVector> Path;
	int32 PathI = 0;
	float RepathT = 0.f;
	FVector PathGoal = FVector(FLT_MAX);
	float StuckT = 0.f;
	FVector LastPos = FVector::ZeroVector;
};
