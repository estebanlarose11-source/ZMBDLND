#include "Sac/ZInventoryComponent.h"
#include "Armes/ZWeaponComponent.h"
#include "Armes/ZWeaponTypes.h"
#include "Donnees/ZDataSubsystem.h"
#include "ZMBLAND.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"

UZInventoryComponent::UZInventoryComponent()
{
	PrimaryComponentTick.bCanEverTick = false;
}

void UZInventoryComponent::BeginPlay()
{
	Super::BeginPlay();
	LoadData();
}

void UZInventoryComponent::LoadData()
{
	UZDataSubsystem* Data = UZDataSubsystem::Get(this);
	const TSharedPtr<FJsonObject> F = Data ? Data->File(TEXT("sac")) : nullptr;
	if (!F.IsValid())
	{
		UE_LOG(LogZMB, Error, TEXT("Sac : sac.json illisible"));
		return;
	}
	const TSharedPtr<FJsonObject>* O = nullptr;
	if (F->TryGetObjectField(TEXT("OBJETS"), O))
	{
		for (const TPair<FString, TSharedPtr<FJsonValue>>& E : (*O)->Values)
		{
			const TSharedPtr<FJsonObject> J = E.Value->AsObject();
			if (!J.IsValid())
			{
				continue;
			}
			FZItemInfo I;
			I.W = (int32)J->GetNumberField(TEXT("w"));
			I.H = (int32)J->GetNumberField(TEXT("h"));
			I.Nom = J->GetStringField(TEXT("nom"));
			I.Couleur = FLinearColor(FColor::FromHex(J->GetStringField(TEXT("couleur"))));
			I.Kg = J->GetNumberField(TEXT("kg"));
			I.Desc = J->GetStringField(TEXT("desc"));
			I.Cat = J->GetStringField(TEXT("cat"));
			Infos.Add(FName(*E.Key), I);
		}
	}
	auto ReadKg = [&F](const TCHAR* Field, TMap<FName, float>& To)
	{
		const TSharedPtr<FJsonObject>* K = nullptr;
		if (F->TryGetObjectField(Field, K))
		{
			for (const TPair<FString, TSharedPtr<FJsonValue>>& E : (*K)->Values)
			{
				To.Add(FName(*E.Key), (float)E.Value->AsNumber());
			}
		}
	};
	ReadKg(TEXT("KG_CAL"), KgCal);
	ReadKg(TEXT("KG_ARME"), KgGun);
	if (Items.Num() == 0)
	{
		const TSharedPtr<FJsonObject>* D = nullptr;
		if (F->TryGetObjectField(TEXT("DEPART"), D))
		{
			for (const TPair<FString, TSharedPtr<FJsonValue>>& E : (*D)->Values)
			{
				Items.Add(FName(*E.Key), (int32)E.Value->AsNumber());
			}
		}
	}
}

UZWeaponComponent* UZInventoryComponent::Weapons() const
{
	return GetOwner() ? GetOwner()->FindComponentByClass<UZWeaponComponent>() : nullptr;
}

FZItemInfo UZInventoryComponent::Info(FName Id) const
{
	if (const FZItemInfo* I = Infos.Find(Id))
	{
		return *I;
	}
	FZItemInfo I;
	const FString S = Id.ToString();
	if (S.StartsWith(TEXT("mun_")))
	{
		I.Nom = TEXT("Munitions ") + ZCalibres::Nom(FName(*S.Mid(4)));
		I.Couleur = FLinearColor(FColor::FromHex(TEXT("6b5a2e")));
		I.Cat = TEXT("MUNITIONS");
	}
	else
	{
		I.Nom = S;
	}
	return I;
}

TArray<FName> UZInventoryComponent::Contents() const
{
	TArray<FName> Out;
	TArray<FName> Ids;
	Items.GetKeys(Ids);
	Ids.Sort(FNameLexicalLess());
	for (const FName& Id : Ids)
	{
		for (int32 i = 0; i < Items[Id]; ++i)
		{
			Out.Add(Id);
		}
	}
	if (const UZWeaponComponent* Wc = Weapons())
	{
		TArray<FName> Cals;
		Wc->Ammo.GetKeys(Cals);
		Cals.Sort(FNameLexicalLess());
		for (const FName& C : Cals)
		{
			const int32 Boxes = FMath::DivideAndRoundUp(FMath::Max(0, Wc->Ammo[C]), ZCalibres::Boite(C));
			for (int32 i = 0; i < Boxes; ++i)
			{
				Out.Add(FName(*(TEXT("mun_") + C.ToString())));
			}
		}
	}
	return Out;
}

