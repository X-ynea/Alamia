# Sources des modèles 3D du Rivage

| Fichiers | Modèle d'origine | Auteur | Licence | Lien |
|---|---|---|---|---|
| rat.glb, statues/, maison/, ruines/, glace/, rochers/, vegetation/, deco/, epaves/, personnages/ | Modèles Meshy de l'autrice | l'autrice (abonnement Meshy) | propres au jeu | — |
| crabe_noir.glb | Crab low poly animated 3d model | methodical pixel | CC0 | https://opengameart.org/content/crab-low-poly-animated-3d-model |
| objets/*.glb, village/kit_village_pecheurs.glb | Modular Wooden Docks (Wooden Dock Set) | loafbrr_1 | CC0 | https://opengameart.org/content/modular-wooden-docks |

Aucun modèle n'exige de crédit. Citer les auteurs CC0 est facultatif mais apprécié.

## Conventions communes

Origine au centre de la base, posé au sol (y = 0), mesures en mètres. Textures JPEG ≤ 1024 px, couleur de base seulement (normales, rugosité et métal retirés pour le style low poly). Couleurs harmonisées : un seul vert pour la végétation (légères variantes de teinte), un gris pour la pierre, un bleu pour la glace ; les modèles sans texture ont reçu une couleur unie.

## Statues (statues/)

Les six personnages Meshy de l'autrice (pêcheur, pêcheuse, garde, garde femme, villageois, villageoise), recolorés en tons de glace (tools/blender/hum_ice_tex.py). Les tissus clairs deviennent du givre, le cuir et le bois un bleu plus profond, les verts un bleu froid, de sorte que les vêtements et les accessoires restent lisibles. Ils sont dans leur pose d'origine, avec leurs accessoires (filet, seau, lance, bouclier). Au pied de chaque statue, des éléments de glace simples (tools/blender/statue_ice2.py) : une dalle à 7 facettes (« glace_socle ») et 3 à 5 cristaux prismatiques à pointe (« glace_cristal_N »), en aplat bleu glace, quelques dizaines de triangles en tout. Teintes éclaircies pour le jeu (tools/blender/statue_light.py, k = 0,65). Maillages statiques, face vers +Z dans Godot, environ 5 000 triangles chacune (tools/blender/statue_lod.py). Les petits objets (moins de 1,6 m) ont des textures de 512 px (tools/blender/small_tex.py).

| Fichier | Personnage | Hauteur |
|---|---|---|
| statue_pecheur | pêcheur, filet et seau | 1,75 m |
| statue_pecheuse | pêcheuse, filet et seau | 1,75 m |
| statue_garde | garde (lance, bouclier) : les Gardiens de la Vertu | 1,75 m |
| statue_garde_femme | garde femme (lance, bouclier) | 1,75 m |
| statue_gardien_vide | le Gardien de la Vertu (modèle du garde), poitrine ouverte de l'intérieur : cavité bleu nuit, 8 éclats de glace tournés vers l'extérieur (« glace_eclat_N »), fissures sombres en couleurs de sommets (COLOR_0). Son âme en est sortie : c'est le golem (tools/blender/gardien_vide.py) | 1,75 m |
| statue_villageois | villageois | 1,75 m |
| statue_villageoise | villageoise | 1,75 m |
| statue_enfant_debout | enfant debout, modèle Meshy de l'autrice | 1,15 m |
| statue_accroupi | enfant accroupi (ancienne statue, en attendant une pose accroupie) | 0,75 m |

Pour une foule, varier les modèles, la rotation et l'échelle (0,95 à 1,05).

## Personnages (personnages/ et rat.glb)

- ael.glb (1 m) : Aël, l'esprit encapuchonné Meshy de l'autrice (texture d'origine, capuche sombre et yeux lumineux). Le cœur est fait de deux nœuds émissifs, « coeur_flamme » (bleu) et « coeur_noyau » (presque blanc), en forme de flamme sur la poitrine, comme la flamme du HUD. Script : tools/blender/ael2.py.
- noeud.glb (2,5 m) : le Nœud, pierre bleu-gris avec des fissures lumineuses (texture d'émission conservée).
- glace_griffe.glb (bloc avec griffe, 1,5 m) et griffes_glace.glb (griffes seules).
- golem_gardien.glb (6 m) : A4, l'âme du Gardien de la Vertu corrompue par Tav. Modèle Meshy de l'autrice, avec squelette (24 os ; noms d'origine Mixamo « mixamorig: » renommés comme la première version : Hips, Spine02 en bas, Spine01, Spine en haut, neck, Head, LeftArm…) et cinq animations à 30 i/s, toutes sur place : « cri » (Zombie_Scream, 85 images), « marche » (walking_2_inplace, 36), « course » (run_fast_10_inplace, 25), « marche_regard » (Walk_Slowly_and_Look_Around, 715 : il marche lentement en regardant autour de lui, après un silence), « attaque » (Charged_Upward_Slash, 96 : il plonge d'environ 2,4 m en avant puis revient ; le coup de griffe remonte vers 1,1 à 1,3 s). Ses couleurs de glace sont d'origine. La racine « golem_gardien » porte l'échelle 0,024 (armature Mixamo en centimètres) : c'est voulu, ne pas la remettre à 1. L'« Icosphere » vue à l'import dans Blender n'est que la forme d'os créée par l'importeur glTF : elle n'est pas dans le fichier. Script : tools/blender/golem3.py (golem2.py : ancienne version, cri seul).
- rat.glb (0,5 m de long) : le rat Meshy, statique.
- crabe_glace.glb (3 m de large, 1,2 m de haut) : le crabe géant, crabe de glace (texture recolorée en trois tons : carapace bleu acier à indigo, pointes givrées presque blanches, anciennes taches de lichen en cristaux turquoise, fissures bleu nuit ; voir tools/blender/crabe_tex.py). Statique, pinces vers l'avant (+Z dans Godot). Remplace crabe_noir.glb pour le crabe géant.

## Maison du Gardien (maison/)

Modèles Meshy de l'autrice, texture de couleur seule, refroidie pour la maison figée dans le gel (désaturée, léger voile bleuté ; tools/blender/maison_convert.py et maison_spec.json). Les petits objets viennent d'un lot Meshy découpé par pièce (tools/blender/split_misc.py, boîtes dans maison_misc_boites.json). Face avant vers +Z dans Godot, origine au centre de la base.

| Fichier | Objet | Taille (L × P × H) |
|---|---|---|
| pupitre | pupitre en bois avec le registre ouvert dessus (le livre fait partie du modèle) | 0,85 × 0,8 × 1,2 m |
| lit | lit simple en bois, drap et couverture | 1,3 × 1,9 × 0,9 m |
| bibliotheque | grande bibliothèque ferrée, pleine de registres | 1,2 × 0,6 × 2 m |
| caisse_livres | petite bibliothèque basse, livres tombés devant | 1,3 × 1,4 × 0,9 m |
| pile_livres | pile de registres anciens | 0,5 m de haut |
| atre | âtre en pierre, vide et éteint | 1,9 × 1 × 1,5 m |
| porte | porte d'entrée vitrée, avec chambranle | 1,1 × 2,1 m |
| porte_cassee | le battant de la porte, arraché de son chambranle, coin haut brisé, couché au sol (tools/blender/porte_cassee.py) | 0,7 × 2 m, 0,25 m d'épaisseur |
| mur_fenetre | pan de mur en planches avec une petite fenêtre | 2 × 1,3 m |
| chaise | chaise à dossier (à poser renversée : partie en hâte) | 1 m |
| chaise_cassee | chaise brisée, débris au sol | 1,2 × 1,5 × 0,7 m |
| banc | table basse ou tabouret large | 0,75 × 0,5 m |
| plateau_repas | plateau, deux bols et un pain : le repas interrompu | 0,6 m |
| etagere_ustensiles | étagère murale, louches et cuillères suspendues | 0,8 m |
| lampe_suspendue | lampe à huile suspendue, éteinte | 0,9 m avec la chaîne |
| porte_placard | porte de placard ou volet | 1 m |
| tonneau_eau | tonneau ouvert avec louche (eau gelée à ajouter) | 0,8 m |
| poutre_cassee | poutre brisée tombée du toit | 1,6 m |
| figurine_interdite | petite sculpture en bois d'un visage qui n'est pas Tav : l'objet interdit caché | 0,45 m |

Écartés du lot : spectre de cristal, feu de braises, pots colorés, herbes séchées, bâton à plumes, boulet, chaîne, palissade, établi et petit poêle (trop vivants ou hors sujet).

## Ruines du village (ruines/)

Maisons en ruine Meshy de l'autrice, bois refroidi comme la maison du Gardien (tools/blender/maison_convert.py). Origine au centre de la base, face avant vers +Z.

| Fichier | Objet | Taille (L × P × H) |
|---|---|---|
| ruine_cabane | cabane en rondins effondrée, sans toit | 4,4 × 5 × 2,2 m |
| ruine_maison | maison à colombages, toit de chaume crevé, soubassement de pierre ; la mousse et les racines sont devenues de la glace (bleu des statues, matériau « glace_racines ») | 6 × 5,6 × 5,1 m |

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
