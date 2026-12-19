#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "Armes/ZWeaponTypes.h"
#include "ZGunPickup.generated.h"

/**
 * Une arme posée là où elle serait vraiment (port de caches.gd, H3) : au sol à côté d'un soldat ou d'un policier mort
 * (chargeur entamé, déjà usée), sur une caisse de l'armée qu'on vient de fouiller (graissée, deux chargeurs pleins),
 * ou une arme que le joueur a posée (écran du sac, échange). On porte 2 armes longues et 1 de poing : en prendre une
 * quand sa place est prise pose l'ancienne par terre. La même arme : on prend ses chargeurs.
 */
UCLASS()
class ZMBLAND_API AZGunPickup : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZGunPickup();
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	/** Key : le point de fouille de la cache (« gal_soldat »), ou « pose ». Given : l'arme exacte (posée par le
	 *  joueur) ; sinon elle est tirée à la première rencontre (Fresh). */
	void Setup(FName InKey, FName GunId, bool bOnBody, bool bVisible, const FZGun* Given = nullptr);
	void Show();

	FName Key;
	FZGun Gun;
	bool bShown = true;
	bool bBody = false;
	bool bReady = false;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;

	/** L'arme telle qu'on la trouve, tirée une fois pour toutes par cache (les mêmes à chaque partie). */
	static FZGun Fresh(const class UZWeaponComponent* W, FName InKey, FName GunId, bool bOnBody);

private:
	void Ready(const class UZWeaponComponent* W);
	UPROPERTY() TObjectPtr<class UStaticMeshComponent> Mesh;
};

/**
 * Un document posé dans le décor (port de documents.gd, étape 22) : feuille, carnet, photo, affiche punaisée au mur,
 * dictaphone. E pour le lire (le jeu s'arrête) ; ramassé, il disparaît (pas les affiches). Repère pâle de près.
 */
UCLASS()
class ZMBLAND_API AZDocument : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZDocument();
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	void Setup(const TSharedPtr<class FJsonObject>& E);
	void SetFound();

	FName Id;
	FString Kind;
	bool bWall = false;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;
	virtual bool Marker(FVector& Where) const override;

private:
	bool Found() const;
	UPROPERTY() TObjectPtr<class UStaticMeshComponent> Sheet;
};
