#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "ZCaptures.generated.h"

/**
 * Le tour de captures : des images du jeu tel qu'il tourne, prises toutes seules, pour les montrer à Claude.
 *  - dans l'éditeur (Jouer) ou le jeu : console (touche ²) « zmb.captures » ;
 *  - au lancement : option « -zmbcaptures » (Duo/CAPTURES.bat) ; le jeu se ferme à la fin.
 * Le joueur est posé à chaque endroit (rues, lieux de la ville, complexe, égouts, métro, devant un zombie), attend
 * que l'image se pose (lumière, textures), puis l'image est écrite avec le HUD. Puis les écrans : titre, pause,
 * options, touches, sac (inventaire, carte, quêtes). Pendant le tour : zmb.dieu 1 (rien ne blesse), remis à la fin.
 * Les images : Saved/Screenshots/ZMB_Captures/ (dans le projet, ou à côté du jeu Windows).
 */
UCLASS(NotPlaceable)
class ZMBLAND_API AZCaptures : public AActor
{
	GENERATED_BODY()

public:
	AZCaptures();
	virtual void Tick(float Dt) override;

	/** Lance le tour (un seul à la fois). bQuitAtEnd : fermer le jeu à la fin (option de lancement). */
	static void Start(UWorld* W, bool bQuitAtEnd);
	/** Au lancement d'une carte : si l'option -zmbcaptures est là, le tour part après quelques secondes. */
	static void CheckCommandLine(UWorld* W);

	enum class EKind : uint8 { Monde, Zombie, Titre, Pause, Options, Touches, Sac, Fin };
	struct FShot
	{
		const TCHAR* Name;
		EKind Kind = EKind::Monde;
		FVector From = FVector::ZeroVector;    // repère carte (x, hauteur du sol, z), m
		FVector2D Look = FVector2D::ZeroVector; // point regardé (x, z)
		float Pitch = -4.f;                    // degrés
		FName Tab;                             // sac : l'onglet
	};

private:
	void Begin(int32 I);
	void Shoot(int32 I);
	void Finish();
	void CloseScreens();
	FString Dir() const;

	TArray<FShot> Shots;
	int32 Cur = -1;
	double T0 = 0.0;
	bool bShot = false;
	bool bQuit = false;
	int32 OldGod = 0;
	int32 Written = 0;
	int32 EtapeFinale = 0;
	int32 Checkpoint = 0;
	float NextAction = 0.f;
	void TestChapitre();
};
