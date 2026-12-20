#include "Joueur/ZDuo.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Sac/ZInventoryComponent.h"
#include "Blessures/ZWoundsComponent.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZTroc.h"
#include "Monde/ZTrocWidget.h"
#include "Monde/ZDocWidget.h"
#include "Interface/ZHUD.h"
#include "Interface/ZMenuWidget.h"
#include "Audio/ZAudioSubsystem.h"
#include "Progression/ZProgressionSubsystem.h"
#include "GameFramework/PlayerController.h"
#include "Engine/World.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "Monde/ZDoor.h"
#include "Monde/ZInterphone.h"
#include "Monde/ZSearchSpot.h"
#include "Monde/ZSouterrain.h"
#include "Progression/ZSaveSubsystem.h"
#include "Core/ZPartieSubsystem.h"

void AZPlayerCharacter::MirrorDuo()
{
    auto* Story = UZProgressionSubsystem::Get(this);
    auto* State = UZMondeSubsystem::Get(this);
    if (!Story || !State || Story->StepCount()==0) return;
    if (auto* PC = GetWorld()->GetFirstPlayerController())
        if (auto* Lead = Cast<AZPlayerCharacter>(PC->GetPawn()); Lead && Lead!=this)
        {
            for (FName K : Lead->Sac->Tools) Sac->Tools.Add(K);
            for (FName K : Sac->Tools) Lead->Sac->Tools.Add(K);
        }
    LanObjective = Story->Objective();
    Duo.Step = Story->Cur();
    const auto Goal=Story->Target();
    Duo.bHasGoal=Goal.IsSet();
    Duo.Goal=Goal.Get(FVector2D::ZeroVector);
    Duo.bHasPlan=ActivePhone.IsValid() && FVector::DistSquared(ActivePhone->GetActorLocation(),GetActorLocation())<102400.;
    if (Duo.bHasPlan) Duo.PlanAt=ActivePhone->GetActorLocation();
    else ActivePhone.Reset();
    Duo.bVictory = Story->bWinShown;
    Duo.bInside = Story->bInLZ;
    Duo.Boss = Story->BossAt.Get(FVector2D::ZeroVector);
    Duo.bBossVisible = Story->BossAt.IsSet();
    if (GetWorld()->GetTimeSeconds() >= NextProps)
    {
        NextProps = GetWorld()->GetTimeSeconds()+.24f;
        GatherProps();
    }
    Duo.Hint = TargetPrompt.Text;
    Duo.Hold = TargetPrompt.Hold;
    Duo.Elapsed = HoldT;
    Duo.bCan = TargetPrompt.bCan;
    if (auto* Pop=UZPopulationSubsystem::Get(this)) Duo.Kills = Pop->Kills;
    if (auto* Pop=UZPopulationSubsystem::Get(this)) Duo.Heads=Pop->Heads;
    if (auto* Save=UZSaveSubsystem::Get(this)) Duo.Seconds=FMath::FloorToInt(Save->PlayTime(GetWorld()));
    if (auto* Pa=UZPartieSubsystem::Get(this)) Duo.Diff=Pa->Diff;
    Weapons->Ammo.GenerateKeyArray(Duo.Calibres);
    Weapons->Ammo.GenerateValueArray(Duo.Rounds);
    Duo.Pieces = Story->Pieces.Array();
    Duo.Placed = Story->Placed.Array();
    Story->PieceSpot.GenerateKeyArray(Duo.PieceSpotKeys);
    Story->PieceSpot.GenerateValueArray(Duo.PieceSpotValues);
    Duo.Valves = Story->Valves;
    Duo.Turbine = Story->Turbine;
    Duo.TurbineT = Story->TurbineT;
    Duo.bCitySeen = Story->bCitySeen;
    Duo.bHouseIn = Story->bHouseIn;
    Duo.Vaccine = Story->Vaccine;
    Duo.PharmKey = Story->PharmKey;
    Duo.Stab = Story->Stab;
    Duo.bLabSeen = Story->bLabSeen;
    Duo.Machine = Story->Machine;
    Duo.MachineT = Story->MachineT;
    Duo.bPlan = Story->bPlan;
    Duo.Sous = Story->Sous;
    Duo.Jerrican = Story->Jerrican;
    Duo.Final = Story->Final;
    Duo.FinalLeft = Story->FinalLeft;
    Duo.Extraction = Story->Extraction;
    Duo.Heard = Story->Heard;
    Duo.KeyAt = Story->KeyAt;
    Duo.ExtractLeft = Story->ExtractLeft;
    Duo.bCamille = Story->bCamille;
    Duo.bMarc = Story->bMarc;
    Duo.bElise = Story->bElise;
    Duo.bEvidence = Story->bEvidence;
    Duo.bPhoto = Story->bPhoto;
    Duo.bIntercept = Story->bIntercept;
    Duo.bKit = Story->bKit;
    Duo.bOrder = Story->bOrder;
    Duo.bExitOpen = Story->bExitOpen;
    Duo.bPhaseTwo = Story->bPhaseTwo;
    Duo.BossHealth = Story->BossHealth;
    Duo.bBossStarted = Story->bBossStarted;
    Duo.bApproach = Story->bApproach;
    Duo.OpenZones = State->OpenZones.Array();
    State->Codes.GenerateKeyArray(Duo.CodesKeys);
    State->Codes.GenerateValueArray(Duo.CodesValues);
    Duo.FoundDocs = State->FoundDocs.Array();
    Duo.DoneSpots = State->DoneSpots.Array();
    Duo.CutLocks = State->CutLocks.Array();
    Duo.TakenGuns = State->TakenGuns.Array();
    Duo.Power = State->Power;
    Duo.Survivant = State->Survivant;
    Duo.Trocs = State->Trocs;
    Sac->Items.GenerateKeyArray(Duo.ItemsKeys);
    Sac->Items.GenerateValueArray(Duo.ItemsValues);
    Duo.Belt = Sac->Belt;
    Duo.Tools = Sac->Tools.Array();
    Duo.Bleed = Wounds->Bleed;
    Duo.Leg = Wounds->Leg;
    Duo.LegT = Wounds->LegT;
    Duo.bBite = Wounds->bBite;
    Duo.Infect = Wounds->Infect;
    Duo.DoseT = Wounds->DoseT;
}

