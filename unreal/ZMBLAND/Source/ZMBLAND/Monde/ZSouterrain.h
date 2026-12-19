#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Monde/ZInteractable.h"
#include "ZSouterrain.generated.h"

class UAudioComponent;
class ULocalLightComponent;
class UMaterialInstanceDynamic;
class ULightComponent;
class UExponentialHeightFogComponent;
class USkyLightComponent;

/** Une lumière du souterrain : fixe, qui grésille ou faible qui vacille lentement (souterrain.gd _light). */
USTRUCT()
struct FZLumiereSous
{
	GENERATED_BODY()

	UPROPERTY() TObjectPtr<ULocalLightComponent> L;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Emit;    // le tube ou la lampe qui brille avec elle
	float Base = 0.f;
	float EmitBase = 0.f;
	uint8 Kind = 0;                                           // 0 fixe, 1 grésille, 2 faible
	float Seed = 0.f;
};

/**
 * Le souterrain (lot U8e, souterrain.gd) : les égouts sous la rue et la station de métro Bellevigne (ligne 4), posés
 * 40 m sous la ville (unreal/Outils/decaler_souterrain.py). La coque et le décor fixe sont des morceaux de la carte
 * (Outils/construire_souterrain.py) ; la rame, les bancs et le tourniquet sont des modèles posés par l'import.
 *
 * Ici, ce qui vit : les lumières (fixes, qui grésillent, faibles), les néons allumés du quai, l'eau de la cunette et du
 * bassin, les inscriptions, les murs bas invisibles (on ne descend ni dans la cunette ni sur les voies : on passe par
 * la passerelle, le caillebotis et la rame), les passages (plaque d'égout de la rue, regard d'arrivée, escalier de
 * la station, bouche de métro derrière le barrage) avec un fondu au noir, les sorties condamnées, l'état « Sous » de la
 * progression (1 égouts, 2 métro, 3 ressorti derrière le barrage), l'ambiance (eau, tunnel, gouttes). Pendant qu'on
 * est dessous, le soleil, le ciel et la brume de la ville sont baissés (dans Godot, la ville était cachée).
 */
UCLASS()
class ZMBLAND_API AZSouterrain : public AActor, public IZInteractable
{
	GENERATED_BODY()

public:
	AZSouterrain();

	/** Plan en mètres. Les sorties ne comprennent que les remontées praticables. */
	static void ParcourirPlan(TFunctionRef<void(FVector2D, FVector2D, int32)> Salle,
		TFunctionRef<void(FVector2D)> Sortie);
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void Tick(float Dt) override;

	virtual float InteractScore(const AZPlayerCharacter* P) const override;
	virtual bool Prompt(const AZPlayerCharacter* P, FZPrompt& Out) const override;
	virtual void Interact(AZPlayerCharacter* P) override;

	/** La zone sous la ville en ce point (repère carte, m) : 0 dehors, 1 égouts, 2 métro. */
	static int32 ZoneAt(const FVector& Map);

	/** Profondeur du souterrain (m, repère carte). */
	static constexpr double SousY = -40.0;

private:
	void Build();
	void AddLight(const FVector& MapAt, const FLinearColor& Col, float Energy, float RangeM, uint8 Kind, bool bShadow,
		const FVector& SpotDir = FVector::ZeroVector, float Angle = 35.f, UMaterialInstanceDynamic* Emit = nullptr, float EmitBase = 0.f);
	void AddText(const TCHAR* Name, const FString& Txt, float SizeM, const FColor& Col, const FVector& MapAt, float Ry);
	void AddBlock(const TCHAR* Name, double X0, double Z0, double X1, double Z1, double Y0, double Y1);
	void AddWater(const TCHAR* Name, double X0, double Z0, double X1, double Z1, double Y, const FLinearColor& Col);
	int32 Nearest(const FVector2D& Me, bool& bDeny) const;
	void Go(int32 Link);
	void Jump();
	void SetUnder(bool bNow);
	void CaptureCity();
	void ApplyCity();

	UPROPERTY() TObjectPtr<USceneComponent> Base;
	UPROPERTY() TArray<FZLumiereSous> Lums;
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Mids;
	UPROPERTY() TObjectPtr<UAudioComponent> AmbE;
	UPROPERTY() TObjectPtr<UAudioComponent> AmbM;

	// la ville au-dessus : intensités d'origine, baissées pendant qu'on est dessous
	TArray<TWeakObjectPtr<ULightComponent>> CityLights;
	TArray<float> CityLightBase;
	TArray<TWeakObjectPtr<USkyLightComponent>> CitySkies;
	TArray<float> CitySkyBase;
	TWeakObjectPtr<UExponentialHeightFogComponent> Fog;
	FVector2D FogBase = FVector2D::ZeroVector;      // densité, décroissance avec la hauteur
	bool bCaptured = false;

	bool bUnder = false;
	float CityK = 1.f;                 // 1 : la ville éclairée ; 0 : éteinte (on est dessous)
	float T = 0.f;
	float DripT = 3.f;
	float VolE = -80.f;
	float VolM = -80.f;
	int32 PendingLink = -1;            // le passage en cours (fondu au noir)
	float FadeT = 0.f;
	int32 Steps = 0;                   // compteur des noms de composants
};
