#pragma once
namespace ZEntraide
{
	constexpr int MaxTraces = 96;
	enum class ESuite { Reprendre, Bas, Fini };
	inline ESuite ApresFouille(bool Haut, int Refus)
	{
		if (Refus) return ESuite::Reprendre;
		return Haut ? ESuite::Bas : ESuite::Fini;
	}
	inline int Niveau(int Ancien, int Allies, int Fouilles)
	{
		int Possible = Allies >= 2 && Fouilles >= 12 ? 2 : (Allies >= 1 && Fouilles >= 4 ? 1 : 0);
		return Ancien > Possible ? Ancien : Possible;
	}
	inline bool Soigner(float Vie, float Maximum, float Delai, float Distance)
	{
		return Vie > 0 && Vie < Maximum*.35f && Delai <= 0 && Distance < 220.f;
	}
	inline int Choc(bool Epaule, bool Genou, float Part, bool Massif)
	{
		if (Massif || Part < .08f) return 0;
		return Genou ? 2 : (Epaule ? 1 : 0);
	}
}
