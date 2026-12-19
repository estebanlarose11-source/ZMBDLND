#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZRefuge.generated.h"

/**
 * Un refuge (lot U9, refuges.gd ; refonte H7) : le seul endroit où l'on sauvegarde. Un lit de camp dans la salle
 * forte (sa lourde porte), un lit de camp chez Valcourt, le lit de la salle de soins de l'hôpital (déjà dans le décor),
 * la radio du camp médical. On ne dort pas avec des zombies vivants à moins de 14 m.
 * Dormir : l'écran s'éteint un instant, le souffle revient, la partie est écrite (UZSaveSubsystem).
 * À la mort, on reprend au dernier refuge.
 */
UCLASS()
class ZMBLAND_API AZRefuge : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZRefuge();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	/** Sorte : lit, lit_kit (lit déjà dans le décor), radio. Place au sol (repère carte, m) ; yaw de la carte (rad). */
	void Setup(FName InId, const FString& InName, FName InKind, double X, double Z, double Yaw);

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;

	/** Pose les 4 refuges (appelé par UZMondeSubsystem::SpawnAll). */
	static void SpawnAll(UWorld* W);

	bool CoffreAccessible(const AZPlayerCharacter* P) const { return InteractScore(P)>=0.f && !Zombies(P); }
	static constexpr float Danger = 14.f;      // m

	FName Id;
	FString Name;
	FName Kind;

private:
	/** Le lit tient-il là (1 × 2 m de sol libre, rien dessus) ? */
	bool Free() const;
	void BuildBed();
	void BuildRadio();
	bool Zombies(const AZPlayerCharacter* P) const;

	FVector2D At = FVector2D::ZeroVector;   // repère carte (x, z)
	double MapYaw = 0.0;
	bool bShown = true;
	int32 Niveau = 0;
	void Equiper(int32 Nouveau);
};
