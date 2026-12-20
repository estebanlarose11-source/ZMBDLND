#include "Donnees/ZDataSubsystem.h"
#include "ZMBLAND.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"

FString UZDataSubsystem::Dir()
{
	return FPaths::ProjectContentDir() / TEXT("Data");
}

void UZDataSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	// Les fichiers indispensables sont lus tout de suite : une erreur se voit dès le lancement.
	for (const TCHAR* Name : { TEXT("game"), TEXT("armes"), TEXT("jeu"), TEXT("population"), TEXT("troc"), TEXT("documents") })
	{
		File(Name);
	}
}

TSharedPtr<FJsonObject> UZDataSubsystem::File(const FString& Name)
{
	if (const TSharedPtr<FJsonObject>* Found = Files.Find(Name))
	{
		return *Found;
	}
	const FString Path = Dir() / (Name + TEXT(".json"));
	FString Text;
	TSharedPtr<FJsonObject> Obj;
	if (!FFileHelper::LoadFileToString(Text, *Path))
	{
		UE_LOG(LogZMB, Error, TEXT("Données : fichier introuvable %s"), *Path);
	}
	else
	{
		const TSharedRef<TJsonReader<>> Reader = TJsonReaderFactory<>::Create(Text);
		if (!FJsonSerializer::Deserialize(Reader, Obj) || !Obj.IsValid())
		{
			UE_LOG(LogZMB, Error, TEXT("Données : JSON illisible %s"), *Path);
			Obj.Reset();
		}
		else
		{
			UE_LOG(LogZMB, Log, TEXT("Données : %s (%d champs)"), *Name, Obj->Values.Num());
		}
	}
	Files.Add(Name, Obj);
	return Obj;
}

TSharedPtr<FJsonObject> UZDataSubsystem::Object(const FString& Name, const FString& Field)
{
	const TSharedPtr<FJsonObject> F = File(Name);
	if (!F.IsValid())
	{
		return nullptr;
	}
	const TSharedPtr<FJsonObject>* Out = nullptr;
	return F->TryGetObjectField(Field, Out) ? *Out : nullptr;
}

TArray<TSharedPtr<FJsonValue>> UZDataSubsystem::Array(const FString& Name, const FString& Field)
{
	const TSharedPtr<FJsonObject> F = File(Name);
	const TArray<TSharedPtr<FJsonValue>>* Out = nullptr;
	if (F.IsValid() && F->TryGetArrayField(Field, Out))
	{
		return *Out;
	}
	return {};
}

UZDataSubsystem* UZDataSubsystem::Get(const UObject* WorldContext)
{
	const UGameInstance* GI = UGameplayStatics::GetGameInstance(WorldContext);
	return GI ? GI->GetSubsystem<UZDataSubsystem>() : nullptr;
}
