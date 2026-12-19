#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZArmoire.generated.h"

class UPointLightComponent;
class UStaticMeshComponent;

/**
 * Le mur du plan, salle du plan du secteur C (lot U8b, quest.gd) : le panneau « plan d'intervention » et ses 3
 * emplacements (dans le décor). On y pose les pièces trouvées (AZPiece) ; les 3 posées, le courant revient :
 * les néons du secteur C clignotent puis s'allument (2,4 s, relais qui claquent), « COURANT RÉTABLI », puis un pan de
 * mur descend et ouvre le passage secret vers la salle forte (AZDoor « s1 »). Le courant tient les portes
 * needs_power (SECTEUR TECHNIQUE). État : UZMondeSubsystem::Power (0 coupé, 1 revient, 2 rétabli).
 */
UCLASS()
class ZMBLAND_API AZArmoire : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZArmoire();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void Tick(float Dt) override;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;

	static const TArray<FName>& Ids();      // fusible, lampe, bobine (ordre de game.json ITEMS)

private:
	void ShowSocket(int32 I);
	void Lamps(float K, bool bRed);
	int32 Carried() const;

	/** Les néons du secteur C : ceux du décor dans les pièces « power » (veilleuses rouges) et ceux qu'on allume. */
	UPROPERTY(Transient) TArray<TObjectPtr<UPointLightComponent>> Veilleuses;
	TArray<float> VeilleI;
	UPROPERTY(Transient) TArray<TObjectPtr<UPointLightComponent>> Neons;
	UPROPERTY(Transient) TArray<TObjectPtr<USceneComponent>> Sockets;
	FVector WallMap = FVector::ZeroVector;   // centre du mur du plan (repère carte)
	FBox2D PlanRoom = FBox2D(ForceInit);
	float PowerT = 0.f;
	float FlickT = 0.f;
	bool bLit = false;
};
