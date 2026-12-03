extends Node3D
## Chapitre 1, le Rivage.
## Étape 0 : les fondations. Le Rivage est posé en « maquette grise » à partir
## de data/rivage.json : chaque sous-zone est une dalle de couleur avec son nom.
## Le contenu (créatures, énigmes, échos…) arrive étape par étape.

const TAV_VOICE := Color(0.7, 0.85, 1.0)
const MUSIC_DB := -6.0
const WIND_DB := -12.0

var env: Environment
var sun: DirectionalLight3D
var camera: Camera3D
var player: Player
var ui: GameUI
var carnet: Carnet
var view: InscriptionView
var touch: TouchControls
var music: AudioStreamPlayer
var wind: AudioStreamPlayer
var world: Node3D

var cam_offset := Vector3(14, 16, 14)
var zones: Array = []            # sous-zones de data/rivage.json
var zone_id := ""                # sous-zone où se trouve Aël
var busy := false
var failures := 0
var _carnet_prev_move := false
var _fail_lines_used := 0


func _ready() -> void:
	_setup_input()
	_build_environment()
	world = Node3D.new()
	add_child(world)
	zones = Textes.rivage().get("sous_zones", [])
	_build_greybox()
	_spawn_player()
	_build_camera()
	_build_audio()
	ui = GameUI.new()
	add_child(ui)
	carnet = Carnet.new()
	add_child(carnet)
	carnet.known_words = GameState.words
	carnet.read = GameState.read
	carnet.heard_tav = GameState.heard_tav
	carnet.flags = GameState.flags
	view = InscriptionView.new()
	add_child(view)
	if TouchControls.is_wanted():
		touch = TouchControls.new()
		add_child(touch)
	player.target_changed.connect(ui.show_prompt)

	# Nouvelle partie ou partie chargée : on part du début de la sous-zone.
	var start: String = GameState.zone if GameState.zone != "" else str(Textes.rivage().get("depart", "banquise"))
	_place_at_zone(start)
	_enter_zone(start, false)
	if GameState.flags.get("reveil_vu", false):
		_resume()
	else:
		_intro()


# ---------------------------------------------------------------- Contrôles

func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
		"carnet": [KEY_C, KEY_TAB],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.3)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		match action:
			"interact":
				var jb := InputEventJoypadButton.new()
				jb.button_index = JOY_BUTTON_A
				InputMap.action_add_event(action, jb)
			"carnet":
				var jy := InputEventJoypadButton.new()
				jy.button_index = JOY_BUTTON_Y
				InputMap.action_add_event(action, jy)
	var axes := {
		"move_left": [JOY_AXIS_LEFT_X, -1.0],
		"move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0],
		"move_down": [JOY_AXIS_LEFT_Y, 1.0],
	}
	for action in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axes[action][0]
		jm.axis_value = axes[action][1]
		InputMap.action_add_event(action, jm)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("carnet"):
		toggle_carnet()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if carnet.visible:
			toggle_carnet()
		else:
			get_tree().change_scene_to_file("res://scenes/title.tscn")


func toggle_carnet() -> void:
	if carnet.visible:
		carnet.close()
		player.can_move = _carnet_prev_move
	elif not busy and not ui.busy and not view.is_open:
		_carnet_prev_move = player.can_move
		player.can_move = false
		carnet.open()


# ---------------------------------------------------------------- Ambiance

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.78, 0.92)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_density = 0.004
	env.fog_light_color = Color(0.8, 0.87, 0.95)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = Color(0.85, 0.9, 1.0)
	sun.light_energy = 0.75
	add_child(sun)


func _build_audio() -> void:
	music = _loop_player("res://assets/audio/theme_principal.ogg", MUSIC_DB)
	wind = _loop_player("res://assets/audio/vent_glace.ogg", WIND_DB)


func _loop_player(path: String, db: float) -> AudioStreamPlayer:
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	p.play()
	return p


func stop_audio() -> void:
	for p in [music, wind]:
		if p:
			p.stop()
			p.stream = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		stop_audio()


# ---------------------------------------------------------------- Maquette

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


