#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZSurvie.h"
#include "ZDoor.generated.h"

class UStaticMeshComponent;
class UTextRenderComponent;
class UMaterialInstanceDynamic;

/**
 * Une porte du complexe : cadre à bandes de danger, vantail qui
 * monte dans le linteau en 1,6 s, voyants au-dessus, panneau avec le nom de la zone. Elle s'ouvre comme une vraie :
 *   badge : lecteur de badge (le badge est sur un corps qu'on fouille) ;
 *   code  : digicode (le code, tiré à chaque partie, est écrit sur un document) ;
 *   pied  : forcée au pied-de-biche en maintenant E 2,6 s : ça s'entend à 24 m ;
 *   pince : chaîne coupée à la pince coupante (1,8 s).
 * Les portes verrouillées (sortie condamnée, grand portail de la turbine) ou sans courant refusent. La porte secrète de
 * la salle forte est cachée par un pan de mur qui descend quand le courant revient (lot U8 : Reveal).
 * Fermée, le vantail bloque le passage et le navmesh : les zombies passent par ailleurs.
 */
UCLASS()
class ZMBLAND_API AZDoor : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZDoor();
	virtual void Tick(float Dt) override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	/** Construit la porte d'après son entrée de jeu.json. */
	void Setup(const TSharedPtr<class FJsonObject>& E);

	FName Id;
	FString Label;
	TArray<FName> Zones;
	FName Acces;             // badge, code, pied, pince, ou rien
	FName Item;              // badge_service, badge_tech
	FName CodeId;            // labo
	bool bLocked = false, bPortal = false, bSealed = false, bSecret = false, bNeedsPower = false;
	bool bOpen = false;
	bool bShown = true;      // porte secrète : faux tant que le pan de mur la cache

	void Open(bool bInstant = false);
	/** La porte secrète apparaît (le pan de mur descend en 2,4 s). */
	void Reveal(bool bInstant = false);
	/** Déverrouille (le portail quand la turbine tourne : lot U8). */
	void Unlock() { bLocked = false; Lit(FLinearColor(1.f, 0.69f, 0.13f)); }

	// IZInteractable
	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void HoldStart(AZPlayerCharacter* P) override;
	virtual void Interact(AZPlayerCharacter* P) override;

	static constexpr float ForceS = 2.6f;
	static constexpr float CutS = 1.8f;

private:
	ZSurvie::FRenforts Renforts;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Traverses;
	float ProchainCoup = 0.f;
	bool RetraitEnCours = false;
	bool PassageLibre() const;
	void AppliquerRenforts();
	void Assaut(float Dt);
	void Lit(const FLinearColor& C);
	FString Sign() const;
	FVector At() const;

	UPROPERTY() TObjectPtr<USceneComponent> Root;
	UPROPERTY() TObjectPtr<USceneComponent> Frame;      // cadre et linteau (cachés tant que la porte secrète l'est)
	UPROPERTY() TObjectPtr<USceneComponent> Slab;       // le vantail et ce qui est dessus
	UPROPERTY() TObjectPtr<UStaticMeshComponent> SlabMesh;
	UPROPERTY() TObjectPtr<USceneComponent> Patch;      // pan de mur de la porte secrète
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Leds;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> ReaderLeds;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> LedMat;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> ReaderMat;

	float Width = 2.f;
	float H = 3.f;
	float OpenTime = 1.6f;
	float Anim = 1.f;        // 0 -> 1 pendant l'ouverture
	float RevealK = 1.f;
	float PatchDrop = 4.4f;
};
