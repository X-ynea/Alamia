extends Node
## Options du jeu (chargé au démarrage, autoload « Options ») : graphismes,
## particules, son par catégorie, touches. Sauvegardées dans user://options.cfg
## et appliquées au lancement, puis à chaque changement.

signal changed

const PATH := "user://options.cfg"

## Préréglages graphiques : Basse / Normale / Haute.
## (La caméra est à environ 25 m de l'Âme : la distance des ombres en tient compte.)
const PRESETS := {
	"basse":   {"ssao": false, "ombres": 1, "ombres_distance": 32.0, "aa": "fxaa",  "glow": false, "brouillard": true, "particules": 0.3},
	"normale": {"ssao": true,  "ombres": 2, "ombres_distance": 40.0, "aa": "msaa2", "glow": true,  "brouillard": true, "particules": 0.6},
	"haute":   {"ssao": true,  "ombres": 3, "ombres_distance": 50.0, "aa": "msaa4", "glow": true,  "brouillard": true, "particules": 1.0},
}

## Actions réassignables, dans l'ordre du menu, avec leurs touches par défaut.
const ACTIONS := [
	["move_up", "Avancer", [KEY_W, KEY_UP]],
	["move_down", "Reculer", [KEY_S, KEY_DOWN]],
	["move_left", "Gauche", [KEY_A, KEY_LEFT]],
	["move_right", "Droite", [KEY_D, KEY_RIGHT]],
	["interact", "Interagir", [KEY_E, KEY_SPACE, KEY_ENTER]],
	["carnet", "Carnet", [KEY_C, KEY_TAB]],
	["pause", "Pause", [KEY_ESCAPE]],
]

const BUSES := ["Musique", "Effets", "Voix"]
## Niveau de base de chaque catégorie (le curseur à 100 % donne ce niveau) :
## l'autrice trouvait tous les sons trop forts.
const BASE_DB := {"Master": -4.0, "Musique": -5.0, "Effets": -6.0, "Voix": -2.0}

var data := {
	"preset": "haute",
	"ssao": true, "ombres": 3, "ombres_distance": 50.0, "aa": "msaa4", "glow": true, "brouillard": true,
	"particules": 1.0,
	"echelle_3d": 1.0, "plein_ecran": false, "vsync": true, "fps_max": 0,
	"volume_general": 1.0, "volume_musique": 1.0, "volume_effets": 1.0, "volume_voix": 1.0,
	"touches": {},       # action → [événements sérialisés]
}


func _ready() -> void:
	_make_buses()
	_load()
	setup_input()
	apply_all()


# ---------------------------------------------------------------- Sauvegarde

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for k in data.keys():
		if cfg.has_section_key("options", k):
			data[k] = cfg.get_value("options", k)


func save() -> void:
	var cfg := ConfigFile.new()
	for k in data.keys():
		cfg.set_value("options", k, data[k])
	cfg.save(PATH)


func set_value(key: String, value) -> void:
	data[key] = value
	if key in ["ssao", "ombres", "ombres_distance", "aa", "glow", "brouillard", "particules"]:
		data["preset"] = "perso"
	save()
	apply_all()


func set_preset(preset: String) -> void:
	if not PRESETS.has(preset):
		return
	for k in PRESETS[preset]:
		data[k] = PRESETS[preset][k]
	data["preset"] = preset
	save()
	apply_all()


# ---------------------------------------------------------------- Application

func apply_all() -> void:
	# Fenêtre (pas en mode sans écran : tests et captures).
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if data["plein_ecran"] else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if data["vsync"] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(data["fps_max"])
	var vp := get_tree().root
	vp.scaling_3d_scale = clampf(float(data["echelle_3d"]), 0.5, 1.0)
	match str(data["aa"]):
		"fxaa":
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		"msaa2":
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		_:
			vp.msaa_3d = Viewport.MSAA_4X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	var q: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
			RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][clampi(int(data["ombres"]) - 1, 0, 2)]
	RenderingServer.directional_soft_shadow_filter_set_quality(q)
	RenderingServer.positional_soft_shadow_filter_set_quality(q)
	# Son.
	_bus_volume("Master", data["volume_general"])
	_bus_volume("Musique", data["volume_musique"])
	_bus_volume("Effets", data["volume_effets"])
	_bus_volume("Voix", data["volume_voix"])
	changed.emit()


