#include "ZVoixComponent.h"
#include "Dom/JsonObject.h"
#include "Serialization/JsonSerializer.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "GameFramework/Actor.h"
#include "Engine/World.h"

UZVoixComponent::UZVoixComponent(){PrimaryComponentTick.bCanEverTick=true;}
void UZVoixComponent::BeginPlay(){
 Super::BeginPlay();
 FString S;
 TArray<TSharedPtr<FJsonValue>> Rows;
 if(!FFileHelper::LoadFileToString(S,*(FPaths::ProjectContentDir()/TEXT("Data/julien.json"))) ||
 !FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(S),Rows)){
 UE_LOG(LogTemp,Warning,TEXT("Banque de Julien absente ou illisible"));return;}
 for(const auto& R:Rows){
 auto O=R->AsObject();if(!O)continue;
 FBloc B;
 B.Id=O->GetStringField(TEXT("id"));B.Nom=O->GetStringField(TEXT("who"));
 B.Event=O->GetStringField(TEXT("event"));B.Cond=O->GetStringField(TEXT("condition"));
 for(const auto& V:O->GetArrayField(TEXT("lines"))){
 auto L=V->AsObject();if(!L)continue;
 B.Textes.Add(FTexte{L->GetStringField(TEXT("who")),L->GetStringField(TEXT("txt")),L->GetStringField(TEXT("audio")),float(L->GetNumberField(TEXT("seconds")))});
 }
 if(B.Textes.Num())Banque.Add(MoveTemp(B));
 }
}
bool UZVoixComponent::Proche(AActor* C) const{
 return IsValid(C)&&C!=GetOwner()&&GetOwner()->GetDistanceTo(C)<=250.f;
}
bool UZVoixComponent::Choisir(const FString& N,const FString& E,const FString& C){
 TArray<int32> A;
 for(int32 I=0;I<Banque.Num();++I){
 const auto& B=Banque[I];
 if(B.Nom==N&&B.Event==E&&B.Cond==C&&!Lus.Contains(B.Id))A.Add(I);}
 if(!A.Num())return false;
 Actif=A[FMath::RandHelper(A.Num())];Position=0;
 Lus.Add(Banque[Actif].Id);return true;
}
bool UZVoixComponent::Parler(AActor* C,FString N,FString K,bool Sauve){
 double T=GetWorld()->GetTimeSeconds();
 if(!Sauve||Combat||Occupe||Furtif||Actif!=INDEX_NONE||T<Discussion||!Proche(C))return false;
 if(!Choisir(N,TEXT("parler"),K)&&!Choisir(N,TEXT("parler"),TEXT("libre")))return false;
 Dialogue=true;Partenaire=C;Discussion=T+15;Auto=T+28;Avancer();return true;
}
bool UZVoixComponent::Reagir(FString N,FString E){
 double T=GetWorld()->GetTimeSeconds();
 bool Alerte=E==TEXT("danger");
 if(Occupe||Furtif||E==TEXT("parler"))return false;
 if(Alerte){
 if(T<Urgence||N==TEXT("Julien"))return false;
 StopVoix();Urgence=T+12;
 }else{
 if(Actif!=INDEX_NONE||T<Auto)return false;
 if((E==TEXT("kill")||E==TEXT("close")||E==TEXT("head"))&&FMath::FRand()>.18f)return false;
 }
 if(!Choisir(N,E,TEXT("libre")))return false;
 Auto=T+FMath::RandRange(24,48);Avancer();return true;
}
void UZVoixComponent::Etat(bool D,bool R,bool F){
 Combat=D;Occupe=R;Furtif=F;
 if(R||F||(D&&Dialogue))StopVoix();
}
void UZVoixComponent::StopVoix(){
 if(Actif==INDEX_NONE)return;
 Actif=INDEX_NONE;Dialogue=false;Partenaire.Reset();Couper.Broadcast();
}
void UZVoixComponent::Avancer(){
 const auto& L=Banque[Actif].Textes;
 if(Position>=L.Num()){StopVoix();return;}
 const auto& X=L[Position++];Suite=GetWorld()->GetTimeSeconds()+X.Duree+.22;
 Ligne.Broadcast(X.Qui,X.Texte,X.Son,X.Duree);
}
void UZVoixComponent::TickComponent(float D,ELevelTick T,FActorComponentTickFunction* F){
 Super::TickComponent(D,T,F);
 if(Actif==INDEX_NONE)return;
 if(Dialogue&&!Proche(Partenaire.Get())){StopVoix();return;}
 if(GetWorld()->GetTimeSeconds()>=Suite)Avancer();
}
