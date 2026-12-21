#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZLootDrop.generated.h"

/**
 * Ce que lâche un zombie abattu, de temps en temps (survival-horror) : une boîte de munitions, plus rarement des piles
 * ou une trousse de soin. Elle tombe du corps et rebondit un peu, à côté de lui. On la ramasse en marchant dessus ou
 * avec E : la boîte donne des cartouches d'un calibre qu'on utilise (rangées dans le sac), les piles rechargent la
 * lampe, la trousse va dans le sac. Si on n'en a pas besoin (sac plein, lampe chargée), elle reste par terre.
 * Elle reste 50 s, clignote les 6 dernières, puis disparaît. Chances et nombre au sol : UZMondeSubsystem::ZombieKilled.
 */
UCLASS()
class ZMBLAND_API AZLootDrop : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZLootDrop();
	virtual void Tick(float Dt) override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	/** Kind : munitions, piles ou trousse ; Floor : le sol sous le corps ; StartZ : hauteur d'où elle tombe (cm). */
	void Setup(FName InKind, const FVector& Floor, float StartZ);

	FName Kind;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;

	static constexpr float Life = 50.f;

private:
	/** Donne le contenu ; vrai si c'est pris (l'acteur disparaît). */
	bool Take(AZPlayerCharacter* P, bool bAsked);

	UPROPERTY() TObjectPtr<class UStaticMeshComponent> Mesh;
	FVector FloorP = FVector::ZeroVector;
	float BaseOffset = 0.f;
	float Drop = 90.f;       // hauteur de chute (cm)
	float T = 0.f;
	float FullT = 0.f;       // « sac plein » déjà dit il y a peu
};
