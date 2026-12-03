extends Node
## Test automatique du chapitre 1 (lancé comme une scène, pour avoir GameState).
## godot --headless --path . res://tests/chapitre1_test.tscn

const TIMEOUT_MS := 60000

var ch: Node
var failed := false


func _ready() -> void:
	Engine.time_scale = 8.0
	_run()


func _run() -> void:
	print("[test] Écran titre…")
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	_check(title.get_child_count() > 0, "Écran titre affiché")
	title._music.stop()
	title._music.stream = null
	title.queue_free()

	print("[test] Nouvelle partie…")
	GameState.reset()
	GameState.delete_save()
	ch = load("res://scenes/chapitre1.tscn").instantiate()
	add_child(ch)
	await _wait_idle()
	_check(ch.player.can_move, "L'Âme peut bouger après le réveil")
	_check(ch.zone_id == "banquise", "Départ sur la banquise")
	_check(GameState.has_save(), "Partie enregistrée")
	_check(GameState.flags.get("reveil_vu", false), "Réveil noté dans la sauvegarde")

	print("[test] Parcours des sous-zones…")
	for z in Textes.rivage().get("sous_zones", []):
		var p: Array = z["depart"]
		ch.player.global_position = Vector3(p[0], 0.1, p[1])
		await get_tree().process_frame
		await get_tree().process_frame
		_check(ch.zone_id == z["id"], "Sous-zone reconnue : " + z["nom"])
		_check(GameState.zone == z["id"], "Sauvegarde à jour : " + z["id"])

	print("[test] Échec sur la glace fine…")
	var b: Array = Textes.rivage()["sous_zones"][0]["depart"]
	ch.player.global_position = Vector3(b[0], 0.1, b[1])
	await get_tree().process_frame
	await get_tree().process_frame
	var d: Array = Textes.rivage()["dangers"][0]["rect"]
	ch.player.global_position = Vector3((d[0] + d[2]) * 0.5, 0.1, (d[1] + d[3]) * 0.5)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(ch.busy, "Échec déclenché")
	await _wait_idle()
	_check(ch.failures == 1, "Un échec compté")
	var back: Vector3 = ch.player.global_position
	_check(Vector2(back.x, back.z).distance_to(Vector2(b[0], b[1])) < 0.5, "Retour au départ de la banquise")
	_check(ch.player.can_move, "L'Âme peut rebouger après l'échec")
	_check(ch.player._visual.scale.is_equal_approx(Vector3.ONE), "L'Âme réapparaît intacte")

	print("[test] Eau et maison du Gardien…")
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

	print("[test] Carnet…")
	ch.toggle_carnet()
	await get_tree().process_frame
	_check(ch.carnet.visible and not ch.player.can_move, "Carnet ouvert")
	_check(ch.carnet.map.visited.size() == Textes.rivage()["sous_zones"].size(), "Carte : tous les lieux visités")
	ch.carnet.tabs.current_tab = 1
	await get_tree().process_frame
	_check(ch.carnet.map.visible, "Onglet de la carte")
	ch.toggle_carnet()
	await get_tree().process_frame
	_check(not ch.carnet.visible and ch.player.can_move, "Carnet fermé")

	print("[test] Chargement de la sauvegarde…")
	GameState.flags["test"] = true
	GameState.save()
	ch.stop_audio()
	ch.queue_free()
	await get_tree().process_frame
	GameState.reset()
	_check(GameState.load_save(), "Sauvegarde relue")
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
