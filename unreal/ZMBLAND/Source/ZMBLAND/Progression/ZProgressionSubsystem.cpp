#include "Progression/ZProgressionSubsystem.h"
#include "Progression/ZSaveSubsystem.h"
#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZDoor.h"
#include "Monde/ZSearchSpot.h"
#include "Monde/ZPiece.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Sac/ZInventoryComponent.h"
#include "Interface/ZHUD.h"
#include "Audio/ZAudioSubsystem.h"
#include "Donnees/ZDataSubsystem.h"
#include "Core/ZCoord.h"
#include "ZMBLAND.h"
#include "Components/AudioComponent.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "Misc/FileHelper.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"

namespace
{
	// lieux des étapes (repère carte, m) : act2.gd, quetes.gd, campagne.gd, extraction.gd, game.json
	const FVector2D PlanWall(54.0, -67.0);                 // devant le mur du plan (PLAN_WALL, z + 1)
	const FVector2D ValveAt[3] = {{19.3, 2.5}, {28.0, -2.7}, {36.7, 11.0}};
	const FVector2D TurbineAt(26.5, 10.5);
	const FVector2D Cooler(64.6, 60.55);
	const FVector2D HouseDoor(68.0, 71.0);
	const FVector2D Pharmacy(9.0, 76.0);
	const FVector2D StabAt(13.4, 60.1);
	const FVector2D Reserve(13.0, 64.4);
	const FVector2D MachineAt(50.38 - 0.8, 100.9);
	const FVector2D Dock(70.5, 114.2);
	const FBox2D Hospital(FVector2D(40.0, 97.0), FVector2D(78.0, 113.0));
	const FVector2D PlanAt(-17.45, 64.2);
	const FBox2D Police(FVector2D(-20.0, 57.0), FVector2D(-2.0, 72.0));
	const FVector2D PoliceDoor(-11.5, 72.8);
	const FVector2D Manhole(-5.5, 84.5);
	const FVector2D Metro(-65.0, -46.5);
	const FVector2D Stairs(-46.5, -60.0);
	const FVector2D Hatch(19.5, 140.1);
	const FVector2D LZ(70.0, 142.0);
	const TCHAR* const Quests[] = {TEXT(""), TEXT("QUÊTE 1 · SORTIR DU CONFINEMENT"), TEXT("QUÊTE 2 · LA PURGE DU RÉACTEUR"),
		TEXT("QUÊTE 3 · LA MAISON DU DOCTEUR"), TEXT("QUÊTE 4 · LA PHARMACIE"), TEXT("QUÊTE 5 · L'HÔPITAL"),
		TEXT("QUÊTE 6 · LE COMMISSARIAT"), TEXT("QUÊTE 7 · LE SOUTERRAIN"), TEXT("QUÊTE 8 · OPÉRATION CENDRES")};
	constexpr float HoldTurbine = 60.f;
	constexpr float HurtEvery = 150.f;

	using FAt = TOptional<FVector2D>;
}

bool UZProgressionSubsystem::ShouldCreateSubsystem(UObject* Outer) const
{
	const UWorld* W = Cast<UWorld>(Outer);
	return W && (W->WorldType == EWorldType::Game || W->WorldType == EWorldType::PIE);
}

UZProgressionSubsystem* UZProgressionSubsystem::Get(const UObject* WorldContext)
{
	const UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	return W ? W->GetSubsystem<UZProgressionSubsystem>() : nullptr;
}

TStatId UZProgressionSubsystem::GetStatId() const
{
	RETURN_QUICK_DECLARE_CYCLE_STAT(UZProgressionSubsystem, STATGROUP_Tickables);
}

void UZProgressionSubsystem::OnWorldBeginPlay(UWorld& World)
{
	Super::OnWorldBeginPlay(World);
	if (UZSaveSubsystem* Save = UZSaveSubsystem::Get(&World))
	{
		Save->RestoreWorld(&World);     // partie reprise : l'état des quêtes avant de bâtir les étapes
	}
	LoadLines();
	BuildSteps();
}

