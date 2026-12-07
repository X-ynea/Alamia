extends Node
## Captures de la sous-zone 1.3 (port, jetée, flash d'Ilo, porte de glace),
## pour vérifier le rendu en local sans refaire toutes les captures.
## SHOTS_DIR=… godot --path . --resolution 1600x900 res://tests/captures_port.tscn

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
	GameState.flags["reveil_vu"] = true
	GameState.flags["village_vu"] = true
	GameState.zone = "port"
	ch = load("res://scenes/chapitre1.tscn").instantiate()
	add_child(ch)
	await _wait(2.0)
	if ch.golem:
		ch.golem.set_process(false)
		ch.golem.set_physics_process(false)
	for v in [["p1-entree", Vector3(18, 0.1, 20)], ["p2-beffroi", Vector3(33.5, 0.1, 11)],
			["p3-stele", Vector3(21.5, 0.1, 14)], ["p4-quai", Vector3(36.5, 0.1, 13)],
			["p5-bassin", Vector3(45, 0.1, 10)], ["p6-sud", Vector3(26, 0.1, 24)],
			["p7-riviere", Vector3(26, 0.1, 4.5)]]:
		ch.player.global_position = v[1]
		ch._snap_camera()
		await _wait(1.0)
		await _shot(v[0])
	var port: Port = ch.port
	ch.player.global_position = Vector3(30, 0.1, 6)
	ch._snap_camera()
	for i in [0, 1]:
		port.ring(i)
		await _wait(0.4)
	await _wait(0.6)
	await _shot("p8-fissures")
	await _wait(3.0)
	GameState.flags["ordre_cloches"] = true
	port.sequence.clear()
	for i in [2, 0, 1]:
		port.ring(i)
		await _wait(0.3)
	while port.locked:
		await get_tree().process_frame
	await _wait(0.5)
	await _shot("p9-pont")
	ch.player.global_position = Vector3(25.0, 0.1, -3.8)
	ch._snap_camera()
	await _wait(2.5)
	await _shot("p10-fissure")
	# La jetée : l'entrée, la niche, la brèche, Ilo au bout.
	var jetee: Jetee = ch.jetee
	for v in [["j1-entree", Vector3(40, 0.1, 20)], ["j2-niche", Vector3(46.3, 0.1, 18.6)],
			["j3-breche", Vector3(55, 0.1, 20)]]:
		ch.player.global_position = v[1]
		ch._snap_camera()
		await _wait(1.0)
		await _shot(v[0])
	# L'ombre du crabe, à l'arrêt sous Aël.
	while ch.busy:
		await get_tree().process_frame
	if not jetee.crab_seen:
		jetee.crab_seen = true
		jetee._crab_passes()
		await _wait(1.0)
		await _shot("j4-crabe-approche")
		await _wait(1.7)
		await _shot("j5-crabe-arret")
		await _wait(3.0)
		await _shot("j6-crabe-port")
		while ch.busy:
			await get_tree().process_frame
	# La boule sur la jetée, puis la brèche comblée.
	ch.player.global_position = Vector3(44, 0.1, 17.0)
	ch._snap_camera()
	jetee._on_plank(null)
	while not jetee._onto_jetty:
		await get_tree().process_frame
	await _wait(0.8)
	await _shot("j7-boule")
	while not jetee.plank_broken:
		await get_tree().process_frame
	ch.player.global_position = Vector3(60.5, 0.1, 20)
	ch._snap_camera()
	await _wait(1.0)
	await _shot("j8-pont-ilo")
	# Le flash d'Ilo.
	var flash: FlashIlo = ch.port.flash
	ch.player.global_position = Vector3(62.2, 0.1, 20.4)
	ch._snap_camera()
	await _wait(0.5)
	flash.start()
	await _wait(0.45)
	await _shot("f1-givre")
	while not ch.in_flash:
		await get_tree().process_frame
	await _wait(0.9)
	await _shot("f2-soir")
	while not flash.stranger_boat.visible:
		await get_tree().process_frame
	await _wait(3.5)
	await _shot("f3-barque")
	while not ch.ui.busy:
		await get_tree().process_frame
	await _wait(0.4)
	await _shot("f4-etranger")
	while flash.step != "course" or ch.busy:
		await get_tree().process_frame
	ch.player.global_position = Vector3(25, 0.1, 18)
	ch._snap_camera()
	await _wait(0.8)
	await _shot("f5-port-vivant")
	ch.player.global_position = Vector3(10.5, 0.1, 12.5)
	ch._snap_camera()
	await _wait(0.8)
	await _shot("f6-enfants")
	var door := Vector3(-28.9, 0.1, 20.0)
	flash._route_i = 99
	flash.ilo.position = door
	ch.player.global_position = door + Vector3(3.0, 0, 0)
	ch._snap_camera()
	while flash.step != "maison":
		await get_tree().process_frame
	while not ch.ui.busy:
		await get_tree().process_frame
	await _wait(0.4)
	await _shot("f7-gardien")
	while not ("soleil" in ch.ui._text.text):
		await get_tree().process_frame
	await _wait(0.3)
	await _shot("f8-fresque")
	while flash.step != "fin":
		await get_tree().process_frame
	await _wait(0.35)
	await _shot("f9-couleurs-vides")
	while flash.active:
		await get_tree().process_frame
	await _wait(0.5)
	await _shot("f10-golem")
	GameState.delete_save()
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("[captures] ", name)
