#pragma once

// Décisions sans dépendance au moteur, distances en mètres et durées en secondes.
namespace ZFurtivite
{
	inline bool DansCone(double Dist2, double Rayon, double CosDirection, double CosLimite)
	{
		return Dist2 <= Rayon * Rayon && CosDirection >= CosLimite;
	}

	inline bool Repere(float Distance, float CosVue, bool Faisceau, bool Alerte, bool Occupe)
	{
		if (Distance < 1.4f) return true; // la ligne de vue est contrôlée séparément
		float Portee = 13.f * (Faisceau ? 1.7f : 1.f) * (Alerte ? 1.25f : 1.f);
		if (Occupe) Portee *= 0.55f;
		return Distance <= Portee && CosVue >= (Alerte ? 0.26f : 0.5f);
	}

	inline float DureeRecherche(float Distance, float Vitesse)
	{
		const float Temps = Distance / (Vitesse > 0.25f ? Vitesse : 0.25f) + 2.f;
		return Temps < 8.f ? 8.f : (Temps > 28.f ? 28.f : Temps);
	}

	struct FSuivi
	{
		bool Connu = false;
		float Perdu = 0.f;

		void Observer(bool Visible, float Dt)
		{
			if (Visible)
			{
				Connu = true;
				Perdu = 0.f;
			}
			else Perdu += Dt;
		}

		bool Chercher() const { return !Connu || Perdu >= 2.5f; }
	};
}
