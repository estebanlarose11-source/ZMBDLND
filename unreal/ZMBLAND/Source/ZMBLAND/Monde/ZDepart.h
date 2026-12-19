#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "Monde/ZDepart.generated.h"

UCLASS()
class ZMBLAND_API AZDepart : public AActor, public IZInteractable
{
	GENERATED_BODY()
public:
	AZDepart();
	static void Installer(UWorld* W);
	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;
private:
	int32 Poste = 0;
	void Construire();
};
