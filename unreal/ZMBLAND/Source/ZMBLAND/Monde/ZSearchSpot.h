#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZSearchSpot.generated.h"

/**
 * Un meuble ou un corps qu'on fouille en maintenant E 1 à 1,5 s (étape 21). Le meuble est dans le
 * décor de la carte ; le corps est un AZCorpse posé ici. Ce qu'on trouve : souvent rien ; des munitions (plus quand on
 * en manque), un bien à troquer, une bouteille ou une brique, des piles, un soin ; à coup sûr le badge ou l'outil qu'on
 * vient chercher, le document rangé là, l'arme de la cache. Les caisses de
 * l'armée cadenassées : la pince coupante d'abord. Repère : un point pâle, seulement à moins de 2,5 m.
 */
UCLASS()
class ZMBLAND_API AZSearchSpot : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZSearchSpot();
	virtual void Tick(float Dt) override;
	UPROPERTY() TObjectPtr<USceneComponent> Battant;
	TWeakObjectPtr<AZPlayerCharacter> Fouilleur;
	bool Pivotant = false;
	bool Bas = false;
	bool DeuxTiroirs() const { return Kind == "bureau" || Kind == "classeur" || Kind == "commode"; }
	float Ouverture = 0.f;
	void PreparerMeuble(AZPlayerCharacter* P);
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	void Setup(const TSharedPtr<class FJsonObject>& E);

	FName Id;
	FName Kind;              // casier, bureau, caisse_mil, corps_soldat…
	FString Nom;             // « la caisse de l'armée »
	float Duree = 1.2f;
	FName Item;              // objet d'accès qu'on y trouve à coup sûr
	FName DocId;             // document rangé là
	bool bPadlock = false;
	bool bDone = false;

	void SetDone(bool bV) { bDone = bV; }

	// IZInteractable
	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void HoldStart(AZPlayerCharacter* P) override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;

	static constexpr float Near = 1.45f;
	static constexpr float MarkDist = 2.5f;

private:
	bool Locked() const;
	void Search(AZPlayerCharacter* P);
	TArray<FName> Roll(AZPlayerCharacter* P) const;

	FVector Look;            // le meuble (UE)
	FVector Front;           // où l'on se tient (UE, au sol)
	FVector MarkAt;
};

/** Un corps couché (soldat, médecin, policier, ouvrier) : le modèle du zombie dans sa dernière pose, ou une forme grise. */
UCLASS()
class ZMBLAND_API AZCorpse : public AActor
{
	GENERATED_BODY()

public:
	AZCorpse();
	void Setup(FName Type, const FVector& Where, float MapYaw);

private:
	UPROPERTY() TObjectPtr<class USkeletalMeshComponent> Body;
	UPROPERTY() TObjectPtr<class UStaticMeshComponent> Shape;
};
