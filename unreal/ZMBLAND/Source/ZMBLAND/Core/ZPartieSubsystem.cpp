#include "Core/ZPartieSubsystem.h"
#include "Donnees/ZDataSubsystem.h"
#include "Progression/ZSaveSubsystem.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Blessures/ZWoundsComponent.h"
#include "Joueur/ZPlayerCharacter.h"
#include "Armes/ZWeaponComponent.h"
#include "ZMBLAND.h"
#include "AudioDevice.h"
#include "Camera/CameraComponent.h"
#include "Engine/World.h"
#include "Engine/GameInstance.h"
#include "GameFramework/PlayerController.h"
#include "HAL/IConsoleManager.h"
#include "Kismet/GameplayStatics.h"

const TCHAR* UZPartieSubsystem::Slot = TEXT("ZMBLAND_reglages");

void UZPartieSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	if (UGameplayStatics::DoesSaveGameExist(Slot, 0))
	{
		if (const UZReglagesSave* S = Cast<UZReglagesSave>(UGameplayStatics::LoadGameFromSlot(Slot, 0)))
		{
			R = S->R;
			Records = S->Records;
		}
	}
}

UZPartieSubsystem* UZPartieSubsystem::Get(const UObject* WorldContext)
{
	const UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	UGameInstance* GI = W ? W->GetGameInstance() : nullptr;
	return GI ? GI->GetSubsystem<UZPartieSubsystem>() : nullptr;
}

void UZPartieSubsystem::SaveReglages()
{
	UZReglagesSave* S = Cast<UZReglagesSave>(UGameplayStatics::CreateSaveGameObject(UZReglagesSave::StaticClass()));
	if (S)
	{
		S->R = R;
		S->Records = Records;
		UGameplayStatics::SaveGameToSlot(S, Slot, 0);
	}
}

FZMode UZPartieSubsystem::Mode(const UObject* WorldContext, FName Id)
{
	FZMode M;
	M.Id = Id.IsNone() ? Diff : Id;
	M.Name = M.Id == "hard" ? TEXT("COMPLIQUÉ") : TEXT("NORMAL");
	// les textes de game.json parlent encore d'acheter des armes (avant H2) : réécrits ici
	M.Desc = M.Id == "hard"
		? TEXT("Les zombies sont plus coriaces, plus rapides et frappent plus fort. Chaque balle compte.")
		: TEXT("Le temps d'explorer, de fouiller et de suivre l'histoire jusqu'à l'extraction.");
	UZDataSubsystem* Data = UZDataSubsystem::Get(WorldContext);
	const TSharedPtr<FJsonObject> Ms = Data ? Data->Object(TEXT("game"), TEXT("MODES")) : nullptr;
	const TSharedPtr<FJsonObject>* N = nullptr;
	const TSharedPtr<FJsonObject>* Me = nullptr;
	if (Ms.IsValid() && Ms->TryGetObjectField(TEXT("normal"), N) && Ms->TryGetObjectField(M.Id.ToString(), Me))
	{
		auto First = [](const TSharedPtr<FJsonObject>& O, const TCHAR* K, double Def)
		{
			const TArray<TSharedPtr<FJsonValue>>* A = nullptr;
			return O->TryGetArrayField(K, A) && A->Num() > 0 ? (*A)[0]->AsNumber() : Def;
		};
		auto Num = [](const TSharedPtr<FJsonObject>& O, const TCHAR* K, double Def)
		{
			double V = Def;
			O->TryGetNumberField(K, V);
			return V;
		};
		M.HpK = float(First(*Me, TEXT("hp"), 110.0) / FMath::Max(1.0, First(*N, TEXT("hp"), 110.0)));
		M.DmgK = float(Num(*Me, TEXT("damage"), 28.0) / FMath::Max(1.0, Num(*N, TEXT("damage"), 28.0)));
		M.SpeedK = float(Num(*Me, TEXT("speed"), 1.0) / FMath::Max(0.1, Num(*N, TEXT("speed"), 1.0)));
	}
	return M;
}

