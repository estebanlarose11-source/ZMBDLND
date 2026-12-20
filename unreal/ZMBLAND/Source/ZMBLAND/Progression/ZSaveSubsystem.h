#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "ZSaveSubsystem.generated.h"

class UZSaveGame;
class AZPlayerCharacter;

/**
 * La sauvegarde (lot U9, sauvegarde.gd et refuges.gd) : une seule partie, écrite seulement à un refuge (H7 : lit de
 * camp, lit de la salle de soins, radio du camp ; AZRefuge), jamais toute seule ni depuis la pause.
 * Reprendre, c'est rouvrir la carte et remettre chaque chose en place avant que les acteurs ne commencent :
 *  - le monde, la progression et la population au début de leur OnWorldBeginPlay (RestoreWorld) ;
 *  - le joueur à l'endroit de la sauvegarde (AZGameMode::RestartPlayer), puis ses armes, son sac, ses blessures
 *    à la fin de son BeginPlay (RestorePlayer).
 * Les acteurs du monde lisent l'état au départ (portes ouvertes, courant, vannes, quêtes, pièces, armes prises…).
 * À la mort : on reprend au dernier refuge (sans sauvegarde : une partie neuve). Effacée à la victoire (lot U13).
 * Console : zmb.charger (reprendre la sauvegarde), zmb.sauver (écrire ici, pour les essais).
 */
UCLASS()
class ZMBLAND_API UZSaveSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	static UZSaveSubsystem* Get(const UObject* WorldContext);

	bool Exists() const;
	void Erase();
	/** Quelques mots pour le bouton « Continuer » : quête · temps de jeu (vide sans sauvegarde). */
	FString Summary() const;

	/** Écrit la partie ; Refuge : le refuge où l'on dort (vide : écrite d'ailleurs, Why le dit). */
	bool Write(AZPlayerCharacter* P, FName Refuge, const FString& Why);
	/** Relit la sauvegarde et rouvre la carte ; faux s'il n'y en a pas (ou illisible). */
	bool LoadAndRestart(const UObject* WorldContext);
	/** Rouvre la carte pour une partie neuve. */
	void NewGame(const UObject* WorldContext);
	/** Le joueur est mort : reprendre au dernier refuge, ou recommencer. */
	void AfterDeath(AZPlayerCharacter* P);

	/** Appelé au début de OnWorldBeginPlay du monde, de la progression et de la population (une fois par carte). */
	void RestoreWorld(UWorld* World);
	/** Où poser le joueur d'une partie reprise (faux : partie neuve). */
	bool PendingPlayer(FVector& Where, float& Yaw) const;
	/** À la fin du BeginPlay du joueur. */
	void RestorePlayer(AZPlayerCharacter* P);

	float PlayTime(const UWorld* World) const;
	/** Le dernier refuge où l'on a dormi dans cette partie. */
	FName LastRefuge() const { return Refuge; }

	static const TCHAR* Slot;
    const TCHAR* ActiveSlot() const;
    void BeginDuo(bool bResume);
    void RememberGuest(AZPlayerCharacter* Guest);
    void RestoreGuest(AZPlayerCharacter* Guest);
    void SyncClock(float Time) { if (GetWorld()) PlayBase=Time-PlayTime(GetWorld())+PlayBase; }

private:
	static void Store(UObject* Obj, TArray<uint8>& Out);
	static void Load(UObject* Obj, const TArray<uint8>& In);
	void LoadBlob(UObject* Obj, FName Key) const;
	UZSaveGame* Read() const;
	void Reopen(const UObject* WorldContext);

	UPROPERTY(Transient) TObjectPtr<UZSaveGame> Pending;
    UPROPERTY(Transient) TObjectPtr<UZSaveGame> GuestSave;
	bool bWorldPending = false;
	bool bPlayerPending = false;
	TWeakObjectPtr<UWorld> RestoredWorld;
	float PlayBase = 0.f;
	FName Refuge;
};
