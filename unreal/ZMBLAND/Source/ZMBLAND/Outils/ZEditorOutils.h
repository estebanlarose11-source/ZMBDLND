#pragma once

#include "CoreMinimal.h"
#include "Kismet/BlueprintFunctionLibrary.h"
#include "ZEditorOutils.generated.h"

/**
 * Outils appelés par les scripts Python de l'éditeur (unreal.ZEditorOutils.…). Sans effet dans le jeu.
 */
UCLASS()
class ZMBLAND_API UZEditorOutils : public UBlueprintFunctionLibrary
{
	GENERATED_BODY()

public:
	/**
	 * Pose (ou refait) le volume de navigation des zombies autour de toute la carte : la boîte qui contient le décor
	 * importé (acteurs marqués « zmb_carte ») et la maquette grise, agrandie de Marge cm. Python ne sait pas donner
	 * une forme à un volume : d'où cette fonction. Renvoie la taille de la boîte (cm), zéro en cas d'échec.
	 */
	UFUNCTION(BlueprintCallable, Category = "ZMB|Editeur", meta = (WorldContext = "WorldContext"))
	static FVector CreerNavigation(UObject* WorldContext, float Marge = 300.f);

	/**
	 * Entre deux imports : attend la fin des compilations en cours (textures, maillages, Nanite, shaders), vide les
	 * commandes du rendu puis libère la mémoire (ramasse-miettes). Sans cela, l'import de centaines de fichiers dans
	 * un seul script entasse tout en mémoire vive et vidéo jusqu'au plantage. Renvoie le nombre de shaders restants.
	 */
	UFUNCTION(BlueprintCallable, Category = "ZMB|Editeur")
	static int32 AttendreCompilation(bool bLibererMemoire = true);
};
