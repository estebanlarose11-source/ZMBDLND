#pragma once

#include "CoreMinimal.h"

/**
 * Passage des coordonnées des données de la carte vers Unreal. Toutes les données (game.json, ville.json, rues.json,
 * jeu.json, population.json, layout_ue.json) sont dans le « repère carte » : on ne les convertit qu'ici, à un seul endroit.
 *
 *   Carte  : mètres, Y vers le haut, repère direct, l'avant d'un objet regarde -Z.
 *   Unreal : centimètres, Z vers le haut, repère indirect, l'avant d'un acteur regarde +X.
 *
 * On échange Y et Z (ce qui change aussi le sens du repère, comme il faut) et on multiplie par 100 :
 *   (x, y, z) carte  ->  (100 x, 100 z, 100 y) Unreal.
 * La carte garde donc exactement ses distances : la salle forte reste à 612 m de marche du sas.
 */
namespace ZCoord
{
	constexpr double M = 100.0; // 1 m = 100 unités Unreal

	/** Position carte (x, y = hauteur, z) en mètres -> position Unreal en centimètres. */
	inline FVector ToUE(double X, double Y, double Z) { return FVector(X * M, Z * M, Y * M); }
	inline FVector ToUE(const FVector& P) { return ToUE(P.X, P.Y, P.Z); }

	/** Point au sol (x, z) du repère carte, à la hauteur h (m). */
	inline FVector Ground(double X, double Z, double H = 0.0) { return ToUE(X, H, Z); }

	/** Retour : position Unreal -> (x, y, z) du repère carte en mètres. */
	inline FVector ToMap(const FVector& UE) { return FVector(UE.X / M, UE.Z / M, UE.Y / M); }

	/** Rotation d'un objet autour de la verticale (yaw du repère carte, en radians) -> yaw Unreal en degrés. */
	inline double ObjectYaw(double MapYawRad) { return -FMath::RadiansToDegrees(MapYawRad); }

	/**
	 * Regard du joueur ou d'un zombie : dans le repère carte, avec un yaw a, on regarde vers (-sin a, -cos a) ;
	 * dans Unreal, l'avant est +X. D'où un quart de tour en plus par rapport à ObjectYaw.
	 */
	inline double FacingYaw(double MapYawRad) { return -FMath::RadiansToDegrees(MapYawRad) - 90.0; }

	/** Quaternion du repère carte (x, y, z, w) -> quaternion Unreal (mêmes axes échangés, sens inversé). */
	inline FQuat ToUE(const FQuat& Q) { return FQuat(-Q.X, -Q.Z, -Q.Y, Q.W); }
}
