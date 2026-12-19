#include "Monde/ZInstances.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Engine/StaticMesh.h"

AZInstances::AZInstances()
{
	PrimaryActorTick.bCanEverTick = false;
	Instances = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("Instances"));
	RootComponent = Instances;
	Instances->SetMobility(EComponentMobility::Static);
	Instances->SetCollisionProfileName(TEXT("BlockAll"));
}

void AZInstances::SetMesh(UStaticMesh* Mesh)
{
	Instances->SetStaticMesh(Mesh);
}

void AZInstances::SetInstances(const TArray<FTransform>& WorldTransforms)
{
	Modify();
	Instances->Modify();
	Instances->ClearInstances();
	Instances->AddInstances(WorldTransforms, /*bShouldReturnIndices*/ false, /*bWorldSpace*/ true);
}

int32 AZInstances::Count() const
{
	return Instances->GetInstanceCount();
}
