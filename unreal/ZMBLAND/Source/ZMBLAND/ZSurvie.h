#pragma once

namespace ZSurvie
{
	inline float Souffle(float Actuel, float Distance, float Vie, float DepuisCoup, float Dt)
	{
		float Cible = Distance >= 14.f ? 0.f : (14.f - Distance) / 12.f;
		if (Vie < .3f) Cible += .35f;
		if (DepuisCoup < 2.f) Cible += .65f;
		if (Cible > 1.f) Cible = 1.f;
		const float K = Dt * (Cible > Actuel ? 2.f : .32f);
		return Actuel + (Cible - Actuel) * (K > 1.f ? 1.f : K);
	}

	struct FRenforts
	{
		int Restants = 3;
		bool Pose = false;
		bool Poser(bool Libre)
		{
			if (Pose || !Libre || !Restants) return false;
			Pose = true;
			return true;
		}
		void Frapper(int Force)
		{
			if (!Pose || Force <= 0) return;
			Restants = Force >= Restants ? 0 : Restants - Force;
			Pose = Restants > 0;
		}
	};

	inline bool Rupture(float& Cumul, float Impact, float VieMax, bool Bras)
	{
		const float Seuil = VieMax * (Bras ? 30.f : 45.f) / 100.f;
		if (Cumul >= Seuil || Impact <= 0.f) return false;
		Cumul += Impact;
		return Cumul >= Seuil;
	}
}
