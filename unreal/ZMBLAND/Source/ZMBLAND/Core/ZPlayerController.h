#pragma once

#include "CoreMinimal.h"
#include "GameFramework/PlayerController.h"
#include "ZPlayerController.generated.h"

class UZMenuWidget;

/**
 * Le contrôleur du joueur : souris capturée en jeu ; les écrans titre, pause et fin (UZMenuWidget, lot U10).
 * Au lancement du jeu (et après « Écran titre »), la carte s'ouvre derrière l'écran titre, arrêtée.
 */
UCLASS()
class ZMBLAND_API AZPlayerController : public APlayerController
{
	GENERATED_BODY()

public:
	/** Les écrans (un seul widget, gardé ici). */
	UPROPERTY(Transient) TObjectPtr<UZMenuWidget> Menu;

	/** Échap, P, Start : la pause (ou la fermer). */
	void TogglePause();
	virtual void PlayerTick(float DeltaSeconds) override;
	bool InFilm() const { return ShotCamera != nullptr; }
	bool IsPrologue() const { return InFilm() && !bEnding; }
	float Elapsed() const { return FilmTime; }
	void EndFilm();

protected:
	virtual void BeginPlay() override;
private:
	void StartFilm(bool bEpilogue);
	void FrameFilm();
	UPROPERTY(Transient) TObjectPtr<class ACameraActor> ShotCamera;
	UPROPERTY(Transient) TObjectPtr<class ASkeletalMeshActor> Officer;
	float FilmTime = 0.f;
	bool bEnding = false;
	bool bPlayedEnding = false;
};
