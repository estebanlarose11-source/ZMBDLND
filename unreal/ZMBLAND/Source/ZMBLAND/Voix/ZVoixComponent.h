#pragma once
#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "ZVoixComponent.generated.h"

DECLARE_DYNAMIC_MULTICAST_DELEGATE_FourParams(FZVoixLigne, FString, Qui, FString, Texte, FString, AudioId, float, Duree);
DECLARE_DYNAMIC_MULTICAST_DELEGATE(FZVoixFin);

UCLASS(ClassGroup=(ZMB),meta=(BlueprintSpawnableComponent))
class UZVoixComponent : public UActorComponent
{
 GENERATED_BODY()
public:
 UZVoixComponent();
 virtual void BeginPlay() override;
 virtual void TickComponent(float Delta, ELevelTick Type, FActorComponentTickFunction* Tick) override;
 UPROPERTY(BlueprintAssignable) FZVoixLigne Ligne;
 UPROPERTY(BlueprintAssignable) FZVoixFin Couper;
 UFUNCTION(BlueprintCallable) bool Parler(AActor* Cible, FString Nom, FString Contexte, bool AllieSauve);
 UFUNCTION(BlueprintCallable) bool Reagir(FString Nom, FString Evenement);
 UFUNCTION(BlueprintCallable) void Etat(bool Danger, bool Radio, bool Discret);
 UFUNCTION(BlueprintCallable) void StopVoix();
private:
 struct FTexte { FString Qui,Texte,Son; float Duree; };
 struct FBloc { FString Id,Nom,Event,Cond; TArray<FTexte> Textes; };
 TArray<FBloc> Banque;
 TSet<FString> Lus;
 TWeakObjectPtr<AActor> Partenaire;
 int32 Actif=INDEX_NONE, Position=0;
 double Suite=0,Auto=0,Discussion=0,Urgence=0;
 bool Combat=false,Occupe=false,Furtif=false,Dialogue=false;
 bool Choisir(const FString& Nom,const FString& Event,const FString& Cond);
 bool Proche(AActor* Cible) const;
 void Avancer();
};
