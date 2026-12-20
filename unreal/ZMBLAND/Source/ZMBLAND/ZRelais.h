#pragma once
namespace ZRelais
{
	constexpr int Capacite = 48;
	inline bool Accepte(int Total, int Disponible, bool Retrait, bool Place)
	{
		return Disponible>0 && (Retrait ? Place : Total<Capacite);
	}
	inline int Suivant(int Ordre) { return Ordre>=0 && Ordre<3 ? Ordre+1 : 0; }
	inline bool Mobile(int Ordre) { return Ordre==0 || Ordre==2; }
	inline bool PeutRepousser(int Ordre) { return Ordre==0 || Ordre==3; }
	inline int Debut(int Choix) { return (Choix/8)*8; }
}
