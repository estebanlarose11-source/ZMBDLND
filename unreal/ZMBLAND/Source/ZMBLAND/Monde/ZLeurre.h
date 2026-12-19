#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "ZLeurre.generated.h"

UCLASS()
class ZMBLAND_API AZLeurre : public AActor
{
	GENERATED_BODY()
public:
	AZLeurre();
	void Lancer(bool Verre,FVector Direction);
	virtual void Tick(float Dt) override;
private:
	bool Fragile=false;
	FVector Vitesse=FVector::ZeroVector;
};