void AZPlayerCharacter::ApplyDuo()
{
    auto* Story = UZProgressionSubsystem::Get(this);
    auto* State = UZMondeSubsystem::Get(this);
    if (!Story || !State || Duo.Step<0 || Duo.Step>=Story->StepCount()) return;
    Story->CurStep = Duo.Step;
    if (Duo.bHasGoal) Story->SharedTarget=Duo.Goal; else Story->SharedTarget.Reset();
    Story->ShownBorne.Reset();
    if (Duo.bHasPlan)
        for (auto Ref : State->Interactables())
            if (Ref.IsValid() && Ref->IsA<AZInterphone>() && Ref->GetActorLocation().Equals(Duo.PlanAt,1.))
                Story->ShownBorne=Ref.Get();
    Story->bInLZ = Duo.bInside;
    Story->BossAt = Duo.Boss;
    if (!Duo.bBossVisible) Story->BossAt.Reset();
    ApplyProps();
    TargetPrompt.Text = Duo.Hint;
    TargetPrompt.Hold = Duo.Hold;
    TargetPrompt.bCan = Duo.bCan;
    HoldT = Duo.Elapsed;
    Target = Duo.Hint.IsEmpty() ? nullptr : this;
    if (auto* Pop=UZPopulationSubsystem::Get(this)) Pop->Kills = Duo.Kills;
    if (auto* Pop=UZPopulationSubsystem::Get(this)) Pop->Heads=Duo.Heads;
    if (auto* Save=UZSaveSubsystem::Get(this)) Save->SyncClock(float(Duo.Seconds));
    if (auto* Pa=UZPartieSubsystem::Get(this)) Pa->Diff=Duo.Diff;
    Weapons->Ammo.Reset();
    for (int32 I=0; I<Duo.Calibres.Num() && I<Duo.Rounds.Num(); ++I)
        Weapons->Ammo.Add(Duo.Calibres[I],Duo.Rounds[I]);
    Story->Pieces.Reset();
    for (FName K : Duo.Pieces) Story->Pieces.Add(K);
    Story->Placed.Reset();
    for (FName K : Duo.Placed) Story->Placed.Add(K);
    Story->PieceSpot.Reset();
    for (int32 I=0; I<Duo.PieceSpotKeys.Num() && I<Duo.PieceSpotValues.Num(); ++I) Story->PieceSpot.Add(Duo.PieceSpotKeys[I], Duo.PieceSpotValues[I]);
    Story->Valves = Duo.Valves;
    Story->Turbine = Duo.Turbine;
    Story->TurbineT = Duo.TurbineT;
    Story->bCitySeen = Duo.bCitySeen;
    Story->bHouseIn = Duo.bHouseIn;
    Story->Vaccine = Duo.Vaccine;
    Story->PharmKey = Duo.PharmKey;
    Story->Stab = Duo.Stab;
    Story->bLabSeen = Duo.bLabSeen;
    Story->Machine = Duo.Machine;
    Story->MachineT = Duo.MachineT;
    Story->bPlan = Duo.bPlan;
    Story->Sous = Duo.Sous;
    Story->Jerrican = Duo.Jerrican;
    Story->Final = Duo.Final;
    Story->FinalLeft = Duo.FinalLeft;
    Story->Extraction = Duo.Extraction;
    Story->Heard = Duo.Heard;
    Story->KeyAt = Duo.KeyAt;
    Story->ExtractLeft = Duo.ExtractLeft;
    Story->bCamille = Duo.bCamille;
    Story->bMarc = Duo.bMarc;
    Story->bElise = Duo.bElise;
    Story->bEvidence = Duo.bEvidence;
    Story->bPhoto = Duo.bPhoto;
    Story->bIntercept = Duo.bIntercept;
    Story->bKit = Duo.bKit;
    Story->bOrder = Duo.bOrder;
    Story->bExitOpen = Duo.bExitOpen;
    Story->bPhaseTwo = Duo.bPhaseTwo;
    Story->BossHealth = Duo.BossHealth;
    Story->bBossStarted = Duo.bBossStarted;
    Story->bApproach = Duo.bApproach;
    State->OpenZones.Reset();
    for (FName K : Duo.OpenZones) State->OpenZones.Add(K);
    State->Codes.Reset();
    for (int32 I=0; I<Duo.CodesKeys.Num() && I<Duo.CodesValues.Num(); ++I) State->Codes.Add(Duo.CodesKeys[I], Duo.CodesValues[I]);
    State->FoundDocs.Reset();
    for (FName K : Duo.FoundDocs) State->FoundDocs.Add(K);
    State->DoneSpots.Reset();
    for (FName K : Duo.DoneSpots) State->DoneSpots.Add(K);
    State->CutLocks.Reset();
    for (FName K : Duo.CutLocks) State->CutLocks.Add(K);
    State->TakenGuns.Reset();
    for (FName K : Duo.TakenGuns) State->TakenGuns.Add(K);
    State->Power = Duo.Power;
    if (Duo.Power==2)
        if (auto* Hidden=State->FindDoor("s1"); Hidden && !Hidden->bShown) Hidden->Reveal(false);
    State->Survivant = Duo.Survivant;
    State->Trocs = Duo.Trocs;
    Sac->Items.Reset();
    for (int32 I=0; I<Duo.ItemsKeys.Num() && I<Duo.ItemsValues.Num(); ++I) Sac->Items.Add(Duo.ItemsKeys[I], Duo.ItemsValues[I]);
    Sac->Belt = Duo.Belt;
    Sac->Tools.Reset();
    for (FName K : Duo.Tools) Sac->Tools.Add(K);
    Wounds->Bleed = Duo.Bleed;
    Wounds->Leg = Duo.Leg;
    Wounds->LegT = Duo.LegT;
    Wounds->bBite = Duo.bBite;
    Wounds->Infect = Duo.Infect;
    Wounds->DoseT = Duo.DoseT;
    if (Duo.bVictory && !bSawVictory)
        bSawVictory = UZMenuWidget::Show(Cast<APlayerController>(Controller), EZEcran::Fin, true) != nullptr;
}

