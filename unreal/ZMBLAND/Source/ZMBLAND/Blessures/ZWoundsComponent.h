#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "Armes/ZWeaponComponent.h"
#include "ZWoundsComponent.generated.h"

class AZPlayerCharacter;

/**
 * Les blessures localisées (H6, port de scripts/blessures.gd). La vie ne remonte plus seule : il faut se soigner.
 *  - saignement : un coup de griffe ouvre parfois une plaie (jusqu'à 3) ; chaque plaie fait perdre 0,55 PV/s tant
 *    qu'elle n'est pas bandée (bandage) ; une trousse de soin arrête tout ;
 *  - jambe touchée : une chute (plus de 11 m/s) ou un coup ; on boite (×0,62, pas de course) ; l'attelle permet de
 *    marcher presque normalement (×0,86), sans courir, jusqu'à ce que ça se remette (4 min) ;
 *  - morsure : l'infection monte (12 min jusqu'au bout) ; fièvre (souffle qui s'épuise plus vite, pas plus lent),
 *    puis la mort. Une dose d'inhibiteur la fait redescendre de 35 % et la retient 3 min.
 * Bandages, attelles et doses sont dans le sac (UZInventoryComponent). H / croix bas : le soin le plus urgent.
 * Console : zmb.dieu 1 (ni dégâts ni blessures, pour visiter).
 */
UCLASS(ClassGroup = (ZMB), meta = (BlueprintSpawnableComponent))
class ZMBLAND_API UZWoundsComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	static constexpr float BleedHp = 0.55f;
	static constexpr float InfectTime = 720.f;
	static constexpr float DosePause = 180.f;
	static constexpr float SplintTime = 240.f;

	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") int32 Bleed = 0;
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") int32 Leg = 0;          // 0 saine, 1 touchée, 2 attelle
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") float LegT = 0.f;
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") bool bBite = false;
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") float Infect = 0.f;     // 0..100
	UPROPERTY(BlueprintReadOnly, SaveGame, Category = "ZMB") float DoseT = 0.f;

	UPROPERTY(BlueprintAssignable, Category = "ZMB") FZOnSay OnSay;

	static bool God();

	/** Un coup de zombie : plaie (40 %), morsure (14 %, 30 % s'il agrippe), jambe (8 %). */
	void OnHit(bool bGrab);
	/** Une chute : vitesse verticale à l'atterrissage, m/s (négative). */
	void OnFall(float Vz);
	/** Chaque image, depuis le Tick du joueur (avant le test de la mort). */
	void Step(float Dt);

	float SpeedK() const;
	bool CanSprint() const { return Leg == 0 && Infect < 80.f; }
	float StaminaK() const { return 1.f + FMath::Clamp((Infect - 30.f) / 50.f, 0.f, 1.f); }

	/** Se servir d'un soin du sac ; false si ça ne sert à rien maintenant (ou si on n'en a pas). */
	bool Use(FName Id);
	/** Ce soin servirait-il maintenant ? (pour griser la touche du sac) */
	bool Useful(FName Id) const;
	/** H / croix bas : une plaie à bander, sinon la trousse. */
	void Urgent();
	/** La trousse arrête aussi les saignements. */
	void OnMed() { Bleed = 0; }
	/** Ce qu'on trouve dans une boîte à pharmacie selon le meuble (fouille, lot U7). */
	static FName RollMed(FName Kind);
	/** Une ligne pour le bas de l'écran (vide si rien). */
	FString Status() const;
	/** Les lignes de la silhouette du sac. */
	TArray<FString> Lines() const;
	void Reset();

private:
	AZPlayerCharacter* Player() const;
	void HurtLeg();
	void Say(const FString& T, const TCHAR* Hex) { OnSay.Broadcast(T, FLinearColor(FColor::FromHex(Hex))); }
	void Snd(FName Name, float Db, float Pitch = 1.f) const;
	float SayT = 0.f;
};
