#include "Outils/ZEditorOutils.h"
#include "ZMBLAND.h"
#include "Core/ZCoord.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/Actor.h"
#include "NavMesh/NavMeshBoundsVolume.h"
#include "NavigationSystem.h"

#if WITH_EDITOR
#include "ActorFactories/ActorFactory.h"
#include "AssetCompilingManager.h"
#include "Builders/CubeBuilder.h"
#include "RenderingThread.h"
#include "ShaderCompiler.h"
#include "UObject/UObjectGlobals.h"
#endif

FVector UZEditorOutils::CreerNavigation(UObject* WorldContext, float Marge)
{
#if WITH_EDITOR
	UWorld* World = WorldContext ? WorldContext->GetWorld() : nullptr;
	if (!World)
	{
		return FVector::ZeroVector;
	}
	static const FName Tag(TEXT("zmb_nav"));
	FBox Box(ForceInit);
	for (TActorIterator<AActor> It(World); It; ++It)
	{
		AActor* A = *It;
		if (A->ActorHasTag(Tag))
		{
			continue;
		}
		if (A->ActorHasTag(TEXT("zmb_carte")) || A->ActorHasTag(TEXT("zmb_gris")))
		{
			const FBox B = A->GetComponentsBoundingBox(true);
			if (B.IsValid && B.GetExtent().GetMax() < 500000.f)
			{
				Box += B;
			}
		}
	}
	if (!Box.IsValid)
	{
		UE_LOG(LogZMB, Warning, TEXT("Navigation : aucun décor (zmb_carte / zmb_gris) dans la carte"));
		return FVector::ZeroVector;
	}
	// le souterrain (lot U8e), 40 m sous la ville : ses murs bas invisibles sont posés en jeu, sa coque est de la carte
	Box += FBox(ZCoord::ToUE(-77.0, -42.5, -71.0), ZCoord::ToUE(-13.0, -33.0, 11.0));
	Box += FBox(ZCoord::ToUE(-197., -1., -85.), ZCoord::ToUE(253., 15., 315.));
	Box = Box.ExpandBy(Marge);
	for (TActorIterator<ANavMeshBoundsVolume> It(World); It; ++It)
	{
		if (It->ActorHasTag(Tag))
		{
			World->EditorDestroyActor(*It, true);
		}
	}
	FActorSpawnParameters P;
	P.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	ANavMeshBoundsVolume* V = World->SpawnActor<ANavMeshBoundsVolume>(Box.GetCenter(), FRotator::ZeroRotator, P);
	if (!V)
	{
		return FVector::ZeroVector;
	}
	UCubeBuilder* Cube = NewObject<UCubeBuilder>();
	const FVector Size = Box.GetSize();
	Cube->X = Size.X;
	Cube->Y = Size.Y;
	Cube->Z = Size.Z;
	UActorFactory::CreateBrushForVolumeActor(V, Cube);
	V->Tags.Add(Tag);
	V->SetActorLabel(TEXT("ZMB_Navigation"));
	V->SetFolderPath(TEXT("ZMB"));
	if (UNavigationSystemV1* Nav = FNavigationSystem::GetCurrent<UNavigationSystemV1>(World))
	{
		Nav->OnNavigationBoundsUpdated(V);
		Nav->Build();
	}
	UE_LOG(LogZMB, Log, TEXT("Navigation : volume de %.0f x %.0f x %.0f m"), Size.X / 100.f, Size.Y / 100.f, Size.Z / 100.f);
	return Size;
#else
	return FVector::ZeroVector;
#endif
}

int32 UZEditorOutils::AttendreCompilation(bool bLibererMemoire)
{
#if WITH_EDITOR
	FAssetCompilingManager::Get().FinishAllCompilation();
	if (GShaderCompilingManager)
	{
		GShaderCompilingManager->FinishAllCompilation();
	}
	FAssetCompilingManager::Get().ProcessAsyncTasks();
	FlushRenderingCommands();
	if (bLibererMemoire)
	{
		CollectGarbage(GARBAGE_COLLECTION_KEEPFLAGS, true);
		FlushRenderingCommands();
	}
	return GShaderCompilingManager ? GShaderCompilingManager->GetNumRemainingJobs() : 0;
#else
	return 0;
#endif
}
