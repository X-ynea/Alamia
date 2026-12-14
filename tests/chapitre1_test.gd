extends Node
## Test automatique du chapitre 1 (lancé comme une scène, pour avoir GameState).
## godot --headless --path . res://tests/chapitre1_test.tscn

const TIMEOUT_MS := 60000

var ch: Node
var failed := false


func _ready() -> void:
	GameUI.auto_advance = true
	Engine.time_scale = 8.0
	_run()


func _run() -> void:
	print("[test] Écran titre…")
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	_check(title.get_child_count() > 0, "Écran titre affiché")
	title._show_credits()
	await get_tree().process_frame
	await get_tree().process_frame
	var credits_back: Button = title._credits.get_child(0)
	_check(credits_back.is_visible_in_tree() and credits_back.get_global_rect().end.y <= get_viewport().get_visible_rect().size.y, "Crédits : le bouton Retour est visible")
	credits_back.pressed.emit()
	_check(title._menu.visible and not title._credits.visible, "Crédits : retour au menu")
	print("[test] Options…")
	title._show_options()
	await get_tree().process_frame
	_check(title._options != null and title._options.is_visible_in_tree(), "Options depuis l'écran titre")
	Options.set_preset("basse")
	_check(Options.data["ssao"] == false and Options.data["aa"] == "fxaa" and Options.particles(100) == 30, "Préréglage « Basse »")
	Options.set_preset("haute")
	_check(Options.data["ssao"] == true and Options.particles(100) == 100, "Préréglage « Haute »")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F
	Options.rebind("interact", ev)
	_check(InputMap.action_has_event("interact", ev) and Options.describe("interact") == "F", "Touche réassignée")
	Options.reset_keys()
	_check("E" in Options.describe("interact"), "Touches par défaut")
	Options.set_value("volume_musique", 0.5)
	_check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Musique")) - (Options.BASE_DB["Musique"] + linear_to_db(0.5))) < 0.01, "Volume de la musique")
	Options.set_value("volume_musique", 1.0)
	_check(FileAccess.file_exists(Options.PATH), "Options sauvegardées")
	title._options.closed.emit()
	await get_tree().process_frame
	_check(title._menu.visible, "Retour des options au menu")
	title._music.stop()
	title._music.stream = null
	title.queue_free()

	print("[test] Langue d'Alamia : conjugaison…")
	_check(Inscriptions.word_key("RÉaa") == "RÉa" and Inscriptions.word_key("mu’mué") == "mu" and Inscriptions.word_key("uk’zaméL") == "zaméL"
			and Inscriptions.word_key("Lootaon") == "Loota" and Inscriptions.word_key("saNlés") == "saNl" and Inscriptions.word_key("idora") == "idora",
			"Un mot conjugué (suffixe, mu’ / uk’) retrouve son mot de base")
	_check(Inscriptions.gloss("oavO ilo. mu’mué réa oranÉ", ["mu", "oranÉ"]) == "·  ·  parler (passé)  ·  étranger", "Traduction mot à mot avec le temps")
	_check(Inscriptions.word_key("oavO+.") == "oavO" and Inscriptions.gloss("oavO+", ["oavO"]) == "pêcheur (pluriel)", "Marque du pluriel (+) reconnue")
	var unknown_words := []
	for id in ["stele", "registre", "socle", "barque", "journal"]:
		for token in str(Inscriptions.entry(id).get("glyphes", "")).split(" ", false):
			if not Inscriptions.words().has(Inscriptions.word_key(token)):
				unknown_words.append(token)
	_check(unknown_words.is_empty(), "Tous les mots des inscriptions sont dans le lexique " + str(unknown_words))
	print("[test] Modèles 3D importés…")
	var rat := load("res://assets/models/rivage/rat.glb") as PackedScene
	_check(rat != null, "Le rat (rongeur) est importé")
	_check(Models.exists("personnages/crabe_glace.glb"), "Le crabe de glace est importé")
	_check(Models.exists("personnages/ael.glb") and Models.exists("statues/statue_pecheur.glb"), "Aël et les statues sont importés")
	var wall := Models.kit_part("Wall_Wall")
	var roof := Models.kit_part("Roof_A")
	_check(wall != null and roof != null, "Les pièces du kit du village sont trouvées")
	for part in [wall, roof]:
		if part:
			part.free()
	_check(not Textes.load_json("res://data/credits.json").get("sections", []).is_empty(), "Crédits présents")

	print("[test] Nouvelle partie…")
	GameState.use_slot(2)
	GameState.reset()
	GameState.delete_save()
	ch = load("res://scenes/chapitre1.tscn").instantiate()
	add_child(ch)
	await _wait_idle()
	_check(ch.player.can_move, "L'Âme peut bouger après le réveil")
	var pa: AnimationPlayer = ch.player.anim
	_check(pa != null and pa.current_animation == "inactif_11", "Aël animé : « inactif 11 » de base")
	_check(ch.player._heart != null and ch.player._heart.get_parent() is BoneAttachment3D, "Le cœur-flamme suit le buste d'Aël")
	await get_tree().process_frame
	var hmi: MeshInstance3D = ch.player._heart
	var hbox: AABB = hmi.global_transform * hmi.get_aabb()
	var hy: float = hmi.global_position.y - ch.player.global_position.y
	_check(hbox.size.length() < 0.5 and hy > 0.5 and hy < 1.1, "Le cœur-flamme a la bonne taille, sur la poitrine")
	_check(ch.player.death_anim("gardien") == "mort_en_arriere" and ch.player.death_anim("gel") == "mort_lente_arriere" and ch.player.death_anim("griffes") == "mort_blessure", "Une mort différente selon ce qui tue Aël")
	_check("banquise.rongeur" in ch.sfx.played, "Le rongeur a poussé son petit cri (son)")
	_check(ch.zone_id == "banquise", "Départ sur la banquise")
	_check(GameState.has_save(), "Partie enregistrée")
	_check(GameState.flags.get("reveil_vu", false), "Réveil noté dans la sauvegarde")
	# Le golem traque l'Âme dans le village : on le met de côté jusqu'à ses
	# propres tests (et on saute le plan d'arrivée, testé plus bas).
	GameState.flags["village_vu"] = true
	ch.golem.set_process(false)
	ch.golem.set_physics_process(false)

	print("[test] Banquise : suivre le rongeur…")
	var bq: Banquise = ch.banquise
	_check(bq.rongeur != null and bq.path.size() >= 2, "Rongeur et chemin en place")
	var start_fail: int = ch.failures
	var guard := 0
	while not bq.rongeur.at_end() and guard < 4000:
		guard += 1
		# L'Âme marche sur les traces, juste derrière le rongeur.
		var target: Vector3 = bq.path[bq.rongeur.index]
		ch.player.global_position = Vector3(target.x, 0.1, target.z)
		await get_tree().physics_frame
	_check(bq.rongeur.at_end(), "Le rongeur a mené l'Âme jusqu'au bout")
	_check(ch.failures == start_fail, "Aucune chute en suivant les traces")
	_check(GameState.flags.get("banquise_finie", false), "Banquise finie (sauvegarde)")
	_check(bq.is_safe(bq.path[3]) and not bq.is_safe(Vector3(15, 0, 90)), "Traces sûres, glace ailleurs fragile")

	print("[test] Parcours des sous-zones…")
	for z in Textes.rivage().get("sous_zones", []):
		var p: Array = z["depart"]
		ch.player.global_position = Vector3(p[0], 0.1, p[1])
		await get_tree().process_frame
		await get_tree().process_frame
		_check(ch.zone_id == z["id"], "Sous-zone reconnue : " + z["nom"])
		_check(GameState.zone == z["id"], "Sauvegarde à jour : " + z["id"])

	print("[test] Échec : la glace cède hors des traces…")
	var b: Array = Textes.rivage()["sous_zones"][0]["depart"]
	ch.player.global_position = Vector3(b[0], 0.1, b[1])
	await get_tree().process_frame
	await get_tree().process_frame
	ch.player.global_position = Vector3(15, 0.1, 90)
	var waited := 0
	while not ch.busy and waited < 600:
		waited += 1
		ch.player.global_position = Vector3(15, 0.1, 90)
		await get_tree().physics_frame
	_check(ch.busy, "La glace a cédé")
	_check("banquise.glace_craque" in ch.sfx.played and "banquise.glace_cede" in ch.sfx.played, "Sons : la glace craque, puis cède")
	_check(bq._cracks.size() > 0, "Les fissures restent sur la glace")
	_check(ch.busy, "Échec déclenché")
	await _wait_idle()
	_check(ch.failures == 1, "Un échec compté")
	_check("tav.cri_echec" in ch.sfx.played, "Son : cri de Tav à l'échec")
	var back: Vector3 = ch.player.global_position
	_check(Vector2(back.x, back.z).distance_to(Vector2(b[0], b[1])) < 0.5, "Retour au départ de la banquise")
	_check(ch.player.can_move, "L'Âme peut rebouger après l'échec")
	_check(ch.player._visual.scale.is_equal_approx(Vector3.ONE), "L'Âme réapparaît intacte")

	print("[test] Cimetière d'épaves…")
	var ep: Epaves = ch.epaves
	_check(ep.bloc != null and ep.boules.size() == 2 and ep.echo != null, "Bloc, boules et statue en place")
	var e: Array = Textes.rivage()["sous_zones"][1]["depart"]
	await _go(Vector3(e[0], 0.1, e[1]))
	_check(ch.zone_id == "epaves", "Arrivée au cimetière d'épaves")
	_check(GameState.flags.get("aide_vue_epaves", false), "Aide du cimetière affichée")
	var space: PhysicsDirectSpaceState3D = (ch as Node3D).get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(8, 0.8, 49), Vector3(8, 0.8, 43))
	_check(not space.intersect_ray(ray).is_empty(), "La barrière d'épaves bloque le passage")
	ray = PhysicsRayQueryParameters3D.create(Vector3(-3.0, 0.8, 49), Vector3(-3.0, 0.8, 43))
	_check(space.intersect_ray(ray).is_empty(), "Le passage est libre à côté du bloc")
	_check(ep.bloc.state == BlocGriffes.State.BURIED, "Le bloc dort sous la neige au loin")

	# Une boule de neige éteint une flamme (le bloc reste endormi pendant ce test).
	ep.bloc.set_process(false)
	var boule: BouleNeige = ep.boules[1]
	_check(ch.flames == 5 and ch.flames_hud.flames == 5, "Cinq flammes bleues au départ")
	waited = 0
	while ch.flames == 5 and waited < 1200:
		waited += 1
		if boule.active():
			ch.player.global_position = Vector3(boule.global_position.x, 0.1, boule.global_position.z)
		await get_tree().physics_frame
	_check(ch.flames == 4 and not ch.busy, "Une boule de neige éteint une flamme")
	await get_tree().create_timer(2.0, true, false, true).timeout
	# À la dernière flamme, une boule de plus : échec.
	await _wait_idle()
	ch.flames = 1
	var f0: int = ch.failures
	waited = 0
	while not ch.busy and waited < 1200:
		waited += 1
		if boule.active():
			ch.player.global_position = Vector3(boule.global_position.x, 0.1, boule.global_position.z)
		await get_tree().physics_frame
	_check(ch.failures == f0 + 1, "Plus de flamme : l'Âme s'éteint")
	await _wait_idle()
	_check(ch.zone_id == "epaves" and ch.player.can_move, "Retour au début du cimetière")
	_check(ch.flames == 5, "Les flammes se rallument")

	# Le bloc frappe l'Âme qui reste à sa portée.
	ep.bloc.set_process(true)
	for bl in ep.boules:
		bl.set_process(false)
		bl.reset()
	f0 = ch.failures
	ch.flames = 2
	waited = 0
	while not ch.busy and waited < 600:
		waited += 1
		ch.player.global_position = Vector3(-5, 0.1, 48.2)
		await get_tree().physics_frame
	_check(ch.failures == f0 + 1, "Le bloc à griffes éteint deux flammes d'un coup")
	_check(ep.bloc.is_awake(), "Le bloc est sorti du sol en voyant l'Âme")
	_check("epaves.griffes_prepare" in ch.sfx.played and "epaves.griffes" in ch.sfx.played, "Sons : le bloc grince puis frappe")
	await _wait_idle()
	_check(ep.bloc.state == BlocGriffes.State.IDLE, "Le bloc se calme après l'échec")

	# On passe pendant que le bloc se reprend.
	f0 = ch.failures
	await _go(Vector3(-3.4, 0.1, 48.9))
	waited = 0
	while not ep.bloc.is_recovering() and waited < 600:
		waited += 1
		ch.player.global_position = Vector3(-3.4, 0.1, 48.9)
		await get_tree().physics_frame
	_check(ep.bloc.is_recovering(), "Le bloc a frappé dans le vide")
	for k in 12:
		ch.player.global_position = Vector3(-3.4, 0.1, 48.9 - 0.6 * (k + 1))
		await get_tree().physics_frame
	for k in 20:
		await get_tree().physics_frame
	_check(ch.failures == f0 and not ch.busy, "Passage réussi pendant que le bloc se reprend")
	_check(ch.player.global_position.z < 43.0, "L'Âme est de l'autre côté de la barrière")
	for bl in ep.boules:
		bl.set_process(true)

	# L'écho de la pêcheuse.
	await _go(ep.echo.global_position + Vector3(0.9, 0.1, 0.0))
	_check(ch.player.current_target == ep.echo, "La statue de la pêcheuse est à portée")
	ch.flames = 3
	ch.flames_hud.set_flames(3)
	ep.echo.interact()
	await _wait_idle()
	_check(GameState.flags.get("echo_pecheuse", false), "Écho de la pêcheuse entendu (sauvegardé)")
	_check(ch.flames == 4, "Un écho entendu la première fois rallume une flamme")
	ep.echo.interact()
	await _wait_idle()
	_check(ch.flames == 4, "Le réécouter ne rend rien")
	ch.flames = 5
	ch.flames_hud.set_flames(5)
	_check(GameState.flags.get("aide_vue_echo", false), "Aide des échos affichée")
	_check(ep.rongeur.position.distance_to(ch.player.global_position) < 13.0, "Le rongeur suit l'Âme")

	print("[test] L'enfant caché, par le sentier des filets…")
	_check(ch.echos.has("enfant") and ch.echos.has("pecheuse"), "Statues de l'enfant et de la pêcheuse en place")
	var space2: PhysicsDirectSpaceState3D = (ch as Node3D).get_world_3d().direct_space_state
	var ray2 := PhysicsRayQueryParameters3D.create(Vector3(12, 0.8, 9), Vector3(12, 0.8, 5.5))
	_check(not space2.intersect_ray(ray2).is_empty(), "Depuis le village, les filets cachent l'enfant")
	ray2 = PhysicsRayQueryParameters3D.create(Vector3(8, 0.8, 5.5), Vector3(11.5, 0.8, 5.5))
	_check(not space2.intersect_ray(ray2).is_empty(), "Les filets ferment aussi le côté ouest")
	_check(not ch.is_walkable(Vector3(9.0, 0, 4.5)), "De l'eau sépare le village du sentier")
	_check(ch.is_walkable(Vector3(18.5, 0, -3.7)) and ch.is_walkable(Vector3(5, 0, 0)) and ch.is_walkable(Vector3(9, 0, 3.0)) and not ch.is_walkable(Vector3(9, 0, -1.5)), "Le sentier tordu relie la porte de glace à la cachette")
	for k in ["pecheur_barque", "pecheuse", "vieil_homme", "gardien_phare"]:
		GameState.flags["echo_" + k] = true
	var enfant: EchoStatue = ch.echos["enfant"]
	# Le parcours des sous-zones est passé par la cachette : on la referme.
	GameState.flags.erase("trouve_enfant")
	enfant._figure.visible = false
	var w0: int = enfant.whispers
	_check(not enfant.is_found(), "L'enfant est invisible tant qu'on ne l'a pas trouvé")
	await _go(Vector3(12.4, 0.1, 8.5))
	for k in 5:
		await get_tree().physics_frame
	_check(ch.zone_id == "village" and enfant.whispers == w0 + 1, "Depuis le village, on entend son murmure")
	_check(not enfant.is_found() and ch.player.current_target != enfant.interactable, "… sans pouvoir le voir ni le toucher")
	_check(ch.ui.busy, "Le murmure s'affiche dans l'encart de dialogue")
	await _wait_idle()
	await _go(enfant.global_position + Vector3(0, 0.1, -1.0))
	for k in 5:
		await get_tree().physics_frame
	_check(ch.zone_id == "filets", "Dans le coin des filets")
	_check(enfant.is_found() and GameState.flags.get("trouve_enfant", false), "La statue apparaît dans la cachette")
	_check(ch.player.current_target == enfant.interactable, "L'enfant est à portée")
	enfant.interactable.interact()
	await _wait_idle()
	_check(GameState.flags.get("echo_enfant", false), "Écho de l'enfant entendu")
	_check(GameState.heard.size() == 1 and GameState.heard[0]["texte"] == "pas regarder", "« pas regarder » noté dans le carnet")
	_check("pas regarder" in ch.carnet.plain_text(), "Le carnet affiche « pas regarder »")
	_check(GameState.flags.get("aide_vue_carnet", false), "Aide : comment ouvrir le carnet")
	_check("village.enfant_appel" in ch.sfx.played, "« mama ? » la première fois près de la cachette")
	_check(GameState.flags.get("cinq_echos_vu", false), "Les cinq échos (avec celui du gardien du phare) : Tav réagit")

	print("[test] Murmure d'une âme…")
	var mur := Murmure.new()
	ch.world.add_child(mur)
	mur.setup(ch, {"id": "test", "pos": [ch.player.global_position.x + 1.0, ch.player.global_position.z]})
	mur.glyphs = "la nur Ea"
	for k in 3:
		await get_tree().physics_frame
	_check(mur.heard == 1, "Près d'une statue, un murmure de glyphes")
	await get_tree().process_frame
	_check(mur.get_child_count() == 3, "Trois glyphes qui flottent")
	mur.queue_free()

	print("[test] Eau et maison du Gardien…")
	var golem: GolemGardien = ch.golem
	golem.set_physics_process(false)       # il erre devant la porte : on le met de côté
	golem.freeze = 0.0
	ch.player.speed_mult = 1.0
	_check(not ch.is_walkable(Vector3(-60, 0, 0)), "On ne marche pas sur l'eau")
	_check(ch.is_walkable(Vector3(-30, 0, 20)), "Seuil de la maison praticable")
	ch.player.global_position = Vector3(-28.0, 0.1, 20.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(ch.zone_id == "village", "Devant la porte, dans le village")
	ch.player.global_position = Vector3(-31.5, 0.1, 20.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(ch.zone_id == "gardien", "Entrée dans la maison du Gardien par la porte")
	var mg: MaisonGardien = ch.maison
	_check(mg != null and mg.registre != null and mg.fresque != null, "Registre et fresque dans la maison")
	await _go(mg.registre.global_position + Vector3(0.8, -0.8, 0.0))
	_check(ch.player.current_target == mg.registre, "Le registre est à portée")
	mg.registre.interact()
	for k in 600:
		if ch.view.is_open:
			break
		await get_tree().process_frame
	_check(ch.view.is_open, "Vue rapprochée du registre")
	_check(ch.view._extra.visible and ch.view._extra.text == "RÉsaoa mu’éuNaLoé", "Le registre a une ligne de plus (le Gardien)")
	var gfont: Font = ch.view._glyphs.get_theme_font("font")
	_check(gfont.get_string_size(ch.view._glyphs.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ch.view.glyph_size).x <= float(ch.view.VP_SIZE.x), "La ligne du registre tient en entier sur la plaque")
	_check(ch.golem.is_watching(), "Pendant la lecture, le Gardien se tourne vers sa maison")
	ch.view.close()
	await _wait_idle()
	_check("registre" in ch.carnet.heard_tav and "registre" in ch.carnet.read, "Le registre est noté dans le carnet (version de Tav)")
	_check(GameState.flags.get("tav_registre", false), "Tav : « Ce ne sont que des noms. »")
	_check(not ch.golem.is_watching(), "Registre refermé : le Gardien reprend sa ronde")
	await _go(mg.fresque.global_position + Vector3(0.3, -0.9, 0.0))
	_check(ch.player.current_target == mg.fresque, "La fresque est à portée")
	mg.fresque.interact()
	for k in 600:
		if ch.view.is_open:
			break
		await get_tree().process_frame
	_check(ch.view.is_open, "Vue rapprochée de la fresque")
	ch.view.close()
	await _wait_idle()
	_check(not ("tal" in ch.carnet.known_words), "La fresque gelée n'apprend pas encore les mots")
	var pb: EchoStatue = ch.echos.get("pecheur_barque")
	var pb_edge: Vector3 = pb.global_position.lerp(Vector3(4.0, pb.global_position.y, 80.0), 0.8 / 2.5) if pb else Vector3.ZERO
	_check(pb != null and ch.banquise.is_safe(Vector3(pb_edge.x, 0.1, pb_edge.z)) and pb.global_position.distance_to(pb_edge) < 1.8, "Écho du pêcheur dans sa barque, à portée depuis la glace sûre")
	_check(not ch.echos.has("gardien") and ch.echos.has("vieil_homme") and not ch.echos.has("rameuse"), "Statues d'écho du village en place (plus de Gardien ni de rameuse)")
	# L'âtre : Aël y confie sa flamme ; feu bleu, toutes les flammes rallumées.
	_check(mg.hearth != null and mg.hearth.global_position.x < -36.0, "L'âtre est contre le mur ouest")
	ch.flames = 1
	ch.flames_hud.set_flames(1)
	await mg.offer_flame()
	_check(ch.flames == 5 and mg.fire_lit and GameState.flags.get("atre_allume", false), "L'âtre : feu bleu, toutes les flammes rallumées")
	_check(not ch.busy and ch.player.can_move and ch.player._heart.visible, "La flamme revient dans la poitrine d'Aël")
	# Une petite flamme bleue cachée : une flamme de plus, une seule fois.
	var hab: Habillage = ch.get_node("Habillage")
	_check(hab.lueurs.size() >= 2 and hab.lueurs.size() <= 3, "Deux ou trois petites flammes bleues cachées")
	var lu: Lueur = hab.lueurs[1]
	var back_pos: Vector3 = ch.player.global_position
	ch.flames = 4
	ch.flames_hud.set_flames(4)
	ch.player.global_position = Vector3(lu.position.x + 1.0, 0.1, lu.position.z)
	for k in 4:
		await get_tree().process_frame
	_check(ch.flames == 5 and GameState.flags.get("lueur_" + lu.id, false), "Petite flamme bleue ramassée : une flamme de plus")
	ch.player.global_position = back_pos
	await get_tree().process_frame
	await get_tree().process_frame

	print("[test] Le Gardien corrompu (A4)…")
	golem.regrow()
	_check(golem != null and golem.spikes_left() == 14, "Le golem de glace erre, couvert de pics")
	golem.set_process(false)
	golem.set_physics_process(true)
	ch.flames = 5
	var gp: Vector3 = golem.global_position
	for k in 40:
		ch.player.global_position = Vector3(gp.x + golem.body_radius + 1.2, 0.1, gp.z)
		await get_tree().physics_frame
	_check(golem.freeze > 0.1 and ch.player.speed_mult < 1.0, "Près de lui, l'Âme gèle et ralentit")
	var gf: int = ch.failures
	waited = 0
	while ch.failures == gf and waited < 600:
		waited += 1
		ch.player.global_position = Vector3(gp.x + golem.body_radius + 0.6, 0.1, gp.z)
		await get_tree().physics_frame
	_check(ch.failures == gf + 1, "Gel complet plusieurs fois : l'Âme s'éteint")
	await _wait_idle()
	gf = ch.failures
	ch.player.global_position = Vector3(gp.x + 0.5, 0.1, gp.z)
	for k in 5:
		await get_tree().physics_frame
	_check(ch.flames == 2 and ch.failures == gf, "S'il touche l'Âme : 3 flammes de moins")
	ch._invincible = 0.0
	for k in 5:
		await get_tree().physics_frame
	_check(ch.failures == gf + 1, "Un deuxième coup : l'Âme s'éteint")
	await _wait_idle()
	golem.set_physics_process(false)
	golem.freeze = 0.0
	golem._frost_vis = 0.0
	golem._apply_freeze()
	golem.regrow()
	for k in 8:
		golem._shed()
	_check(golem.spikes_left() == 6, "Il perd ses pics")
	golem._food = golem._nearest_food()
	golem.eating = true
	golem._eat_timer = 0.05
	golem.set_process(true)
	for k in 5:
		await get_tree().process_frame
	_check(golem.spikes_left() == 14 and not golem.eating, "Il mange un bloc de glace : ses pics repoussent")
	golem.running = true
	golem._run_t = 3.0
	var lure_food: Dictionary = golem._foods[1]
	lure_food["node"].visible = true
	golem.lure(lure_food)
	_check(golem._food == lure_food, "Faire craquer la glace détourne le Gardien")
	golem._food = {}
	golem._stop_run()

	print("[test] La traque du Gardien…")
	golem.set_physics_process(false)        # pas de gel pendant ces tests
	golem.set_process(true)
	golem._armed.fill(false)
	golem._listen_cd = 999.0               # pas de pause d'écoute pendant ces mesures
	while golem.is_screaming():             # le cri de l'appât finit d'abord
		await get_tree().process_frame
	golem.position = Vector3(-14.0, 0.1, 31.0)
	ch.player.global_position = Vector3(-2.0, 0.1, 31.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(ch.zone_id == "village", "L'Âme dans le village")
	var g0: Vector3 = golem.position
	await _wait(0.5)
	var moved := golem.position.distance_to(g0)
	print("    (marche : %.2f m en 0,5 s)" % moved)
	_check(golem.position.x > g0.x and moved > 0.6 and moved < 2.6 * 0.5 + 0.3 and not golem.running, "Il marche vers l'Âme, moins vite que l'Âme")
	# Point sensible : le seuil de sa maison. Il rugit (figé), puis court.
	golem._armed.fill(true)
	golem.position = Vector3(-16.0, 0.1, 20.0)
	ch.player.global_position = Vector3(-24.5, 0.1, 22.5)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(golem.is_screaming() and golem._charge_after, "L'Âme près du seuil de sa maison : il rugit")
	var gs: Vector3 = golem.position
	var gr: float = golem.rotation.y
	await _wait(0.4)
	_check(golem.position == gs and golem.rotation.y == gr, "Pendant le cri, il reste figé (ni pas, ni rotation)")
	waited = 0
	while not golem.running and waited < 900:
		waited += 1
		await get_tree().process_frame
	_check(golem.running, "Après le cri, il court")
	var g1: Vector3 = golem.position
	await _wait(0.3)
	_check(golem.position.distance_to(g1) > 2.6 * 0.3 + 0.2, "Il court plus vite qu'il ne marche")
	# L'Âme s'éloigne à plus de 15 m : il renonce.
	ch.player.global_position = golem.position + Vector3(16.5, 0, 0) if golem.position.x < -3.0 else golem.position + Vector3(0, 0, 16.5)
	await _wait(0.1)
	_check(not golem.running, "L'Âme loin : il arrête de courir")
	# Hors du village, il ne la suit pas.
	golem.position = Vector3(11.0, 0.1, 20.0)
	ch.player.global_position = Vector3(20.0, 0.1, 20.0)
	await _wait(0.6)
	_check(ch.zone_id == "port" and golem.position.x <= 13.01, "Il ne sort jamais du village")
	# Dans la maison, l'Âme est à l'abri : il s'arrête au seuil.
	golem.position = Vector3(-23.0, 0.1, 20.0)
	ch.player.global_position = Vector3(-33.0, 0.1, 20.0)
	await _wait(2.5)
	_check(ch.zone_id == "gardien" and golem.position.x >= -28.3 and golem.position.distance_to(golem._threshold) < 1.0, "L'Âme dans la maison : il s'arrête au seuil")
	# Pendant un écho (scène en cours), il ne bouge plus.
	ch.player.global_position = Vector3(-10.0, 0.1, 31.0)
	await get_tree().process_frame
	ch.busy = true
	var gb: Vector3 = golem.position
	await _wait(0.4)
	_check(golem.position == gb, "Pendant un écho, il attend")
	ch.busy = false
	# Les vraies animations de l'autrice (marche, course, recherche).
	_check(golem._gaits.size() == 3, "Animations de marche, de course et de recherche")
	golem.position = Vector3(-20.0, 0.1, 31.0)
	await _wait(0.4)
	_check(golem._anim.current_animation == "marche" and absf(golem._anim.speed_scale - golem.WALK_SPEED / float(golem._gaits["marche"]["vitesse"])) < 0.05, "Il marche avec son animation, à la bonne cadence")
	# Il s'arrête et écoute, en silence, puis cherche en regardant autour de lui.
	golem._listen_cd = 0.01
	await _wait(0.2)
	var gl: Vector3 = golem.position
	_check(golem.mode == GolemGardien.Mode.LISTEN, "Il s'arrête et écoute")
	await _wait(0.5)
	_check(golem.position == gl, "Pendant qu'il écoute, il ne bouge pas")
	waited = 0
	while golem.mode != GolemGardien.Mode.SEARCH and waited < 900:
		waited += 1
		await get_tree().process_frame
	await _wait(0.2)
	_check(golem.mode == GolemGardien.Mode.SEARCH and golem._anim.current_animation == "marche_regard", "Puis il cherche (marche en regardant autour)")
	golem._listen_cd = 999.0
	# Se cacher derrière une ruine : il va là où il l'a vue, puis cherche.
	golem._set_mode(GolemGardien.Mode.HUNT)
	golem.position = Vector3(-2.5, 0.1, 24.2)
	ch.player.global_position = Vector3(-2.5, 0.1, 31.0)
	await _wait(0.2)
	_check(golem.sees, "Il voit l'Âme à découvert")
	ch.player.global_position = Vector3(9.5, 0.1, 24.2)
	golem._last_seen = Vector3(9.5, 0.1, 24.2)
	golem.position = Vector3(-2.5, 0.1, 24.2)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not golem.sees and golem.mode == GolemGardien.Mode.GO_LAST, "Derrière une ruine : il ne voit plus l'Âme, il va là où il a vu l'Âme")
	ch.player.global_position = Vector3(-2.5, 0.1, 30.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(golem.is_screaming() and golem.mode == GolemGardien.Mode.HUNT, "Il retrouve l'Âme : il rugit")
	while golem.is_screaming():
		await get_tree().process_frame
	# L'attaque : à quelques mètres, un coup de griffe (3 flammes), ancré au sol.
	ch.flames = 5
	ch.flames_hud.set_flames(5)
	ch._invincible = 0.0
	golem._recover_t = 0.0
	golem._set_mode(GolemGardien.Mode.HUNT)
	golem.position = Vector3(-8.0, 0.1, 31.5)
	golem.rotation.y = PI / 2.0
	ch.player.global_position = Vector3(-4.6, 0.1, 31.5)
	waited = 0
	while not golem.is_attacking() and waited < 600:
		waited += 1
		await get_tree().process_frame
	_check(golem.is_attacking(), "Tout près, il attaque")
	var ga: Vector3 = golem.position
	waited = 0
	while golem.is_attacking() and ch.flames == 5 and waited < 900:
		waited += 1
		await get_tree().process_frame
	_check(ch.flames == 2 and ch.last_hurt == "gardien", "Le coup de griffe : 3 flammes de moins")
	_check(golem.position == ga, "Pendant l'attaque, il reste ancré au sol")
	while golem.is_attacking():
		await get_tree().process_frame
	_check(golem._recover_t > 0.0, "Après le coup, il se fige un moment (le temps de fuir)")
	_check(golem.dark > 0.3, "Il traque : les bords de l'écran s'assombrissent")
	ch.player.global_position = Vector3(-4.0, 0.1, 36.0)
	await _wait_idle()
	ch.flames = 5
	ch.flames_hud.set_flames(5)
	# Givre à l'écran : seulement de près.
	golem.set_process(false)
	golem.set_physics_process(true)
	golem._frost_vis = 0.0
	golem.freeze = 0.0
	ch.player.global_position = golem.position + Vector3(14.0, 0, 0)
	await _wait(0.5)
	_check(golem._frost_vis < 0.01, "Loin de lui : pas de givre à l'écran")
	ch.player.global_position = golem.position + Vector3(5.5, 0, 0)
	await _wait(1.5)
	_check(golem._frost_vis > 0.2 and golem.freeze < 0.01, "Près de lui : le givre monte sur les bords")
	golem.set_physics_process(false)
	golem._frost_vis = 0.0
	golem._apply_freeze()
	golem.set_process(true)
	# Trois erreurs au port : furieux, il franchit les filets et éteint tout.
	ch.flames = 5
	ch.flames_hud.set_flames(5)
	ch._invincible = 0.0
	golem._recover_t = 0.0
	golem._set_mode(GolemGardien.Mode.WANDER)
	golem.position = Vector3(9.0, 0.1, 20.0)
	ch.player.global_position = Vector3(19.5, 0.1, 20.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(ch.zone_id == "port", "L'Âme au port")
	var fr0: int = ch.failures
	var revived_kinds: Array = []
	ch.revived.connect(func(k: String): revived_kinds.append(k), CONNECT_ONE_SHOT)
	golem.charge_port()
	_check(golem.charging and golem.is_screaming(), "Charge du port : il rugit, puis s'élance")
	waited = 0
	while ch.failures == fr0 and waited < 2000:
		waited += 1
		await get_tree().process_frame
	_check(ch.failures == fr0 + 1 and ch.last_hurt == "gardien_furieux", "Il franchit les filets et éteint toutes les flammes d'un coup")
	_check(golem.position.x > 13.5 and not golem.charging, "Il reste près de la barrière du port")
	await _wait_idle()
	var fresque_front: Vector3 = mg.fresque.global_position + Vector3(0, 0, 1.3)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(ch.zone_id == "gardien" and Vector2(ch.player.global_position.x - fresque_front.x, ch.player.global_position.z - fresque_front.z).length() < 0.5, "L'Âme revient devant la fresque de la maison du Gardien")
	_check(revived_kinds == ["gardien_furieux"], "Signal « revived » pour le port")
	waited = 0
	while golem.position.x > 13.0 and waited < 2000:
		waited += 1
		await get_tree().process_frame
	_check(golem.position.x <= 13.0, "Puis il rentre au village")
	golem._recover_t = 0.0
	ch.player.global_position = Vector3(-10.0, 0.1, 31.0)
	await get_tree().process_frame
	# Première entrée dans le village : plan d'arrivée.
	print("[test] Arrivée dans le village…")
	GameState.flags.erase("village_vu")
	golem.position = Vector3(-14.0, 0.1, 24.0)
	await ch._village_intro()
	_check(GameState.flags.get("village_vu", false) and "golem.rugissement" in ch.sfx.played, "Arrivée : silence, puis le rugissement")
	_check(ch.music_path == ch.VILLAGE_MUSIC and ch.cam_focus == null and ch.player.can_move, "Puis la musique du village, et l'Âme repart")
	golem.set_process(false)
	_check(ch.get_node("Habillage").ruins.size() >= 5, "Ruines dans le village")
	# Retour dans la maison (la suite des tests y sauvegarde la partie).
	ch.player.global_position = Vector3(-31.5, 0.1, 20.0)
	for k in 3:
		await get_tree().process_frame

	print("[test] Port et cloches (1.3)…")
	await _go(Vector3(17, 0.1, 20))
	await _wait(0.5)
	_check(ch.zone_id == "port", "Entrée au port")
	_check(ch.is_walkable(Vector3(46, 0.1, 10)), "On marche sur la glace claire du bassin")
	var port: Port = ch.port
	_check(port.bells.size() == 3 and port.stele != null, "Le beffroi a ses trois cloches, la stèle est là")
	await _wait(3.0)
	_check(ch.wind.volume_db < -40.0, "Pas de vent au port, seulement les vagues")
	await _go(Vector3(34.4, 0.1, 9.9))
	for i in [2, 0, 1]:
		port.ring(i)
	_check(port.porte.crack_count() == 6, "Deux fissures sur la plaque à chaque coup")
	await _until(func(): return not port.locked)
	await _wait_idle()
	_check(port.porte.crack_count() == 0 and not port.porte.open and port.errors == 1, "Avant le flash, l'ordre ne marche pas : le gel répare la plaque")
	_check("port.gardien_lointain" in ch.sfx.played, "Le Gardien répond aux cloches depuis le village")
	_check(GameState.flags.get("cloches_tot_dit", false), "Tav : « Ce n'est pas l'heure. »")
	GameState.flags["ordre_cloches"] = true
	for i in [0, 2, 1]:
		port.ring(i)
	await _until(func(): return not port.locked)
	await _wait_idle()
	_check(not port.porte.open and port.errors == 2, "Mauvais ordre après le flash : deuxième erreur d'affilée")
	for i in [1, 0, 2]:
		port.ring(i)
	await _until(func(): return not port.locked)
	_check(ch.golem.charging, "Troisième erreur d'affilée : le Gardien perd patience et charge")
	ch.golem._end_charge()
	ch.revived.emit("gardien_furieux")
	_check(port.errors == 0, "Après la mort d'Aël, le compte des erreurs repart à zéro")
	await _wait_idle()
	for i in [2, 0, 1]:
		port.ring(i)
	await _until(func(): return not port.locked)
	await _wait_idle()
	_check(port.porte.open and port.errors == 0, "Soleil, mer, Vertu : la plaque tombe en pont")
	_check(not is_instance_valid(port.porte._gap_body), "On peut traverser la rivière")
	_check(GameState.flags.get("porte_ouverte", false), "Porte ouverte enregistrée")
	await _go(Vector3(26.4, 0.1, -3.4))
	await _until(func(): return GameState.flags.get("tav_vers_noeud", false))
	_check(ch.zone_id == "porte" and GameState.flags.get("tav_vers_noeud", false), "Derrière la porte : « Par là. Le Nœud t'attend. »")
	await _until(func(): return port.porte._beyond == "attend" or ch.epaves.rongeur == null)
	_check(port.porte._beyond == "attend", "Le rongeur regarde la fissure, puis part vers la grève")
	await _go(Vector3(32, 0.1, -10))
	await _wait(0.3)
	_check(GameState.flags.get("tav_vers_greve", false) and port.porte._beyond == "fini", "Suivre le rongeur vers la grève : Tav soupire")
	await _wait_idle()
	await _test_greve()
	print("[test] Jetée d'Ilo (1.3.1)…")
	var jetee: Jetee = ch.jetee
	await _go(Vector3(41, 0.1, 20))
	_check(ch.zone_id == "jetee", "Entrée sur la jetée")
	_check(not jetee.crab_seen, "L'ombre du crabe attend qu'Aël avance")
	await _go(Vector3(52, 0.1, 20))
	await _until(func(): return jetee.crab_seen and not ch.busy)
	await _wait_idle()
	_check(GameState.flags.get("crabe_jetee_vu", false) and not jetee.crab_shadow.visible, "L'ombre du crabe passe sous la glace, puis disparaît")
	_check(is_instance_valid(jetee._breach_body), "La brèche barre le chemin")
	await _go(Vector3(26, 0.1, 20))
	jetee._on_plank(null)
	_check(jetee.plank_placed, "La planche est poussée en travers du chemin")
	await _until(func(): return jetee.plank_broken)
	_check(not is_instance_valid(jetee._breach_body) and GameState.flags.get("breche_comblee", false), "La boule comble la brèche : un pont")
	_check(jetee.plank_broken and jetee.ilo_spot.enabled, "La planche s'est fendue ; Ilo est à portée")
	_check(not jetee.barque_spot.enabled, "Avant le flash, la barque ne se fouille pas")
	GameState.flags["flash_ilo"] = true
	jetee.refresh()
	_check(jetee.barque_spot.enabled, "Après le flash, la barque se fouille")
	jetee._on_barque(null)
	await _until(func(): return ch.view.is_open)
	_check(ch.view.is_open, "Vue rapprochée de l'inscription de la barque")
	ch.view.close()
	await _wait_idle()
	_check("piece_alkka" in GameState.items, "La pièce d'Alkka est trouvée")
	_check(ch.carnet.tabs.get_tab_count() == 3 and ch.carnet.tabs.get_tab_title(2) == "Objets", "Le carnet a un onglet « Objets »")
	_check("Pièce d'Alkka" in ch.carnet.plain_text(), "La pièce d'Alkka est dans l'onglet « Objets »")
	GameState.flags.erase("flash_ilo")

	print("[test] Flash d'Ilo (1.3.2)…")
	var flash: FlashIlo = ch.port.flash
	var golem_proc: bool = ch.golem.is_processing()
	var golem_phys: bool = ch.golem.is_physics_processing()
	await _go(Vector3(62.2, 0.1, 20.4))
	_check(jetee.ilo_spot.enabled, "La main d'Ilo se touche")
	flash.start()
	await _until(func(): return flash.step == "course" and not ch.busy)
	_check(ch.in_flash and flash.active, "Le souvenir commence")
	_check(not ch.is_walkable(Vector3(26, 0.1, 0)) and not ch.is_walkable(Vector3(46, 0.1, 10)), "Pendant le souvenir : ni rivière ni bassin")
	_check(ch.is_walkable(Vector3(20, 0.1, 20)), "Pendant le souvenir : on marche dans le port")
	_check(not ch.golem.visible and not jetee.ilo_spot.is_visible_in_tree(), "Le golem et la statue d'Ilo n'existent pas encore")
	_check(flash.stranger.position.x < 36.8, "L'étranger s'éloigne vers le village")
	var door := Vector3(-28.9, 0.1, 20.0)
	flash._route_i = 99
	flash.ilo.position = door
	await _go(door + Vector3(3.0, 0, 0))
	await _until(func(): return not flash.active and not ch.busy)
	await _wait_idle()
	_check(not ch.in_flash, "Retour au présent")
	_check(ch.carnet.knows("tal") and ch.carnet.knows("aR") and ch.carnet.knows("mau"), "Le Gardien montre la fresque : soleil, mer, Vertu")
	_check(GameState.flags.get("ordre_cloches", false) and GameState.flags.get("flash_ilo", false), "L'ordre des cloches est appris")
	_check(ch.golem.visible and Vector2(ch.golem.global_position.x - door.x, ch.golem.global_position.z - door.z).length() < 1.5, "Le golem se dresse à la place du Gardien")
	_check(not jetee.ilo_spot.enabled, "Le souvenir ne se rejoue pas")
	_check("flash_ilo.sortie" in ch.sfx.played, "Son du retour au présent")
	await _wait(3.2)
	ch.golem.set_process(golem_proc)
	ch.golem.set_physics_process(golem_phys)

	await _go(Vector3(-31.6, 0.1, 20))      # retour chez le Gardien (la suite du test en part)
	await _wait(0.5)

	print("[test] Pause…")
	ch.pause_menu.open()
	_check(get_tree().paused and ch.pause_menu.is_open(), "Pause ouverte : le jeu est figé")
	ch.pause_menu._show_options()
	await get_tree().process_frame
	_check(ch.pause_menu._options != null, "Options depuis la pause")
	ch.pause_menu.close()
	_check(not get_tree().paused, "Pause refermée")
	# Sauvegarde manuelle : interdite près du Gardien, possible dans sa maison.
	var house_pos: Vector3 = ch.player.global_position
	ch.player.global_position = ch.golem.global_position + Vector3(4, 0.1, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	ch.pause_menu.open()
	_check(ch.pause_menu._save_btn.disabled and ch.pause_menu._reason.text != "", "Pas de sauvegarde près du Gardien")
	ch.pause_menu.close()
	ch.player.global_position = house_pos
	await get_tree().process_frame
	await get_tree().process_frame
	var shown0: int = ch.save_indicator.shown
	ch.pause_menu.open()
	_check(not ch.pause_menu._save_btn.disabled, "« Sauvegarder » dans le menu pause")
	ch.pause_menu._save()
	ch.pause_menu.close()
	var sd = JSON.parse_string(FileAccess.get_file_as_string(GameState.slot_path(GameState.slot)))
	_check(sd is Dictionary and (sd.get("position", []) as Array).size() == 2, "La position de l'Âme est sauvegardée")
	_check(ch.save_indicator.shown == shown0 + 1 and ch.save_indicator.is_showing(), "Le diamant de sauvegarde s'affiche")

	print("[test] Carnet…")
	ch.toggle_carnet()
	await get_tree().process_frame
	_check(ch.carnet.visible and not ch.player.can_move, "Carnet ouvert")
	_check(ch.carnet_button.visible, "Bouton du carnet à l'écran")
	_check(ch.carnet.map.visited.size() == Textes.rivage()["sous_zones"].size(), "Carte : tous les lieux visités")
	ch.carnet.tabs.current_tab = 1
	await get_tree().process_frame
	_check(ch.carnet.map.visible, "Onglet de la carte")
	ch.toggle_carnet()
	await get_tree().process_frame
	_check(not ch.carnet.visible and ch.player.can_move, "Carnet fermé")

	print("[test] Tav fredonne…")
	await _wait_idle()
	ch._hum_timer = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	_check("tav.fredonne" in ch.sfx.played and ch._hum_timer > 100.0, "Tav fredonne, puis attend plusieurs minutes")

	print("[test] Chargement de la sauvegarde…")
	GameState.flags["test"] = true
	GameState.save()
	ch.stop_audio()
	ch.queue_free()
	await get_tree().process_frame
	GameState.reset()
	_check(GameState.load_save(), "Sauvegarde relue")
	var info := GameState.slot_info(2)
	_check(info.get("existe", false) and info.get("zone", "") == "gardien" and str(info.get("date", "")) != "", "Emplacement 2 : zone et date enregistrées")
	_check(not GameState.slot_info(3).get("existe", true), "Emplacement 3 vide")
	_check(GameState.zone == "gardien" and GameState.flags.get("test", false), "Sauvegarde complète")
	ch = load("res://scenes/chapitre1.tscn").instantiate()
	add_child(ch)
	await _wait_idle()
	_check(ch.zone_id == "gardien", "Reprise dans la maison du Gardien")
	_check(ch.player.can_move, "L'Âme peut bouger après la reprise")

	GameState.delete_save()
	ch.stop_audio()
	await get_tree().create_timer(0.3, true, false, true).timeout
	ch.queue_free()
	await get_tree().create_timer(0.3, true, false, true).timeout
	if failed:
		printerr("[test] ÉCHEC")
		get_tree().quit(1)
	else:
		print("[test] OK : fondations du chapitre 1")
		get_tree().quit(0)


## Grève collante (1.4) et phare (1.4.1).
func _test_greve() -> void:
	print("[test] Grève collante (1.4)…")
	var g: Greve = ch.greve
	var r: Rongeur = ch.epaves.rongeur
	_check(g != null and g.path.size() > 10 and g.length > 60.0, "Le chemin du rongeur est chargé")
	_check(ch.zone_id == "greve", "Sur la grève")
	await _until(func(): return g.rongeur_mode == "guide")
	_check(str(r.get_meta("en_balade", "")) == "greve" and g.nearest(r.position)[1] < 0.6, "Le rongeur rejoint son chemin")
	g.interval = 2.0                  # la cloche sonne plus vite pendant le test
	g.crab_slow *= 3.0
	for b in g.boules:            # les boules attendent (on les teste à part)
		b.reset()
		b.set_process(false)
	# Hors des traces : l'Âme ralentit, puis repart sur les traces.
	var collant: float = g.collant_s
	g.collant_s = 40.0             # (test : on a le temps de regarder)
	await _go(Vector3(45, 0.1, -9))
	await _physics(6)
	_check(g.stick > 0.1 and ch.player.speed_mult < 0.95, "Hors des traces, les grains collent : l'Âme ralentit")
	_check(g.save_blocked() != "", "Pas de sauvegarde dans les grains")
	await _go(g._point_at(0.0))
	await _physics(150)
	_check(g.stick < 0.05 and ch.player.speed_mult > 0.97, "De retour sur les traces, l'Âme repart normalement")
	g.collant_s = collant
	# Trop longtemps hors des traces : le gel prend l'Âme sur place.
	await _go(Vector3(45, 0.1, -9))
	await _until(func(): return ch.busy)
	_check(ch.last_hurt == "gel", "Le gel sur place : c'est la mort")
	await _wait_idle()
	_check(ch.zone_id == "greve" and ch.player.global_position.distance_to(g._point_at(0.0)) < 3.0, "Retour au début de la grève")
	_check(ch.flames == ch.flames_hud.max_flames and g.stick == 0.0, "Flammes rallumées, grains oubliés")
	# Suivre le rongeur : il avance devant l'Âme et laisse des traces.
	await _until(func(): return g.rongeur_mode == "guide")
	var guard := 0
	while g.rongeur_s < 30.0 and guard < 3000:
		guard += 1
		ch.player.global_position = g._point_at(maxf(0.0, g.rongeur_s - 2.0)) + Vector3(0, 0.1, 0)
		await get_tree().physics_frame
	_check(g.revealed_hi >= 29.0 and g.print_count() > 50, "Le rongeur avance et laisse des traces fraîches")
	_check(g.on_tracks(g._point_at(20.0)) and not g.on_tracks(g._point_at(45.0)), "Les traces s'arrêtent où le rongeur n'est pas encore allé")
	_check(g.on_tracks(g.old_path[8]) and g.old_path.back().distance_to(g.path.back()) > 8.0, "Les anciennes traces givrées mènent à une impasse")
	# Le vent efface les traces si l'on attend trop.
	var prints: int = g.print_count()
	var gusts0: int = g.gusts
	g.wind_t = g.vent_s - 0.05
	await _wait(0.3)
	_check(g.gusts == gusts0 + 1 and g.print_count() < prints and "greve.rafale" in ch.sfx.played, "Coup de vent : les traces s'effacent")
	_check(g.on_tracks(ch.player.global_position), "… sauf sous l'Âme")
	await _until(func(): return g.rongeur_mode == "guide")
	_check(r.position.distance_to(ch.player.global_position) < 3.5, "Le rongeur revient remontrer le chemin")
	# Une boule de neige.
	var b0: BouleNeige = g.boules[0]
	b0.set_process(true)
	await _until(func(): return b0.active() and b0.radius > 0.5)
	var f0: int = ch.flames
	await _go(b0.global_position)
	await _wait(0.1)
	_check(ch.flames < f0, "Une boule de neige dévale les dunes et touche l'Âme")
	b0.set_process(false)
	b0.reset()
	ch.gain_flame(5)
	await _wait(1.5)
	# La petite flamme bleue, loin du chemin.
	_check(g.lueur != null and not g.lueur.taken, "Une petite flamme bleue au milieu des grains")
	await _go(g.lueur.global_position)
	await _wait(0.2)
	_check(GameState.flags.get("lueur_greve", false), "On peut aller la chercher")
	_check(ch.get_tree().get_nodes_in_group("interactable").filter(func(n): return n.prompt == "Se cacher").size() >= 4, "Des cachettes sur la grève et à la porte de glace")
	# Jusqu'au phare.
	guard = 0
	while g.rongeur_s < g.length - 0.05 and guard < 5000:
		guard += 1
		ch.player.global_position = g._point_at(maxf(0.0, g.rongeur_s - 2.0)) + Vector3(0, 0.1, 0)
		await get_tree().physics_frame
	_check(g.rongeur_s >= g.length - 0.05, "Le rongeur s'arrête au pied du phare")
	await _go(g.path.back() + Vector3(0.5, 0.1, -0.5))
	await _wait(0.3)
	_check(ch.zone_id == "phare" and g.guide_dir == 1, "Le phare : le rongeur attend au pied")

	print("[test] Le phare (1.4.1)…")
	var ph: Phare = g.phare
	_check(not ph.inside(ch.player.global_position) and ph.current_floor == -1, "Dehors, au pied du phare")
	await _go(ph.at(ph.door_angle, ph.r_in - 1.0, 0, 0.05))
	_check(ph.current_floor == 0 and not ph.floor_roots[1].visible and not ph.floor_roots[2].visible, "L'entrée : les salles du haut sont cachées")
	_check(g.guide_dir == -1, "Au retour, le rongeur repartira devant l'Âme")
	var up: Interactable = ph.stairs.filter(func(s): return s[1] == 0 and s[2])[0][0]
	_check(up.can_interact(), "L'escalier en colimaçon se monte")
	ph.climb(0, true)
	await _wait_idle()
	_check(ph.current_floor == 1 and ch.player.global_position.y > 4.5, "La salle de vie, à l'étage")
	ph._on_journal(null)
	await _until(func(): return ch.view.is_open)
	ch.view.close()
	await _wait_idle()
	_check("journal" in GameState.read and "journal" in GameState.heard_tav, "Le journal : les glyphes et la traduction de Tav dans le carnet")
	_check("Mer calme. Rien à signaler." in ch.carnet.plain_text(), "« Mer calme. Rien à signaler. »")
	ph.climb(1, true)
	await _wait_idle()
	_check(ph.current_floor == 2 and ch.player.global_position.y > 9.5, "Le sommet")
	_check(ph.echo_statue != null and ch.echos.has("gardien_phare"), "Le gardien du phare, figé, avec son écho")
	ph.echo_statue._on_activated(null)
	await _wait_idle()
	_check(GameState.flags.get("echo_gardien_phare", false) and GameState.heard.any(func(h): return "voile" in str(h.get("texte", ""))), "Son écho s'écrit dans « Entendu »")
	_check(not ch.carnet.real_known("journal"), "… sans changer la traduction de Tav")
	ch.flames = 2
	ch.flames_hud.set_flames(2)
	ph.offer_flame()
	await _wait_idle()
	_check(ph.lamp_on and GameState.flags.get("phare_allume", false), "La lampe rallumée par la flamme de l'Âme")
	_check(ch.flames == ch.flames_hud.max_flames, "… qui retrouve toutes ses flammes")
	_check(GameState.flags.get("tav_phare_lampe", false) and GameState.zone == "phare", "« Ne la gaspille pas… » ; point de sauvegarde")
	_check(ch.respawn_at.distance_to(ph.top_spot()) < 0.01, "On reviendra en haut du phare")

	print("[test] La cloche de brume et le crabe…")
	_check(g.crab != null and g.crab.is_home(), "Le crabe est au récif du Nœud")
	ph.bell_started.emit()
	await _wait(0.2)
	_check(g.bell_active and g.strokes == 1 and g.crab.state == "vient", "Premier coup : le crabe rugit au loin et se met en route")
	_check("crabe.rugit_loin" in ch.sfx.played and "phare.cloche_brume" in ch.sfx.played, "Rugissement lointain, cloche de brume")
	_check(g.save_blocked() != "", "Pas de sauvegarde pendant que le crabe rôde")
	await _until(func(): return g.crab.state != "vient")
	_check(g.strokes == 5, "Au 5e coup, il est devant le phare")
	# L'Âme est restée dans le phare : il ne sent rien, il frappe le phare.
	await _until(func(): return g.crab.state == "retour")
	_check(not g.bell_active and "crabe.frappe_phare" in ch.sfx.played, "Il ne sent rien : il frappe le phare, la cloche se tait")
	await _until(func(): return g.crab.is_home())
	_check(g.crab.is_home(), "Il rentre au Nœud")
	# Deuxième fois : l'Âme est dehors, tout près : il sent sa flamme et suit son chemin.
	ph.bell_started.emit()
	ph.climb(2, false)
	await _wait_idle()
	ph.climb(1, false)
	await _wait_idle()
	await _go(g._point_at(g.length - 20.0))
	await _until(func(): return g.crab.state in ["suit", "charge"])
	_check(g.crab.state in ["suit", "charge"], "Il sent la flamme de l'Âme : il hurle et prend son chemin")
	_check(GameState.flags.get("tav_devant_crabe", false), "« Méfie-toi de lui, petite âme… »")
	# L'Âme se cache : il ne sent plus rien.
	var c: Dictionary = g.cachettes[3]
	ch.player.global_position = c["pos"] + Vector3(1.0, 0.0, 0.0)
	g.hide_in(c)
	await _until(func(): return not g._hide_busy)
	_check(not g.hidden.is_empty() and g._hide_black.visible and not ch.player.visible, "Dans la cachette : l'écran est noir, on ne voit que la flamme")
	_check(not ch.player.can_move and g.save_blocked() != "", "L'Âme ne bouge plus")
	await _until(func(): return g.crab.state == "retour")
	_check(g.crab.state == "retour", "Il ne sent plus la flamme : il repart vers le récif")
	await _until(func(): return g.crab.flat_distance(ch.player.global_position) > g.flair_m + 2.0)
	g.leave_hiding()
	await _until(func(): return not g._hide_busy)
	_check(g.hidden.is_empty() and ch.player.can_move and ch.player.visible, "L'Âme sort de la cachette")
	await _wait(0.2)
	_check(g.crab.state == "retour", "Attente suffisante : il continue sa route")
	await _until(func(): return g.crab.is_home())
	# Troisième fois : l'Âme traîne ; le crabe repère sa flamme et fonce.
	await _go(ph.top_spot())
	ph.bell_started.emit()
	ph.climb(2, false)
	await _wait_idle()
	ph.climb(1, false)
	await _wait_idle()
	await _go(ph.at(ph.door_angle, ph.r_out + 1.5, 0, 0.05))
	await _until(func(): return ch.busy)
	_check(g.kills == 1, "Il voit l'Âme : il court, un seul coup suffit")
	await _wait_idle()
	_check(ph.floor_of(ch.player.global_position) == 2, "Retour en haut du phare")
	_check(g.crab.is_home() and not g.bell_active, "Cloche silencieuse, le crabe repart du Nœud")
	_check(g.save_blocked() == "", "On peut de nouveau sauvegarder")
	for b in g.boules:
		b.set_process(true)
	# On redescend, et on quitte la grève par la porte de glace.
	ph.climb(2, false)
	await _wait_idle()
	ph.climb(1, false)
	await _wait_idle()
	await _go(Vector3(26.4, 0.1, -3.4))
	await _wait(0.3)
	_check(ch.zone_id == "porte" and ch.player.speed_mult == 1.0 and ch.respawn_at == Vector3.INF, "De retour à la porte de glace")
	_check(not r.has_meta("en_balade"), "Le rongeur suit de nouveau l'Âme")


func _physics(n: int) -> void:
	for k in n:
		await get_tree().physics_frame


func _go(pos: Vector3) -> void:
	ch.player.global_position = pos
	for k in 3:
		await get_tree().physics_frame
		await get_tree().process_frame


func _wait_idle() -> void:
	var start := Time.get_ticks_msec()
	await get_tree().process_frame
	while ch.busy or ch.ui.busy:
		if Time.get_ticks_msec() - start > TIMEOUT_MS:
			_check(false, "Délai dépassé")
			get_tree().quit(1)
			return
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ✔ ", what)
	else:
		failed = true
		printerr("  ✘ ", what)


## Attend qu'une condition soit vraie (au plus 20 s).
func _until(cond: Callable) -> void:
	var start := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - start > 20000:
			_check(false, "Délai dépassé")
			return
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
