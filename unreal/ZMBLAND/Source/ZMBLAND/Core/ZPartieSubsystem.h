#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "GameFramework/SaveGame.h"
#include "InputCoreTypes.h"
#include "ZPartieSubsystem.generated.h"

class AZPlayerCharacter;

/** Les touches du clavier (et de la souris) choisies pour une action (lot U10d). */
USTRUCT()
struct FZTouches
{
	GENERATED_BODY()

	UPROPERTY() TArray<FKey> Keys;
};

/** Une action du joueur qu'on peut changer de touche (Options > Touches du clavier). La manette ne change pas. */
struct FZAction
{
	FName Id;
	const TCHAR* Label;
	TArray<FKey> Default;     // AZERTY et QWERTY en même temps (Z et W pour avancer…)
};

/** Les réglages du joueur (lot U10, G.settings) : écrits dans leur propre fichier, gardés d'une partie à l'autre. */
USTRUCT()
struct FZReglages
{
	GENERATED_BODY()

	UPROPERTY() float SensMouse = 1.f;     // ×
	UPROPERTY() float SensPad = 1.f;       // ×
	UPROPERTY() bool bInvert = false;      // axe vertical inversé
	UPROPERTY() float Fov = 75.f;          // degrés
	UPROPERTY() float Bright = 1.f;        // luminosité (biais d'exposition, ×)
	UPROPERTY() float Vol = 0.85f;         // volume général
	UPROPERTY() float Subs = 1.f;          // taille des sous-titres (×)
	UPROPERTY() float Amb = 0.8f;          // volume des ambiances (eau, tunnel, vent, gouttes ; lot U10d), × du général
	UPROPERTY() float Voix = 1.f;          // volume des voix (radio, interphones, dictaphones, survivants), × du général
	/** Les touches changées (action -> touches) ; une action absente garde ses touches d'origine. */
	UPROPERTY() TMap<FName, FZTouches> Keys;
};

/** Le meilleur score d'un mode, et le meilleur temps de victoire (0 : pas encore gagné). */
USTRUCT()
struct FZRecord
{
	GENERATED_BODY()

	UPROPERTY() int32 Score = 0;
	UPROPERTY() float Time = 0.f;
};

UCLASS()
class ZMBLAND_API UZReglagesSave : public USaveGame
{
	GENERATED_BODY()

public:
	UPROPERTY() FZReglages R;
	UPROPERTY() TMap<FName, FZRecord> Records;
};

/** Un mode de jeu (game.json MODES) ramené à des facteurs sur les zombies de population.json. */
struct FZMode
{
	FName Id;
	FString Name;
	FString Desc;
	float HpK = 1.f;
	float DmgK = 1.f;
	float SpeedK = 1.f;
};

/** Fin de partie : score, records battus, record possible (pas de triche). */
struct FZFin
{
	int32 Score = 0;
	bool bNewScore = false;
	bool bNewTime = false;
	bool bOk = true;
};

/**
 * La partie au-delà d'une carte (lot U10, g.gd et main.gd) : le mode choisi à l'écran titre (Normal, Compliqué),
 * l'écran titre à montrer au prochain départ, les réglages du joueur et les records de chaque mode.
 * Le score : 10 par zombie, 15 de plus par tête ; à la victoire, un bonus (plus fort en Compliqué) et un bonus de
 * rapidité. Pas de record si une triche a servi (zmb.dieu, zmb.sanszombies).
 */
UCLASS()
class ZMBLAND_API UZPartieSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	static UZPartieSubsystem* Get(const UObject* WorldContext);

	/** Le mode de la partie en cours. */
	FName Diff = TEXT("normal");
	/** Le mode avec lequel les zombies de cette carte ont été posés. */
	FName SpawnedDiff = TEXT("normal");
	/** Montrer l'écran titre au prochain départ d'une carte (vrai au lancement du jeu). */
	bool bTitle = true;
	bool bStartChapter = false;

	FZMode Mode(const UObject* WorldContext, FName Id = NAME_None);
	TArray<FName> ModeIds() const { return {TEXT("normal"), TEXT("hard")}; }

	FZReglages R;
	void SaveReglages();

	// --- les touches (lot U10d)
	/** Les actions qu'on peut changer de touche, dans l'ordre de l'écran. */
	static const TArray<FZAction>& Actions();
	static const FZAction* FindAction(FName Id);
	/** Les touches du clavier et de la souris d'une action : celles choisies, sinon celles d'origine. */
	TArray<FKey> KeysFor(FName Id) const;
	/** La touche à écrire dans les aides (« E », « Maj », « Clic droit ») : la première de l'action. */
	FString KeyLabel(FName Id) const;
	/** Le nom court, en français, d'une touche. */
	static FString KeyName(const FKey& K);
	/** Une touche qu'on peut donner à une action (pas Échap, ni la manette, ni la souris qui bouge). */
	static bool Bindable(const FKey& K);
	/**
	 * Donne la touche K à l'action Id (elle remplace les siennes). Si une autre action l'avait, elle la perd ;
	 * s'il ne lui reste plus rien, elle prend les anciennes touches de Id (échange). Renvoie l'action qui a cédé
	 * sa touche (NAME_None sinon).
	 */
	FName Bind(FName Id, const FKey& K);
	/** Toutes les touches d'origine. */
	void ResetKeys() { R.Keys.Reset(); }
	/** Volume des ambiances (multiplicateur linéaire) ; 1 sans sous-système. */
	static float AmbK(const UObject* WorldContext);
	/** Volume des voix (multiplicateur linéaire). */
	static float VoixK(const UObject* WorldContext);
	/** Applique les réglages : volume (tout de suite), champ de vision, sensibilité et luminosité (joueur). */
	void Apply(const UObject* WorldContext);
	void ApplyToPlayer(AZPlayerCharacter* P) const;

	const FZRecord* Record(FName Id) const { return Records.Find(Id); }
	int32 Score(const UObject* WorldContext, bool bWin) const;
	bool Cheated() const;
	/** Fin de partie (mort ou victoire) : met à jour le record du mode. */
	FZFin End(const UObject* WorldContext, bool bWin);

	static FString FmtTime(float Seconds);
	static FString Thousands(int32 N);

	/** La carte vue de dessus (ZCarte), faite une fois. */
	UPROPERTY(Transient) TObjectPtr<class UTexture2D> Carte;

private:
	TMap<FName, FZRecord> Records;
	static const TCHAR* Slot;
};
