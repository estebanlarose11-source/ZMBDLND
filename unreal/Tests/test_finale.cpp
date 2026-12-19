#include "Progression/ZFinale.h"
#include <cassert>
#include <cstdio>

int main()
{
	using namespace ZFinale;
	assert(Zone(70,142,0) && Zone(78,142,.9));
	assert(!Zone(78.1,142,.9) && !Zone(70,142,-6) && !Zone(70,142,4));
	assert(Tenir(12,1,false)==12 && Tenir(12,1,true)==11 && Tenir(1,2,true)==0);
	assert(Tenir(12,-5,true)==12);
	assert(Renforts(false,false)==14 && Renforts(true,false)==22);
	assert(Renforts(false,true)==5 && Renforts(true,true)==8);
	assert(!PriveDeCibles(false,0,0) && !PriveDeCibles(true,1,0) && !PriveDeCibles(true,0,1));
	assert(PriveDeCibles(true,0,0));
	assert(Depart(79,true,true)==Fin::Famille);
	assert(Depart(80,true,true)==Fin::Contamination);
	assert(Depart(0,true,false)==Fin::Survivant && Depart(0,false,true)==Fin::Survivant);
	std::puts("Finale OK");
}