void AZPlayerCharacter::ClientNote_Implementation(const FString& Message, FLinearColor Tint)
{
    if (auto* PC = Cast<APlayerController>(Controller))
        if (auto* HUD = Cast<AZHUD>(PC->GetHUD())) HUD->Say(Message,Tint);
}

void AZPlayerCharacter::ClientPage_Implementation(FName Id, const FString& Head, const FString& Body)
{
    auto* PC = Cast<APlayerController>(Controller);
    auto* State = UZMondeSubsystem::Get(this);
    if (!PC || !State) return;
    if (const auto* Doc=State->Doc(Id))
        if (auto* Page=CreateWidget<UZDocWidget>(PC, UZDocWidget::StaticClass())) Page->Open(*Doc,Head,Body);
}

void AZPlayerCharacter::ClientLine_Implementation(FName SoundId, const FString& Speaker, const FString& Line, float Duration)
{
    if (!SoundId.IsNone())
        if (auto* Audio=UZAudioSubsystem::Get(this)) Audio->PlayVoice(SoundId,-1.f);
    if (auto* PC=Cast<APlayerController>(Controller))
        if (auto* HUD=Cast<AZHUD>(PC->GetHUD())) HUD->Subtitle(Speaker,Line,Duration);
}

void AZPlayerCharacter::ClientTrade_Implementation(FName Merchant)
{
    if (auto* PC=Cast<APlayerController>(Controller))
    {
        if (!TradeUI) TradeUI=CreateWidget<UZTrocWidget>(PC,UZTrocWidget::StaticClass());
        if (TradeUI && !TradeUI->IsInViewport()) TradeUI->Open(this,Merchant);
    }
}

