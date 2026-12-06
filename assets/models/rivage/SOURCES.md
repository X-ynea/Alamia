# Sources des modèles 3D du Rivage

| Fichiers | Modèle d'origine | Auteur | Licence | Lien |
|---|---|---|---|---|
| rat.glb, statues/, glace/, rochers/, vegetation/, deco/, epaves/, personnages/ | Modèles Meshy de l'autrice | l'autrice (abonnement Meshy) | propres au jeu | — |
| crabe_noir.glb | Crab low poly animated 3d model | methodical pixel | CC0 | https://opengameart.org/content/crab-low-poly-animated-3d-model |
| objets/*.glb, village/kit_village_pecheurs.glb | Modular Wooden Docks (Wooden Dock Set) | loafbrr_1 | CC0 | https://opengameart.org/content/modular-wooden-docks |

Aucun modèle n'exige de crédit. Citer les auteurs CC0 est facultatif mais apprécié.

## Conventions communes

Origine au centre de la base, posé au sol (y = 0), mesures en mètres. Textures JPEG ≤ 1024 px, couleur de base seulement (normales, rugosité et métal retirés pour le style low poly). Couleurs harmonisées : un seul vert pour la végétation (légères variantes de teinte), un gris pour la pierre, un bleu pour la glace ; les modèles sans texture ont reçu une couleur unie.

## Statues (statues/)

La statue de l'autrice, posée dans Blender puis figée en maillage statique (sans squelette : les corps figés ne bougent jamais). Teinte bleutée de la glace. Au pied de chaque statue : une dalle de glace (« glace_socle ») et 4 à 6 cristaux (« glace_cristal_N »), pour qu'on lise tout de suite que ce sont des statues de glace. Face vers +Z dans Godot.

| Fichier | Pose | Hauteur |
|---|---|---|
| statue_debout | debout, bras le long du corps | 1,75 m |
| statue_marche | en pleine marche | 1,75 m |
| statue_bras_tendu | bras droit tendu devant | 1,75 m |
| statue_poing_leve | bras levé (révolte, ou Gardien « main levée ») | 1,75 m |
| statue_se_protege | mains levées devant le visage, effrayée | 1,75 m |
| statue_pecheuse_harpon | pose de la pêcheuse au harpon (harpon à ajouter : objets/harpon.glb) | 1,75 m |
| statue_rameuse | pose de rameuse (rame : objets/rame.glb) | 1,75 m |
| statue_enfant_debout | enfant debout | 1,15 m |
| statue_accroupi | accroupi, bras serrés (l'enfant caché) | 0,75 m |

Un groupe de révoltés = plusieurs instances (poing_leve, marche, se_protege) côte à côte, tournées différemment.

## Personnages (personnages/ et rat.glb)

- ael.glb (1 m) : Aël, manteau blanc dégradé vers le bleu (couleurs de sommets COLOR_0), intérieur de capuche et visage dans l'ombre. Le cœur est fait de deux nœuds émissifs, « coeur_flamme » (bleu) et « coeur_noyau » (presque blanc), en forme de flamme sur la poitrine, comme la flamme du HUD. Une OmniLight bleue faible au même endroit le fera rayonner.
- noeud.glb (2,5 m) : le Nœud, pierre bleu-gris avec des fissures lumineuses (texture d'émission conservée).
- glace_griffe.glb (bloc avec griffe, 1,5 m) et griffes_glace.glb (griffes seules).
- golem_gardien.glb (6 m, pics compris) : A4, l'âme du Gardien de la Vertu corrompue par Tav. Assemblé dans Blender avec les blocs de glace de l'autrice (glace_1, glace_2, stalagmite) et sa statue « poing levé », prise dans le torse en bleu nuit (nœud « gardien_prisonnier »). Chaque partie est un nœud (jambe_g/d, bassin, torse, torse_haut, epaule_g/d, bras_g/d, poing_g/d, tete). Les 14 pics sont des nœuds « pic_1 » à « pic_14 », origine à leur base : les mettre à l'échelle 0 les fait rentrer dans le corps, et les faire tomber est possible aussi. Face +Z. Environ 28 000 triangles affichés. Script : tools/blender/golem.py.
- rat.glb (0,5 m de long) : le rat Meshy, statique.
- crabe_glace.glb (3 m de large, 1,2 m de haut) : le crabe géant, crabe de glace (texture recolorée en trois tons : carapace bleu acier à indigo, pointes givrées presque blanches, anciennes taches de lichen en cristaux turquoise, fissures bleu nuit ; voir tools/blender/crabe_tex.py). Statique, pinces vers l'avant (+Z dans Godot). Remplace crabe_noir.glb pour le crabe géant.

## Glace, rochers, végétation, déco, épaves

| Dossier | Fichiers (taille approx. L × H) |
|---|---|
| glace/ | bloc_glace_1 (1,6 × 1,5), bloc_glace_2 (dalle), glace_1, glace_2, glace_2_eclats (2,6 × 1,5), glace_3 (2 m), glace_3_pics (2 m), glace_4_cubes (au sol), glace_5, stalagmite (2,5 m) |
| rochers/ | rochers_1 à 4 (≈ 1,5 m), rochers_vege_1 à 3 (moussus, jusqu'à 2 m) |
| vegetation/ | arbre_1 à 3 (4 à 4,5 m), buisson_1, buisson_2 (bas), herbe_1 à 5 (≈ 0,5 m) |
| deco/ | branche_epineuse, buche, epee (1,7 m), feu_de_camp (ajouter une lumière), lanterne_metal, materiel_camp, planche, poteau_corde (0,9 m de haut, 0,35 m de large, bois des barques), poteau_fer, seau, tresors_du_sol |
| epaves/ | debris (3 m), epave_1 (6 m), epave_2 (8 m) |

## Objets (objets/)

Textures 512 px intégrées. Les nœuds suffixés « -colonly » sont des collisions, que Godot transforme automatiquement en StaticBody invisible.

barque_a (3,5 m), barque_b (5,5 m), barque_retournee, support_barque, harpon, rame, tonneau, caisse, caisse_ouverte, cordage_enroule, corde_segment, sechoir_poissons, sechoir_vide, poisson, lanterne, bitte_amarrage, banc, tabouret, table.

Pas de filet de pêche dans le kit : à faire en code (plan + texture de maille) si besoin.

## Village (village/kit_village_pecheurs.glb)

Le kit complet, avec 139 pièces nommées en grille de 2 m : murs (Wall_Wall, Wall_Door_1-4, Wall_Window_1-4, coins), toits (Roof_A/B, côtés, faîtes, bords), planchers, pontons (Floor_Dock, Floor_Dock_End, supports, poteaux), escaliers, barrière, plus tous les objets ci-dessus. Les pièces sont étalées comme dans le fichier d'origine : instancier chaque pièce par son nom et la replacer.

## Outils

tools/blender/ contient les scripts utilisés (pose.py/poses.json : anciennes statues ; pose2.py/poses2.json + statue_ice.py : statues actuelles ; export_pieces.py/pieces.json : objets ; meshy_convert.py/meshy_spec.json, recolor.py/recolor_plan.json, tex_apply.py, ael.py, noeud2.py, recompress.py, fix_emissive.py : modèles Meshy). Ils tournent avec le module Python `bpy` (pip install bpy). Les chemins vers les fichiers sources sont ceux de la session qui les a produits.
