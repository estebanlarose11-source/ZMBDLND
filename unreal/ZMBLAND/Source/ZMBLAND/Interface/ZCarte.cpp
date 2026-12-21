#include "Interface/ZCarte.h"
#include "Donnees/ZDataSubsystem.h"
#include "ZMBLAND.h"
#include "Engine/Texture2D.h"
#include "Misc/Base64.h"
#include "Misc/FileHelper.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "Core/ZPartieSubsystem.h"

namespace
{
	constexpr double X0 = -201.0, Z0 = -89.0, X1 = 257.0, Z1 = 319.0;
	constexpr int32 Ppm = 4;

	const ZCarte::FLieu LieuxDef[] = {
		{ TEXT("Maison Mercier"), FVector2D(-180.0, 43.0) },
		{ TEXT("Usine"), FVector2D(210.0, -61.0) },
		{ TEXT("Horlogerie"), FVector2D(185.0, 65.0) },
		{ TEXT("Bijouterie"), FVector2D(235.0, 101.0) },
		{ TEXT("Gare"), FVector2D(185.0, 145.0) },
		{ TEXT("Mini-golf"), FVector2D(-169.0, -53.0) },
		{ TEXT("Poste militaire"), FVector2D(45.0, 246.0) },
		{ TEXT("Complexe"), FVector2D(28.0, -28.0) },
		{ TEXT("Maison Valcourt"), FVector2D(70.0, 70.0) },
		{ TEXT("Pharmacie"), FVector2D(10.0, 76.0) },
		{ TEXT("Commissariat"), FVector2D(-12.0, 58.0) },
		{ TEXT("École des Tilleuls"), FVector2D(58.0, 45.0) },
		{ TEXT("Hôpital"), FVector2D(59.0, 105.0) },
		{ TEXT("Supermarché"), FVector2D(-1.0, 101.0) },
		{ TEXT("Station-service"), FVector2D(-33.0, 113.0) },
		{ TEXT("Barrage de l'armée"), FVector2D(29.0, 119.0) },
		{ TEXT("Camp médical"), FVector2D(24.0, 150.0) },
	};
}

FBox2D ZCarte::World()
{
	return FBox2D(FVector2D(X0, Z0), FVector2D(X1, Z1));
}

FVector2D ZCarte::ToUV(const FVector2D& Map)
{
	return FVector2D((Map.X - X0) / (X1 - X0), (Map.Y - Z0) / (Z1 - Z0));
}

TArrayView<const ZCarte::FLieu> ZCarte::Lieux()
{
	return TArrayView<const FLieu>(LieuxDef, UE_ARRAY_COUNT(LieuxDef));
}

