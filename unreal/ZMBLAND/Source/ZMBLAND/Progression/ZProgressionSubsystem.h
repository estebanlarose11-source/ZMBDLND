#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "Monde/ZOuverture.h"
#include "ZProgressionSubsystem.generated.h"

class AZPlayerCharacter;
class AZZombie;
class UPointLightComponent;
class UAudioComponent;
class AZInterphone;

/** Une réplique de Content/Data/radio.json : texte, durée de la voix, qui parle. */
struct FZRadioLine
{
	FString Txt;
	float Dur = 0.f;
	FString Who;
	bool bSubtitleOnly = false;
};

/** Une étape de l'histoire (radio.gd, STEPS). */
struct FZStep
{
	int32 Act = 1;                              // numéro de la quête (1 à 8)
	FString T;                                  // ligne de la liste (pause)
	TFunction<FString()> Obj;                   // objectif en haut à gauche
	TFunction<bool()> Done;
	FName Say;                                  // message de l'étape (interphone)
	TFunction<FName()> Re;                      // message de rappel, s'il n'y a pas de message d'étape
	TFunction<TOptional<FVector2D>()> At;       // repère de l'objectif (repère carte, m : x, z)
};

/**
 * La progression (lot U8, radio.gd) : l'histoire est une suite d'étapes ; l'étape en cours est celle qui suit la
 * dernière terminée (on peut faire les choses dans le désordre). Elle donne l'objectif (haut gauche) et son repère.
 * Le message du lieutenant Roussel ne s'écoute qu'aux bornes d'interphone (AZInterphone, E1 du 18 décembre 2026) :
 * plus de voix automatique ni de rappels, sauf quelques mots au fil de la partie (blessé, pièce trouvée…).
 * Tient aussi l'état des quêtes (sauvegarde : lot U9) que posent les lots suivants (pièces, vannes, maison, pharmacie,
 * hôpital, commissariat, souterrain, camp, extraction).
 */
