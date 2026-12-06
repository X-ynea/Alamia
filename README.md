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

## Tester la démo

Cette branche contient la **démo** (prototype du Rivage), publiée à part du vrai jeu.

**Dans le navigateur (le plus simple)** : <https://x-ynea.github.io/Alamia/demo/>
Cliquer dans la page pour lui donner le clavier. Chrome, Edge ou Firefox récents.

**À télécharger** : <https://github.com/X-ynea/Alamia/releases/tag/demo>
- Windows : `Alamia-Windows.zip` → dézipper → double-cliquer sur `Alamia.exe` (si Windows avertit : « Informations complémentaires » → « Exécuter quand même »).
- macOS : `Alamia-macOS.zip` → dézipper → **clic droit** sur Alamia → **Ouvrir** (la première fois seulement).

Ces versions sont refaites automatiquement à chaque modification de la branche `prototype-rivage` (quelques minutes).
Avant de les fabriquer, un test automatique joue tout le prototype de bout en bout ; si quelque chose casse, rien n'est publié.
Suivi : onglet [Actions](https://github.com/X-ynea/Alamia/actions) du dépôt (rond vert = tout va bien).

### Pour modifier le jeu dans Godot (facultatif)

Installer **Godot 4.4** (version standard), récupérer ce dépôt, puis dans Godot : **Importer** → `project.godot` → **F5**.

## Contrôles

| Action | Clavier | Manette | Écran tactile |
| --- | --- | --- | --- |
| Se déplacer | ZQSD (AZERTY), WASD (QWERTY) ou flèches | Stick gauche | Joystick : glisser le doigt sur la moitié gauche |
| Interagir / passer une réplique | E, Espace ou Entrée | A | Bouton « E » en bas à droite |
| Quitter | Échap | | |

Sur téléphone, tenir l'écran à l'horizontale. Le jeu reste pensé pour ordinateur.

## Organisation

| Fichier | Rôle |
| --- | --- |
| `scenes/main.tscn` | Scène de départ |
| `scripts/main.gd` | Construit le Rivage (présent et passé) et déroule la scène |
| `scripts/player.gd` | Aël : déplacement, interaction, puissance absorbée |
| `scripts/ui.gd` | Répliques, indications, titres, fondus |
| `scripts/touch_controls.gd` | Joystick et bouton tactiles (téléphone, tablette) |
| `scripts/interactable.gd` | Point d'interaction (statue, cloche, barque…) |
| `scripts/visuals.gd`, `shaders/` | Effets visuels légers pour le Web : glace, ombres douces, grain du sol, paillettes, brume, lumière du Nœud, neige soufflée, couleurs par époque |
| `assets/audio/theme_principal.ogg` | Thème principal, par nojisuma |
| `assets/audio/theme_aleph.ogg` | Thème d'Aleph (premier flash), par nojisuma |
| `assets/audio/cloche_*.ogg` | Les trois cloches (l'aiguë est dérivée de la moyenne) |
| `assets/audio/vagues.ogg` | Vagues, par-dessus le thème d'Aleph pendant le flash |
| `assets/audio/` (autres) | Bruitages : transition du flash (aller, et à l'envers pour le retour), glace brisée, objet trouvé, sceau brisé, absorption |
| `assets/audio/vent_glace.ogg` | Fond sonore : « Freezing Winter Wind », Dragon Studio (libre de droits) |
| `assets/audio/reserve/` | Musiques de nojisuma gardées pour plus tard (non incluses dans le jeu) |
| `tests/walkthrough.gd` | Test automatique qui joue tout le prototype |
| `export_presets.cfg` | Réglages d'export (Web, Windows, macOS) |
| `.github/workflows/build.yml` | Test et publication automatiques |