void UZPartieSubsystem::Apply(const UObject* WorldContext)
{
	UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	if (!W)
	{
		return;
	}
	FAudioDeviceHandle Dev = W->GetAudioDevice();
	if (Dev.IsValid())
	{
		Dev->SetTransientPrimaryVolume(FMath::Clamp(R.Vol, 0.f, 1.f));
	}
	if (APlayerController* PC = W->GetFirstPlayerController())
	{
		ApplyToPlayer(Cast<AZPlayerCharacter>(PC->GetPawn()));
	}
}

void UZPartieSubsystem::ApplyToPlayer(AZPlayerCharacter* P) const
{
	if (!P)
	{
		return;
	}
	P->HipFov = R.Fov;
	P->Weapons->HipFov = R.Fov;
	if (P->Weapons->AdsK < 0.01f)
	{
		P->Camera->SetFieldOfView(R.Fov);
	}
	P->Camera->PostProcessSettings.bOverride_AutoExposureBias = true;
	P->Camera->PostProcessSettings.AutoExposureBias = FMath::Log2(FMath::Clamp(R.Bright, 0.3f, 3.f));
}

bool UZPartieSubsystem::Cheated() const
{
	const IConsoleVariable* NoZ = IConsoleManager::Get().FindConsoleVariable(TEXT("zmb.sanszombies"));
	return UZWoundsComponent::God() || (NoZ && NoZ->GetInt() != 0);
}

int32 UZPartieSubsystem::Score(const UObject* WorldContext, bool bWin) const
{
	const UZPopulationSubsystem* Pop = UZPopulationSubsystem::Get(WorldContext);
	int32 S = Pop ? Pop->Kills * 10 + Pop->Heads * 15 : 0;
	if (bWin)
	{
		const UZSaveSubsystem* Save = UZSaveSubsystem::Get(WorldContext);
		const float T = Save ? Save->PlayTime(WorldContext->GetWorld()) : 0.f;
		S += FMath::RoundToInt(5000.f * (Diff == "normal" ? 1.f : 1.6f)) + FMath::Max(0, FMath::RoundToInt((5400.f - T) * 2.f));
	}
	return S;
}

FZFin UZPartieSubsystem::End(const UObject* WorldContext, bool bWin)
{
	FZFin F;
	F.Score = Score(WorldContext, bWin);
	F.bOk = !Cheated();
	if (!F.bOk)
	{
		return F;
	}
	FZRecord& Rc = Records.FindOrAdd(Diff);
	if (F.Score > Rc.Score)
	{
		Rc.Score = F.Score;
		F.bNewScore = true;
	}
	if (bWin)
	{
		const UZSaveSubsystem* Save = UZSaveSubsystem::Get(WorldContext);
		const float T = Save ? Save->PlayTime(WorldContext->GetWorld()) : 0.f;
		if (Rc.Time <= 0.f || T < Rc.Time)
		{
			Rc.Time = T;
			F.bNewTime = true;
		}
	}
	SaveReglages();
	return F;
}

FString UZPartieSubsystem::FmtTime(float Seconds)
{
	const int32 T = FMath::Max(0, FMath::FloorToInt(Seconds));
	return T >= 3600 ? FString::Printf(TEXT("%d h %02d min"), T / 3600, (T / 60) % 60) : FString::Printf(TEXT("%d min %02d s"), T / 60, T % 60);
}

FString UZPartieSubsystem::Thousands(int32 N)
{
	// 18450 -> « 18 450 » (espace insécable)
	FString D = FString::FromInt(FMath::Abs(N));
	FString Out;
	for (int32 i = 0; i < D.Len(); ++i)
	{
		if (i > 0 && (D.Len() - i) % 3 == 0)
		{
			Out += TEXT("\u00A0");
		}
		Out += D[i];
	}
	return N < 0 ? TEXT("-") + Out : Out;
}

// ------------------------------------------------------------------------------------------------ touches (U10d)