void UZProgressionSubsystem::LoadLines()
{
	// radio.json est une liste (pas un objet) : lu ici, pas par UZDataSubsystem::File
	FString Text;
	const FString Path = UZDataSubsystem::Dir() / TEXT("radio.json");
	TArray<TSharedPtr<FJsonValue>> Arr;
	if (!FFileHelper::LoadFileToString(Text, *Path) || !FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Text), Arr))
	{
		UE_LOG(LogZMB, Warning, TEXT("Progression : %s illisible, pas de messages"), *Path);
		return;
	}
	for (const TSharedPtr<FJsonValue>& V : Arr)
	{
		const TSharedPtr<FJsonObject> O = V.IsValid() ? V->AsObject() : nullptr;
		if (!O.IsValid()) continue;
		FZRadioLine L;
		O->TryGetStringField(TEXT("txt"), L.Txt);
		double D = 0.0;
		O->TryGetNumberField(TEXT("dur"), D);
		L.Dur = float(D);
		O->TryGetBoolField(TEXT("subtitleOnly"), L.bSubtitleOnly);
		if (!O->TryGetStringField(TEXT("who"), L.Who)) L.Who = TEXT("ROUSSEL");
		Lines.Add(FName(O->GetStringField(TEXT("id"))), L);
	}
	UE_LOG(LogZMB, Log, TEXT("Progression : %d messages radio"), Lines.Num());
}

AZPlayerCharacter* UZProgressionSubsystem::Player() const
{
	APlayerController* PC = GetWorld() ? GetWorld()->GetFirstPlayerController() : nullptr;
	return PC ? Cast<AZPlayerCharacter>(PC->GetPawn()) : nullptr;
}

FVector2D UZProgressionSubsystem::PlayerMap() const
{
	const AZPlayerCharacter* P = Player();
	if (!P) return FVector2D::ZeroVector;
	const FVector M = ZCoord::ToMap(P->GetActorLocation());
	return FVector2D(M.X, M.Z);
}

bool UZProgressionSubsystem::InCity() const
{
	// la ville jouable : x -38..94, z 17..151 (act2.gd, PLAY) ; dessous (égouts, métro), ce n'est pas la ville
	const AZPlayerCharacter* P = Player();
	if (!P) return false;
	const FVector M = ZCoord::ToMap(P->GetActorLocation());
	return M.Z > 16.5 && M.X > -38.0 && M.X < 94.0 && M.Y > -1.5;
}

bool UZProgressionSubsystem::HasTool(FName Id) const
{
	const AZPlayerCharacter* P = Player();
	return P && P->Sac && P->Sac->HasTool(Id);
}

FAt UZProgressionSubsystem::DoorAt(FName Id) const
{
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (const AZDoor* D = M ? M->FindDoor(Id) : nullptr)
	{
		const FVector P = ZCoord::ToMap(D->GetActorLocation());
		return FVector2D(P.X, P.Z);
	}
	return FAt();
}

FAt UZProgressionSubsystem::SpotAt(FName Id) const
{
	const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	if (!M) return FAt();
	for (const TWeakObjectPtr<AActor>& A : M->Interactables())
	{
		if (const AZSearchSpot* S = Cast<AZSearchSpot>(A.Get()))
		{
			if (S->Id == Id)
			{
				const FVector P = ZCoord::ToMap(S->GetActorLocation());
				return FVector2D(P.X, P.Z);
			}
		}
	}
	return FAt();
}

FAt UZProgressionSubsystem::Nearest(const TArray<FVector2D>& Pts) const
{
	const FVector2D Me = PlayerMap();
	FAt Best;
	double Bd = 1e18;
	for (const FVector2D& P : Pts)
	{
		const double D = FVector2D::DistSquared(Me, P);
		if (D < Bd) { Bd = D; Best = P; }
	}
	return Best;
}

FString UZProgressionSubsystem::FinalObj() const
{
	if (!bOrder) return TEXT("Écouter le canal interne · dépôt verrouillé");
 if (!bCamille && !bExitOpen) return TEXT("Actionner le déverrouillage de secours au sas");
 return FString::Printf(TEXT("Abattre le Colosse · %d PV"), FMath::CeilToInt(BossHealth));
}

