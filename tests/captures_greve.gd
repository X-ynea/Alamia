extends Node
## Captures de la sous-zone 1.4 (grève collante, phare, crabe), pour vérifier
## le rendu en local sans refaire toutes les captures.
## SHOTS_DIR=… godot --path . --resolution 1600x900 res://tests/captures_greve.tscn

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
	GameState.reset()
	GameState.delete_save()
	for f in ["reveil_vu", "village_vu", "banquise_finie", "porte_ouverte"]:
		GameState.flags[f] = true
	GameState.zone = "greve"
	ch = load("res://scenes/chapitre1.tscn").instantiate()
	add_child(ch)
	await _wait(2.0)
	var g: Greve = ch.greve
	for b in g.boules:
		b.set_process(false)
	# Le rongeur avance devant l'Âme.
	var guard := 0
	while g.rongeur_s < 22.0 and guard < 4000:
		guard += 1
		ch.player.global_position = g._point_at(maxf(0.0, g.rongeur_s - 2.5)) + Vector3(0, 0.1, 0)
		await get_tree().physics_frame
	ch._snap_camera()
	await _wait(0.6)
	await _shot("g1-traces")
	for b in g.boules:
		b.set_process(true)
	ch.player.global_position = g._point_at(36.0) + Vector3(0, 0.1, 0)
	ch._snap_camera()
	g.rongeur_s = 38.0
	g._reveal(0.0, 38.0)
	await _wait(1.5)
	await _shot("g2-embranchement")
	ch.player.global_position = Vector3(33.5, 0.1, -25.0)
	ch._snap_camera()
	await _wait(0.4)
	await _shot("g3-statues-flamme")
	g.stick = 0.0
	ch.player.global_position = g._point_at(g.length - 1.0) + Vector3(0, 0.1, 0)
	g.rongeur_s = g.length
	g._reveal(0.0, g.length)
	ch._snap_camera()
	await _wait(1.0)
	await _shot("g4-phare")
	var ph: Phare = g.phare
	ch.player.global_position = ph.at(ph.door_angle, ph.r_in - 1.0, 0, 0.05)
	ch._snap_camera()
	await _wait(0.8)
	await _shot("g5-entree")
	ch.player.global_position = ph.at(-0.2, 1.2, 1, 0.05)
	ch._snap_camera()
	await _wait(0.8)
	await _shot("g6-salle-de-vie")
	ch.player.global_position = ph.top_spot()
	ch._snap_camera()
	await _wait(0.8)
	await _shot("g7-sommet")
	ph._light_lamp(true)
	await _wait(0.5)
	await _shot("g8-lampe")
	# Le crabe devant le phare.
	g.interval = 1.0
	g.crab_slow *= 6.0
	g._on_bell()
	ch.player.global_position = g._point_at(g.length - 6.0) + Vector3(0, 0.1, 0)
	ch._snap_camera()
	while g.crab.state == "vient" or g.crab.state == "noeud":
		await get_tree().process_frame
	g.crab.state = "attend"
	g._crab_wait = 999.0
	await _wait(0.3)
	await _shot("g9-crabe")
	g.hide_in(g.cachettes[3])
	await _wait(1.0)
	await _shot("g10-cachette")
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("[captures] ", name)
