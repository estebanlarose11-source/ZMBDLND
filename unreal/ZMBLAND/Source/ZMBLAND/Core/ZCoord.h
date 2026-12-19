#pragma once

#include "CoreMinimal.h"

/**
 * Passage des coordonnées du jeu d'origine (Godot) vers Unreal. Toutes les données (game.json, ville.json, rues.json,
 * marqueurs exportés) restent en coordonnées Godot : on ne les convertit qu'ici, à un seul endroit.
 *
 *   Godot  : mètres, Y vers le haut, repère direct, l'avant d'un objet regarde -Z.
 *   Unreal : centimètres, Z vers le haut, repère indirect, l'avant d'un acteur regarde +X.
 *
 * On échange Y et Z (ce qui change aussi le sens du repère, comme il faut) et on multiplie par 100 :
 *   (x, y, z) Godot  ->  (100 x, 100 z, 100 y) Unreal.
 * La carte garde donc exactement ses distances : la salle forte reste à 612 m de marche du sas.
 */
namespace ZCoord
{
	constexpr double M = 100.0; // 1 m = 100 unités Unreal

	/** Position Godot (x, y = hauteur, z) en mètres -> position Unreal en centimètres. */
	inline FVector ToUE(double X, double Y, double Z) { return FVector(X * M, Z * M, Y * M); }
	inline FVector ToUE(const FVector& Godot) { return ToUE(Godot.X, Godot.Y, Godot.Z); }

	/** Point au sol de la carte (x, z) Godot, à la hauteur h (m). */
	inline FVector Ground(double X, double Z, double H = 0.0) { return ToUE(X, H, Z); }

	/** Retour : position Unreal -> (x, y, z) Godot en mètres. */
	inline FVector ToGodot(const FVector& UE) { return FVector(UE.X / M, UE.Z / M, UE.Y / M); }

	/** Rotation d'un objet autour de la verticale (yaw Godot en radians) -> yaw Unreal en degrés. */
	inline double ObjectYaw(double GodotYawRad) { return -FMath::RadiansToDegrees(GodotYawRad); }

	/**
	 * Regard du joueur ou d'un zombie : dans Godot, avec un yaw a, on regarde vers (-sin a, -cos a) ;
	 * dans Unreal, l'avant est +X. D'où un quart de tour en plus par rapport à ObjectYaw.
	 */
	inline double FacingYaw(double GodotYawRad) { return -FMath::RadiansToDegrees(GodotYawRad) - 90.0; }

	/** Quaternion Godot (x, y, z, w) -> quaternion Unreal (mêmes axes échangés, sens inversé). */
	inline FQuat ToUE(const FQuat& Q) { return FQuat(-Q.X, -Q.Z, -Q.Y, Q.W); }
}
