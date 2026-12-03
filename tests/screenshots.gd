extends SceneTree
## Prend des captures d'écran du prototype à quelques moments clés.
## Lancé par la CI avec un vrai rendu (moteur « Compatibility », celui de la
## version Web) : les images servent à vérifier la lisibilité du décor.
## Dossier de sortie : variable d'environnement SHOTS_DIR.

var main: Node
var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOTS_DIR")
	if out_dir == "":
		out_dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	Engine.time_scale = 4.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	if main.touch == null:
		main.touch = TouchControls.new()
		main.add_child(main.touch)
	_run()


func _run() -> void:
	await _wait(1.8)
	await _shot("1-intro")
	await _wait_idle()
	await _wait(0.5)
	await _shot("2-depart")

	_teleport(Vector3(3.0, 0.1, -4.2))
	main._on_activated(_spot("lire:stele"))
	while not main.view.is_open:
		await process_frame
	await _wait(0.4)
	await _shot("6-stele-presente")
	main.view.close()
	await _wait_idle()

	_teleport(Vector3(-1.2, 0.1, 7.7))
	await _wait(0.5)
	await _shot("3-statue")

	main._on_activated(main.ilo_spot)
	while not main.in_past:
		await process_frame
	await _wait(3.0)
	await _shot("4-passe")
	while not main.view.is_open:
		await process_frame
	await _wait(0.3)
	await _shot("7-fresque-passe")
	await _wait_idle()
	main.toggle_carnet()
	await _wait(0.3)
	await _shot("8-carnet")
	main.toggle_carnet()

	_teleport(Vector3(1.5, 0.1, -4.0))
	await _wait(0.5)
	await _shot("5-nord")
	quit(0)


func _spot(id: String) -> Node:
	for n in get_nodes_in_group("interactable"):
		if n.id == id:
			return n
	return null


func _teleport(pos: Vector3) -> void:
	main.player.global_position = pos
	main._snap_camera()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _wait_idle() -> void:
	await process_frame
	while main.busy or main.ui.busy:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("[captures] ", path)
