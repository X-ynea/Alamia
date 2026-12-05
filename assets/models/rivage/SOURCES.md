# Sources des modèles 3D du Rivage

| Fichiers | Modèle d'origine | Auteur | Licence | Lien |
|---|---|---|---|---|
| rat.glb | Low Poly Rat | Mathilde_Lea | CC-BY 4.0 (crédit obligatoire) | https://opengameart.org/node/141195 |
| crabe_noir.glb | Crab low poly animated 3d model | methodical pixel | CC0 | https://opengameart.org/content/crab-low-poly-animated-3d-model |
| statues/*.glb | Character Base Model (rigged) | overactiongamestudio | CC0 | https://opengameart.org/content/character-base-model |
| objets/*.glb, village/kit_village_pecheurs.glb | Modular Wooden Docks (Wooden Dock Set) | loafbrr_1 | CC0 | https://opengameart.org/content/modular-wooden-docks |

Seul le rat exige un crédit. Citer les autres est facultatif mais apprécié.

## Statues (statues/)

Personnage de base posé dans Blender, puis figé en maillage statique (sans squelette : les corps figés ne bougent jamais). Matériau « glace » opaque par défaut, à remplacer par celui du jeu. Pieds à y = 0, centré sur l'origine, face vers −Z dans Godot.

| Fichier | Pose | Hauteur |
|---|---|---|
| statue_debout | debout, bras le long du corps | 1,75 m |
| statue_marche | en pleine marche | 1,75 m |
| statue_bras_tendu | bras droit tendu devant | 1,75 m |
| statue_poing_leve | bras levé (révolte, ou Gardien « main levée ») | 1,75 m |
| statue_se_protege | bras devant le visage, un pied en arrière | 1,75 m |
| statue_pecheuse_harpon | tient un harpon vertical (nœud « objet » = le harpon, texturé) | 1,75 m |
| statue_rameuse | tient une rame verticale (nœud « objet » = la rame, texturée) | 1,75 m |
| statue_enfant_debout | enfant debout | 1,15 m |
| statue_accroupi | accroupi, bras serrés (l'enfant caché) | 0,75 m |

Un groupe de révoltés = plusieurs instances (poing_leve, marche, se_protege) côte à côte, tournées différemment.

## Objets (objets/)

Origine au centre de la base, posés au sol. Textures 512 px intégrées. Les nœuds suffixés « -colonly » sont des collisions, que Godot transforme automatiquement en StaticBody invisible.

barque_a (3,5 m), barque_b (5,5 m), barque_retournee, support_barque, harpon, rame, tonneau, caisse, caisse_ouverte, cordage_enroule, corde_segment, sechoir_poissons, sechoir_vide, poisson, lanterne, bitte_amarrage, banc, tabouret, table.

Pas de filet de pêche dans le kit : à faire en code (plan + texture de maille) si besoin.

## Village (village/kit_village_pecheurs.glb)

Le kit complet, avec 139 pièces nommées en grille de 2 m : murs (Wall_Wall, Wall_Door_1-4, Wall_Window_1-4, coins), toits (Roof_A/B, côtés, faîtes, bords), planchers, pontons (Floor_Dock, Floor_Dock_End, supports, poteaux), escaliers, barrière, plus tous les objets ci-dessus. Les pièces sont étalées comme dans le fichier d'origine : instancier chaque pièce par son nom et la replacer.

## Outils

tools/blender/ contient les scripts utilisés (pose.py + poses.json pour les statues, export_pieces.py + pieces.json pour les objets). Ils tournent avec le module Python `bpy` (pip install bpy). Les chemins vers les fichiers sources sont ceux de la session qui les a produits.
