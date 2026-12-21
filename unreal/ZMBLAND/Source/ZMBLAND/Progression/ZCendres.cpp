#include "Progression/ZProgressionSubsystem.h"
#include "Core/ZCoord.h"
#include "Interface/ZMenuWidget.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Monde/ZMondeSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Zombies/ZZombie.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "Components/AudioComponent.h"
#include "Monde/ZMondeOutils.h"
#include "Components/SpotLightComponent.h"
#include "Audio/ZAudioSubsystem.h"

namespace ZCendres
{
 const FVector2D Reserve(13.4,60.1), Police(-17.45,64.2), Depot(19.5,140.1), Piste(70.,142.);
 constexpr double Rayon = 6.;
}

int32 UZProgressionSubsystem::EvacCount() const
{
 return 2 + int32(bCamille) + int32(bMarc) + int32(GetWorld()->GetNumPlayerControllers() > 1 || GetWorld()->GetNetMode()==NM_Client);
}

FString UZProgressionSubsystem::CendresPrompt(const AZPlayerCharacter* User) const
{
 if (!User) User=Player();
 if (!User) return {};
 const FVector Map=ZCoord::ToMap(User->GetActorLocation());
 if (Map.Y < -1.5 || Map.Z <= 16.5) return {};
 const FVector2D Here(Map.X, Map.Z);
 if (Final == 0)
 {
  if (Stab && !bMarc && FVector2D::Distance(Here,ZCendres::Reserve)<2.8)
   return TEXT("Tirer le verrou de la réserve · sauver Marc");
  if (bPlan && !bEvidence && FVector2D::Distance(Here,ZCendres::Police)<2.8)
   return TEXT("Photographier le registre Cendres");
 }
 if (Final == 1 && bOrder && !bExitOpen && FVector2D::Distance(Here,ZCendres::Depot)<3.)
  return TEXT("Actionner la poignée de secours");
 if (Extraction == 3 && FVector2D::Distance(Here,ZCendres::Piste)<=ZCendres::Rayon)
  return FString::Printf(TEXT("Embarquer · %d personnes"),EvacCount());
 return FString();
}

void UZProgressionSubsystem::CendresUse(AZPlayerCharacter* User)
{
 if (!User) User=Player();
 if (!User || CendresPrompt(User).IsEmpty()) return;
 const FVector Map=ZCoord::ToMap(User->GetActorLocation());
 if (Final == 0)
 {
  if (FVector2D::Distance(FVector2D(Map.X,Map.Z),ZCendres::Reserve)<2.8)
  {
   bMarc = true;
   if (!bCamille) { Say("seul"); Say("mensonge"); }
   Say("marc_ok");
  }
  else { bEvidence = true; Say("preuve"); }
 }
 else if (Final == 1)
 {
  bExitOpen = true;
  Say(bMarc ? FName("mardi") : FName("liste"));
 }
 else if (Extraction == 3)
 {
  for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
  {
   auto* Ally=It->Get() ? Cast<AZPlayerCharacter>(It->Get()->GetPawn()) : nullptr;
   if (!Ally || !Ally->IsAlive()) { User->Say(TEXT("Attends ton équipe")); return; }
   const FVector At=ZCoord::ToMap(Ally->GetActorLocation());
   if (At.Y < -1.5 || FVector2D::Distance(FVector2D(At.X,At.Z),ZCendres::Piste)>ZCendres::Rayon)
   { User->Say(TEXT("Regroupez-vous tous dans la zone")); return; }
  }
  for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
   if (It->Get() && It->Get()->GetPawn()) It->Get()->GetPawn()->SetCanBeDamaged(false);
  Extraction = 4;
  if (auto* P = Player()) P->SetCanBeDamaged(false);
  Say(EvacCount()>2 ? FName("compter") : FName("oublie"));
  Say("mercier"); Say("a_bord");
 }
}

void UZProgressionSubsystem::FreeElise()
{
 if (bElise || Machine<3 || Final!=0) return;
 bElise = true;
 Say("retrouve");
 Say(EvacCount()>2 ? FName("debut") : FName("ensemble"));
 Say("poste");
 if (bCamille) Say("poste_cam");
 if (bMarc) Say("poste_marc");
}

void UZProgressionSubsystem::Betrayal()
{
 bElise = true;
 Say("depot_ok",true); Say("pourquoi"); Say("ordre"); Say("operateur"); Say("ouvrez");
}

