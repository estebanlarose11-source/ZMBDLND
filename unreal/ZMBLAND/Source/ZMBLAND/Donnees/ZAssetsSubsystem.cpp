#include "Donnees/ZAssetsSubsystem.h"
#include "Donnees/ZDataSubsystem.h"
#include "ZMBLAND.h"
#include "Engine/StaticMesh.h"
#include "Engine/SkeletalMesh.h"
#include "Animation/AnimSequenceBase.h"
#include "Animation/Skeleton.h"
#include "Animation/AnimSequence.h"
#include "Materials/MaterialInterface.h"
#include "Sound/SoundBase.h"
#include "NiagaraSystem.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"
#include "UObject/SoftObjectPath.h"
#include "Engine/GameInstance.h"
#include "Kismet/GameplayStatics.h"
#include "HAL/IConsoleManager.h"
#include "UObject/UObjectIterator.h"

namespace
{
	/** Repli quand un modèle manque : un cube de 1 m de côté (l'appelant lui donne la bonne taille). */
	const TCHAR* FallbackMesh = TEXT("/Engine/BasicShapes/Cube.Cube");
	const TCHAR* FallbackMaterial = TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial");

	/** « /Game/ZMB/Armes/SM_M4A1 » -> « /Game/ZMB/Armes/SM_M4A1.SM_M4A1 » (les deux écritures sont acceptées). */
	FString FullPath(const FString& P)
	{
		if (P.IsEmpty() || P.Contains(TEXT(".")))
		{
			return P;
		}
		FString Name;
		P.Split(TEXT("/"), nullptr, &Name, ESearchCase::IgnoreCase, ESearchDir::FromEnd);
		return P + TEXT(".") + Name;
	}
}

void UZAssetsSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Collection.InitializeDependency<UZDataSubsystem>();
	Super::Initialize(Collection);
	Reload();

	static FAutoConsoleCommand Cmd(
		TEXT("zmb.assets.relire"),
		TEXT("Relit Content/Data/assets_ue.json"),
		FConsoleCommandDelegate::CreateLambda([]()
		{
			for (TObjectIterator<UZAssetsSubsystem> It; It; ++It)
			{
				if (!It->HasAnyFlags(RF_ClassDefaultObject) && It->GetGameInstance())
				{
					It->Reload();
				}
			}
		}));
}

void UZAssetsSubsystem::Reload()
{
	Paths.Reset();
	Cache.Reset();
	Warned.Reset();
	const UGameInstance* GI = GetGameInstance();
	UZDataSubsystem* Data = GI ? GI->GetSubsystem<UZDataSubsystem>() : nullptr;
	const TSharedPtr<FJsonObject> F = Data ? Data->File(TEXT("assets_ue")) : nullptr;
	if (!F.IsValid())
	{
		return;
	}
	for (const TPair<FString, TSharedPtr<FJsonValue>>& Group : F->Values)
	{
		// Les groupes (« armes », « zombies », « decor »…) ne servent qu'à ranger le fichier.
		const TSharedPtr<FJsonObject>* G = nullptr;
		if (Group.Key == TEXT("_axes_glb") || !Group.Value.IsValid() || !Group.Value->TryGetObject(G))
		{
			continue;
		}
		for (const TPair<FString, TSharedPtr<FJsonValue>>& Entry : (*G)->Values)
		{
			FString P;
			if (Entry.Value.IsValid() && Entry.Value->TryGetString(P) && !P.IsEmpty())
			{
				Paths.Add(FName(*Entry.Key), FullPath(P));
			}
		}
	}
	UE_LOG(LogZMB, Log, TEXT("Registre des modèles : %d identifiants avec un asset"), Paths.Num());
}

FString UZAssetsSubsystem::PathOf(FName Id) const
{
	const FString* P = Paths.Find(Id);
	return P ? *P : FString();
}

