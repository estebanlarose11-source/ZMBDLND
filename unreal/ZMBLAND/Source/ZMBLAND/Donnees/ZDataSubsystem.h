#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Dom/JsonObject.h"
#include "ZDataSubsystem.generated.h"

/**
 * Les données du jeu, reprises telles quelles de la version Godot (Content/Data/*.json) :
 * game.json (carte du complexe, zones, portes, points d'apparition), ville.json et rues.json (la ville),
 * armes.json, troc.json, documents.json, radio.json (étapes de l'histoire), materiaux.json, vivant.json.
 *
 * Toutes les coordonnées y sont en mètres Godot : passer par ZCoord pour les placer dans Unreal.
 */
UCLASS()
class ZMBLAND_API UZDataSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;

	/** Le fichier Content/Data/<Name>.json (lu une fois, gardé en mémoire). nullptr s'il manque. */
	TSharedPtr<FJsonObject> File(const FString& Name);

	/** Raccourci : un champ de premier niveau d'un fichier (ex. File("game") -> "START"). */
	TSharedPtr<FJsonObject> Object(const FString& Name, const FString& Field);
	TArray<TSharedPtr<FJsonValue>> Array(const FString& Name, const FString& Field);

	/** Dossier des données (Content/Data). */
	static FString Dir();

	static UZDataSubsystem* Get(const UObject* WorldContext);

private:
	TMap<FString, TSharedPtr<FJsonObject>> Files;
};
