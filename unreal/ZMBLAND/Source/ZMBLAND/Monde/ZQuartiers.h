#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZParcours.h"
#include "ZQuartiers.generated.h"

UCLASS()
class ZMBLAND_API AZQuartiers : public AActor, public IZInteractable
{
	GENERATED_BODY()
public:
	AZQuartiers();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
	virtual void EndPlay(const EEndPlayReason::Type R) override;
	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P,FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
private:
	UPROPERTY() TObjectPtr<class UStaticMeshComponent> Balle;
	TSet<FIntPoint> Cellules;
	ZParcours::FBalle Partie;
	float Attente=0.f;
	void Construire(FIntPoint Cellule,bool Detail);
	FVector Position() const;
	static double ForceTir(const AZPlayerCharacter* P);
};
