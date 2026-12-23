# Enregistrement français • 71 répliques

Ce dossier ne contient aucun enregistrement vocal. Il prépare le remplacement des anciens OGG et conserve les textes du projet. Les prises CC BY-SA ne doivent pas être réutilisées comme sources du mixage.

## Écarts contrôlés

Les 66 noms radio, les quatre dictaphones et le haut-parleur ont été vérifiés avec les anciennes prises. Chaque champ source du JSON est l’identifiant Git de l’ancienne prise, pour comparaison uniquement. Les textes viennent des données de jeu radio.json et documents.json et de l’écoute des sources. Les durées renseignées correspondent aux anciens fichiers. Recaler les sous-titres après production.

- Le registre radio contient 65 entrées. Le fichier technique.ogg existe aussi. Sa dernière phrase « Deux mille points » est conservée. Vérifier sa pertinence avant réactivation, car le scénario actuel prévoit le badge du technicien.
- Valcourt a 17 répliques radio et un dictaphone. Utiliser une voix masculine pour les 18, notamment ville.ogg et d05.ogg. La formule « le docteur » reprend la correction du texte du jeu.
- La voix de l’infirmière dans d14 se présente comme Claire Moreau. Ne pas la confondre avec Camille Moreau.
- Le code de l’armurerie se prononce chiffre par chiffre.

## Traitement local

Utiliser Python 3 et FFmpeg avec libvorbis. Depuis ce dossier, créer un dossier prises avec les chemins du JSON, en remplaçant .ogg par .wav. Utiliser uniquement des prises originales autorisées pour le projet. Lancer la commande suivante.

    python produire.py rendu --prises prises

Test effectué sur 71 signaux de contrôle temporaires. Le script applique les filtres radio, dictaphone ou haut-parleur, puis exporte en OGG Vorbis mono 48 kHz. Il refuse un dossier de destination non vide. Les signaux de contrôle ne sont pas livrés.

## Option de maquette vocale non testée

La synthèse n’a pas pu être exécutée dans l’environnement de création. Pour un essai local, installer piper-tts compatible avec Piper 1.5 et placer les fichiers .onnx et .onnx.json de fr_FR-gilles-low et fr_FR-siwis-medium dans modeles. Lancer ensuite la commande suivante.

    python produire.py essai --modeles modeles

Cette maquette donne une même base vocale aux rôles masculins avec de légères variations de hauteur. Elle ne remplace pas un casting individuel. Vérifier les droits applicables aux rendus et conserver les crédits avant publication. Les mentions ci-dessous concernent les jeux de données indiqués par les fiches et ne constituent pas une confirmation de licence des OGG.

- Gilles, jeu de données annoncé CC0, https://huggingface.co/rhasspy/piper-voices/blob/main/fr/fr_FR/gilles/low/MODEL_CARD
- SIWIS, jeu de données annoncé CC BY 4.0, https://huggingface.co/rhasspy/piper-voices/blob/main/fr/fr_FR/siwis/medium/MODEL_CARD
- API Piper, https://github.com/OHF-Voice/piper1-gpl/blob/main/docs/API_PYTHON.md

Sources de travail ZMBLAND, révision 0208556f0575fecf9c21abeb246fb3793e457b40. Les dialogues restent ceux du projet. Aucune nouvelle licence attribuée aux répliques existantes.