void UZProgressionSubsystem::BuildSteps()
{
	UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
	auto Zone = [M](FName Z) { return M && M->ZoneOpen(Z); };
	auto Power = [M]() { return M ? M->Power : 0; };
	auto Fini = [this]() { return Machine >= 3; };
	auto Add = [this](int32 InAct, const TCHAR* InT, TFunction<FString()> InObj, TFunction<bool()> InDone, const TCHAR* InSay,
		TFunction<FName()> InRe, TFunction<FAt()> InAt)
	{
		FZStep S;
		S.Act = InAct; S.T = InT; S.Obj = MoveTemp(InObj); S.Done = MoveTemp(InDone); S.Say = FName(InSay); S.Re = MoveTemp(InRe); S.At = MoveTemp(InAt);
		Steps.Add(MoveTemp(S));
	};
	auto Fixed = [](const TCHAR* Txt) { return [Str = FString(Txt)]() { return Str; }; };
	auto Name = [](const TCHAR* Txt) { return [N = FName(Txt)]() { return N; }; };
	auto AtP = [](FVector2D Pt) { return [Pt]() { return FAt(Pt); }; };

	Steps.Reset();
	// ---- Q1 · Sortir du confinement
	Add(1, TEXT("Ouvrir la porte des galeries de service (lecteur de badge)"),
		[this]() { return HasTool("badge_service") ? FString(TEXT("Passer le badge sur la porte des galeries de service"))
			: FString(TEXT("Trouver un badge de service · le technicien mort dans le sas")); },
		[Zone]() { return Zone("galeries"); }, TEXT("intro"), Name(TEXT("r_galeries")),
		[this]() { return HasTool("badge_service") ? DoorAt("d1") : SpotAt("sas_technicien"); });
	Add(1, TEXT("Entrer dans le laboratoire 1, au bout des galeries (digicode)"),
		[M]() { return M && M->KnowsCode("labo") ? FString::Printf(TEXT("Taper le code %s sur le digicode du laboratoire 1"), *M->Code("labo"))
			: FString(TEXT("Trouver le code du laboratoire 1 · fouiller les galeries")); },
		[Zone]() { return Zone("labo"); }, TEXT("labo"), Name(TEXT("r_labo")),
		[this, M]() { return M && M->KnowsCode("labo") ? DoorAt("d2") : SpotAt("gal_casier"); });
	// ---- Q2 · La purge du réacteur
	Add(2, TEXT("Forcer les portes des couloirs au nord du labo et trouver le bon"),
		[this]() { return HasTool("pied_de_biche") ? FString(TEXT("Trouver le bon couloir · forcer les 4 portes au pied-de-biche"))
			: FString(TEXT("Trouver un pied-de-biche · une caisse dans les galeries, à l'ouest")); },
		[Zone]() { return Zone("plan"); }, TEXT("couloirs"), Name(TEXT("r_couloirs")),
		[this]() { return HasTool("pied_de_biche") ? DoorAt("p3") : SpotAt("gal_caisse"); });
	Add(2, TEXT("Trouver les 3 pièces cachées : le fusible haute tension, la carte de commande, la batterie de secours"),
		[this]() { return FString::Printf(TEXT("Trouver les 3 pièces cachées · %d/3  (fusible HT, carte, batterie)"), Pieces.Num()); },
		[this, Power]() { return Pieces.Num() >= 3 || Power() > 0; }, TEXT("pieces"),
		[this]() { return FName(*FString::Printf(TEXT("r_pieces%d"), FMath::Clamp(3 - Pieces.Num(), 1, 3))); },
		[this, M]() {
			// au bout de 150 s sur cette étape, le repère montre la pièce la plus proche ; toutes trouvées : le mur du plan
			if (CurT < 150.f) return FAt();
			TArray<FVector2D> L;
			if (M) for (const TWeakObjectPtr<AActor>& A : M->Interactables())
			{
				if (const AZPiece* Pc = Cast<AZPiece>(A.Get())) { const FVector Q = ZCoord::ToMap(Pc->GetActorLocation()); L.Add(FVector2D(Q.X, Q.Z)); }
			}
			return L.Num() ? Nearest(L) : FAt(PlanWall); });
	Add(2, TEXT("Poser les pièces dans l'armoire électrique, sur le mur du plan"), Fixed(TEXT("Poser les pièces sur le mur de la salle du plan")),
		[Power]() { return Power() > 0; }, TEXT("poser"), Name(TEXT("r_poser")), AtP(PlanWall));
	Add(2, TEXT("Passer le passage secret jusqu'à la salle forte (l'établi)"),
		Fixed(TEXT("Le courant est revenu : passer le passage secret de la salle du plan")),
		[Zone]() { return Zone("forte"); }, TEXT("courant"), Name(TEXT("r_secret")), [this]() { return DoorAt("s1"); });
	Add(2, TEXT("Ouvrir la porte SECTEUR TECHNIQUE, dans le sas (badge du chef technicien)"),
		[this]() { return HasTool("badge_tech") ? FString(TEXT("Passer le badge du chef technicien sur la porte SECTEUR TECHNIQUE, dans le sas"))
			: FString(TEXT("Prendre le badge du chef technicien · son corps est dans la salle forte")); },
		[Zone]() { return Zone("technique"); }, TEXT("forte"), Name(TEXT("r_technique")),
		[this]() { return HasTool("badge_tech") ? DoorAt("l1") : SpotAt("forte_technicien"); });
	Add(2, TEXT("Ouvrir les 3 vannes de purge rouges de la salle des machines"),
		[this]() { return FString::Printf(TEXT("Ouvrir les 3 vannes de purge rouges · %d/3"), int32(FMath::CountBits(uint64(Valves & 7)))); },
		[this]() { return Turbine > 0; }, TEXT("vannes"), Name(TEXT("r_vannes")),
		[this]() { TArray<FVector2D> L; for (int32 i = 0; i < 3; ++i) if (!(Valves & (1 << i))) L.Add(ValveAt[i]); return Nearest(L); });
	Add(2, TEXT("Tenir 60 secondes pendant la purge du réacteur"),
		[this]() { return FString::Printf(TEXT("Tenir pendant la purge du réacteur · %d s"), FMath::CeilToInt(FMath::Max(0.f, HoldTurbine - TurbineT))); },
		[this]() { return Turbine >= 2; }, TEXT("tenir"), Name(TEXT("")), AtP(TurbineAt));
	// ---- Q3 · La maison du docteur
	auto Portal = [this]() { return FAt(FVector2D(28.0, InCity() ? 15.0 : 18.5)); };
	auto House = [this, Portal]() { return !InCity() ? Portal() : FAt(HouseDoor); };
	Add(3, TEXT("Sortir dans la ville par le grand portail"), Fixed(TEXT("Sortir dans la ville par le grand portail")),
		[this]() { return bCitySeen; }, TEXT("portail"), Name(TEXT("r_portail")), Portal);
	Add(3, TEXT("Entrer dans la maison du docteur Valcourt"), Fixed(TEXT("Entrer dans la maison du docteur Valcourt (repère sur la carte)")),
		[this]() { return bHouseIn || Vaccine > 0; }, TEXT("ville"), Name(TEXT("r_maison")), House);
	Add(3, TEXT("Prendre le vaccin dans la glacière médicale du bureau"), Fixed(TEXT("Prendre le vaccin dans la glacière médicale du bureau")),
		[this]() { return Vaccine > 0; }, TEXT("maison"), Name(TEXT("r_glaciere")),
		[this, House]() { return bHouseIn ? FAt(Cooler) : House(); });
	// ---- Q4 · La pharmacie
	Add(4, TEXT("Trouver le pharmacien (blouse blanche) : il a la clé de la réserve"),
		[this]() { return PharmKey == 2 ? FString(TEXT("Ramasser la clé de la réserve")) : FString(TEXT("Trouver le pharmacien en blouse blanche · il a la clé de la réserve")); },
		[this]() { return PharmKey >= 3 || Stab >= 1; }, TEXT("pharmacie"), Name(TEXT("r_pharmacien")),
		[this]() { return PharmKey == 2 ? FAt(KeyAt) : (PharmacistAt.IsSet() ? PharmacistAt : FAt(Pharmacy)); });
	Add(4, TEXT("Ouvrir la réserve de la pharmacie et prendre le stabilisant"), Fixed(TEXT("Ouvrir la réserve de la pharmacie · prendre le stabilisant")),
		[this]() { return Stab >= 1; }, TEXT("cle"), Name(TEXT("r_reserve")),
		[this]() { const auto* WorldState = UZMondeSubsystem::Get(this); return FAt(WorldState && WorldState->OpenDoors.Contains("reserve") ? StabAt : Reserve); });
	// ---- Q5 · L'hôpital
	auto Hosp = [this]() { return FAt(Hospital.IsInside(PlayerMap()) ? MachineAt : Dock); };
	Add(5, TEXT("Entrer dans l'hôpital par le quai de livraison et rejoindre le labo de recherche"),
		Fixed(TEXT("Rejoindre le labo de recherche de l'hôpital · par le quai de livraison")),
		[this]() { return Stab >= 1 && (bLabSeen || Machine >= 1); }, TEXT("hopital"), Name(TEXT("r_hopital")), Hosp);
	Add(5, TEXT("Mettre la dose et le stabilisant dans la machine de synthèse"), Fixed(TEXT("Lancer la machine de synthèse · la dose et le stabilisant")),
		[this]() { return Machine >= 1; }, TEXT("machine"), Name(TEXT("r_machine")), Hosp);
	Add(5, TEXT("Tenir 90 secondes pendant que la machine finit le vaccin"),
		[this]() { return FString::Printf(TEXT("Tenir pendant que la machine finit le vaccin · %d s"), FMath::CeilToInt(MachineT)); },
		[this]() { return Machine >= 2; }, TEXT("tenir_machine"), Name(TEXT("")), Hosp);
	Add(5, TEXT("Prendre le vaccin fini dans la machine"), Fixed(TEXT("Prendre le vaccin fini dans la machine")),
		[this]() { return Machine >= 3; }, TEXT("machine_finie"), Name(TEXT("r_machine_finie")), Hosp);
	// ---- Q6 · Le commissariat
	Add(6, TEXT("Prendre le plan des égouts et la clé de la plaque au commissariat"),
		Fixed(TEXT("Commissariat · prendre le plan des égouts et la clé de la plaque")),
		[this, Fini]() { return bPlan && Fini(); }, TEXT("commissariat"), Name(TEXT("r_commissariat")),
		[this]() { return FAt(Police.IsInside(PlayerMap()) ? PlanAt : PoliceDoor); });
	// ---- Q7 · Le souterrain
	Add(7, TEXT("Descendre dans les égouts par la plaque devant le commissariat"), Fixed(TEXT("Descendre dans les égouts · plaque devant le commissariat")),
		[this, Fini]() { return Sous >= 1 && bPlan && Fini(); }, TEXT("egouts"), Name(TEXT("r_egouts")), AtP(Manhole));
	Add(7, TEXT("Suivre le collecteur jusqu'au mur effondré de la station de métro"), Fixed(TEXT("Suivre le collecteur jusqu'à la station de métro")),
		[this, Fini]() { return Sous >= 2 && bPlan && Fini(); }, TEXT("sous"), Name(TEXT("r_sous")), AtP(Metro));
	Add(7, TEXT("Traverser le métro et remonter derrière le barrage"),
		Fixed(TEXT("Traverser la station · le seul escalier ouvert remonte derrière le barrage")),
		[this, Fini]() { return Sous >= 3 && Fini(); }, TEXT("metro"), Name(TEXT("r_metro")), AtP(Stairs));
	// ---- Q8 · Le camp et le Colosse
	Add(8, TEXT("Déposer le vaccin dans le sas du camp médical"), [this]() { return FString(bElise ? TEXT("Déposer le vaccin dans le sas du camp") : TEXT("Libérer Élise à la radio du camp · infirmerie 2")); },
		[this]() { return Vaccine >= 2; }, TEXT("camp"), Name(TEXT("r_depot")),
		[this, Portal]() { return !InCity() ? Portal() : FAt(bElise ? Hatch : FVector2D(24.,142.5)); });
	Add(8, TEXT("Survivre au piège de Roussel"), [this]() { return FinalObj(); },
		[this]() { return Final >= 2; }, TEXT("colosse"), Name(TEXT("r_colosse")), [this]() { return BossAt; });
	// ---- la vraie fin : l'extraction (lot U13)
	Add(8, TEXT("Rejoindre la zone d'atterrissage"), Fixed(TEXT("Rejoindre la zone d’atterrissage après les tentes")),
		[this]() { return Extraction >= 2; }, TEXT("victoire"), Name(TEXT("r_lz")), AtP(LZ));
	Add(8, TEXT("Tenir la zone jusqu'à ce que l'hélicoptère se pose"),
		[this]() { const int32 L = FMath::CeilToInt(ExtractLeft);
			return bInLZ ? FString::Printf(TEXT("Tenir la zone d'atterrissage · hélicoptère dans %d:%02d"), L / 60, L % 60) : FString(TEXT("Revenir dans la zone d'atterrissage !")); },
		[this]() { return Extraction >= 3; }, TEXT("lz"), Name(TEXT("")), AtP(LZ));
	Add(8, TEXT("Monter dans l'hélicoptère"), Fixed(TEXT("Regrouper les survivants et embarquer dans la zone")),
		[this]() { return Extraction >= 4; }, TEXT("helico_pose"), Name(TEXT("helico_pose")), AtP(LZ));
	Add(8, TEXT("Zone libérée"), Fixed(TEXT("ZONE LIBÉRÉE · VICTOIRE")), []() { return false; }, TEXT(""), Name(TEXT("")), []() { return FAt(); });
}

