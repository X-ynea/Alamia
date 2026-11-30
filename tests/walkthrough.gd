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

	print("[test] Flash d'Ilo…")
	_check(not main.barque_spot.can_interact(), "Barque inactive avant le flash")
	main._on_activated(main.ilo_spot)
	await _wait_idle()
	_check(main.flash_seen, "Flash vu")
	_check(not main.in_past, "Retour au présent après le flash")
	_check(main.barque_spot.can_interact(), "Barque active après le flash")
	_check(main.current_theme == main.music and main.aleph_theme.stream_paused, "Retour au thème principal après le flash")
	_check(not main.waves.playing, "Les vagues du passé se sont tues")

	print("[test] Barque…")
	main._on_activated(main.barque_spot)
	await _wait_idle()
	_check(main.coin_found, "Pièce d'Alkka trouvée")

	print("[test] Stèle…")
	main._on_activated(_spot("stele"))
	await _wait_idle()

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
