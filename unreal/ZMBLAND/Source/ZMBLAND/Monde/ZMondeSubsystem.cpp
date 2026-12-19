#include "Monde/ZMondeSubsystem.h"
#include "Monde/ZDoor.h"
#include "Monde/ZSearchSpot.h"
#include "Monde/ZGunPickup.h"
#include "Monde/ZDocWidget.h"
#include "Monde/ZMondeOutils.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Donnees/ZDataSubsystem.h"
#include "Core/ZCoord.h"
#include "ZMBLAND.h"
#include "Engine/World.h"
#include "Blueprint/UserWidget.h"
#include "GameFramework/PlayerController.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"

bool UZMondeSubsystem::ShouldCreateSubsystem(UObject* Outer) const
{
	const UWorld* W = Cast<UWorld>(Outer);
	return W && (W->WorldType == EWorldType::Game || W->WorldType == EWorldType::PIE);
}

UZMondeSubsystem* UZMondeSubsystem::Get(const UObject* WorldContext)
{
	const UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	return W ? W->GetSubsystem<UZMondeSubsystem>() : nullptr;
}

void UZMondeSubsystem::OnWorldBeginPlay(UWorld& World)
{
	Super::OnWorldBeginPlay(World);
	OpenZones = {TEXT("sas")};
	LoadDocs();
	SpawnAll();
}

void UZMondeSubsystem::OpenZone(FName Z)
{
	if (!OpenZones.Contains(Z))
	{
		OpenZones.Add(Z);
		UE_LOG(LogZMB, Log, TEXT("Monde : zone ouverte %s"), *Z.ToString());
	}
}

void UZMondeSubsystem::LoadDocs()
{
	UZDataSubsystem* Data = UZDataSubsystem::Get(GetWorld());
	const TSharedPtr<FJsonObject> F = Data ? Data->File(TEXT("documents")) : nullptr;
	const TArray<TSharedPtr<FJsonValue>>* Arr = nullptr;
	if (F.IsValid() && F->TryGetArrayField(TEXT("docs"), Arr))
	{
		for (const TSharedPtr<FJsonValue>& V : *Arr)
		{
			const TSharedPtr<FJsonObject> O = V->AsObject();
			if (!O.IsValid()) continue;
			FZDocText D;
			D.Id = FName(ZMonde::Str(O, TEXT("id")));
			D.Kind = ZMonde::Str(O, TEXT("kind"));
			D.Titre = ZMonde::Str(O, TEXT("titre"));
			D.Entete = ZMonde::Str(O, TEXT("entete"));
			D.Texte = ZMonde::Str(O, TEXT("texte"));
			D.Quete = int32(ZMonde::Num(O, TEXT("quete")));
			Docs.Add(D.Id, D);
		}
	}
	const TSharedPtr<FJsonObject> Troc = Data ? Data->File(TEXT("troc")) : nullptr;
	const TSharedPtr<FJsonObject>* B = nullptr;
	if (Troc.IsValid() && Troc->TryGetObjectField(TEXT("BIENS"), B))
	{
		for (const auto& KV : (*B)->Values)
		{
			TArray<FName> Where;
			const TArray<TSharedPtr<FJsonValue>>& L = KV.Value->AsArray();
			if (L.Num() >= 3)
			{
				for (const TSharedPtr<FJsonValue>& K : L[2]->AsArray())
				{
					Where.Add(FName(K->AsString()));
				}
			}
			Biens.Add(TPair<FName, TArray<FName>>(FName(KV.Key), Where));
		}
	}
}

