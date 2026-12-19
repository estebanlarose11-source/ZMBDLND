#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZQuetesVille.generated.h"

class UMaterialInstanceDynamic;
class UPointLightComponent;
class USpotLightComponent;
class UStaticMeshComponent;
class UTextRenderComponent;
class AZZombie;

/**
 * Les quêtes de la ville (lot U8d, campagne.gd et quetes.gd) : la maison du Dr Henri Valcourt et la glacière du vaccin,
 * le pharmacien et la clé de la réserve, le stabilisant, la machine de synthèse de l'hôpital (tenir 90 s), le plan des
 * égouts du commissariat, l'armurerie (code du survivant), le jerrican de la station et le groupe électrogène du camp,
 * le sas de dépôt du camp médical. L'état est dans UZProgressionSubsystem (sauvegarde : lot U9) ; les objets qui
 * bougent ou s'en vont ont été retirés du décor exporté (unreal/Outils/retirer_quetes_carte.py).
 */

/** Base des choses de quête qu'on utilise avec E : s'inscrit auprès du monde, portée autour d'une place (repère carte). */
UCLASS(Abstract)
class ZMBLAND_API AZQueteActeur : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZQueteActeur();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override { return false; }
	virtual void Interact(AZPlayerCharacter* P) override {}
	virtual bool Marker(FVector& Where) const override;

protected:
	/** Faux : rien à faire ici pour le moment (pas de ligne d'aide). */
	virtual bool Active() const { return true; }

	FVector2D UseAt = FVector2D::ZeroVector;     // là où l'on se tient (repère carte, m : x, z)
	float Reach = 1.5f;
	bool bMarker = false;                        // le petit point pâle de près
	UPROPERTY() TObjectPtr<USceneComponent> Base;
};

/**
 * Un objet de quête qu'on ramasse : « stab » (la mallette isotherme du stabilisant, réserve de la pharmacie), « plan »
 * (le plan des égouts plié en quatre et la clé à béquille de la plaque, commissariat), « jerrican » (station-service),
 * « cle » (la clé de la réserve, lâchée par le pharmacien). Une petite lueur chaude pour qu'on le voie dans le noir.
 */
UCLASS()
class ZMBLAND_API AZObjetQuete : public AZQueteActeur
{
	GENERATED_BODY()

public:
	/** Sorte, place (repère carte, m) et lacet (rad, repère carte). */
	void Setup(FName InKind, const FVector& MapAt, float Yaw);

	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;

protected:
	virtual bool Active() const override;

private:
	void Build();
	FName Kind;
	UPROPERTY() TObjectPtr<UPointLightComponent> Glow;
};

/**
 * Une porte fermée de la ville (batiments.gd, LOCKS) : deux battants de 40 mm sur leurs gonds, béquilles en inox, le
 * nom écrit dessus. « reserve » (pharmacie : la clé du pharmacien) et « armurerie » (commissariat : le code que donne le
 * survivant du gymnase). Ouverte, elle le reste (UZMondeSubsystem::OpenDoors).
 */
UCLASS()
class ZMBLAND_API AZPorteVille : public AZQueteActeur
{
	GENERATED_BODY()

public:
	AZPorteVille();
	virtual void Tick(float Dt) override;

	/**
	 * Id, nom écrit, mur le long de x (sinon de z), position du mur sur l'autre axe, début et fin de l'ouverture (m),
	 * place devant la porte, matière du kit des battants.
	 */
	void Setup(FName InId, const FString& InLabel, bool bAlongX, double Mid, double S0, double S1, const FVector2D& InUseAt, const FString& LeafMat);
	bool IsOpen() const;
	void Open(bool bInstant);

	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;

protected:
	virtual bool Active() const override { return !IsOpen(); }

private:
	FName Id;
	FString Label;
	UPROPERTY(Transient) TArray<TObjectPtr<USceneComponent>> Leaves;
	float Closed[2] = {0.f, 0.f};                // lacet des battants fermés (degrés, Unreal)
	float Opened[2] = {0.f, 0.f};
	float Anim = -1.f;                           // >= 0 : les battants tournent
};

/**
 * La maison du Dr Henri Valcourt (campagne.gd) : en entrant, les deux habitants qui attendaient dans le bureau du fond
 * sortent ; sur le bureau, la glacière médicale (coque blanche, bande bleue, croix rouge, afficheur « +4 °C ») où il a
 * laissé la première dose du vaccin. E : le couvercle se lève, le voyant passe au rouge.
 */
UCLASS()
class ZMBLAND_API AZGlaciere : public AZQueteActeur
{
	GENERATED_BODY()

public:
	AZGlaciere();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;

	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;

protected:
	virtual bool Active() const override;

private:
	void Taken(bool bInstant);
	UPROPERTY() TObjectPtr<USceneComponent> Lid;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Led;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Vial;
	UPROPERTY() TObjectPtr<UPointLightComponent> Light;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LedRed;
	float LidAnim = -1.f;
};

/**
 * La machine de synthèse du labo de l'hôpital (quetes.gd) : on y met la première dose et le stabilisant ; elle tourne
 * 90 s, et son bruit attire les infectés (une vague de renfort arrive) : il faut tenir. Écran, voyant, le flacon fini
 * derrière la vitre. Le cadre et la vitre de l'écran sont dans le décor.
 */
UCLASS()
class ZMBLAND_API AZMachineSynthese : public AZQueteActeur
{
	GENERATED_BODY()

public:
	AZMachineSynthese();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;

	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;

	static constexpr float Duration = 90.f;

protected:
	virtual bool Active() const override;

private:
	void Show();                       // écran, voyant, flacon d'après l'état
	UPROPERTY() TObjectPtr<UTextRenderComponent> Screen;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Led;
	UPROPERTY() TObjectPtr<USceneComponent> VialNode;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LedR;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LedO;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LedG;
	float T = 0.f;
	float WaveT = 0.f;
	int32 WaveLeft = 0;
	float NoiseT = 0.f;
};

/**
 * Le camp médical de l'armée (campagne.gd, quetes.gd) : le sas de dépôt du module blanc (on y dépose le vaccin fini :
 * la dernière bataille commence, lot U13) et le groupe électrogène (le jerrican de la station rallume les 3 projecteurs).
 */
UCLASS()
class ZMBLAND_API AZDepot : public AZQueteActeur
{
	GENERATED_BODY()

public:
	AZDepot();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;

private:
	bool AtHatch(const AZPlayerCharacter* P) const;
	bool AtGene(const AZPlayerCharacter* P) const;
	void Floods(bool bInstant);
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Lamp;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LampGreen;
	UPROPERTY(Transient) TArray<TObjectPtr<USpotLightComponent>> Spots;
	float FloodAnim = -1.f;
};

/**
 * Le chef d'orchestre des quêtes de la ville : pose les acteurs ci-dessus d'après l'état (partie chargée comprise),
 * fait errer le pharmacien en blouse blanche dans le quartier dès que la première dose est prise (il a la clé de la
 * réserve : abattu, il la lâche à côté de lui), note la visite du labo.
 */
UCLASS()
class ZMBLAND_API AZQuetesVille : public AActor
{
	GENERATED_BODY()

public:
	AZQuetesVille();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;

private:
	void SpawnPharmacist();
	void DropKey(const FVector& At);
	AZObjetQuete* Objet(FName Kind, const FVector& MapAt, float Yaw);

	TWeakObjectPtr<AZZombie> Pharmacist;
	float SpawnCd = 0.f;
};
