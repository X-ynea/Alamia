# Alamia

Jeu d'exploration et d'énigmes en 3D isométrique, sur ordinateur, réalisé avec [Godot 4](https://godotengine.org).
L'univers, l'histoire et les personnages sont décrits dans la bible du monde (document partagé à part).

## Lancer le jeu

1. Installer **Godot 4.4 ou plus récent** (version standard, pas .NET) : <https://godotengine.org/download>
2. Récupérer ce dépôt (par exemple avec [GitHub Desktop](https://desktop.github.com), sur la branche de travail).
3. Ouvrir Godot → **Importer** → choisir le fichier `project.godot` de ce dossier.
4. Appuyer sur **F5** (ou le bouton ▶ en haut à droite).

## Contrôles

| Action | Clavier |
| --- | --- | --- |
| Se déplacer | ZQSD (AZERTY), WASD (QWERTY) ou flèches |
| Interagir / passer une réplique | E, Espace ou Entrée |
| Quitter | Échap |

## Organisation

| Fichier | Rôle |
| --- | --- |
| `scenes/main.tscn` | Scène de départ |
| `scripts/main.gd` | Construit le Rivage (présent et passé) et déroule la scène |
| `scripts/player.gd` | Déplacement, interaction, puissance absorbée |
| `scripts/ui.gd` | Répliques, indications, titres, fondus |
| `scripts/interactable.gd` | Point d'interaction (statue, cloche, barque…) |
