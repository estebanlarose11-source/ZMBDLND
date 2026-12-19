#pragma once

#include "CoreMinimal.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Components/StaticMeshComponent.h"
#include "Dom/JsonObject.h"

/** Petits outils partagés par les acteurs du monde (lot U7) : pièces taillées en cubes, matières de la carte. */
namespace ZMonde
{
	/** Le cube d'Unreal : 100 unités de côté, centré ; une échelle de 1 = 1 m. */
	inline UStaticMesh* Cube() { return LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube")); }
	inline UStaticMesh* Plane() { return LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Plane.Plane")); }
	inline UStaticMesh* Cylinder() { return LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder")); }

	/** L'instance de matière de la carte (zmb_import_carte.py) : MI_<matière>, sinon la matière de base d'Unreal. */
	inline UMaterialInterface* Mat(const FString& Key)
	{
		const FString Path = FString::Printf(TEXT("/Game/ZMB/Materiaux/Instances/Carte/MI_%s.MI_%s"), *Key, *Key);
		if (UMaterialInterface* M = LoadObject<UMaterialInterface>(nullptr, *Path, nullptr, LOAD_NoWarn | LOAD_Quiet))
		{
			return M;
		}
		return LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	}

	/** Une matière unie (teinte, rugosité, métal, émission) faite sur le maître M_ZMB_Surface. */
	inline UMaterialInstanceDynamic* Solid(UObject* Outer, const FLinearColor& Col, float Rough = 0.8f, float Metal = 0.f, float Emit = 0.f)
	{
		UMaterialInterface* Base = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/ZMB/Materiaux/Maitres/M_ZMB_Surface.M_ZMB_Surface"), nullptr, LOAD_NoWarn | LOAD_Quiet);
		if (!Base)
		{
			Base = LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
		}
		UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(Base, Outer);
		M->SetVectorParameterValue(TEXT("Teinte"), Col);
		M->SetVectorParameterValue(TEXT("Color"), Col);          // matière de base d'Unreal, faute de mieux
		M->SetScalarParameterValue(TEXT("Rugosite"), Rough);
		M->SetScalarParameterValue(TEXT("Metal"), Metal);
		if (Emit > 0.f)
		{
			M->SetVectorParameterValue(TEXT("Emission"), Col);
			M->SetScalarParameterValue(TEXT("EmissionForce"), Emit);
		}
		return M;
	}

	/** Une pièce taillée : un cube de taille S (m), posé en P (m, repère de l'acteur), sans ombre portée si petite. */
	inline UStaticMeshComponent* Piece(AActor* Owner, USceneComponent* Parent, const FName& Name, const FVector& S, const FVector& P, UMaterialInterface* M, bool bCollide)
	{
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Owner, Name);
		C->SetStaticMesh(Cube());
		C->SetupAttachment(Parent);
		C->SetRelativeScale3D(S);
		C->SetRelativeLocation(P * 100.f);
		C->SetMaterial(0, M);
		C->SetCollisionProfileName(bCollide ? TEXT("BlockAll") : TEXT("NoCollision"));
		C->SetCanEverAffectNavigation(bCollide);
		C->SetCastShadow(S.GetMin() > 0.05f);
		C->RegisterComponent();
		return C;
	}

	inline double Num(const TSharedPtr<FJsonObject>& O, const TCHAR* K, double Def = 0.0) { double V = Def; O->TryGetNumberField(K, V); return V; }
	inline bool Bool(const TSharedPtr<FJsonObject>& O, const TCHAR* K) { bool V = false; O->TryGetBoolField(K, V); return V; }
	inline FString Str(const TSharedPtr<FJsonObject>& O, const TCHAR* K) { FString V; O->TryGetStringField(K, V); return V; }
}