int32 UZProgressionSubsystem::Current() const
{
	int32 Last = -1;
	for (int32 i = 0; i < Steps.Num(); ++i)
	{
		if (Steps[i].Done && Steps[i].Done()) Last = i;
	}
	return FMath::Min(Last + 1, Steps.Num() - 1);
}

int32 UZProgressionSubsystem::StepState(int32 I) const
{
	const int32 C = Cur();
	return I < C ? 2 : (I == C ? 1 : 0);
}

FString UZProgressionSubsystem::Objective() const
{
	return Steps.Num() ? Steps[Cur()].Obj() : FString();
}

FString UZProgressionSubsystem::QuestName(int32 Act)
{
	return FString(Quests[FMath::Clamp(Act, 0, LastAct)]);
}

FString UZProgressionSubsystem::QuestTitle() const
{
	return Steps.Num() ? FString(Quests[FMath::Clamp(Steps[Cur()].Act, 0, LastAct)]) : FString();
}

TOptional<FVector2D> UZProgressionSubsystem::Target() const
{
    if (GetWorld() && GetWorld()->GetNetMode()==NM_Client) return SharedTarget;
	return Steps.Num() ? Steps[Cur()].At() : TOptional<FVector2D>();
}

FName UZProgressionSubsystem::MessageId() const
{
	if (!Steps.Num()) return NAME_None;
	const FZStep& S = Steps[Cur()];
	FName Id = S.Say;
	if (Id.IsNone() || !Lines.Contains(Id)) Id = S.Re ? S.Re() : NAME_None;
	return Lines.Contains(Id) ? Id : NAME_None;
}

