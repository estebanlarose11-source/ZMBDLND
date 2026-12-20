# Ambiance du sas d’accueil

Neuf créations sonores originales de ZMBLAND avec l’aide de ChatGPT, synthétisées sans échantillons externes. [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) dans la limite des droits disponibles.

Avec Python 3 et FFmpeg dans le PATH, lancer `python SonSas/convertir.py` depuis la racine. Importer les neuf WAV mono 48 kHz du nouveau dossier WAV_Sas.

- Ventilation en boucle de 24 s à la grille. Limiter à une instance et baisser de 6 dB pendant les dialogues.
- Gouttes près du tuyau, choisir une variante différente toutes les 6 à 17 secondes.
- Badge sur la réponse du lecteur, une seule fois par tentative. Porte au départ du rail, à ajuster aux 3 s du son.
- Radio au début et à la fin de la transmission, sans couvrir les mots. Omettre si la prise contient déjà ces bruits.

Ces réglages sont proposés pour le mixage en jeu. Vérifier les événements existants avant de les raccorder pour éviter de les doubler.