## Ce qui dépend de la scène : l'environnement (SSAO, glow, brouillard) et le soleil.
func apply_environment(env: Environment, sun: DirectionalLight3D) -> void:
	if env:
		env.ssao_enabled = bool(data["ssao"])
		env.glow_enabled = bool(data["glow"])
		env.fog_enabled = bool(data["brouillard"])
	if sun:
		sun.directional_shadow_max_distance = float(data["ombres_distance"])


## Nombre de particules selon la densité choisie (0 : aucune).
func particles(base: int) -> int:
	return int(round(base * float(data["particules"])))


func _bus_volume(bus: String, linear) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	var v := clampf(float(linear), 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, float(BASE_DB.get(bus, 0.0)) + linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)


static func _make_buses() -> void:
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, "Master")


# ---------------------------------------------------------------- Touches

## Crée les actions (touches par défaut, puis celles choisies par le joueur).
func setup_input() -> void:
	for a in ACTIONS:
		var action: String = a[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.3)
		_set_action_keys(action, _saved_events(action) if data["touches"].has(action) else _default_events(a[2]))
	# Manette (pas réassignable dans le menu).
	_add_joy_button("interact", JOY_BUTTON_A)
	_add_joy_button("carnet", JOY_BUTTON_Y)
	_add_joy_button("pause", JOY_BUTTON_START)
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
			"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axes[action][0]
		jm.axis_value = axes[action][1]
		InputMap.action_add_event(action, jm)


func _add_joy_button(action: String, button: JoyButton) -> void:
	var jb := InputEventJoypadButton.new()
	jb.button_index = button
	InputMap.action_add_event(action, jb)


func _default_events(keys: Array) -> Array:
	var out: Array = []
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		out.append(ev)
	return out


func _saved_events(action: String) -> Array:
	var out: Array = []
	for s in data["touches"][action]:
		var ev := _deserialize(s)
		if ev:
			out.append(ev)
	return out


## Remplace les touches clavier et souris d'une action (garde la manette).
func _set_action_keys(action: String, events: Array) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			InputMap.action_erase_event(action, ev)
	for ev in events:
		InputMap.action_add_event(action, ev)


## Les touches clavier et souris d'une action, en clair (« E, Espace »).
func describe(action: String) -> String:
	var names := PackedStringArray()
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			names.append(OS.get_keycode_string(ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode))
		elif ev is InputEventMouseButton:
			names.append(_mouse_name(ev.button_index))
	return ", ".join(names)


static func _mouse_name(b: int) -> String:
	match b:
		MOUSE_BUTTON_LEFT: return "Clic gauche"
		MOUSE_BUTTON_RIGHT: return "Clic droit"
		MOUSE_BUTTON_MIDDLE: return "Clic molette"
	return "Souris %d" % b


## Nouvelle touche principale pour une action (les autres touches sont retirées).
func rebind(action: String, ev: InputEvent) -> void:
	_set_action_keys(action, [ev])
	data["touches"][action] = [_serialize(ev)]
	save()
	changed.emit()


func reset_keys() -> void:
	data["touches"] = {}
	for a in ACTIONS:
		_set_action_keys(a[0], _default_events(a[2]))
	save()
	changed.emit()


static func _serialize(ev: InputEvent) -> String:
	if ev is InputEventKey:
		return "k:%d" % (ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode)
	if ev is InputEventMouseButton:
		return "m:%d" % ev.button_index
	return ""


static func _deserialize(s: String) -> InputEvent:
	var parts := s.split(":")
	if parts.size() != 2:
		return null
	if parts[0] == "k":
		var k := InputEventKey.new()
		k.physical_keycode = int(parts[1])
		return k
	if parts[0] == "m":
		var m := InputEventMouseButton.new()
		m.button_index = int(parts[1])
		return m
	return null
