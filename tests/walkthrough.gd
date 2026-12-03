extends SceneTree
## Test automatique : joue tout le prototype du Rivage gelé, sans écran.
## Lancé par la CI : godot --headless --script res://tests/walkthrough.gd
## Sort avec le code 0 si tout s'est bien passé, 1 sinon.

const TIMEOUT_MS := 120000

var main: Node
var failed := false


func _initialize() -> void:
	Engine.time_scale = 8.0  # accélère dialogues, fondus et animations
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func _run() -> void:
	print("[test] Intro…")
	await _wait_idle()
	_check(main.player.can_move, "Aël peut bouger après l'intro")
	_check(main.music != null and main.music.playing, "Le thème principal joue")
	_check(main.wind != null and main.wind.playing, "Le vent glacé joue par-dessus")

	print("[test] Inscriptions avant le flash…")
	await _read("stele")
	_check(main.carnet.read.has("stele"), "Stèle notée dans le carnet")
	_check(main.carnet.heard_tav.has("stele"), "Tav a lu la stèle")
	await _read("registre")
	_check(main.carnet.heard_tav.has("registre"), "Tav a lu le registre")
	_check(not main.carnet.real_known("registre"), "Vraie traduction du registre encore inconnue")
	_check(main.carnet.knows("tal") == false, "Aucun mot connu avant le flash")

	print("[test] Flash d'Ilo…")
	_check(not main.barque_spot.can_interact(), "Barque inactive avant le flash")
	main._on_activated(main.ilo_spot)
	await _wait_idle()
	_check(main.flash_seen, "Flash vu")
	_check(not main.in_past, "Retour au présent après le flash")
	_check(main.barque_spot.can_interact(), "Barque active après le flash")
	_check(main.current_theme == main.music and main.aleph_theme.stream_paused, "Retour au thème principal après le flash")
	_check(not main.waves.playing, "Les vagues du passé se sont tues")
	_check(main.carnet.knows("tal") and main.carnet.knows("aR") and main.carnet.knows("mau"), "Fresque : soleil, mer, Vertu appris")
	_check(main.carnet.tav_contradicted("registre"), "Registre : version de Tav démentie")
	_check(main.carnet.real_known("registre"), "Registre : vraie traduction connue")
	_check(not main.carnet.real_known("socle"), "Socle : vraie traduction pas encore connue")
	_check(not main.carnet.tav_contradicted("stele"), "Stèle : Tav n'a pas menti")

	print("[test] Carnet…")
	main.toggle_carnet()
	await process_frame
	_check(main.carnet.visible and not main.player.can_move, "Carnet ouvert, Aël immobile")
	var txt: String = main.carnet.plain_text()
	_check(txt.contains("Fidèle") and txt.contains("A parlé à l'étranger"), "Carnet : registre, version de Tav et vraie traduction")
	_check(txt.contains("soleil") and txt.contains("Vertu"), "Carnet : mots appris")
	_check(main.carnet._ins_text.text.contains("[s]"), "Carnet : version de Tav barrée")
	main.toggle_carnet()
	await process_frame
	_check(not main.carnet.visible and main.player.can_move, "Carnet fermé, Aël peut bouger")
	await _read("barque")
	_check(not main.carnet.read.has("barque"), "Barque : glyphes seuls, pas dans le carnet")

	print("[test] Barque…")
	main._on_activated(main.barque_spot)
	await _wait_idle()
	_check(main.coin_found, "Pièce d'Alkka trouvée")

	print("[test] Stèle relue (mot « Vertu » connu)…")
	await _read("stele")

	print("[test] Cloches : mauvais ordre…")
	await main._ring(0)
	_check(main.bell_input.is_empty(), "Mauvaise cloche : la séquence repart à zéro")
	_check(not main.puzzle_solved, "Énigme pas résolue après une erreur")

	print("[test] Cloches : bon ordre…")
	for id in main.get_script().BELL_ORDER:
		await main._ring(id)
	await _wait_idle()
	_check(main.puzzle_solved, "Énigme des cloches résolue")
	_check(not is_instance_valid(main.ice_wall), "Mur de glace ouvert")

	await _read("socle")
	_check(main.carnet.heard_tav.has("socle"), "Tav a lu le socle")

	print("[test] Nœud…")
	main._on_activated(main.nexus_spot)
	await _wait_idle()
	_check(main.node_broken, "Nœud brisé")
	_check(main.player.power == 1, "Puissance absorbée")

	await _test_touch()

	# Quelques images de plus pour laisser finir les animations.
	for i in 30:
		await process_frame

	# Fermeture propre : on coupe le son et on laisse le moteur audio le relâcher.
	main.stop_audio()
	await create_timer(0.3, true, false, true).timeout
	main.queue_free()
	await create_timer(0.3, true, false, true).timeout

	if failed:
		printerr("[test] ÉCHEC")
		quit(1)
	else:
		print("[test] OK : prototype joué de bout en bout")
		quit(0)


## Commandes tactiles : on simule des doigts sur l'écran.
func _test_touch() -> void:
	print("[test] Commandes tactiles…")
	var tc := TouchControls.new()
	root.add_child(tc)
	await process_frame
	var size: Vector2 = tc._screen_size()

	# Joystick : un doigt posé à gauche, glissé vers la droite.
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = Vector2(size.x * 0.2, size.y * 0.7)
	tc._input(down)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = down.position + Vector2(200, 0)
	tc._input(drag)
	_check(Input.get_action_strength("move_right") > 0.9, "Joystick vers la droite = aller à droite")
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down").x > 0.9, "Aël reçoit la direction")
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = drag.position
	tc._input(up)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down") == Vector2.ZERO, "Doigt levé = Aël s'arrête")

	# Bouton E : un deuxième doigt sur le bouton.
	var press := InputEventScreenTouch.new()
	press.index = 1
	press.pressed = true
	press.position = tc._button_center()
	tc._input(press)
	await process_frame
	_check(Input.is_action_pressed("interact"), "Bouton tactile = interagir")
	press.pressed = false
	tc._input(press)
	await process_frame
	_check(not Input.is_action_pressed("interact"), "Bouton relâché")
	tc.queue_free()


## Lit une inscription : ouvre la vue rapprochée, la ferme, attend la fin.
func _read(id: String) -> void:
	main._on_activated(_spot("lire:" + id))
	var start := Time.get_ticks_msec()
	while not main.view.is_open:
		if Time.get_ticks_msec() - start > 5000:
			_check(false, "Vue de l'inscription « %s » jamais ouverte" % id)
			return
		await process_frame
	_check(main.view._glyphs.text == str(Inscriptions.entry(id).get("glyphes", "x")), "Glyphes affichés : " + id)
	await process_frame
	main.view.close()
	await _wait_idle()


func _spot(id: String) -> Node:
	for n in get_nodes_in_group("interactable"):
		if n.id == id:
			return n
	_check(false, "Point d'interaction « %s » introuvable" % id)
	return null


## Attend que la scène en cours (dialogue, fondu, flash…) soit terminée.
func _wait_idle() -> void:
	var start := Time.get_ticks_msec()
	await process_frame
	while main.busy or main.ui.busy:
		if Time.get_ticks_msec() - start > TIMEOUT_MS:
			_check(false, "Délai dépassé : la scène reste bloquée")
			quit(1)
			return
		await process_frame


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ✔ ", what)
	else:
		failed = true
		printerr("  ✘ ", what)
