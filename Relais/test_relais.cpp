#include "ZRelais.h"
#include <cassert>
#include <cstdio>
int main()
{
    using namespace ZRelais;
    int ordre=0;
    for(int i=0;i<4;i++){
        assert(ordre==i);
        assert(Mobile(ordre)==(i==0||i==2));
        assert(PeutRepousser(ordre)==(i==0||i==3));
        ordre=Suivant(ordre);
    }
    assert(ordre==0);
    for(int i=0;i<=Capacite;++i){
        assert(Debut(i)<=i && i-Debut(i)<8 && Debut(i)%8==0);
        for(int n=0;n<3;++n){
            assert(Accepte(i,n,false,false)==(i<Capacite && n>0));
            assert(!Accepte(i,n,true,false));
            assert(Accepte(i,n,true,true)==(n>0));
        }
    }
    puts("OK : ordres, pagination et conditions de transfert");
}
