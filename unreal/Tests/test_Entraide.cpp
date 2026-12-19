#include "ZEntraide.h"
#include <cassert>
#include <iostream>

int main()
{
    using namespace ZEntraide;
    assert(Choc(true,false,.1f,false)==1);
    assert(Choc(false,true,.1f,false)==2);
    assert(!Choc(true,false,.05f,false));
    assert(!Choc(true,false,.4f,true));
    assert(Soigner(29,100,0,180));
    assert(!Soigner(0,100,0,120));
    assert(!Soigner(35,100,0,120));
    assert(!Soigner(30,100,4,120));
    assert(!Soigner(30,100,0,280));
    assert(Niveau(0,1,3)==0 && Niveau(0,0,15)==0);
    assert(Niveau(0,1,4)==1 && Niveau(1,2,11)==1);
    assert(Niveau(1,2,12)==2 && Niveau(2,0,0)==2);
    for(int haut=0; haut<=1; ++haut)
    for(int bas=0; bas<=1; ++bas)
    for(int blocage=0; blocage<8; ++blocage)
    {
        bool premier=true;
        int pris=0, reste[2]={haut,bas};
        for(int i=0;i<6;++i)
        {
            int &objet=reste[premier ? 0 : 1];
            if(!(blocage & (1<<i))) { pris+=objet; objet=0; }
            const auto suite=ApresFouille(premier,objet);
            if(suite==ESuite::Bas) premier=false;
            if(suite==ESuite::Fini) break;
        }
        assert(!premier && pris==haut+bas && !reste[0] && !reste[1]);
    }
    assert(MaxTraces==96);
    std::cout<<"OK : 32 scénarios de tiroirs, soins, refuges, réactions et plafond des traces\n";
}
