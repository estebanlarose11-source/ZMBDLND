#pragma once

namespace ZFinale
{
	enum class Fin { Survivant, Famille, Sacrifice, Verite, Contamination };

	inline Fin Depart(float Infection, bool Piste, bool Liste)
	{
		if (Infection >= 80.f) return Fin::Contamination;
		return Piste && Liste ? Fin::Famille : Fin::Survivant;
	}
	inline int Renforts(bool Difficile, bool Rage)
	{
		return Rage ? (Difficile ? 8 : 5) : (Difficile ? 22 : 14);
	}
	inline float Tenir(float Reste, float Dt, bool Dedans)
	{
		if (!Dedans || Dt <= 0.f) return Reste;
		return Dt < Reste ? Reste - Dt : 0.f;
	}
	inline bool Zone(double X, double Y, double Z)
	{
		return Z >= -1.5 && Z <= 2.8 && (X-70)*(X-70)+(Y-142)*(Y-142)<=64;
	}
	inline bool PriveDeCibles(bool ColosseTombe, int Attente, int EnVie)
	{
		return ColosseTombe && Attente == 0 && EnVie == 0;
	}
}
