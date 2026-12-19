#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZTroc.generated.h"

class UZTrocWidget;

/**
 * La porte du gymnase (repère carte 59.3, 46.0) : un survivant s'y est barricadé (quêtes, refonte H2).
 * La première fois, on frappe : il répond à travers la porte (voix « radio_survivant », sous-titrée) et donne le code
 * de l'armurerie du commissariat, 4071. Ensuite il troque à travers la porte : l'écran UZTrocWidget, ses offres dans
 * Content/Data/troc.json (MARCHANDS.gymnase). L'état (a-t-il répondu ?) est UZMondeSubsystem::Survivant.
 */
UCLASS()
class ZMBLAND_API AZTroc : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZTroc();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	/** Marchand (troc.json MARCHANDS) et position de la porte (repère carte, m). */
	void Setup(FName InMarchand, double X, double Z);

	FName Marchand = "gymnase";

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;

	static constexpr float Reach = 1.6f;   // m, comme à l'origine

private:
	void Knock(AZPlayerCharacter* P);

	UPROPERTY(Transient) TObjectPtr<UZTrocWidget> Widget;
};
