#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZInterphone.generated.h"

class UStaticMeshComponent;
class UMaterialInstanceDynamic;

/**
 * Une borne d'interphone (E1, interphones.gd) : une dans chaque lieu d'étape (18, relevées par
 * unreal/Outils/interphones_jeu.py dans jeu.json « interphones » ; la borne elle-même est dans le décor).
 * On l'utilise : le message de l'étape en cours passe (voix de Roussel, rejouable à l'infini) et le plan de la zone
 * s'affiche à droite (la borne, le joueur, l'objectif) tant qu'on reste à côté. Toutes les bornes donnent l'étape en
 * cours ; leur voyant clignote en orange tant que son message n'a pas été écouté, vert ensuite.
 */
UCLASS()
class ZMBLAND_API AZInterphone : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZInterphone();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void Tick(float Dt) override;

	/** Pied de la borne (repère carte, m) et orientation de sa façade (yaw de la carte d'origine, radians). */
	void Setup(double X, double Z, double Y, double Yaw);

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;

	static constexpr float Near = 1.8f;     // m
	static constexpr float ShowR = 3.2f;    // le plan reste affiché tant qu'on est à moins de 3,2 m

private:
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Led;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LedNew;
	UPROPERTY(Transient) TObjectPtr<UMaterialInstanceDynamic> LedOn;
	bool bBlinkOn = false;
	int32 LedState = -1;
};
