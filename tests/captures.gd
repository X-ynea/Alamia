extends Node
## Captures d'écran du chapitre 1 (rendu de la version Web), pour la CI.
## Dossier de sortie : variable d'environnement SHOTS_DIR.

var out_dir := ""
var ch: Node


func _ready() -> void:
	GameUI.auto_advance = true
	out_dir = OS.get_environment("SHOTS_DIR")
	if out_dir == "":
		out_dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	Engine.time_scale = 4.0
	_run()


func _run() -> void:
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await _wait(0.5)
	await _shot("1-titre")
	title._show_options()
	await _wait(0.4)
	await _shot("1-options")
	title._options.closed.emit()
	await _wait(0.2)
	title._music.stop()
	title._music.stream = null
	title.queue_free()

	GameState.reset()
	GameState.delete_save()
	ch = load("res://scenes/chapitre1.tscn").instantiate()
	add_child(ch)
	await _wait(2.0)
	await _shot("2-reveil")
	while ch.cam_focus == null:
		await get_tree().process_frame
	await _wait(1.6)
	await _shot("2-rencontre")
	while ch.busy or ch.ui.busy:
		await get_tree().process_frame
	# Le golem traque l'Âme : on le fige jusqu'à ses propres captures.
	GameState.flags["village_vu"] = true
	ch.golem.set_process(false)
	ch.golem.set_physics_process(false)
	# Le rongeur et ses traces, puis l'Âme hors des traces (fissures).
	var bq = ch.banquise
	for k in 3:
		var t: Vector3 = bq.path[bq.rongeur.index]
		ch.player.global_position = Vector3(t.x, 0.1, t.z)
		await _wait(1.2)
	await _shot("2-rongeur")
	# L'Âme s'écarte des traces en marchant : les fissures restent derrière.
	var off: Vector3 = ch.player.global_position + Vector3(3.5, 0, 0)
	for k in 4:
		ch.player.global_position = off + Vector3(0.0, 0, -1.3 * k)
		await _wait(0.12)
	await _shot("2-fissures")
	while ch.busy or ch.ui.busy or bq.crack > 0.0:
		await get_tree().process_frame
	# Cimetière d'épaves : le bloc qui se prépare, puis la statue de la pêcheuse.
	var ep = ch.epaves
	ch._place_at_zone("epaves")
	await _wait(1.5)
	await _shot("2-epaves")
	ch.player.global_position = Vector3(-4.2, 0.1, 49.2)
	var guard := 0
	while ep.bloc.state != BlocGriffes.State.STRIKE and ep.bloc.state != BlocGriffes.State.RECOVER and guard < 600:
		guard += 1
		await get_tree().process_frame
	ch.player.global_position = Vector3(-4.2, 0.1, 50.5)
	await _shot("2-bloc")
	while ch.busy or ch.ui.busy:
		await get_tree().process_frame
	ch.player.global_position = ep.echo.global_position + Vector3(1.0, 0.1, 0.4)
	await _wait(0.4)
	ep.echo.interact()
	await _wait(0.6)
	await _shot("2-echo")
	while ch.busy or ch.ui.busy:
		await get_tree().process_frame
	# L'enfant caché : depuis le village, son murmure et le halo.
	ch.player.global_position = Vector3(12.4, 0.1, 8.5)
	await _wait(1.6)
	await _shot("3-murmure")
	for id in ["banquise", "epaves", "village", "gardien", "port", "jetee", "filets", "baie", "recif"]:
		ch._place_at_zone(id)
		await _wait(1.2)
		await _shot("3-" + id)
	# Habillage : la foule figée, une maison, le crabe de glace.
	for v in [["5-foule", Vector3(-7, 0.1, 31)], ["5-maison", Vector3(-17.5, 0.1, 11)],
			["5-port", Vector3(24, 0.1, 14)], ["5-crabe", Vector3(6, 0.1, -44)],
			["6-registre", Vector3(-33.6, 0.1, 20.4)], ["6-fresque", Vector3(-34.0, 0.1, 18.8)], ["6-poteau", Vector3(-18.5, 0.1, 34.5)], ["6-interieur", Vector3(-33.2, 0.1, 21.6)]]:
		ch.player.global_position = v[1]
		await _wait(1.2)
		await _shot(v[0])
	# Le golem du Gardien, vu de près (on le fige le temps de la capture).
	ch.golem.set_physics_process(false)
	ch.player.global_position = ch.golem.global_position + Vector3(3.5, 0.1, 3.0)
	await _wait(1.0)
	await _shot("6-golem")
	# Le Gardien tourné vers sa maison (pendant la lecture du registre), puis la
	# vue rapprochée du registre avec la ligne du Gardien.
	ch.player.global_position = Vector3(-33.4, 0.1, 21.2)
	ch.golem.position = Vector3(-26.0, 0.1, 19.0)      # devant sa maison, pour la capture
	ch.golem.watch(Vector3(-34, 0, 20))
	await _wait(2.5)
	await _shot("6-golem-maison")
	ch.golem.watch(Vector3.INF)
	ch.maison.registre.interact()
	await _wait(0.8)
	await _shot("6-registre-vue")
	ch.view.close()
	while ch.busy or ch.ui.busy:
		await get_tree().process_frame
	# Le corps du Gardien, poitrine ouverte, et ses empreintes vers le golem.
	ch.player.global_position = Vector3(-11.0, 0.1, 12.5)
	await _wait(1.0)
	await _shot("6-gardien-corps")
	# L'âtre contre le mur ouest, la flamme d'Aël qui s'y envole, le feu bleu.
	ch.player.global_position = Vector3(-35.2, 0.1, 21.2)
	await _wait(1.2)
	await _shot("8-atre")
	ch.flames = 2
	ch.flames_hud.set_flames(2)
	ch.maison.offer_flame()
	while ch.maison.flame_orb == null:
		await get_tree().process_frame
	await _wait(0.6)
	await _shot("8-flamme-vol")
	while ch.busy:
		await get_tree().process_frame
	await _wait(0.5)
	await _shot("8-feu-bleu")
	# Une petite flamme bleue, cachée derrière une ruine du village.
	ch.player.global_position = Vector3(3.0, 0.1, 27.8)
	await _wait(1.2)
	await _shot("8-lueur")
	# Arrivée dans le village : le Gardien rugit, vu de près.
	var golem: GolemGardien = ch.golem
	golem.set_process(true)
	GameState.flags.erase("village_vu")
	golem.position = Vector3(-14.0, 0.1, 24.0)
	ch.player.global_position = Vector3(-6.0, 0.1, 33.0)
	await _wait(0.3)
	ch._village_intro()
	while not golem.is_screaming():
		await get_tree().process_frame
	await _wait(0.9)
	await _shot("7-arrivee")
	while ch.busy or ch.ui.busy:
		await get_tree().process_frame
	print("[captures] (arrivée terminée)")
	# Une poursuite : l'Âme près du corps du Gardien, il rugit puis court.
	golem._armed = [true, true]
	golem._recover_t = 0.0
	golem.position = Vector3(-11.0, 0.1, 17.0)
	ch.player.global_position = Vector3(-3.0, 0.1, 12.0)     # à 4 m du corps du Gardien
	var until := Time.get_ticks_msec() + 20000
	while not golem.running and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await _wait(0.5)
	await _shot("7-poursuite")
	golem._stop_run()
	# Il marche vers l'Âme.
	golem._listen_cd = 999.0
	golem._set_mode(GolemGardien.Mode.HUNT)
	golem.position = Vector3(-16.0, 0.1, 30.0)
	ch.player.global_position = Vector3(-5.0, 0.1, 31.0)
	await _wait(1.0)
	await _shot("7-marche")
	# Il cherche, en regardant autour de lui.
	golem._set_mode(GolemGardien.Mode.SEARCH, 30.0)
	await _wait(2.0)
	await _shot("7-recherche")
	# L'attaque, à l'instant de l'impact, puis le HUD à 2 flammes.
	ch.flames = 5
	ch.flames_hud.set_flames(5)
	golem._recover_t = 0.0
	golem._set_mode(GolemGardien.Mode.HUNT)
	golem.position = Vector3(-12.0, 0.1, 31.5)
	golem.rotation.y = PI / 2.0
	ch.player.global_position = Vector3(-8.4, 0.1, 31.5)
	var until2 := Time.get_ticks_msec() + 20000
	while not golem.is_attacking() and Time.get_ticks_msec() < until2:
		await get_tree().process_frame
	while golem.is_attacking() and golem._attack_t < 1.15 and Time.get_ticks_msec() < until2:
		await get_tree().process_frame
	await _shot("7-attaque")
	await _wait(1.0)
	await _shot("7-coup")
	golem.set_process(false)
	while ch.busy or ch.ui.busy:
		await get_tree().process_frame
	ch.flames = 5
	ch.flames_hud.set_flames(5)
	# Le givre sur les bords de l'écran, tout près de lui.
	golem.set_process(false)
	golem._stand()
	ch.player.global_position = golem.position + Vector3(4.2, 0, 1.5)
	golem.set_physics_process(true)
	await _wait(2.0)
	await _shot("7-givre")
	golem.set_physics_process(false)
	golem._frost_vis = 0.0
	golem.freeze = 0.0
	golem._apply_freeze()
	# Les ruines et les bords du village.
	for v in [["7-ruines", Vector3(-18.0, 0.1, 30.0)], ["7-ruines-est", Vector3(4.0, 0.1, 17.0)],
			["7-bord-epaves", Vector3(-6.0, 0.1, 34.0)], ["7-bord-port", Vector3(11.5, 0.1, 20.0)]]:
		ch.player.global_position = v[1]
		await _wait(1.2)
		await _shot(v[0])
	ch.pause_menu.open()
	await get_tree().create_timer(0.3, true, false, true).timeout
	await _shot("4-pause")
	ch.pause_menu.close()
	# Sauvegarde manuelle depuis la maison du Gardien : le diamant en bas à droite.
	ch.player.global_position = Vector3(-33.0, 0.1, 18.5)
	await _wait(0.3)
	ch.pause_menu.open()
	ch.pause_menu._save()
	await get_tree().create_timer(0.4, true, false, true).timeout
	await _shot("4-pause-sauvegarde")
	ch.pause_menu.close()
	await _wait(0.3)
	await _shot("4-sauvegarde")
	ch.toggle_carnet()
	ch.carnet.tabs.current_tab = 1
	await _wait(0.5)
	await _shot("4-carte")
	ch.toggle_carnet()
	# Aël animé, de près : au repos, puis deux morts.
	ch.player.global_position = Vector3(-3.0, 0.1, 33.0)
	ch.cam_zoom = 5.0
	await _wait(1.5)
	await _shot("9-ael")
	for m in [["9-mort-gardien", "gardien"], ["9-mort-gel", "gel"]]:
		ch.player.play_death(m[1])
		await _wait(2.4)
		await _shot(m[0])
		await _wait(1.5)
		ch.player.revive()
		await _wait(0.6)
	ch.cam_zoom = 14.0
	GameState.delete_save()
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("[captures] ", name)