// ------------------------------------------------------------------ la voix
void UZProgressionSubsystem::Say(FName Id, bool bMain)
{
	if (!Lines.Contains(Id)) return;
	if (bMain)
	{
		Queue.RemoveAll([](FName Q) { return Q.ToString().StartsWith(TEXT("r_")); });
	}
	if (Queue.Contains(Id) || (Playing == Id && Clock < PlayUntil)) return;
	Queue.Add(Id);
}

void UZProgressionSubsystem::Event(FName Id)
{
	if (!Speaking() && Queue.Num() == 0) Say(Id);
}

void UZProgressionSubsystem::PlayNow(FName Id)
{
	if (Final >= 1) return;
 if (bElise && Id == "camp") Id = "r_depot";
 if (Speaking() || Queue.Num()) { Say(Id); return; }
	if (VoiceComp) VoiceComp->Stop();
	Playing = NAME_None;
	Queue.Reset();
	if (Lines.Contains(Id)) Start(Id);
}

bool UZProgressionSubsystem::Speaking() const
{
	if (const auto* WorldState = UZMondeSubsystem::Get(this))
 {
  if (WorldState->PlayingRecorder(GetWorld()->GetTimeSeconds())) return true;
 }
 return !Playing.IsNone() && Clock < PlayUntil;
}