UCLASS()
class ZMBLAND_API UZProgressionSubsystem : public UTickableWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual bool ShouldCreateSubsystem(UObject* Outer) const override;
	virtual void OnWorldBeginPlay(UWorld& World) override;
	virtual void Tick(float Dt) override;
	virtual TStatId GetStatId() const override;
	static UZProgressionSubsystem* Get(const UObject* WorldContext);

	// --- état des quêtes (sauvegarde : lot U9)
	UPROPERTY(SaveGame) TSet<FName> Pieces;        // pièces de l'armoire électrique trouvées (fusible, lampe, bobine)
	UPROPERTY(SaveGame) TSet<FName> Placed;        // … et posées sur le mur du plan
	UPROPERTY(SaveGame) TMap<FName, int32> PieceSpot;   // place tirée pour chaque pièce (game.json ITEMS[].at)
	UPROPERTY(SaveGame) int32 Valves = 0;          // vannes de purge ouvertes (bits 0..2)
	UPROPERTY(SaveGame) int32 Turbine = 0;         // 0 arrêtée, 1 monte en pression, 2 tourne
	UPROPERTY(SaveGame) float TurbineT = 0.f;      // temps tenu pendant la purge
	UPROPERTY(SaveGame) bool bCitySeen = false;
	UPROPERTY(SaveGame) bool bHouseIn = false;
	UPROPERTY(SaveGame) int32 Vaccine = 0;         // 0 dans la glacière, 1 porté, 2 livré au camp
	UPROPERTY(SaveGame) int32 PharmKey = 0;        // clé de la réserve : 0 pas là, 1 sur le pharmacien, 2 par terre, 3 en poche
	UPROPERTY(SaveGame) int32 Stab = 0;            // stabilisant : 0 réserve, 1 en poche, 2 dans la machine
	UPROPERTY(SaveGame) bool bLabSeen = false;
	UPROPERTY(SaveGame) int32 Machine = 0;         // 0 arrêtée, 1 tourne, 2 finie, 3 vaccin pris
	UPROPERTY(SaveGame) float MachineT = 0.f;      // temps restant de la synthèse
	UPROPERTY(SaveGame) bool bPlan = false;        // plan des égouts et clé de la plaque
	UPROPERTY(SaveGame) int32 Sous = 0;            // 0 dehors, 1 égouts, 2 métro, 3 ressorti derrière le barrage
	UPROPERTY(SaveGame) int32 Jerrican = 0;        // 0 à la station, 1 porté, 2 au groupe électrogène
	UPROPERTY(SaveGame) int32 Final = 0;           // 0, 1 combat du Colosse, 2 Colosse tombé (lot U13)
	UPROPERTY(SaveGame) int32 FinalLeft = 0;       // zombies de la dernière vague encore à venir
	UPROPERTY(SaveGame) int32 Extraction = 0;      // 0, 1 en route, 2 dans la zone, 3 hélicoptère posé, 4 à bord (lot U13)
	UPROPERTY(SaveGame) int32 Heard = -1;          // étape dont le message a été écouté à une borne
	UPROPERTY(SaveGame) FVector2D KeyAt = FVector2D::ZeroVector;   // clé de la réserve par terre (x, z)
	TOptional<FVector2D> PharmacistAt;             // le pharmacien (zombie) tant qu'il marche
	TOptional<FVector2D> BossAt;                   // le Colosse (lot U13)
	UPROPERTY(SaveGame) float ExtractLeft = 0.f;
 UPROPERTY(SaveGame) bool bCamille = false;
 UPROPERTY(SaveGame) bool bMarc = false;
 UPROPERTY(SaveGame) bool bElise = false;
 UPROPERTY(SaveGame) bool bEvidence = false;
 UPROPERTY(SaveGame) bool bPhoto = false;
 UPROPERTY(SaveGame) bool bIntercept = false;
 UPROPERTY(SaveGame) bool bKit = false;
 UPROPERTY(SaveGame) bool bOrder = false;
 UPROPERTY(SaveGame) bool bExitOpen = false;
 UPROPERTY(SaveGame) bool bPhaseTwo = false;
 UPROPERTY(SaveGame) float BossHealth = 2200.f;
 FString CendresPrompt(const AZPlayerCharacter* User = nullptr) const;
 void CendresUse(AZPlayerCharacter* User = nullptr);
 void FreeElise();
 void Betrayal();
 int32 EvacCount() const;

	bool bInLZ = false;

	// --- les étapes
	int32 Current() const;
	int32 Cur() const { return CurStep >= 0 ? CurStep : Current(); }
	int32 StepCount() const { return Steps.Num(); }
	const FZStep& Step(int32 I) const { return Steps[I]; }
	/** 0 à venir, 1 en cours, 2 faite. */
	int32 StepState(int32 I) const;
	FString Objective() const;
	FString QuestTitle() const;
	/** Le titre d'une quête (1 à 8) : « QUÊTE 4 · LA PHARMACIE ». */
	static FString QuestName(int32 Act);
	TOptional<FVector2D> Target() const;
	/** Le message de l'étape en cours (ce qu'on entend à une borne). */
	FName MessageId() const;
	bool Fresh() const { return Cur() != Heard; }

	// --- la voix
	const FZRadioLine* Line(FName Id) const { return Lines.Find(Id); }
	/** Un message dans la file ; bMain : passe avant les rappels et remplace ceux en attente. */
	void Say(FName Id, bool bMain = false);
	/** Un petit mot (pièce trouvée…) seulement si personne ne parle. */
	void Event(FName Id);
	/** Coupe ce qui joue et lit ce message tout de suite (borne d'interphone). */
	void PlayNow(FName Id);
	bool Speaking() const;
	bool RadioBusy() const { return Speaking() || Queue.Num() > 0; }
	FString LastWho() const;

	/** La borne dont le plan de zone est affiché (AZInterphone::Listen) ; le HUD le dessine tant qu'on reste à côté. */
	TWeakObjectPtr<AActor> ShownBorne;

	/** Le joueur est-il dans la ville (dehors, au nord du complexe) ? */
	bool InCity() const;
	FVector2D PlayerMap() const;

	static constexpr int32 LastAct = 8;

	/** Partie reprise (UZSaveSubsystem) : pas d'attente d'introduction. */
	void Resumed() { IntroT = 0.f; }

private:
    friend class AZPlayerCharacter;
    TOptional<FVector2D> SharedTarget;
	void LoadLines();
 void TickCendres(float Dt, AZPlayerCharacter* P);
 TWeakObjectPtr<AZZombie> Colosse;
 TWeakObjectPtr<AActor> PisteEclairee;
 TWeakObjectPtr<class USpotLightComponent> Phare;
 void BaliserPiste();
 float SpawnDelay = 0.f;
 float TrackDelay = 0.f;
 UPROPERTY(SaveGame) bool bBossStarted = false;
 bool bWinShown = false;
 UPROPERTY(SaveGame) bool bApproach = false;
	void BuildSteps();
	void Start(FName Id);
	AZPlayerCharacter* Player() const;
	bool HasTool(FName Id) const;
	TOptional<FVector2D> DoorAt(FName Id) const;
	TOptional<FVector2D> SpotAt(FName Id) const;
	TOptional<FVector2D> Nearest(const TArray<FVector2D>& Pts) const;
	FString FinalObj() const;

	TMap<FName, FZRadioLine> Lines;
	TArray<FZStep> Steps;
	TArray<FName> Queue;
	FName Playing;
	FName LastId;
	float PlayUntil = -1.f;
	UPROPERTY(Transient) TObjectPtr<UAudioComponent> VoiceComp;
	int32 CurStep = -1;
	float CurT = 0.f;
	float IntroT = 2.2f;
	ZOuverture::FConduite Conduite;
	float HurtCd = 0.f;
	float Clock = 0.f;
};