func _box(size: Vector3, pos: Vector3, m: Material, collide := false) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		col.shape = bs
		body.add_child(col)
		body.add_child(mi)
		world.add_child(body)
	else:
		mi.position = pos
		world.add_child(mi)


func _rect_center(r: Array) -> Vector3:
	return Vector3((r[0] + r[2]) * 0.5, 0, (r[1] + r[3]) * 0.5)


func _build_greybox() -> void:
	# Sol général (mer gelée), puis une dalle par sous-zone, un peu surélevée.
	_box(Vector3(220, 1, 220), Vector3(10, -0.6, 10), _mat(Color(0.5, 0.62, 0.78)), true)
	var height := 0.0
	for z in zones:
		var r: Array = z["rect"]
		var c: Array = z["sol"]
		height += 0.002  # évite le scintillement entre dalles qui se chevauchent
		var size := Vector3(r[2] - r[0], 0.2, r[3] - r[1])
		_box(size, _rect_center(r) + Vector3(0, -0.1 + height, 0), _mat(Color(c[0], c[1], c[2]) * 0.72), false)
		var l := Label3D.new()
		l.text = "%d. %s" % [int(z["etape"]), z["nom"]]
		l.font_size = 64
		l.pixel_size = 0.012
		l.outline_size = 16
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = _rect_center(r) + Vector3(0, 3.0, 0)
		l.modulate = Color(1, 1, 1, 0.85)
		world.add_child(l)
	# Murs des intérieurs (maison du Gardien).
	for z in zones:
		if not z.get("interieur", false):
			continue
		var r: Array = z["rect"]
		var wall := _mat(Color(0.45, 0.4, 0.36))
		var w: float = r[2] - r[0]
		var d: float = r[3] - r[1]
		var c := _rect_center(r)
		_box(Vector3(w, 3, 0.4), c + Vector3(0, 1.5, -d * 0.5), wall, true)
		_box(Vector3(w, 3, 0.4), c + Vector3(0, 1.5, d * 0.5), wall, true)
		_box(Vector3(0.4, 3, d), c + Vector3(-w * 0.5, 1.5, 0), wall, true)
		_box(Vector3(0.4, 3, d), c + Vector3(w * 0.5, 1.5, 0), wall, true)
	# Dangers provisoires (glace fine) en bleu sombre.
	for d in Textes.rivage().get("dangers", []):
		var r: Array = d["rect"]
		_box(Vector3(r[2] - r[0], 0.05, r[3] - r[1]), _rect_center(r) + Vector3(0, 0.03, 0), _mat(Color(0.2, 0.32, 0.5)))
	# Murs de la maison du Gardien (intérieur à part, relié par une porte).
	for p in Textes.rivage().get("passages", []):
		_door(Vector3(p["a"][0], 0, p["a"][1]), "Entrer dans la maison", Vector3(p["b"][0], 0.1, p["b"][1]))
		_door(Vector3(p["b"][0] - 2.5, 0, p["b"][1]), "Sortir", Vector3(p["a"][0] + 2.0, 0.1, p["a"][1]))
	# Bords du monde.
	for b in [[Vector3(220, 6, 1), Vector3(10, 3, 110)], [Vector3(220, 6, 1), Vector3(10, 3, -90)],
			[Vector3(1, 6, 220), Vector3(-90, 3, 10)], [Vector3(1, 6, 220), Vector3(110, 3, 10)]]:
		_box(b[0], b[1], _mat(Color(0.6, 0.66, 0.75)), true)


func _door(pos: Vector3, prompt: String, dest: Vector3) -> void:
	var it := Interactable.new()
	it.id = "porte"
	it.prompt = prompt
	it.position = pos
	it.set_meta("dest", dest)
	world.add_child(it)
	it.activated.connect(_on_activated)
	_box(Vector3(1.2, 2.2, 0.3), pos + Vector3(0, 1.1, 0), _mat(Color(0.42, 0.3, 0.2)))


func _spawn_player() -> void:
	player = Player.new()
	add_child(player)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14.0
	camera.near = 0.1
	camera.far = 300.0
	add_child(camera)
	camera.current = true
	player.camera = camera
	_snap_camera()