void AZPlayerCharacter::ServerTrade_Implementation(int32 Index)
{
    if (GetWorld()->GetTimeSeconds()<NextTrade) return;
    auto* Vendor=Trader.Get();
    auto* State=UZMondeSubsystem::Get(this);
    if (!IsAlive() || !Vendor || !State || State->Survivant<1 || Vendor->InteractScore(this)<0.f) return;
    UZTrocWidget::TradeRemote(this, Vendor->Marchand, Index);
    NextTrade=GetWorld()->GetTimeSeconds()+.2f;
}

void AZPlayerCharacter::ServerBag_Implementation(uint8 Request, FName Item, int32 Index, const FString& Key)
{
    if (!IsAlive() || Key.Len()>100 || !Sac || !Weapons) return;
    if (Request==2)
    {
        if (Weapons->Guns.IsValidIndex(Index)) Weapons->SelectSlot(Index);
        return;
    }
    if (Request==1)
    {
        if (Index>=0) { Weapons->DropGun(Index); return; }
        if (Item.ToString().StartsWith(TEXT("mun_")))
        {
            const FName Cal(*Item.ToString().Mid(4));
            if (!Weapons->Ammo.Contains(Cal)) return;
            const int32 Count=Sac->BoxCount(Cal,Key);
            if (Count>0 && Count<=Weapons->Loose(Cal)) Weapons->Ammo[Cal]-=Count;
        }
        else if (Sac->Count(Item)>0) Sac->Remove(Item);
        return;
    }
    if (Request!=0) return;
    if (Index>=0 || Item=="entretien")
    {
        if (Sac->Count("entretien")<1) return;
        if (Index<0)
            for (int32 I=0;I<Weapons->Guns.Num();++I)
                if (Index<0 || Weapons->Guns[I].Wear>Weapons->Guns[Index].Wear) Index=I;
        if (Weapons->Guns.IsValidIndex(Index) && Weapons->Maintain(Index)) Sac->Remove("entretien");
    }
    else if (Item=="trousse") UseMed();
    else if (Item=="bandage" || Item=="dose" || Item=="attelle") Wounds->Use(Item);
}

