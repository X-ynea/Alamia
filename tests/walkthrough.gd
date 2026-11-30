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

	print("[test] Flash d'Ilo…")
	_check(not main.barque_spot.can_interact(), "Barque inactive avant le flash")
	main._on_activated(main.ilo_spot)
	await _wait_idle()
	_check(main.flash_seen, "Flash vu")
	_check(not main.in_past, "Retour au présent après le flash")
	_check(main.barque_spot.can_interact(), "Barque active après le flash")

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

	# Quelques images de plus pour laisser finir les animations.
	for i in 30:
		await process_frame

	if failed:
		printerr("[test] ÉCHEC")
		quit(1)
	else:
		print("[test] OK : prototype joué de bout en bout")
		quit(0)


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