func _snap_camera() -> void:
	camera.global_position = player.global_position + cam_offset
	camera.look_at(player.global_position, Vector3.UP)


func _process(delta: float) -> void:
	if camera and player:
		camera.global_position = camera.global_position.lerp(player.global_position + cam_offset, 1.0 - exp(-delta * 5.0))
	if busy or player == null:
		return
	var here := zone_at(player.global_position)
	if here != "" and here != zone_id:
		_enter_zone(here, true)
	if player.can_move and in_danger(player.global_position):
		fail()


# ---------------------------------------------------------------- Sous-zones

func zone_data(id: String) -> Dictionary:
	for z in zones:
		if z["id"] == id:
			return z
	return {}


## Sous-zone sous une position : la plus petite qui la contient
## (le récif est dans la baie, la maison est à part…).
func zone_at(pos: Vector3) -> String:
	var best := ""
	var best_area := INF
	for z in zones:
		var r: Array = z["rect"]
		if pos.x >= r[0] and pos.x <= r[2] and pos.z >= r[1] and pos.z <= r[3]:
			var area: float = (r[2] - r[0]) * (r[3] - r[1])
			if area < best_area:
				best = z["id"]
				best_area = area
	return best


func in_danger(pos: Vector3) -> bool:
	for d in Textes.rivage().get("dangers", []):
		var r: Array = d["rect"]
		if pos.x >= r[0] and pos.x <= r[2] and pos.z >= r[1] and pos.z <= r[3]:
			return true
	return false


func _place_at_zone(id: String) -> void:
	var z := zone_data(id)
	var p: Array = z.get("depart", [0, 0])
	player.global_position = Vector3(p[0], 0.1, p[1])
	player.velocity = Vector3.ZERO
	if camera:
		_snap_camera()


## Entrée dans une sous-zone : on l'annonce et on enregistre la partie.
func _enter_zone(id: String, announce: bool) -> void:
	zone_id = id
	GameState.zone = id
	GameState.save()
	if announce:
		ui.toast(zone_data(id).get("nom", id))


# ---------------------------------------------------------------- Échec

## Aël échoue : Tav hurle sa déception, fondu au blanc, retour au début
## de la sous-zone.
func fail() -> void:
	if busy:
		return
	busy = true
	failures += 1
	player.can_move = false
	var lines: Array = Textes.tav("echec")
	# Deux reproches à la suite, en faisant tourner la liste.
	for i in 2:
		if lines.is_empty():
			break
		var line: String = lines[_fail_lines_used % lines.size()]
		_fail_lines_used += 1
		await ui.say("Voix", line, Color(1.0, 0.6, 0.6))
	await ui.fade(1.0, 0.8)
	_place_at_zone(zone_id)
	await get_tree().create_timer(0.4).timeout
	await ui.fade(0.0, 1.0)
	busy = false
	player.can_move = true


# ---------------------------------------------------------------- Déroulé

func _intro() -> void:
	busy = true
	ui.set_fade_instant(1.0)
	await get_tree().create_timer(0.5).timeout
	await ui.fade(0.0, 2.5)
	await ui.title(str(Textes.rivage().get("titre", "")), 2.0)
	for line in Textes.tav("reveil"):
		await ui.say("Voix", line, TAV_VOICE)
	await ui.say("Voix", Textes.tav("premier_ordre"), TAV_VOICE)
	ui.toast("Maquette du Rivage : chaque dalle de couleur est une sous-zone")
	GameState.flags["reveil_vu"] = true
	GameState.save()
	busy = false
	player.can_move = true


func _resume() -> void:
	busy = true
	ui.set_fade_instant(1.0)
	await ui.fade(0.0, 1.2)
	ui.toast(zone_data(zone_id).get("nom", zone_id))
	busy = false
	player.can_move = true


func _on_activated(node: Interactable) -> void:
	if busy or ui.busy:
		return
	if node.id == "porte":
		busy = true
		player.can_move = false
		await ui.fade(1.0, 0.4, Color.BLACK)
		player.global_position = node.get_meta("dest")
		_snap_camera()
		await ui.fade(0.0, 0.4, Color.BLACK)
		busy = false
		player.can_move = true
