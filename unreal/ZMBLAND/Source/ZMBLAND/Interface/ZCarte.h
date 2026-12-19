#pragma once

#include "CoreMinimal.h"

class UTexture2D;

/**
 * La carte vue de dessus (lot U10b) : une image faite au lancement à partir des données du jeu, sans asset :
 * la grille des hauteurs de la ville (ville.json : bâtiments, murets), les rues (rues.json « axes ») et les salles du
 * complexe (game.json ROOMS). Repère carte : x vers la droite, z vers le bas (le nord en haut), 2 px par mètre.
 * Servie à l'onglet Carte du sac et au plan des bornes d'interphone.
 */
namespace ZCarte
{
	/** Le rectangle couvert (repère carte, m : x, z). */
	FBox2D World();

	/** L'image (faite une fois, gardée pour la partie). */
	UTexture2D* Texture(const UObject* WorldContext);

	/** (x, z) carte -> (u, v) de l'image, 0..1. */
	FVector2D ToUV(const FVector2D& Map);

	/** Les lieux nommés sur la carte. */
	struct FLieu
	{
		const TCHAR* Name;
		FVector2D At;
	};
	TArrayView<const FLieu> Lieux();
}