const TArray<FZAction>& UZPartieSubsystem::Actions()
{
	static const TArray<FZAction> A = {
		{TEXT("avancer"), TEXT("Avancer"), {EKeys::Z, EKeys::W, EKeys::Up}},
		{TEXT("reculer"), TEXT("Reculer"), {EKeys::S, EKeys::Down}},
		{TEXT("gauche"), TEXT("Aller à gauche"), {EKeys::Q, EKeys::A, EKeys::Left}},
		{TEXT("droite"), TEXT("Aller à droite"), {EKeys::D, EKeys::Right}},
		{TEXT("courir"), TEXT("Courir · retenir son souffle"), {EKeys::LeftShift}},
		{TEXT("sauter"), TEXT("Sauter"), {EKeys::SpaceBar}},
		{TEXT("tirer"), TEXT("Tirer"), {EKeys::LeftMouseButton}},
		{TEXT("viser"), TEXT("Viser"), {EKeys::RightMouseButton}},
		{TEXT("recharger"), TEXT("Recharger"), {EKeys::R}},
		{TEXT("utiliser"), TEXT("Utiliser · fouiller"), {EKeys::E}},
		{TEXT("lampe"), TEXT("Lampe torche"), {EKeys::F}},
		{TEXT("secouer"), TEXT("Secouer la lampe"), {EKeys::T}},
		{TEXT("lancer"), TEXT("Lancer une bouteille ou une brique"), {EKeys::B}},
		{TEXT("soigner"), TEXT("Se soigner"), {EKeys::H}},
		{TEXT("sac"), TEXT("Ouvrir le sac"), {EKeys::Tab, EKeys::I}},
		{TEXT("arme1"), TEXT("Arme 1"), {EKeys::One, EKeys::Ampersand}},
		{TEXT("arme2"), TEXT("Arme 2"), {EKeys::Two, EKeys::E_AccentAigu}},
		{TEXT("arme3"), TEXT("Arme 3"), {EKeys::Three, EKeys::Quote}},
	};
	return A;
}

const FZAction* UZPartieSubsystem::FindAction(FName Id)
{
	return Actions().FindByPredicate([Id](const FZAction& A) { return A.Id == Id; });
}

TArray<FKey> UZPartieSubsystem::KeysFor(FName Id) const
{
	if (const FZTouches* T = R.Keys.Find(Id))
	{
		if (T->Keys.Num() > 0)
		{
			return T->Keys;
		}
	}
	const FZAction* A = FindAction(Id);
	return A ? A->Default : TArray<FKey>();
}

FString UZPartieSubsystem::KeyLabel(FName Id) const
{
	const TArray<FKey> K = KeysFor(Id);
	return K.Num() > 0 ? KeyName(K[0]) : FString(TEXT("?"));
}