bool UZInventoryComponent::Put(TArray<uint8>& Used, int32 Iw, int32 Ih, int32 X, int32 Y)
{
	if (X < 0 || Y < 0 || X + Iw > W || Y + Ih > H)
	{
		return false;
	}
	for (int32 yy = 0; yy < Ih; ++yy)
	{
		for (int32 xx = 0; xx < Iw; ++xx)
		{
			if (Used[(Y + yy) * W + X + xx] != 0)
			{
				return false;
			}
		}
	}
	for (int32 yy = 0; yy < Ih; ++yy)
	{
		for (int32 xx = 0; xx < Iw; ++xx)
		{
			Used[(Y + yy) * W + X + xx] = 1;
		}
	}
	return true;
}

FIntPoint UZInventoryComponent::Free(const TArray<uint8>& Used, int32 Iw, int32 Ih)
{
	for (int32 y = 0; y <= H - Ih; ++y)
	{
		for (int32 x = 0; x <= W - Iw; ++x)
		{
			bool bOk = true;
			for (int32 yy = 0; yy < Ih && bOk; ++yy)
			{
				for (int32 xx = 0; xx < Iw; ++xx)
				{
					if (Used[(y + yy) * W + x + xx] != 0)
					{
						bOk = false;
						break;
					}
				}
			}
			if (bOk)
			{
				return FIntPoint(x, y);
			}
		}
	}
	return FIntPoint(-1, -1);
}

bool UZInventoryComponent::Pack(const TArray<FName>& List, TArray<FZSacSlot>* Out) const
{
	TArray<FName> L = List;
	// les plus hauts d'abord, puis les plus larges (sac.gd) ; tri stable : même sorte, même ordre
	L.StableSort([this](const FName& A, const FName& B)
	{
		const FZItemInfo Ia = Info(A), Ib = Info(B);
		return Ia.H * 10 + Ia.W > Ib.H * 10 + Ib.W;
	});
	TArray<uint8> Used;
	Used.SetNumZeroed(W * H);
	TMap<FName, int32> N;
	for (const FName& Id : L)
	{
		const FZItemInfo I = Info(Id);
		const FIntPoint At = Free(Used, I.W, I.H);
		if (At.X < 0)
		{
			return false;
		}
		Put(Used, I.W, I.H, At.X, At.Y);
		if (Out)
		{
			int32& K = N.FindOrAdd(Id);
			Out->Add({Id, At.X, At.Y, I.W, I.H, FString::Printf(TEXT("%s#%d"), *Id.ToString(), K)});
			++K;
		}
	}
	return true;
}

bool UZInventoryComponent::Room(FName Id) const
{
	TArray<FName> L = Contents();
	L.Add(Id);
	return Pack(L);
}

int32 UZInventoryComponent::AmmoRoom(FName Cal) const
{
	const UZWeaponComponent* Wc = Weapons();
	const int32 B = ZCalibres::Boite(Cal);
	const int32 Have = Wc ? Wc->Loose(Cal) : 0;
	const int32 FreeInBox = FMath::DivideAndRoundUp(Have, B) * B - Have;
	TArray<FName> L = Contents();
	const FName Box(*(TEXT("mun_") + Cal.ToString()));
	int32 K = 0;
	while (K < W * H)
	{
		L.Add(Box);
		if (!Pack(L))
		{
			break;
		}
		++K;
	}
	return FreeInBox + K * B;
}

TArray<TPair<FName, FString>> UZInventoryComponent::Keys() const
{
	TArray<TPair<FName, FString>> Out;
	TMap<FName, int32> N;
	for (const FName& Id : Contents())
	{
		int32& K = N.FindOrAdd(Id);
		Out.Add({Id, FString::Printf(TEXT("%s#%d"), *Id.ToString(), K)});
		++K;
	}
	return Out;
}

