extends Node
## Captures d'écran du chapitre 1 (rendu de la version Web), pour la CI.
## Dossier de sortie : variable d'environnement SHOTS_DIR.

var out_dir := ""
var ch: Node


func _ready() -> void:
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
	title._music.stop()
	title._music.stream = null
	title.queue_free()

	GameState.reset()
	GameState.delete_save()
	ch = load("res://scenes/chapitre1.tscn").instantiate()
	add_child(ch)
	await _wait(2.0)
	await _shot("2-reveil")
	while ch.busy or ch.ui.busy:
		await get_tree().process_frame
	for id in ["banquise", "epaves", "village", "gardien", "port", "baie"]:
		ch._place_at_zone(id)
		await _wait(1.2)
		await _shot("3-" + id)
	ch.toggle_carnet()
	ch.carnet.tabs.current_tab = 1
	await _wait(0.5)
	await _shot("4-carte")
	ch.toggle_carnet()
	GameState.delete_save()
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("[captures] ", name)