FString UZProgressionSubsystem::LastWho() const
{
	const FZRadioLine* L = Lines.Find(LastId);
	return L ? L->Who : FString(TEXT("ROUSSEL"));
}

void UZProgressionSubsystem::Start(FName Id)
{
	const FZRadioLine& L = Lines[Id];
	Playing = LastId = Id;
	PlayUntil = Clock + L.Dur + 0.3f;
	// la voix : « radio_<id> » (un « _1 » final perd son tiret bas : le son irait sinon dans un groupe)
	FString Snd = Id.ToString();
	int32 U;
	if (Snd.FindLastChar(TEXT('_'), U) && U + 1 < Snd.Len() && Snd.Mid(U + 1).IsNumeric())
	{
		Snd = Snd.Left(U) + Snd.Mid(U + 1);
	}
	if (UZAudioSubsystem* Au = UZAudioSubsystem::Get(this))
	{
		VoiceComp = L.bSubtitleOnly ? nullptr : Au->Voice(FName(*(TEXT("radio_") + Snd)), -1.f);
	}
    if (GetWorld()->GetNetMode()==NM_ListenServer)
    {
        const auto* State=UZMondeSubsystem::Get(this);
        for (auto It=GetWorld()->GetPlayerControllerIterator(); It; ++It)
            if (auto* PC=It->Get(); PC && !PC->IsLocalController())
                if (auto* Guest=Cast<AZPlayerCharacter>(PC->GetPawn()))
                    Guest->ClientLine(L.bSubtitleOnly ? NAME_None : FName(*(TEXT("radio_")+Snd)), L.Who, State ? State->Fill(L.Txt) : L.Txt,L.Dur);
    }
	if (APlayerController* PC = GetWorld()->GetFirstPlayerController())
	{
		if (AZHUD* Hud = Cast<AZHUD>(PC->GetHUD()))
		{
			const UZMondeSubsystem* M = UZMondeSubsystem::Get(this);
			Hud->Subtitle(L.Who, M ? M->Fill(L.Txt) : L.Txt, L.Dur);
		}
	}
}