void UZProgressionSubsystem::BaliserPiste()
{
 const FVector Centre = ZCoord::Ground(ZCendres::Piste.X,ZCendres::Piste.Y,.06);
 if (!PisteEclairee.IsValid())
 {
  AActor* Piste=GetWorld()->SpawnActor<AActor>();
  if (!Piste) return;
  auto* Root=NewObject<USceneComponent>(Piste);
  Piste->SetRootComponent(Root);
  Root->RegisterComponent();
  Piste->SetActorLocation(Centre);
  auto* Ambre=ZMonde::Solid(Piste,FLinearColor(.97,.28,.05),.6f,0.f,12.f);
  auto* Vert=ZMonde::Solid(Piste,FLinearColor(.18,.93,.58),.6f,0.f,14.f);
  for (int32 I=0;I<12;++I)
  {
   const FVector Bord=FVector(100.*ZCendres::Rayon,0,0).RotateAngleAxis(30.*I,FVector::UpVector);
   auto* Feu=NewObject<UStaticMeshComponent>(Piste);
   Feu->SetupAttachment(Root);
   Feu->SetCanEverAffectNavigation(false);
   Feu->SetCollisionEnabled(ECollisionEnabled::NoCollision);
   Feu->SetStaticMesh(ZMonde::Cylinder());
   Feu->SetRelativeLocation(Bord);
   Feu->SetRelativeScale3D(FVector(.18,.18,.12));
   Feu->SetMaterial(0, I%3==0 ? Vert : Ambre);
   Feu->SetCastShadow(false);
   Feu->RegisterComponent();
  }
  auto* Spot=NewObject<USpotLightComponent>(Piste);
  Spot->SetupAttachment(Root);
  Spot->SetMobility(EComponentMobility::Movable);
  Spot->SetCastShadows(false);
  Spot->SetLightColor(FLinearColor(.77,.87,1.));
  Spot->SetIntensityUnits(ELightUnits::Candelas);
  Spot->SetAttenuationRadius(4800.f);
  Spot->SetInnerConeAngle(9.f);
  Spot->SetOuterConeAngle(23.f);
  Spot->SetVisibility(false);
  Spot->RegisterComponent();
  Phare=Spot;
  PisteEclairee=Piste;
 }
 if (auto* Spot=Phare.Get())
 {
  const float K=Extraction>=3 ? 1.f : FMath::SmoothStep(0.f,1.f,1.f-ExtractLeft/15.f);
  const FVector Pos=Centre+FMath::Lerp(FVector(-1800.,1200.,3450.),FVector(0,0,920),double(K));
  Spot->SetWorldLocationAndRotation(Pos,(Centre-Pos).Rotation());
  Spot->SetIntensity(K*14500.f);
  Spot->SetVisibility(K>0.f && Extraction<4);
 }
}

