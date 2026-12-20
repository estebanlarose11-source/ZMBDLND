#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZAtelier.generated.h"

UCLASS()
class ZMBLAND_API AZAtelier : public AActor, public IZInteractable
{
	GENERATED_BODY()
public:
	AZAtelier();
	static void Installer(UWorld* W);
	static FString Trouvaille(FName Id);
	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P,FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
private:
	int32 CaseAtelier=0;
};
