#include "ZOuverture.h"
#include <cassert>
#include <iostream>

int main()
{
	using namespace ZOuverture;
	using S = ESignal;
	for (int fps : {15, 30, 60, 120, 144})
	{
		const float dt = 1.f / fps;
		float t = 0.f;
		int contacts = 0;
		for (int i = 0; i < fps; ++i)
		{
			contacts += Contact(t, dt);
			assert(Hauteur(t, 120.f) >= Hauteur(t + dt, 120.f));
			t += dt;
		}
		assert(contacts == 1 && Hauteur(t, 120.f) == 0.f);
	}
	assert(Contact(.1f, 1.f));
	FConduite partie;
	assert(partie.Avancer(9.5, 1, 11.5, false, false, 0) == S::Silence);
	assert(partie.Avancer(13.5, 1, 8, true, true, 0) == S::Silence);
	assert(partie.Avancer(13.5, 1, 8, true, false, 0) == S::Sas);
	assert(partie.Avancer(13.5, 1, 8, true, false, 0) == S::Silence);
	assert(partie.Avancer(9, -38, -7, true, false, 1) == S::Silence);
	assert(partie.Avancer(9, 1, -7, true, true, 1) == S::Silence);
	assert(partie.Avancer(9, 1, -9, true, false, 1) == S::Galeries);
	assert(partie.Avancer(9, 1, -10, true, false, 1) == S::Silence);
	FConduite reprise;
	assert(reprise.Avancer(9, 1, 12, true, false, 4) == S::Silence);
	assert(reprise.Termine);
	std::cout << "OK : signal, radio, reprise, chute et contact a 5 cadences.\n";
}
