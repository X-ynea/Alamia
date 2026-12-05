# Modèles 3D du Rivage

| Fichier | Modèle d'origine | Auteur | Licence | Source |
|---|---|---|---|---|
| rat.glb | Low Poly Rat | Mathilde_Lea | CC-BY 4.0 (créditer l'auteur) | https://opengameart.org/node/141195 |
| crabe_noir.glb | Crab low poly animated 3d model | methodical pixel | CC0 | https://opengameart.org/content/crab-low-poly-animated-3d-model |

## Notes d'intégration

- **rat.glb** : maillage statique (204 faces), texture embarquée, environ 0,51 m du museau au bout de la queue, axe long = X. Pas d'animation : la course par bonds se fait en code (balancement, petits sauts, inclinaison).
- **crabe_noir.glb** : maillage + squelette, animations `idle` (48 images) et `walk` (24 images). Texture d'origine recolorée en noir bleuté glacé. Environ 2,7 m d'envergure à l'échelle 1 : à agrandir pour le crabe géant.
- Conversion : FBX / .blend → glTF binaire avec Blender 5.3 (module Python), sans compression Draco.

Le crédit CC-BY du rat doit figurer dans l'écran des crédits du jeu :
« Low Poly Rat » par Mathilde_Lea, CC-BY 4.0, via OpenGameArt.