UTexture2D* ZCarte::Texture(const UObject* WorldContext)
{
	UZPartieSubsystem* Pa = UZPartieSubsystem::Get(WorldContext);
	if (Pa && Pa->Carte)
	{
		return Pa->Carte;
	}
	const int32 W = int32(X1 - X0) * Ppm, H = int32(Z1 - Z0) * Ppm;
	TArray<FColor> Px;
	Px.Init(FColor(13, 26, 30, 255), W * H);
	auto Fill = [&](double Ax, double Az, double Bx, double Bz, const FColor& Col)
	{
		const int32 I0 = FMath::Clamp(FMath::FloorToInt((FMath::Min(Ax, Bx) - X0) * Ppm), 0, W);
		const int32 I1 = FMath::Clamp(FMath::CeilToInt((FMath::Max(Ax, Bx) - X0) * Ppm), 0, W);
		const int32 J0 = FMath::Clamp(FMath::FloorToInt((FMath::Min(Az, Bz) - Z0) * Ppm), 0, H);
		const int32 J1 = FMath::Clamp(FMath::CeilToInt((FMath::Max(Az, Bz) - Z0) * Ppm), 0, H);
		for (int32 j = J0; j < J1; ++j)
		{
			for (int32 i = I0; i < I1; ++i)
			{
				Px[j * W + i] = Col;
			}
		}
	};
	UZDataSubsystem* Data = UZDataSubsystem::Get(WorldContext);
	// la ville : le sol, les rues, puis les murets et les bâtiments (une case par mètre)
	const TSharedPtr<FJsonObject> V = Data ? Data->File(TEXT("ville")) : nullptr;
	const TSharedPtr<FJsonObject> Ru = Data ? Data->File(TEXT("rues")) : nullptr;
	struct FRectQ { double A,B,C,D; int32 Type; };
    static const FRectQ Quartiers[] = {
        #include "Monde/ZRects.inl"
    };
    const FColor PaletteQ[] = { FColor(46,52,44), FColor(87,86,79), FColor(122,107,81), FColor(48,103,71), FColor(160,94,58) };
    for (const auto& R : Quartiers) Fill(R.A,R.B,R.C,R.D,PaletteQ[R.Type]);
    if (V.IsValid())
	{
		const int32 Vx0 = int32(V->GetNumberField(TEXT("x0"))), Vz0 = int32(V->GetNumberField(TEXT("z0")));
		const int32 Nx = int32(V->GetNumberField(TEXT("nx"))), Nz = int32(V->GetNumberField(TEXT("nz")));
		Fill(Vx0, Vz0, Vx0 + Nx, Vz0 + Nz, FColor(25, 45, 50, 255));
		const TSharedPtr<FJsonObject>* Ax = nullptr;
		if (Ru.IsValid() && Ru->TryGetObjectField(TEXT("axes"), Ax))
		{
			const TArray<TSharedPtr<FJsonValue>>* Xs = nullptr;
			const TArray<TSharedPtr<FJsonValue>>* Zs = nullptr;
			const FColor Road(69, 92, 96, 255);
			if ((*Ax)->TryGetArrayField(TEXT("x"), Xs))
			{
				for (const TSharedPtr<FJsonValue>& A : *Xs)
				{
					const TArray<TSharedPtr<FJsonValue>>& P = A->AsArray();
					Fill(P[0]->AsNumber(), Vz0, P[1]->AsNumber(), Vz0 + Nz, Road);
				}
			}
			if ((*Ax)->TryGetArrayField(TEXT("z"), Zs))
			{
				for (const TSharedPtr<FJsonValue>& A : *Zs)
				{
					const TArray<TSharedPtr<FJsonValue>>& P = A->AsArray();
					Fill(Vx0, P[0]->AsNumber(), Vx0 + Nx, P[1]->AsNumber(), Road);
				}
			}
		}
		TArray<uint8> Hs;
		if (FBase64::Decode(V->GetStringField(TEXT("h")), Hs) && Hs.Num() >= Nx * Nz)
		{
			for (int32 j = 0; j < Nz; ++j)
			{
				for (int32 i = 0; i < Nx; ++i)
				{
					const uint8 Hh = Hs[j * Nx + i];
					if (Hh == 0) continue;
					Fill(Vx0 + i, Vz0 + j, Vx0 + i + 1, Vz0 + j + 1, Hh >= 12 ? FColor(128, 138, 125, 255) : FColor(51, 74, 78, 255));
				}
			}
		}
		else
		{
			UE_LOG(LogZMB, Warning, TEXT("Carte : grille de la ville illisible"));
		}
	}
	// le complexe : ses salles
	const TSharedPtr<FJsonObject> G = Data ? Data->File(TEXT("game")) : nullptr;
	const TArray<TSharedPtr<FJsonValue>>* Rooms = nullptr;
	if (G.IsValid() && G->TryGetArrayField(TEXT("ROOMS"), Rooms))
	{
		for (const TSharedPtr<FJsonValue>& Rv : *Rooms)
		{
			const TArray<TSharedPtr<FJsonValue>>* Rr = nullptr;
			if (Rv->AsObject()->TryGetArrayField(TEXT("r"), Rr) && Rr->Num() == 4)
			{
				const double A = (*Rr)[0]->AsNumber(), B = (*Rr)[1]->AsNumber(), C = (*Rr)[2]->AsNumber(), D = (*Rr)[3]->AsNumber();
				Fill(A - 0.5, B - 0.5, C + 0.5, D + 0.5, FColor(15, 30, 33, 255));     // les murs
				Fill(A, B, C, D, FColor(67, 93, 92, 255));
			}
		}
	}
	UTexture2D* T = UTexture2D::CreateTransient(W, H, PF_B8G8R8A8, TEXT("T_CarteVueDeDessus"));
	if (!T)
	{
		return nullptr;
	}
	T->SRGB = true;
	T->Filter = TF_Bilinear;
	T->AddressX = TA_Clamp;
	T->AddressY = TA_Clamp;
	FTexture2DMipMap& Mip = T->GetPlatformData()->Mips[0];
	void* Dst = Mip.BulkData.Lock(LOCK_READ_WRITE);
	FMemory::Memcpy(Dst, Px.GetData(), Px.Num() * sizeof(FColor));
	Mip.BulkData.Unlock();
	T->UpdateResource();
	if (Pa)
	{
		Pa->Carte = T;      // gardée pour la partie (le jeu entier)
	}
	UE_LOG(LogZMB, Log, TEXT("Carte : image %d × %d faite"), W, H);
	return T;
}
