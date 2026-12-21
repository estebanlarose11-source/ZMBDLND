#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "Monde/ZInteractable.h"
#include "ZSecours.generated.h"

UCLASS()
class ZMBLAND_API AZSecours : public ACharacter, public IZInteractable
{
	GENERATED_BODY()
public:
	AZSecours();
	FName Identite() const { return Cle; }
	static void Creer(UWorld* Monde);
	virtual void Tick(float Dt) override;
	virtual void EndPlay(const EEndPlayReason::Type R) override;
	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P,FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;
private:
	bool Medical = false;
	bool Allie = false;
	bool Place = false;
	bool Marche = false;
	bool Histoire = false;
	FName Role;
	float Parole = 0.f;
	UPROPERTY() TObjectPtr<class UAnimSequence> Parler;
	UPROPERTY() TObjectPtr<class UAnimSequence> Actuelle;
	void Animer(float Dt, const FVector& VersJoueur, bool Dialogue);
	float Appel = 0.f;
	float Aide = 0.f;
	float Calcul = 0.f;
	float Placement = 0.f;
	float HorsPortee = 0.f;
	FName Cle;
	FVector Etape = FVector::ZeroVector;
	UPROPERTY() TObjectPtr<class UAnimSequence> Repos;
	UPROPERTY() TObjectPtr<class UAnimSequence> Pas;
	UPROPERTY() TObjectPtr<class UTextRenderComponent> Repere;
	bool Libre(const AActor* Cible) const;
};
