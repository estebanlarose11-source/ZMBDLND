#include "ZParcours.h"
#include <cassert>
#include <cstdio>
#include <initializer_list>
using ZParcours::FBalle;
void coup(FBalle& B,double x,double y,int fps)
{
    double dx=x-B.X,dy=y-B.Y;
    double v=std::sqrt(3.6*std::hypot(dx,dy));
    assert(v<=8. && B.Frapper(dx,dy,v));
    assert(!B.Frapper(1,0,4));
    for(int i=0;i<fps*10 && B.Roule();++i) B.Pas(1./fps);
    assert(!B.Roule());
}
int main()
{
    for(int fps : {15,30,60,120}) {
        FBalle B;
        assert(!B.Frapper(0,0,1));
        coup(B,8.6,0,fps);assert(B.Piste==1);
        coup(B,8.6,0,fps);assert(B.X<0 && B.Piste==1);
        B.Depart();
        coup(B,0,-2,fps);coup(B,8.6,0,fps);assert(B.Piste==2);
        coup(B,-3,1.8,fps);coup(B,3,-1.8,fps);coup(B,8.6,0,fps);
        assert(B.Fin && B.Coups==7 && !B.Frapper(1,0,3));
        for(int p=0;p<3;++p) for(int a=0;a<360;++a) {
            FBalle C; C.Piste=p;
            assert(C.Frapper(std::cos(a*.0174533),std::sin(a*.0174533),8.));
            for(int i=0;i<fps*10 && C.Roule();++i) {
                C.Pas(1./fps);
                assert(std::abs(C.X)<=9.86 && std::abs(C.Y)<=2.86);
            }
            assert(!C.Roule());
        }
    }
    puts("3 trous terminés à 4 cadences et 4320 tirs contrôlés");
}
