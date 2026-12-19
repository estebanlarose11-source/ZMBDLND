#include "ZSurvie.h"
#include <cassert>
#include <iostream>

int main()
{
    using namespace ZSurvie;
    for (int fps : {15, 30, 60, 120})
    {
        float s = 0.f, dt = 1.f / fps;
        for(int i=0;i<fps;i++) s=Souffle(s,14,1,99,dt);
        assert(s==0);
        for(int i=0;i<fps;i++) s=Souffle(s,2,1,99,dt);
        assert(s>.85f && s<=1);
        for(int i=0;i<fps*5;i++) s=Souffle(s,14,1,99,dt);
        assert(s<.3f);
        for(int i=0;i<fps;i++) s=Souffle(s,14,1,.5f,dt);
        assert(s>.5f);
        for(int i=0;i<fps*3;i++) s=Souffle(s,14,.2f,99,dt);
        assert(s>.3f && s<.5f);
    }
    for(int force : {1,2})
    {
        FRenforts b;
        assert(!b.Poser(false) && b.Poser(true) && !b.Poser(true));
        b.Frapper(force);
        assert(b.Pose && b.Restants==3-force);
        b.Pose=false;
        b.Frapper(1);
        assert(b.Poser(true) && b.Restants==3-force);
        b.Frapper(force);
        if(force==1) {assert(b.Restants==1);b.Frapper(1);}
        assert(!b.Pose && !b.Restants && !b.Poser(true));
    }
    float gauche=0, droite=0, jambe=0;
    assert(!Rupture(gauche,20,100,true));
    assert(!Rupture(droite,20,100,true));
    assert(Rupture(gauche,10,100,true));
    assert(!Rupture(gauche,10,100,true));
    assert(!Rupture(jambe,35,100,false));
    assert(Rupture(jambe,10,100,false));
    std::cout<<"OK : stress, récupération, renforts, dégâts par os\n";
}
