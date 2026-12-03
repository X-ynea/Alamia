# Alamia

Jeu d'exploration et d'énigmes en 3D isométrique, sur ordinateur, réalisé avec [Godot 4](https://godotengine.org).
L'univers, l'histoire et les personnages sont décrits dans la bible du monde et les scénarios par zone (Notion).

## Branches

| Branche | Contenu | Version jouable |
| --- | --- | --- |
| `prototype-rivage` | La démo (prototype du Rivage), à faire tourner entre amis | Web : `…/Alamia/demo/` · Téléchargement : release « demo » |
| `beta-zone1` | Chapitre 1, le Rivage, en construction | Web : `…/Alamia/beta-zone1/` · Téléchargement : release « telecharger-beta-zone1 » |
| `fix-zoneN` | Corrections d'une zone déjà validée | Même principe, au nom de la branche |
| `Main` | Les zones validées | |

Chaque modification d'une de ces branches relance la vérification automatique (le jeu est joué de bout en bout
sans écran) puis, si tout va bien, publie la version Web et les versions Windows / macOS.

- **Jouer dans le navigateur** : <https://x-ynea.github.io/Alamia/> (une page liste toutes les versions).
- **Télécharger** : <https://github.com/X-ynea/Alamia/releases>
  - Windows : dézipper, double-cliquer sur `Alamia.exe` (si Windows avertit : « Informations complémentaires » → « Exécuter quand même »).
  - macOS : dézipper, **clic droit** sur Alamia → **Ouvrir** (la première fois seulement).

## Chapitre 1 : où on en est

Étape 0, les fondations :

- Écran titre : Continuer / Nouvelle partie / Quitter.
- Sauvegarde automatique à chaque entrée dans une sous-zone (sur le Web, elle reste dans le navigateur).
- Échec : Tav crie sa déception, fondu au blanc, retour au début de la sous-zone.
- Le Rivage en maquette : une dalle de couleur par sous-zone, avec son nom. Plan : `docs/plan-rivage.png`.
- Textes et plan dans des fichiers modifiables sans toucher au code : `data/textes.json`, `data/rivage.json`,
  `data/inscriptions.json`. Après une modification du plan : `python3 tools/plan_rivage.py` redessine l'image.

## Contrôles

| Action | Clavier | Manette | Écran tactile |
| --- | --- | --- | --- |
| Se déplacer | ZQSD (AZERTY), WASD (QWERTY) ou flèches | Stick gauche | Joystick : glisser le doigt sur la moitié gauche |
| Interagir / passer une réplique | E, Espace ou Entrée | A | Bouton « E » en bas à droite |
| Carnet | C ou Tab | Y | Bouton « Carnet » en haut à droite |
| Revenir à l'écran titre | Échap | | |

## Organisation

| Fichier | Rôle |
| --- | --- |
| `scenes/title.tscn`, `scripts/title.gd` | Écran titre |
| `scenes/chapitre1.tscn`, `scripts/chapitre1.gd` | Chapitre 1 : sous-zones, sauvegarde, échec |
| `scripts/game_state.gd` | État de la partie et sauvegarde (chargé partout : « GameState ») |
| `scripts/player.gd` | L'Âme : déplacement, interaction, halo |
| `scripts/ui.gd` | Répliques, indications, titres, fondus |
| `scripts/carnet.gd`, `scripts/inscriptions.gd`, `scripts/inscription_view.gd` | Carnet et inscriptions en glyphes |
| `scripts/textes.gd` | Lecture des textes et du plan |
| `scripts/touch_controls.gd` | Commandes tactiles |
| `tests/` | Tests automatiques et captures d'écran (non inclus dans le jeu) |
| `assets/` | Sons, musiques, police Originel |