TArray<FZSacSlot> UZInventoryComponent::Layout()
{
	const TArray<TPair<FName, FString>> Ks = Keys();
	if (Place.Num() > 0)
	{
		TArray<uint8> Used;
		Used.SetNumZeroed(W * H);
		TArray<FZSacSlot> Out;
		TArray<TPair<FName, FString>> Rest;
		for (const TPair<FName, FString>& E : Ks)
		{
			const FZItemInfo I = Info(E.Key);
			const FIntPoint* P = Place.Find(E.Value);
			if (P && Put(Used, I.W, I.H, P->X, P->Y))
			{
				Out.Add({E.Key, P->X, P->Y, I.W, I.H, E.Value});
			}
			else
			{
				Rest.Add(E);
			}
		}
		Rest.StableSort([this](const TPair<FName, FString>& A, const TPair<FName, FString>& B)
		{
			const FZItemInfo Ia = Info(A.Key), Ib = Info(B.Key);
			return Ia.H * 10 + Ia.W > Ib.H * 10 + Ib.W;
		});
		bool bOk = true;
		for (const TPair<FName, FString>& E : Rest)
		{
			const FZItemInfo I = Info(E.Key);
			const FIntPoint At = Free(Used, I.W, I.H);
			if (At.X < 0)
			{
				bOk = false;
				break;
			}
			Put(Used, I.W, I.H, At.X, At.Y);
			Out.Add({E.Key, At.X, At.Y, I.W, I.H, E.Value});
		}
		if (bOk)
		{
			return Out;
		}
		Place.Reset();
	}
	TArray<FZSacSlot> Out;
	Pack(Contents(), &Out);
	return Out;
}

bool UZInventoryComponent::Fits(const FString& Key, FName Id, int32 X, int32 Y)
{
	TArray<uint8> Used;
	Used.SetNumZeroed(W * H);
	for (const FZSacSlot& E : Layout())
	{
		if (E.Key != Key)
		{
			Put(Used, E.W, E.H, E.X, E.Y);
		}
	}
	const FZItemInfo I = Info(Id);
	return Put(Used, I.W, I.H, X, Y);
}

bool UZInventoryComponent::Move(const FString& Key, int32 X, int32 Y)
{
	const TArray<FZSacSlot> Lay = Layout();
	const FZSacSlot* Me = Lay.FindByPredicate([&Key](const FZSacSlot& E) { return E.Key == Key; });
	if (!Me || !Fits(Key, Me->Id, X, Y))
	{
		return false;
	}
	for (const FZSacSlot& E : Lay)
	{
		Place.Add(E.Key, FIntPoint(E.X, E.Y));
	}
	Place.Add(Key, FIntPoint(X, Y));
	return true;
}

bool UZInventoryComponent::Add(FName Id, int32 N)
{
	for (int32 i = 0; i < N; ++i)
	{
		if (!Room(Id))
		{
			return i > 0;
		}
		Items.FindOrAdd(Id) += 1;
	}
	return true;
}

bool UZInventoryComponent::Remove(FName Id, int32 N)
{
	int32* C = Items.Find(Id);
	if (!C || *C < N)
	{
		return false;
	}
	*C -= N;
	if (*C <= 0)
	{
		Items.Remove(Id);
	}
	return true;
}

float UZInventoryComponent::CalKg(FName Cal) const
{
	const float* K = KgCal.Find(Cal);
	return K ? *K : 0.015f;
}

float UZInventoryComponent::GunKg(FName GunId) const
{
	const float* K = KgGun.Find(GunId);
	return K ? *K : 3.f;
}

float UZInventoryComponent::Weight() const
{
	float Kg = 0.f;
	for (const TPair<FName, int32>& E : Items)
	{
		Kg += Info(E.Key).Kg * E.Value;
	}
	if (const UZWeaponComponent* Wc = Weapons())
	{
		for (const TPair<FName, int32>& A : Wc->Ammo)
		{
			Kg += CalKg(A.Key) * A.Value;
		}
		for (const FZGun& G : Wc->Guns)
		{
			Kg += GunKg(G.Id);
		}
	}
	return Kg;
}

int32 UZInventoryComponent::CellsUsed() const
{
	int32 N = 0;
	for (const FName& Id : Contents())
	{
		const FZItemInfo I = Info(Id);
		N += I.W * I.H;
	}
	return N;
}

FString UZInventoryComponent::Describe(FName Id) const
{
	const FString S = Id.ToString();
	if (S.StartsWith(TEXT("mun_")))
	{
		const FName C(*S.Mid(4));
		return FString::Printf(TEXT("Cartouches de %s en vrac (%d par boîte). Elles servent à garnir les chargeurs : R tenu, en jeu."),
			*ZCalibres::Nom(C), ZCalibres::Boite(C));
	}
	return Info(Id).Desc;
}

int32 UZInventoryComponent::BoxCount(FName Cal, const FString& Key) const
{
	const UZWeaponComponent* Wc = Weapons();
	const int32 B = ZCalibres::Boite(Cal);
	const int32 Have = Wc ? Wc->Loose(Cal) : 0;
	const int32 Boxes = FMath::DivideAndRoundUp(Have, B);
	FString Num;
	Key.Split(TEXT("#"), nullptr, &Num);
	const int32 K = FCString::Atoi(*Num);
	return K < Boxes - 1 ? B : Have - B * (Boxes - 1);
}
