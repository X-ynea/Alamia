# Alamia

Jeu d'exploration et d'énigmes en 3D isométrique, sur ordinateur, réalisé avec [Godot 4](https://godotengine.org).
L'univers, l'histoire et les personnages sont décrits dans la bible du monde (document partagé à part).

## Prototype actuel : le Rivage gelé

Une petite tranche jouable pour valider le style et les mécaniques :

- Aël se réveille sur le Rivage gelé ; la voix de Tav guide ses pas.
- Toucher la statue d'Ilo déclenche un **flash** dans l'Alamia d'avant la Léthargie.
- Le flash montre l'ordre des cloches du soir : il ouvre le mur de glace au nord.
- Après le flash, la barque d'Ilo cache la **pièce d'Alkka** (1re clé de la fin cachée).
- Le **premier Nœud** se brise, et Aël en absorbe la puissance.

Le décor est fait de formes simples générées par le code, en attendant de vrais modèles.

## Lancer le jeu

1. Installer **Godot 4.4 ou plus récent** (version standard, pas .NET) : <https://godotengine.org/download>
2. Récupérer ce dépôt (par exemple avec [GitHub Desktop](https://desktop.github.com), sur la branche de travail).
3. Ouvrir Godot → **Importer** → choisir le fichier `project.godot` de ce dossier.
4. Appuyer sur **F5** (ou le bouton ▶ en haut à droite).

## Contrôles

| Action | Clavier | Manette |
| --- | --- | --- |
| Se déplacer | ZQSD (AZERTY), WASD (QWERTY) ou flèches | Stick gauche |
| Interagir / passer une réplique | E, Espace ou Entrée | A |
| Quitter | Échap | |

## Organisation

| Fichier | Rôle |
| --- | --- |
| `scenes/main.tscn` | Scène de départ |
| `scripts/main.gd` | Construit le Rivage (présent et passé) et déroule la scène |
| `scripts/player.gd` | Aël : déplacement, interaction, puissance absorbée |
| `scripts/ui.gd` | Répliques, indications, titres, fondus |
| `scripts/interactable.gd` | Point d'interaction (statue, cloche, barque…) |