UObject* UZAssetsSubsystem::Load(FName Id, UClass* Class)
{
	if (TObjectPtr<UObject>* Hit = Cache.Find(Id))
	{
		return Hit->Get();
	}
	UObject* Obj = nullptr;
	if (const FString* P = Paths.Find(Id))
	{
		Obj = FSoftObjectPath(*P).TryLoad();
		if (Obj && !Obj->IsA(Class))
		{
			UE_LOG(LogZMB, Warning, TEXT("Registre : %s n'est pas un %s (%s)"), *Id.ToString(), *Class->GetName(), **P);
			Obj = nullptr;
		}
	}
	if (!Obj && !Warned.Contains(Id))
	{
		Warned.Add(Id);
		UE_LOG(LogZMB, Log, TEXT("Registre : « %s » n'a pas encore de modèle, repli"), *Id.ToString());
	}
	Cache.Add(Id, Obj);
	return Obj;
}

UStaticMesh* UZAssetsSubsystem::Mesh(FName Id)
{
	UStaticMesh* M = Cast<UStaticMesh>(Load(Id, UStaticMesh::StaticClass()));
	return M ? M : LoadObject<UStaticMesh>(nullptr, FallbackMesh);
}

USkeletalMesh* UZAssetsSubsystem::Skeletal(FName Id)
{
	return Cast<USkeletalMesh>(Load(Id, USkeletalMesh::StaticClass()));
}

UAnimSequence* UZAssetsSubsystem::PersonClip(FName Role, FName Action)
{
	const FString Key = TEXT("pnj/") + Role.ToString();
	USkeletalMesh* Body = Skeletal(FName(*Key));
	const FName Clip(*(Key + TEXT("/") + Action.ToString()));
	UAnimSequence* Sequence = Cast<UAnimSequence>(Load(Clip, UAnimSequence::StaticClass()));
	return Body && Sequence && Body->GetSkeleton() == Sequence->GetSkeleton() ? Sequence : nullptr;
}

UAnimSequenceBase* UZAssetsSubsystem::ZombieAnim(FName Type, FName Key, const USkeletalMesh* Mesh)
{
	const FName Ids[] = {FName(*FString::Printf(TEXT("zombies3d/%s/anim_%s"), *Type.ToString(), *Key.ToString())),
		FName(*FString::Printf(TEXT("zombies3d/anim_%s"), *Key.ToString()))};
	for (const FName& Id : Ids)
	{
		if (!Paths.Contains(Id))
		{
			continue;                       // pas déclarée : pas de ligne « repli » dans le journal pour chaque modèle
		}
		UAnimSequenceBase* A = Cast<UAnimSequenceBase>(Load(Id, UAnimSequenceBase::StaticClass()));
		if (!A)
		{
			continue;
		}
		if (Mesh && Mesh->GetSkeleton() && A->GetSkeleton() != Mesh->GetSkeleton())
		{
			continue;                       // faite pour un autre squelette
		}
		return A;
	}
	return nullptr;
}

UMaterialInterface* UZAssetsSubsystem::Material(FName Id)
{
	UMaterialInterface* M = Cast<UMaterialInterface>(Load(Id, UMaterialInterface::StaticClass()));
	return M ? M : LoadObject<UMaterialInterface>(nullptr, FallbackMaterial);
}

USoundBase* UZAssetsSubsystem::Sound(FName Id)
{
	return Cast<USoundBase>(Load(Id, USoundBase::StaticClass()));
}

UNiagaraSystem* UZAssetsSubsystem::Vfx(FName Id)
{
	return Cast<UNiagaraSystem>(Load(Id, UNiagaraSystem::StaticClass()));
}

TArray<FName> UZAssetsSubsystem::Missing() const
{
	TArray<FName> Out;
	for (const FName& Id : Warned)
	{
		Out.Add(Id);
	}
	return Out;
}

UZAssetsSubsystem* UZAssetsSubsystem::Get(const UObject* WorldContext)
{
	const UGameInstance* GI = UGameplayStatics::GetGameInstance(WorldContext);
	return GI ? GI->GetSubsystem<UZAssetsSubsystem>() : nullptr;
}
