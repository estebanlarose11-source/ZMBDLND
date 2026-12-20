#include "ZFurtivite.h"
#include <cassert>
#include <cmath>
#include <iostream>

int main()
{
    using namespace ZFurtivite;
    const double radians = std::acos(-1.)/180.;
    for (int angle=-180; angle<=180; ++angle)
        for (int m=1; m<=40; ++m)
            assert(DansCone(m*m,34,std::cos(angle*radians),std::cos(33*radians))
                == (std::abs(angle)<=33 && m<=34));
    assert(!Repere(18,1,false,false,false));
    assert(Repere(18,1,true,false,false));
    assert(!Repere(18,-1,true,false,false));
    assert(Repere(1,-1,false,false,false));
    assert(!Repere(9,1,false,false,true));
    assert(Repere(9,1,false,false,false));
    assert(Repere(15,.3f,false,true,false));
    assert(!Repere(23,1,true,false,false));
    assert(DureeRecherche(1,1)==8);
    assert(DureeRecherche(12,1)==14);
    assert(DureeRecherche(100,0)==28);
    for(int fps: {15, 30, 60, 120})
    {
        FSuivi suivi;
        assert(suivi.Chercher());
        suivi.Observer(true,0.f);
        for(int i=0;i<fps*2;i++) suivi.Observer(false,1.f/fps);
        assert(!suivi.Chercher());
        suivi.Observer(true,0.f);
        assert(suivi.Perdu==0.f);
        int n=0;
        while(!suivi.Chercher() && n<fps*4) { suivi.Observer(false,1.f/fps); ++n; }
        assert(std::abs(double(n)/fps-2.5) <= 1.01/fps);
    }
    std::cout << "OK : 14440 positions, perception, bruit et poursuite a 4 cadences\n";
}