FString UZPartieSubsystem::KeyName(const FKey& K)
{
	static const TMap<FKey, const TCHAR*> N = {
		{EKeys::LeftShift, TEXT("Maj")}, {EKeys::RightShift, TEXT("Maj droite")},
		{EKeys::LeftControl, TEXT("Ctrl")}, {EKeys::RightControl, TEXT("Ctrl droite")},
		{EKeys::LeftAlt, TEXT("Alt")}, {EKeys::RightAlt, TEXT("Alt Gr")},
		{EKeys::SpaceBar, TEXT("Espace")}, {EKeys::Tab, TEXT("Tab")}, {EKeys::Enter, TEXT("Entrée")},
		{EKeys::BackSpace, TEXT("Retour arrière")}, {EKeys::CapsLock, TEXT("Verr. Maj")},
		{EKeys::Up, TEXT("Flèche haut")}, {EKeys::Down, TEXT("Flèche bas")},
		{EKeys::Left, TEXT("Flèche gauche")}, {EKeys::Right, TEXT("Flèche droite")},
		{EKeys::LeftMouseButton, TEXT("Clic gauche")}, {EKeys::RightMouseButton, TEXT("Clic droit")},
		{EKeys::MiddleMouseButton, TEXT("Clic molette")}, {EKeys::ThumbMouseButton, TEXT("Souris 4")},
		{EKeys::ThumbMouseButton2, TEXT("Souris 5")},
		{EKeys::Insert, TEXT("Inser")}, {EKeys::Delete, TEXT("Suppr")}, {EKeys::Home, TEXT("Début")},
		{EKeys::End, TEXT("Fin")}, {EKeys::PageUp, TEXT("Page préc.")}, {EKeys::PageDown, TEXT("Page suiv.")},
		{EKeys::Zero, TEXT("0")}, {EKeys::One, TEXT("1")}, {EKeys::Two, TEXT("2")}, {EKeys::Three, TEXT("3")},
		{EKeys::Four, TEXT("4")}, {EKeys::Five, TEXT("5")}, {EKeys::Six, TEXT("6")}, {EKeys::Seven, TEXT("7")},
		{EKeys::Eight, TEXT("8")}, {EKeys::Nine, TEXT("9")},
		{EKeys::Ampersand, TEXT("&")}, {EKeys::E_AccentAigu, TEXT("é")}, {EKeys::Quote, TEXT("\"")},
		{EKeys::Apostrophe, TEXT("'")}, {EKeys::LeftParantheses, TEXT("(")}, {EKeys::RightParantheses, TEXT(")")},
		{EKeys::Hyphen, TEXT("-")}, {EKeys::E_AccentGrave, TEXT("è")}, {EKeys::Underscore, TEXT("_")},
		{EKeys::C_Cedille, TEXT("ç")}, {EKeys::A_AccentGrave, TEXT("à")}, {EKeys::Section, TEXT("§")},
		{EKeys::Comma, TEXT(",")}, {EKeys::Period, TEXT(".")}, {EKeys::Semicolon, TEXT(";")},
		{EKeys::Colon, TEXT(":")}, {EKeys::Exclamation, TEXT("!")}, {EKeys::Slash, TEXT("/")},
		{EKeys::Asterix, TEXT("*")}, {EKeys::Dollar, TEXT("$")}, {EKeys::Caret, TEXT("^")},
		{EKeys::Equals, TEXT("=")}, {EKeys::Tilde, TEXT("²")},
		{EKeys::NumPadZero, TEXT("Pavé 0")}, {EKeys::NumPadOne, TEXT("Pavé 1")}, {EKeys::NumPadTwo, TEXT("Pavé 2")},
		{EKeys::NumPadThree, TEXT("Pavé 3")}, {EKeys::NumPadFour, TEXT("Pavé 4")}, {EKeys::NumPadFive, TEXT("Pavé 5")},
		{EKeys::NumPadSix, TEXT("Pavé 6")}, {EKeys::NumPadSeven, TEXT("Pavé 7")}, {EKeys::NumPadEight, TEXT("Pavé 8")},
		{EKeys::NumPadNine, TEXT("Pavé 9")}, {EKeys::Add, TEXT("Pavé +")}, {EKeys::Subtract, TEXT("Pavé -")},
		{EKeys::Multiply, TEXT("Pavé *")}, {EKeys::Divide, TEXT("Pavé /")}, {EKeys::Decimal, TEXT("Pavé .")},
	};
	if (const TCHAR* const* S = N.Find(K))
	{
		return *S;
	}
	return K.IsValid() ? K.GetDisplayName(false).ToString() : FString(TEXT("—"));
}

bool UZPartieSubsystem::Bindable(const FKey& K)
{
	return K.IsValid() && !K.IsGamepadKey() && !K.IsTouch() && !K.IsAxis1D() && !K.IsAxis2D() && !K.IsAxis3D()
		&& K != EKeys::Escape && K != EKeys::P && K != EKeys::MouseScrollUp && K != EKeys::MouseScrollDown
		&& K != EKeys::Tilde;       // Échap et P : la pause ; ² : la console
}

FName UZPartieSubsystem::Bind(FName Id, const FKey& K)
{
	if (!FindAction(Id) || !Bindable(K))
	{
		return NAME_None;
	}
	const TArray<FKey> Old = KeysFor(Id);
	FName Gave = NAME_None;
	for (const FZAction& A : Actions())
	{
		if (A.Id == Id)
		{
			continue;
		}
		TArray<FKey> Ks = KeysFor(A.Id);
		if (Ks.Remove(K) > 0)
		{
			Gave = A.Id;
			if (Ks.Num() == 0)
			{
				Ks = Old;
				Ks.Remove(K);
			}
			R.Keys.FindOrAdd(A.Id).Keys = Ks;
		}
	}
	R.Keys.FindOrAdd(Id).Keys = {K};
	return Gave;
}

float UZPartieSubsystem::AmbK(const UObject* WorldContext)
{
	const UZPartieSubsystem* Pa = Get(WorldContext);
	return Pa ? FMath::Clamp(Pa->R.Amb, 0.f, 1.f) : 1.f;
}

float UZPartieSubsystem::VoixK(const UObject* WorldContext)
{
	const UZPartieSubsystem* Pa = Get(WorldContext);
	return Pa ? FMath::Clamp(Pa->R.Voix, 0.f, 1.f) : 1.f;
}