void AZPlayerCharacter::GatherProps()
{
    auto* WorldState=UZMondeSubsystem::Get(this);
    if (!WorldState) return;
    Duo.Markers.Reset();
    Duo.Props.Reset();
    const FVector Origin=GetActorLocation();
    TArray<UStaticMeshComponent*> Candidates;
    for (const auto& Ref : WorldState->Interactables())
    {
        auto* Object=Ref.Get();
        if (!Object || Object->IsHidden() || Object->IsA<AZDoor>() || Object->IsA<AZInterphone>() || Object->IsA<AZSouterrain>()) continue;
        FVector Point;
        const auto* Interaction=Cast<IZInteractable>(Object);
        if (Interaction && Interaction->Marker(Point) && FVector::DistSquared(Origin,Point)<90000.)
            Duo.Markers.Add(Point);
        TInlineComponentArray<UStaticMeshComponent*> Parts;
        Object->GetComponents(Parts);
        for (auto* Part : Parts)
            if (Part && Part->IsVisible() && !Part->bHiddenInGame && Part->GetStaticMesh()
                && FVector::DistSquared(Origin,Part->GetComponentLocation())<1440000.)
                Candidates.Add(Part);
    }
    if (Candidates.Num()>96)
    {
        Candidates.Sort([Origin](const UStaticMeshComponent& A,const UStaticMeshComponent& B)
        {
            return FVector::DistSquared(Origin,A.GetComponentLocation()) < FVector::DistSquared(Origin,B.GetComponentLocation());
        });
        Candidates.SetNum(96);
    }
    for (auto* Part : Candidates)
    {
        FZDuoProp& Entry=Duo.Props.AddDefaulted_GetRef();
        Entry.Mesh=Part->GetStaticMesh();
        if (auto* Surface=Part->GetMaterial(0); Surface && Surface->IsAsset()) Entry.Surface=Surface;
        Entry.Pose=Part->GetComponentTransform();
        Entry.bBlocks=Part->IsQueryCollisionEnabled() && Part->GetCollisionResponseToChannel(ECC_Pawn)==ECR_Block;
    }
}

void AZPlayerCharacter::ApplyProps()
{
    while (Nearby.Num()>Duo.Props.Num())
    {
        auto* Old=Nearby.Last().Get();
        Nearby.Pop();
        if (Old) Old->DestroyComponent();
    }
    for (int32 I=0; I<Duo.Props.Num(); ++I)
    {
        const auto& Data=Duo.Props[I];
        if (!Nearby.IsValidIndex(I))
        {
            auto* Visual=NewObject<UStaticMeshComponent>(this);
            Visual->SetMobility(EComponentMobility::Movable);
            Visual->SetCollisionEnabled(ECollisionEnabled::NoCollision);
            Visual->SetCanEverAffectNavigation(false);
            Visual->SetAbsolute(true,true,true);
            Visual->RegisterComponent();
            Nearby.Add(Visual);
        }
        auto* Part=Nearby[I].Get();
        if (Part->GetStaticMesh()!=Data.Mesh.Get()) Part->SetStaticMesh(Data.Mesh.Get());
        if (!Part->GetComponentTransform().Equals(Data.Pose)) Part->SetWorldTransform(Data.Pose);
        if (Part->GetMaterial(0)!=Data.Surface.Get()) Part->SetMaterial(0,Data.Surface.Get());
        Part->SetCollisionEnabled(Data.bBlocks ? ECollisionEnabled::QueryOnly : ECollisionEnabled::NoCollision);
    }
}

void AZPlayerCharacter::ClientSound_Implementation(FName SoundId, FVector Where, float Db, float Pitch)
{
    if (!HasAuthority())
        if (auto* Audio=UZAudioSubsystem::Get(this)) Audio->PlayAt(SoundId,Where,Db,Pitch);
}