void UZMondeSubsystem::SpawnAll()
{
	UZDataSubsystem* Data = UZDataSubsystem::Get(GetWorld());
	const TSharedPtr<FJsonObject> F = Data ? Data->File(TEXT("jeu")) : nullptr;
	if (!F.IsValid())
	{
		UE_LOG(LogZMB, Warning, TEXT("Monde : jeu.json illisible (godot/tools/jeu_ue5.gd), ni portes ni fouille"));
		return;
	}
	UWorld* W = GetWorld();
	auto Arr = [&F](const TCHAR* K)
	{
		const TArray<TSharedPtr<FJsonValue>>* A = nullptr;
		static const TArray<TSharedPtr<FJsonValue>> Empty;
		return F->TryGetArrayField(K, A) ? *A : Empty;
	};

	// tables et noms
	const TSharedPtr<FJsonObject>* O = nullptr;
	if (F->TryGetObjectField(TEXT("objets_acces"), O))
	{
		for (const auto& KV : (*O)->Values)
		{
			TArray<FString> N;
			for (const TSharedPtr<FJsonValue>& V : KV.Value->AsArray()) N.Add(V->AsString());
			Tools.Add(FName(KV.Key), N);
		}
	}
	if (F->TryGetObjectField(TEXT("codes_documents"), O))
	{
		for (const auto& KV : (*O)->Values)
		{
			CodeDocs.Add(FName(KV.Key), FName(KV.Value->AsString()));
			// le code de cette partie : 4 chiffres, sans 0 devant (acces.gd reset)
			if (!Codes.Contains(FName(KV.Key)))
			{
				Codes.Add(FName(KV.Key), FString::Printf(TEXT("%d%d%d%d"), FMath::RandRange(1, 9), FMath::RandRange(0, 9), FMath::RandRange(0, 9), FMath::RandRange(0, 9)));
			}
		}
	}
	if (F->TryGetObjectField(TEXT("fouille_tables"), O))
	{
		for (const auto& KV : (*O)->Values)
		{
			TArray<float> T;
			for (const TSharedPtr<FJsonValue>& V : KV.Value->AsArray()) T.Add(float(V->AsNumber()));
			Loot.Add(FName(KV.Key), T);
		}
	}

	FActorSpawnParameters Sp;
	Sp.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	int32 NS = 0, NC = 0;
	for (const TSharedPtr<FJsonValue>& V : Arr(TEXT("portes")))
	{
		if (AZDoor* D = W->SpawnActor<AZDoor>(AZDoor::StaticClass(), FTransform::Identity, Sp))
		{
			D->Setup(V->AsObject());
			Doors.Add(D);
		}
	}
	for (const TSharedPtr<FJsonValue>& V : Arr(TEXT("fouille")))
	{
		if (AZSearchSpot* S = W->SpawnActor<AZSearchSpot>(AZSearchSpot::StaticClass(), FTransform::Identity, Sp))
		{
			S->Setup(V->AsObject());
			++NS;
		}
	}
	for (const TSharedPtr<FJsonValue>& V : Arr(TEXT("corps")))
	{
		const TSharedPtr<FJsonObject> E = V->AsObject();
		if (AZCorpse* C = W->SpawnActor<AZCorpse>(AZCorpse::StaticClass(), FTransform::Identity, Sp))
		{
			C->Setup(FName(ZMonde::Str(E, TEXT("type"))), ZCoord::Ground(ZMonde::Num(E, TEXT("x")), ZMonde::Num(E, TEXT("z")), ZMonde::Num(E, TEXT("y"))),
				ZMonde::Num(E, TEXT("yaw")));
			++NC;
		}
	}
	// les armes des caches (leur état est tiré à la première rencontre, avec les définitions des armes du joueur)
	for (const TSharedPtr<FJsonValue>& V : Arr(TEXT("armes")))
	{
		const TSharedPtr<FJsonObject> E = V->AsObject();
		const FName Key(ZMonde::Str(E, TEXT("cle")));
		if (TakenGuns.Contains(Key)) continue;
		const FName GunId(ZMonde::Str(E, TEXT("arme")));
		const bool bBody = ZMonde::Bool(E, TEXT("corps"));
		// couchée sur le flanc
		const FVector At = ZCoord::ToUE(ZMonde::Num(E, TEXT("x")), ZMonde::Num(E, TEXT("y")), ZMonde::Num(E, TEXT("z")));
		const FRotator R(0.f, ZCoord::ObjectYaw(ZMonde::Num(E, TEXT("yaw"))), 90.f);
		if (AZGunPickup* Gp = W->SpawnActor<AZGunPickup>(AZGunPickup::StaticClass(), FTransform(R, At), Sp))
		{
			Gp->Setup(Key, GunId, bBody, ZMonde::Bool(E, TEXT("visible")) || DoneSpots.Contains(Key));
			Guns.Add(Gp);
		}
	}
	for (const TSharedPtr<FJsonValue>& V : Arr(TEXT("documents")))
	{
		if (AZDocument* D = W->SpawnActor<AZDocument>(AZDocument::StaticClass(), FTransform::Identity, Sp))
		{
			D->Setup(V->AsObject());
			Documents.Add(D);
		}
	}
	UE_LOG(LogZMB, Log, TEXT("Monde : %d portes, %d points de fouille, %d corps, %d armes, %d documents"),
		Doors.Num(), NS, NC, Guns.Num(), Documents.Num());
}

