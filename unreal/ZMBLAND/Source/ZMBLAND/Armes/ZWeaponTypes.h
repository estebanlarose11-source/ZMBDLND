#pragma once

#include "CoreMinimal.h"
#include "ZWeaponTypes.generated.h"

/** Une arme telle que décrite dans Content/Data/armes.json (champ WEAPONS), mêmes noms de champs que la version Godot. */
USTRUCT(BlueprintType)
struct FZWeaponDef
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadOnly) FName Id;
	UPROPERTY(BlueprintReadOnly) FString Name;     // « Springfield XD »
	UPROPERTY(BlueprintReadOnly) FName Cal;        // calibre : 9mm, 50ae, 762, 556, 545, 12…
	UPROPERTY(BlueprintReadOnly) FName Feed;       // mag (chargeur), tube (cartouche par cartouche), energy, melee
	UPROPERTY(BlueprintReadOnly) bool bAuto = false;
	UPROPERTY(BlueprintReadOnly) bool bPistol = false;
	UPROPERTY(BlueprintReadOnly) bool bZoom = false;
	UPROPERTY(BlueprintReadOnly) bool bCraft = false;
	UPROPERTY(BlueprintReadOnly) float Rpm = 400.f;
	UPROPERTY(BlueprintReadOnly) float Dmg = 50.f;
	UPROPERTY(BlueprintReadOnly) float Head = 3.f;      // multiplicateur à la tête
	UPROPERTY(BlueprintReadOnly) int32 Mag = 10;        // cartouches par chargeur
	UPROPERTY(BlueprintReadOnly) int32 Mags = 3;        // chargeurs de rechange qu'on peut porter
	UPROPERTY(BlueprintReadOnly) int32 Start = 1;       // chargeurs pleins quand on trouve l'arme neuve
	UPROPERTY(BlueprintReadOnly) float Rel = 2.f;       // durée du rechargement (s)
	UPROPERTY(BlueprintReadOnly) float Spr = 0.02f;     // dispersion à la hanche (rad)
	UPROPERTY(BlueprintReadOnly) float Ads = 0.004f;    // dispersion en visée (rad)
	UPROPERTY(BlueprintReadOnly) float Rec = 0.02f;     // recul (rad de visée qui monte)
	UPROPERTY(BlueprintReadOnly) int32 Pen = 1;         // corps traversés
	UPROPERTY(BlueprintReadOnly) float Range = 25.f;    // portée utile (m) avant que les dégâts baissent
	UPROPERTY(BlueprintReadOnly) int32 Pel = 1;         // plombs par coup (fusil à pompe)
	UPROPERTY(BlueprintReadOnly) float Bruit = 35.f;    // portée du bruit (m de marche)
	UPROPERTY(BlueprintReadOnly) float Usure = 0.f;     // usure par tir (0 -> 1)
	UPROPERTY(BlueprintReadOnly) float Fiab = 1.f;      // × la chance d'enrayement
	UPROPERTY(BlueprintReadOnly) FName Snd;
};

/** Une arme qu'on porte : chargeur engagé, chargeurs de rechange, usure, enrayée ou non (port de new_gun). */
USTRUCT(BlueprintType)
struct FZGun
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadOnly, SaveGame) FName Id;
	UPROPERTY(BlueprintReadOnly, SaveGame) int32 Mag = 0;
	UPROPERTY(BlueprintReadOnly, SaveGame) TArray<int32> Mags;
	UPROPERTY(BlueprintReadOnly, SaveGame) float Wear = 0.f;
	UPROPERTY(BlueprintReadOnly, SaveGame) bool bJam = false;
};

/** Les calibres : nom affiché et cartouches par boîte (weapons.gd CAL). */
namespace ZCalibres
{
	inline FString Nom(FName Cal)
	{
		static const TMap<FName, FString> N = {
			{ "9mm", TEXT("9 mm") }, { "50ae", TEXT(".50 AE") }, { "762", TEXT("7,62 OTAN") }, { "556", TEXT("5,56 OTAN") },
			{ "545", TEXT("5,45 × 39") }, { "12", TEXT("calibre 12") }, { "rivet", TEXT("rivets") }, { "carreau", TEXT("carreaux") },
			{ "gaz", TEXT("gaz") }, { "cellule", TEXT("cellules") } };
		const FString* S = N.Find(Cal);
		return S ? *S : Cal.ToString();
	}

	inline int32 Boite(FName Cal)
	{
		static const TMap<FName, int32> B = {
			{ "9mm", 50 }, { "50ae", 20 }, { "762", 20 }, { "556", 30 }, { "545", 30 }, { "12", 25 },
			{ "rivet", 40 }, { "carreau", 6 }, { "gaz", 120 }, { "cellule", 4 } };
		const int32* V = B.Find(Cal);
		return V ? *V : 30;
	}
}
