#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "ZInstances.generated.h"

class UInstancedStaticMeshComponent;
class UStaticMesh;

/**
 * Un même maillage répété beaucoup de fois (herbes, papiers, pièces du kit modulaire) : un seul acteur, des instances.
 * Posé par Content/Python/zmb_import_carte.py (port des MultiMeshInstance3D de la version Godot).
 */
UCLASS()
class ZMBLAND_API AZInstances : public AActor
{
	GENERATED_BODY()

public:
	AZInstances();

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "ZMB")
	TObjectPtr<UInstancedStaticMeshComponent> Instances;

	/** Identifiant ou fichier d'origine (pour retrouver ce que remplace un futur modèle). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "ZMB")
	FString Origine;

	UFUNCTION(BlueprintCallable, Category = "ZMB")
	void SetMesh(UStaticMesh* Mesh);

	/** Remplace toutes les instances (transformations dans le repère du monde). */
	UFUNCTION(BlueprintCallable, Category = "ZMB")
	void SetInstances(const TArray<FTransform>& WorldTransforms);

	UFUNCTION(BlueprintCallable, Category = "ZMB")
	int32 Count() const;
};
