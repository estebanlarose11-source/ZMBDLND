#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZPiece.generated.h"

class UPointLightComponent;

/**
 * Une des 3 pièces de l'armoire électrique du secteur C (lot U8b, quest.gd) : le fusible haute tension, la carte de
 * commande, la batterie de secours. Sa place est tirée parmi celles de game.json (ITEMS[].at) au début de la partie
 * (UZProgressionSubsystem::PieceSpot). Elle tourne doucement sur elle-même avec une petite lueur chaude pour qu'on la
 * voie dans le noir. E à moins de 1,5 m : elle part dans la poche (UZProgressionSubsystem::Pieces).
 */
UCLASS()
class ZMBLAND_API AZPiece : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZPiece();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void Tick(float Dt) override;

	/** Id (fusible, lampe, bobine), nom complet (« Le fusible haute tension »), place (repère carte, m). */
	void Setup(FName InId, const FString& InName, const FVector& MapAt);

	/** Le modèle de la pièce sous Parent (le vrai fusible du registre, sinon fait de petits blocs), à l'échelle K. */
	static void Build(AActor* Owner, USceneComponent* Parent, FName Id, float K);
	/** Nom complet d'une pièce (game.json ITEMS, noms de 2026). */
	static FString NameOf(FName Id);

	FName Id;
	FString Name;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;

private:
	UPROPERTY() TObjectPtr<USceneComponent> Model;
	UPROPERTY() TObjectPtr<UPointLightComponent> Glow;
	float Ph = 0.f;
};
