#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "ZInventoryComponent.generated.h"

class UZWeaponComponent;

/** Ce qu'on sait d'une sorte d'objet (sac.json). */
USTRUCT(BlueprintType)
struct FZItemInfo
{
	GENERATED_BODY()
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") int32 W = 1;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") int32 H = 1;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") FString Nom;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") FLinearColor Couleur = FLinearColor(0.33f, 0.33f, 0.33f);
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") float Kg = 0.2f;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") FString Desc;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") FString Cat = TEXT("TROC");
};

/** Un objet posé dans la grille : sorte, case, taille, clé unique (« trousse#0 »). */
USTRUCT(BlueprintType)
struct FZSacSlot
{
	GENERATED_BODY()
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") FName Id;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") int32 X = 0;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") int32 Y = 0;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") int32 W = 1;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") int32 H = 1;
	UPROPERTY(BlueprintReadOnly, Category = "ZMB") FString Key;
};

/**
 * Le sac de 6 × 4 cases (port de godot/scripts/sac.gd, refonte H4) : chaque chose prend sa place (une trousse 2 × 1,
 * une bouteille 1 × 2…) ; quand rien ne rentre plus, on ne ramasse plus (« SAC PLEIN »). Les cartouches en vrac
 * (UZWeaponComponent::Ammo) prennent une case par boîte entamée. Les badges et outils sont à la ceinture (hors sac).
 * L'ordre choisi à la souris est gardé (Place) ; si ça ne tient plus, tout est rangé à nouveau.
 */
UCLASS(ClassGroup = (ZMB), meta = (BlueprintSpawnableComponent))
class ZMBLAND_API UZInventoryComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UZInventoryComponent();
	virtual void BeginPlay() override;

	static constexpr int32 W = 6;
	static constexpr int32 H = 4;

	/** Objets (hors cartouches) : sorte -> nombre. */
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") TMap<FName, int32> Items;
	/** Ceinture : badges, clés, outils (lot U7). */
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") TArray<FName> Belt;
	/** Objets d'accès (lot U7, acces.gd) : badges, pied-de-biche, pince coupante. Hors de la grille. */
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") TSet<FName> Tools;
	bool HasTool(FName Id) const { return Tools.Contains(Id); }

	FZItemInfo Info(FName Id) const;
	int32 Count(FName Id) const { const int32* N = Items.Find(Id); return N ? *N : 0; }

	/** Une entrée par objet (les boîtes de cartouches comprises, « mun_9mm »). */
	TArray<FName> Contents() const;
	/** Range une liste dans la grille (les plus hauts d'abord) ; faux si ça ne tient pas. */
	bool Pack(const TArray<FName>& List, TArray<FZSacSlot>* Out = nullptr) const;
	/** Y a-t-il la place pour un objet de plus ? */
	bool Room(FName Id) const;
	/** Cartouches de ce calibre qu'on peut encore ranger. */
	int32 AmmoRoom(FName Cal) const;
	/** La grille telle qu'on la voit (objets déplacés à la souris gardés à leur place). */
	TArray<FZSacSlot> Layout();
	/** Déplacer un objet (glisser) ; faux si la place est prise. */
	bool Move(const FString& Key, int32 X, int32 Y);
	bool Fits(const FString& Key, FName Id, int32 X, int32 Y);

	/** Ajouter (vrai si la place y était) ; retirer (vrai s'il y en avait). */
	bool Add(FName Id, int32 N = 1);
	bool Remove(FName Id, int32 N = 1);

	float Weight() const;
	int32 CellsUsed() const;
	FString Describe(FName Id) const;
	/** Cartouches dans la boîte de cette clé (« mun_9mm#2 » : la dernière boîte est l'entamée). */
	int32 BoxCount(FName Cal, const FString& Key) const;
	float GunKg(FName GunId) const;
	float CalKg(FName Cal) const;

private:
	void LoadData();
	UZWeaponComponent* Weapons() const;
	TArray<TPair<FName, FString>> Keys() const;
	static bool Put(TArray<uint8>& Used, int32 Iw, int32 Ih, int32 X, int32 Y);
	static FIntPoint Free(const TArray<uint8>& Used, int32 Iw, int32 Ih);

	TMap<FName, FZItemInfo> Infos;
	TMap<FName, float> KgCal;
	TMap<FName, float> KgGun;
	TMap<FString, FIntPoint> Place;
};
