#pragma once

// Coordonnées de la carte en mètres. Sans dépendance Unreal pour les essais hors éditeur.
namespace ZOuverture
{
	enum class ESignal { Silence, Sas, Galeries };

	struct FConduite
	{
		bool SasJoue = false;
		bool Termine = false;

		ESignal Avancer(double X, double Y, double Z, bool Badge, bool Voix, int Etape)
		{
			if (Etape > 1) Termine = true;
			if (Termine || Voix || Y <= 0.) return ESignal::Silence;
			if (!SasJoue && Badge && X > 0. && X < 18. && Z > 0. && Z < 14. && Y < 4.2)
			{
				SasJoue = true;
				return ESignal::Sas;
			}
			if (SasJoue && X >= 7. && X <= 11. && Z < -4. && Z > -25. && Y < 3.4)
			{
				Termine = true;
				return ESignal::Galeries;
			}
			return ESignal::Silence;
		}
	};

	inline constexpr float DureeChute = .35f;
	inline float Hauteur(float Temps, float Depart)
	{
		if (Temps >= DureeChute) return 0.f;
		const float K = Temps / DureeChute;
		return (1.f - K * K) * Depart;
	}

	inline bool Contact(float Temps, float Delta)
	{
		return Temps < DureeChute && Temps + Delta >= DureeChute;
	}
}
