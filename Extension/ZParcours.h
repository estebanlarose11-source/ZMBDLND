#pragma once
#include <cmath>

namespace ZParcours
{
	struct FBalle
	{
		double X=-8.6, Y=0., U=0., V=0., Reste=0.;
		int Piste=0, Coups=0;
		bool Fin=false;
		bool Roule() const { return U*U+V*V>.0001; }
		double Ligne() const { return -67.+14.*Piste; }
		void Depart() { X=-8.6; Y=0.; U=V=Reste=0.; }
		bool Frapper(double Dx,double Dy,double Vitesse)
		{
			const double N=std::sqrt(Dx*Dx+Dy*Dy);
			if (Roule() || Fin || N<.01 || Vitesse<=0. || Vitesse>10.) return false;
			U=Dx*Vitesse/N; V=Dy*Vitesse/N;
			++Coups;
			return true;
		}
		void Pas(double Dt)
		{
			if (!Roule()) return;
			Reste+=Dt;
			constexpr double H=1./120.;
			while (Reste>=H && Roule())
			{
				Reste-=H;
				const double Avant=X;
				X+=U*H; Y+=V*H;
				if (std::abs(X)>9.86) { X=std::copysign(9.86,X); U*=-.71; }
				if (std::abs(Y)>2.86) { Y=std::copysign(2.86,Y); V*=-.71; }
				// Deuxième piste par la gauche, troisième en zigzag.
				auto Butoir=[&](double A,double Bas,double Haut)
				{
					if (Y<Bas || Y>Haut || (Avant-A)*(X-A)>0.) return;
					X=A-std::copysign(.09,U);
					U*=-.60;
				};
				if (Piste==1) Butoir(0.,-.85,2.95);
				if (Piste==2) { Butoir(-3.,-2.95,.35); Butoir(3.,-.35,2.95); }
				const double S=std::sqrt(U*U+V*V);
				if ((X-8.6)*(X-8.6)+Y*Y<.22*.22 && S<3.6)
				{
					if (Piste==2) Fin=true;
					else ++Piste;
					Depart();
					return;
				}
				const double K=S<=1.8*H ? 0. : 1.-1.8*H/S;
				U*=K; V*=K;
			}
		}
	};
}