void UZProgressionSubsystem::TickCendres(float Dt, AZPlayerCharacter* P)
{
 if (!Final)
 {
  const auto* M = UZMondeSubsystem::Get(this);
  if (!bPhoto && M && M->ZoneOpen("labo") && !bCitySeen && !InCity() && Sous==0)
  {
   bPhoto=true;
   Say("photo"); Say("dimanche"); Say("ficelle");
  }
  if (!bIntercept && Machine==1)
  {
   bIntercept=true;
   Say("onde"); Say("interdit"); Say("gaffe"); Say("doute");
  }
  return;
 }
 if (Final==1)
 {
  if (!bElise) Betrayal(); // sauvegarde antérieure au nouveau final
  if (!bOrder)
  {
   if (Speaking() || Queue.Num()) return;
   bOrder=true;
   bExitOpen=bCamille;
   if (bCamille) { Say("issue"); Say("qui"); Say("fenetre"); SpawnDelay=6.f; }
  }
  if (!bExitOpen)
  {
   BossAt=ZCendres::Depot;
   return;
  }
  auto* Pop=UZPopulationSubsystem::Get(this);
  if (!Pop) return;
  AZZombie* Boss=Colosse.Get();
  if (Pop->DisabledForTest() || (Boss && Boss->IsDead()) || BossHealth<=0.f)
  {
   Final=2; FinalLeft=0; Extraction=1;
   BossAt.Reset();
   Say("victoire",true);
   if (bEvidence) Say("dossier");
   return;
  }
  SpawnDelay-=Dt;
  if (!Boss)
  {
   if (SpawnDelay>0.f) return;
   SpawnDelay=1.f;
   FVector Where;
   if (!Pop->PickSpawn(8.f,16.f,Where,true) && !Pop->PickSpawn(5.f,9.f,Where,true))
   {
    P->Say(TEXT("Colosse · rejoignez le terrain dégagé derrière les tentes"));
    BossAt=ZCendres::Piste;
    return;
   }
   const FVector At=ZCoord::ToMap(Where);
   FZZombieSpawn S;
   S.X=At.X; S.Y=At.Y; S.Z=At.Z;
   S.Type="colosse"; S.Kind="run"; S.Speed=3.1f; S.Hp=2200.f; S.DmgK=1.6f;
   Boss=Pop->SpawnExtra(S,true);
   if (!Boss) return;
   Colosse=Boss;
   if (bBossStarted) Boss->Hp=FMath::Min(BossHealth,Boss->MaxHp);
   else { bBossStarted=true; Say("colosse"); }
   if (bPhaseTwo) Boss->Spawn.Speed=4.2f;
   SpawnDelay=4.f;
  }
  BossHealth=Boss->Hp;
  const FVector Pos=ZCoord::ToMap(Boss->GetActorLocation());
  BossAt=FVector2D(Pos.X,Pos.Z);
  TrackDelay-=Dt;
  if (TrackDelay<=0.f) { TrackDelay=2.f; if (Boss->IsCalm()) Boss->Hunt(); }
  if (!bPhaseTwo && BossHealth<=Boss->MaxHp*.5f)
  {
   bPhaseTwo=true; Boss->Spawn.Speed=4.2f; Say("phase");
  }
  if (bMarc && !bKit && P->Health<P->HealthMax*.4f)
  {
   bKit=true;
   P->Health=FMath::Min(P->HealthMax,P->Health+P->HealthMax*.35f);
   Say("soin"); P->Say(TEXT("Trousse de Marc · +35 %"));
  }
  if (FinalLeft>0 && SpawnDelay<=0.f)
  {
   SpawnDelay=5.f;
   FVector Where;
   if (Pop->PickSpawn(12.f,20.f,Where))
   {
    const FVector At=ZCoord::ToMap(Where);
    FZZombieSpawn S;
    S.X=At.X; S.Y=At.Y; S.Z=At.Z; S.Kind="jog"; S.Speed=2.f;
    if (Pop->SpawnExtra(S,true)) --FinalLeft;
   }
  }
  return;
 }
 BaliserPiste();
 if (Extraction==4)
 {
  if (!bWinShown && !Speaking() && Queue.Num()==0)
  {
   bWinShown=UZMenuWidget::Show(GetWorld()->GetFirstPlayerController(),EZEcran::Fin,true)!=nullptr;
   if (!bWinShown) { P->SetCanBeDamaged(true); Extraction=3; }
  }
  return;
 }
 const bool WasInside=bInLZ;
 bInLZ=InCity() && FVector2D::Distance(PlayerMap(),ZCendres::Piste)<=ZCendres::Rayon;
 if (!bInLZ && GetWorld()->GetNumPlayerControllers()>1)
 {
  for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
  {
   auto* Ally=It->Get() ? Cast<AZPlayerCharacter>(It->Get()->GetPawn()) : nullptr;
   if (!Ally || !Ally->IsAlive()) continue;
   const FVector At=ZCoord::ToMap(Ally->GetActorLocation());
   if (At.Y > -1.5 && FVector2D::Distance(FVector2D(At.X,At.Z),ZCendres::Piste)<=ZCendres::Rayon)
   { bInLZ=true; break; }
  }
 }
 if (!bInLZ)
 {
  if (WasInside) Say("lz_dehors");
  return;
 }
 if (Extraction<=1)
 {
  Extraction=2; ExtractLeft=30.f; Say("lz");
 }
 if (Extraction==2)
 {
  ExtractLeft=FMath::Max(0.f,ExtractLeft-Dt);
  if (ExtractLeft<=15.f && !bApproach)
  {
   bApproach=true; Say("annule"); Say("pilote");
   if (auto* Son=UZAudioSubsystem::Get(this)) Son->Play("helico",-18.f);
  }
  if (ExtractLeft<=0.f) { Extraction=3; Say("helico_pose"); }
 }
}
