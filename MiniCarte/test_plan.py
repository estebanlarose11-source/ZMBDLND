"""Depuis la racine ue5 après application du patch. Test C++ isolé, sans Unreal."""
from pathlib import Path
import tempfile, subprocess

base = Path('unreal/ZMBLAND/Source/ZMBLAND')
hud = (base/'Interface/ZHUD.cpp').read_text(encoding='utf8')
monde = (base/'Monde/ZSouterrain.cpp').read_text(encoding='utf8')

def bloc(s, debut, fin):
    i = s.index(debut)
    return s[i:s.index(fin, i)]

code = r'''
#include <algorithm>
#include <cassert>
#include <cmath>
#include <functional>
#include <iostream>
using int32 = int;
using TCHAR = char;
#define TEXT(x) x
constexpr double PI = 3.141592653589793;
template<class T> using TFunctionRef = std::function<T>;
struct FVector2D {
 double X,Y;
 FVector2D(double x,double y):X(x),Y(y){}
 FVector2D operator+(FVector2D b)const{return {X+b.X,Y+b.Y};}
 FVector2D operator-(FVector2D b)const{return {X-b.X,Y-b.Y};}
 FVector2D operator*(double k)const{return {X*k,Y*k};}
};
namespace FMath {
 double Max(double x,double y){return std::max(x,y);}
 double Min(double x,double y){return std::min(x,y);}
 double Abs(double x){return std::abs(x);}
}
struct AZSouterrain {
 static void ParcourirPlan(TFunctionRef<void(FVector2D,FVector2D,int)> Salle,
                           TFunctionRef<void(FVector2D)> Sortie);
};
'''
code += bloc(monde,'struct FSalle','struct FRefus')
code += bloc(monde,'void AZSouterrain::ParcourirPlan','int32 AZSouterrain::ZoneAt')
code += '''
int main(){
 int salles=0, sorties=0;
 AZSouterrain::ParcourirPlan([&](FVector2D a,FVector2D b,int zone){
   assert(a.X<b.X && a.Y<b.Y && (zone==1||zone==2)); ++salles;
 },[&](FVector2D e){
   assert((e.X==-16.5 && e.Y==5.45)||(e.X==-46.5 && e.Y==-60.2)); ++sorties;
 });
 assert(salles==14 && sorties==2);
 int tests=0, rects=0;
 for(float S: {0.5f, 720.f/1080.f, 1.f, 2.f}){
  const float Sz=230.f*S;
  const FVector2D O(100*S,36*S);
  for(int x=-1000;x<=1000;x+=20) for(int y=-1000;y<=1000;y+=20){
   FVector2D Q=O+FVector2D(Sz,Sz)*.5+FVector2D(x,y);
   const auto before=Q;
'''
code += bloc(hud,'const FVector2D Center = O + FVector2D(Sz, Sz) * 0.5;', 'const float Rr = (bOut')
code += '''
   auto v=Q-Center;
   assert(std::abs(v.X*y-v.Y*x)<1e-6 && v.X*x+v.Y*y>=0);
   const double m=std::max(std::abs(v.X),std::abs(v.Y));
   assert(m<=Limit+1e-6);
   if(bOut) assert(std::abs(m-Limit)<1e-6);
   else assert(Q.X==before.X && Q.Y==before.Y);
   ++tests;
  }
  for(int x=-95;x<=0;++x) for(int y=-85;y<=20;++y){
   auto ToPx=[&](FVector2D p){return O+(p-FVector2D(x-28,y-28))*(Sz/56.);};
   AZSouterrain::ParcourirPlan([&](FVector2D Lo,FVector2D Hi,int){
'''
code += bloc(hud,'const FVector2D A = ToPx(Lo), B = ToPx(Hi);','DrawRect(Zone == 1')
code += '''
     assert(X0>=O.X && Y0>=O.Y && X1<=O.X+Sz && Y1<=O.Y+Sz);
     ++rects;
    }
   },[](FVector2D){});
  }
 }
 assert(rects>0);
 std::cout << salles << " zones, " << sorties << " sorties, " << tests << " caps, " << rects << " rectangles valides" << std::endl;
}
'''
with tempfile.TemporaryDirectory() as d:
    exe = Path(d)/'plan'
    subprocess.run(['g++','-std=c++17','-x','c++','-','-o',str(exe)],input=code.encode(),check=True)
    subprocess.run([str(exe)],check=True)