bool UZMondeSubsystem::KnowsCode(FName Id) const
{
	const FName* D = CodeDocs.Find(Id);
	return D && FoundDocs.Contains(*D);
}

FString UZMondeSubsystem::ToolName(FName Id, bool bSentence) const
{
	const TArray<FString>* N = Tools.Find(Id);
	return N && N->Num() >= 2 ? (*N)[bSentence ? 1 : 0] : Id.ToString();
}

FString UZMondeSubsystem::Fill(const FString& T) const
{
	FString Out = T;
	for (const auto& KV : Codes)
	{
		Out = Out.Replace(*FString::Printf(TEXT("{code_%s}"), *KV.Key.ToString()), *KV.Value);
	}
	return Out;
}

AZDoor* UZMondeSubsystem::FindDoor(FName Id) const
{
	for (AZDoor* D : Doors)
	{
		if (D && D->Id == Id) return D;
	}
	return nullptr;
}

AZDocument* UZMondeSubsystem::FindDocument(FName Id) const
{
	for (AZDocument* D : Documents)
	{
		if (D && D->Id == Id) return D;
	}
	return nullptr;
}

void UZMondeSubsystem::RevealGun(FName SpotId)
{
	for (AZGunPickup* G : Guns)
	{
		if (IsValid(G) && G->Key == SpotId && !G->bShown)
		{
			G->Show();
			if (APlayerController* PC = GetWorld()->GetFirstPlayerController())
			{
				if (AZPlayerCharacter* P = Cast<AZPlayerCharacter>(PC->GetPawn()))
				{
					const FZWeaponDef* D = P->Weapons->Def(G->Gun.Id);
					P->Say(FString::Printf(TEXT("%s DANS LA CAISSE"), D ? *D->Name.ToUpper() : TEXT("UNE ARME")), FLinearColor(FColor(232, 216, 168)));
				}
			}
		}
	}
}

TArray<float> UZMondeSubsystem::LootTable(FName Kind) const
{
	const TArray<float>* T = Loot.Find(Kind);
	return T ? *T : TArray<float>();
}

FName UZMondeSubsystem::TrocFind(FName Kind) const
{
	TArray<FName> Ids;
	for (const auto& B : Biens)
	{
		const int32 Wt = B.Value.Contains(Kind) ? 3 : 1;
		for (int32 i = 0; i < Wt; ++i) Ids.Add(B.Key);
	}
	return Ids.Num() ? Ids[FMath::RandRange(0, Ids.Num() - 1)] : NAME_None;
}

void UZMondeSubsystem::Noise(const FVector& Where, float RangeM, FName Kind) const
{
	if (UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(GetWorld()))
	{
		Pop->Noise(Where, RangeM, Kind);
	}
}

void UZMondeSubsystem::ReadDoc(FName Id, AZPlayerCharacter* P)
{
	const bool bNew = !FoundDocs.Contains(Id);
	FoundDocs.Add(Id);
	if (AZDocument* D = FindDocument(Id))
	{
		D->SetFound();
	}
	const FZDocText* T = Doc(Id);
	APlayerController* PC = P ? Cast<APlayerController>(P->GetController()) : nullptr;
	if (!T || !PC)
	{
		return;
	}
	if (bNew && P)
	{
		P->Say(FString::Printf(TEXT("DOCUMENT %d / %d"), FoundDocs.Num(), Docs.Num()), FLinearColor(FColor(216, 200, 160)));
	}
	if (UZDocWidget* Wd = CreateWidget<UZDocWidget>(PC, UZDocWidget::StaticClass()))
	{
		Wd->Open(*T, Fill(T->Entete), Fill(T->Texte));
	}
}
