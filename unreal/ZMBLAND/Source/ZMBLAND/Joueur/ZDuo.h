#pragma once
#include "CoreMinimal.h"
#include "ZDuo.generated.h"

USTRUCT()
struct FZDuoProp
{
    GENERATED_BODY()
    UPROPERTY() TObjectPtr<class UStaticMesh> Mesh = nullptr;
    UPROPERTY() TObjectPtr<class UMaterialInterface> Surface = nullptr;
    UPROPERTY() FTransform Pose = FTransform::Identity;
    UPROPERTY() bool bBlocks = false;
};

// Etat envoyé par l'hôte au seul propriétaire du second personnage.
// Les cartes et ensembles sont convertis en tableaux pour la réplication Unreal.
USTRUCT()
struct FZDuo
{
    GENERATED_BODY()
    UPROPERTY() TArray<FName> Pieces;
    UPROPERTY() TArray<FName> Placed;
    UPROPERTY() TArray<FName> PieceSpotKeys;
    UPROPERTY() TArray<int32> PieceSpotValues;
    UPROPERTY() int32 Valves = 0;
    UPROPERTY() int32 Turbine = 0;
    UPROPERTY() float TurbineT = 0.f;
    UPROPERTY() bool bCitySeen = false;
    UPROPERTY() bool bHouseIn = false;
    UPROPERTY() int32 Vaccine = 0;
    UPROPERTY() int32 PharmKey = 0;
    UPROPERTY() int32 Stab = 0;
    UPROPERTY() bool bLabSeen = false;
    UPROPERTY() int32 Machine = 0;
    UPROPERTY() float MachineT = 0.f;
    UPROPERTY() bool bPlan = false;
    UPROPERTY() int32 Sous = 0;
    UPROPERTY() int32 Jerrican = 0;
    UPROPERTY() int32 Final = 0;
    UPROPERTY() int32 FinalLeft = 0;
    UPROPERTY() int32 Extraction = 0;
    UPROPERTY() int32 Heard = 0;
    UPROPERTY() FVector2D KeyAt = FVector2D::ZeroVector;
    UPROPERTY() float ExtractLeft = 0.f;
    UPROPERTY() bool bCamille = false;
    UPROPERTY() bool bMarc = false;
    UPROPERTY() bool bElise = false;
    UPROPERTY() bool bEvidence = false;
    UPROPERTY() bool bPhoto = false;
    UPROPERTY() bool bIntercept = false;
    UPROPERTY() bool bKit = false;
    UPROPERTY() bool bOrder = false;
    UPROPERTY() bool bExitOpen = false;
    UPROPERTY() bool bPhaseTwo = false;
    UPROPERTY() float BossHealth = 0.f;
    UPROPERTY() bool bBossStarted = false;
    UPROPERTY() bool bApproach = false;
    UPROPERTY() TArray<FName> OpenZones;
    UPROPERTY() TArray<FName> CodesKeys;
    UPROPERTY() TArray<FString> CodesValues;
    UPROPERTY() TArray<FName> FoundDocs;
    UPROPERTY() TArray<FName> DoneSpots;
    UPROPERTY() TArray<FName> CutLocks;
    UPROPERTY() TArray<FName> TakenGuns;
    UPROPERTY() int32 Power = 0;
    UPROPERTY() int32 Survivant = 0;
    UPROPERTY() int32 Trocs = 0;
    UPROPERTY() TArray<FName> ItemsKeys;
    UPROPERTY() TArray<int32> ItemsValues;
    UPROPERTY() TArray<FName> Belt;
    UPROPERTY() TArray<FName> Tools;
    UPROPERTY() int32 Bleed = 0;
    UPROPERTY() int32 Leg = 0;
    UPROPERTY() float LegT = 0.f;
    UPROPERTY() bool bBite = false;
    UPROPERTY() float Infect = 0.f;
    UPROPERTY() float DoseT = 0.f;
    UPROPERTY() int32 Step = -1;
    UPROPERTY() int32 Kills = 0;
    UPROPERTY() int32 Heads = 0;
    UPROPERTY() int32 Seconds = 0;
    UPROPERTY() FName Diff;
    UPROPERTY() TArray<FVector> Markers;
    UPROPERTY() TArray<FZDuoProp> Props;
    UPROPERTY() bool bBossVisible = false;
    UPROPERTY() FVector2D Goal = FVector2D::ZeroVector;
    UPROPERTY() bool bHasGoal = false;
    UPROPERTY() bool bHasPlan = false;
    UPROPERTY() FVector PlanAt = FVector::ZeroVector;
    UPROPERTY() bool bVictory = false;
    UPROPERTY() bool bInside = false;
    UPROPERTY() FString Hint;
    UPROPERTY() float Hold = 0.f;
    UPROPERTY() float Elapsed = -1.f;
    UPROPERTY() bool bCan = false;
    UPROPERTY() TArray<FName> Calibres;
    UPROPERTY() TArray<int32> Rounds;
    UPROPERTY() FVector2D Boss = FVector2D::ZeroVector;
};
