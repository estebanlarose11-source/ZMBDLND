#pragma once

#include "CoreMinimal.h"
#include "GameFramework/PlayerController.h"
#include "ZPlayerController.generated.h"

/** Le contrôleur du joueur : souris capturée en jeu. Le HUD et les menus (UMG) s'y brancheront (lot U10). */
UCLASS()
class ZMBLAND_API AZPlayerController : public APlayerController
{
	GENERATED_BODY()

protected:
	virtual void BeginPlay() override;
};
