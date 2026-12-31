# Alamia sous Unity (essai)

Essai de portage du chapitre 1 (le Rivage) vers Unity, avec le rendu URP.
Le projet Godot, à la racine du dépôt, reste la référence.

- Le décor est construit avec ProBuilder ; les statues et les créatures restent les modèles Meshy (`../assets/models`).
- Les données (`../data/*.json`), les sons (`../assets/audio`) et la police Originel (`../assets/fonts`) sont lus à leur place, sans copie à modifier.
- Le fichier `.gdignore` empêche Godot d'importer ce dossier.

Pour ouvrir le projet : Unity Hub → « Add » → « Add project from disk » → choisir ce dossier `unity`.
