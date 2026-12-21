#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "ZAssetsSubsystem.generated.h"

class UStaticMesh;
class USkeletalMesh;
class UMaterialInterface;
class USoundBase;
class UNiagaraSystem;
class UAnimSequenceBase;

/**
 * Le registre des modèles : le code ne connaît que des identifiants (« lit_camp », « zombie_civil », « arme_m4a1 »),
 * jamais un chemin de fichier. Content/Data/assets_ue.json dit quel asset Unreal correspond à chaque identifiant.
 *
 * Quand un nouveau modèle arrive (direction artistique), on l'importe dans /Game/ZMB/..., puis on change sa ligne dans
 * assets_ue.json : le jeu le prend au prochain lancement, sans toucher au C++. Tant qu'un identifiant n'a pas de
 * modèle, le jeu pose un repli (forme simple de la bonne taille) et l'écrit une fois dans le journal.
 */
UCLASS()
class ZMBLAND_API UZAssetsSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;

	/** Relit assets_ue.json (commande console « zmb.assets.relire »). */
	void Reload();

	UStaticMesh* Mesh(FName Id);
	USkeletalMesh* Skeletal(FName Id);
	class UAnimSequence* PersonClip(FName Role, FName Action);
	UMaterialInterface* Material(FName Id);
	USoundBase* Sound(FName Id);
	UNiagaraSystem* Vfx(FName Id);
	/** N'importe quel asset du registre (animations…), nul s'il n'y en a pas encore. */
	UObject* Asset(FName Id, UClass* Class) { return Load(Id, Class); }

	/**
	 * Animation d'un zombie : « zombies3d/<type>/anim_<clé> » (importée pour son squelette), sinon « zombies3d/anim_<clé> ».
	 * Écartée si elle n'est pas faite pour le squelette de Mesh : elle tordrait le maillage, mieux vaut qu'elle manque.
	 */
	UAnimSequenceBase* ZombieAnim(FName Type, FName Key, const USkeletalMesh* Mesh);

	/** Chemin déclaré pour un identifiant (vide s'il n'y en a pas). */
	FString PathOf(FName Id) const;

	/** Identifiants qui n'ont encore que leur repli (liste à donner à la direction artistique). */
	TArray<FName> Missing() const;

	static UZAssetsSubsystem* Get(const UObject* WorldContext);

private:
	UObject* Load(FName Id, UClass* Class);

	TMap<FName, FString> Paths;
	UPROPERTY(Transient)
	TMap<FName, TObjectPtr<UObject>> Cache;
	TSet<FName> Warned;
};
