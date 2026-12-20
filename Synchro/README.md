# Animation de la bouche des PNJ

Après production des nouvelles voix avec Doublage/produire.py, lancer depuis la racine avec Python 3 et FFmpeg dans le PATH.

```
python Synchro/test_parole.py
python Synchro/analyser.py nouvelles_voix parole.json
```

Le dossier doit contenir radio, dicta et vivant avec les 71 OGG. Les anciens fichiers à l’identique sont refusés par leur empreinte Git, même renommés. Cela ne détecte pas un réencodage. Vérifier les droits des prises séparément. La sortie doit être un fichier neuf.

Le JSON est un format intermédiaire à raccorder dans Unreal. Pour chaque chemin relatif dans pistes, lire role, secondes et le tableau Parole. Pour un personnage visible du dossier Expressions, partir du temps de lecture audio en secondes multiplié par hz (30). Interpoler entre les deux indices voisins et appliquer Set Morph Target sur Parole. À la fin, en cas d’annulation ou de changement de locuteur, remettre à zéro. Si la transmission est hors champ, ignorer cette courbe.

Désactiver la piste Parole de A_Parler lors de cette lecture pour éviter deux commandes simultanées. Garder les gestes, les sourcils et les paupières. La courbe suit l’énergie sonore, sans distinguer les phonèmes. Contrôler les échos des pistes vivant et les bruits de fond sur les vraies prises. Les tests synthétiques ne vérifient que le calcul.