void UZProgressionSubsystem::Tick(float Dt)
{
	Super::Tick(Dt);
    if (GetWorld()->GetNetMode() == NM_Client) return;
	UWorld* W = GetWorld();
	if (!W || W->IsPaused() || !Steps.Num()) return;
	Clock += Dt;
	AZPlayerCharacter* P = Player();
	if (!P) return;
	if (IntroT > 0.f)
	{
		IntroT -= Dt;
		return;
	}
	// l'étape en cours
	if (P->IsAlive()) TickCendres(Dt, P);
	const int32 C = Current();
	if (C != CurStep)
	{
		const bool bFirst = CurStep < 0;
		CurStep = C;
		CurT = 0.f;
		if (!bFirst)
		{
			UE_LOG(LogZMB, Log, TEXT("Progression : étape %d · %s"), C, *Steps[C].T);
			if (APlayerController* PC = W->GetFirstPlayerController())
			{
				if (AZHUD* Hud = Cast<AZHUD>(PC->GetHUD()))
				{
					Hud->NewObjective();
					if (!bElise && Final == 0) Hud->Say(TEXT("NOUVEAU MESSAGE À L'INTERPHONE"), FLinearColor(FColor(143, 134, 112)));
				}
			}
		}
	}
	CurT += Dt;
	// Trois coups sur la conduite. Après le sas, leur origine se déplace au-dessus du joueur.
	// Ne pas interrompre la radio, ne pas rejouer le signal après une reprise hors du complexe.
	if (!Conduite.Termine && P->IsAlive())
	{
		const FVector Ici = ZCoord::ToMap(P->GetActorLocation());
		const auto Signal = Conduite.Avancer(Ici.X, Ici.Y, Ici.Z, HasTool("badge_service"), RadioBusy(), C);
		if (Signal != ZOuverture::ESignal::Silence)
		{
			const bool Sas = Signal == ZOuverture::ESignal::Sas;
			const FVector Origine = Sas ? ZCoord::ToUE(10.2, 3.55, .55) : ZCoord::ToUE(8.1, 3.1, Ici.Z + 1.);
			if (auto* Audio = UZAudioSubsystem::Get(this))
				Audio->PlayAmbAt(TEXT("S_Conduite"), Origine, Sas ? -5.f : -3.f);
		}
	}
	// quelques mots au fil de la partie
	HurtCd = FMath::Max(0.f, HurtCd - Dt);
	if (Final == 0 && !bElise && P->IsAlive() && P->Health < P->HealthMax * 0.33f && HurtCd <= 0.f)
	{
		HurtCd = HurtEvery;
		Say("blesse");
	}
	if (!Speaking() && Queue.Num() > 0)
	{
		const FName Id = Queue[0];
		Queue.RemoveAt(0);
		Start(Id);
	}
	else if (!Speaking())
	{
		Playing = NAME_None;
	}
}
