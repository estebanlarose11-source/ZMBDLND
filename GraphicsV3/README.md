# ZMBLAND · Livraison artistique

Récupérer uniquement ce dossier sur la branche de développement après sauvegarde des modifications locales.

```sh
git fetch origin graphics-v3
git restore --source=origin/graphics-v3 -- GraphicsV3
```

Le dossier est indépendant du C++. Conserver les chemins relatifs. Les textures sont ajoutées par lots. Vérifier la présence de Diffuse.jpg, arm.jpg et nor_dx.jpg avant import. En UE5, importer Diffuse en sRGB, arm en Masks linéaire (R occlusion, G rugosité, B métal), nor_dx en Normalmap sans inversion. Les nor_gl sont destinées au glTF.

Les instructions sur les animaux infectés se trouvent dans ANIMAUX_INFECTES.md.
