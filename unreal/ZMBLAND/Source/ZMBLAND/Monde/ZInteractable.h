#pragma once

#include "CoreMinimal.h"
#include "UObject/Interface.h"
#include "ZInteractable.generated.h"

class AZPlayerCharacter;

/** Ce que dit la ligne d'aide en bas de l'écran devant une chose qu'on peut utiliser. */
struct FZPrompt
{
	FString Text;            // « Fouiller la caisse », « Porte bloquée · il faut un pied-de-biche »
	bool bCan = true;        // faux : la touche ne fait que le bruit du refus
	float Hold = 0.f;        // > 0 : il faut maintenir la touche (s)
};

UINTERFACE(MinimalAPI, meta = (CannotImplementInterfaceInBlueprint))
class UZInteractable : public UInterface
{
	GENERATED_BODY()
};

/**
 * Une chose de la carte qu'on utilise avec E (manette : X) : porte, point de fouille, arme au sol, document (lot U7).
 * Le joueur demande à chacune une note (plus petit = mieux, négatif = hors de portée) et prend la meilleure.
 */
class ZMBLAND_API IZInteractable
{
	GENERATED_BODY()

public:
	/** < 0 : pas maintenant ; sinon plus petit = plus en face, plus près. */
	virtual float InteractScore(const AZPlayerCharacter* P) const = 0;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const = 0;
	/** Début d'une action à maintenir (bruit de fouille, du pied-de-biche…). */
	virtual void HoldStart(AZPlayerCharacter* P) {}
	virtual void Interact(AZPlayerCharacter* P) = 0;
	/** Le petit point pâle qui n'apparaît que de près (fouille, documents) ; faux : rien. */
	virtual bool Marker(FVector& Where) const { return false; }
};
