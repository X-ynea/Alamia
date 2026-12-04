class_name EchoStatue
extends Node3D
## Statue d'écho : un Alamien figé dans la glace. En la touchant, l'Âme
## entend une phrase de sa dernière nuit (data/textes.json → « echos »).
## Quand les cinq échos du Rivage ont été entendus, Tav dit une phrase de plus
## (data/textes.json → tav.cinq_echos).
##
## Statue cachée (« cache » dans data/rivage.json) : elle reste invisible tant
## que l'Âme n'est pas entrée dans sa cachette. De près, on entend seulement
## des bribes de sa phrase (« murmure ») et un halo pulse un instant à sa place.

var id := ""
var ch: Node
var interactable: Interactable
var hidden_in := ""              # sous-zone de la cachette ("" : statue visible)
var whisper_range := 5.5
var whispers := 0                # nombre de murmures déjà entendus (tests)

var _mat: StandardMaterial3D
var _figure: Node3D
var _armed := true               # le murmure se redéclenche après s'être éloigné
var _label: Label3D
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _light: OmniLight3D


## `d` : une entrée de data/rivage.json (id, pos, rot, objet, penche, accroupi, cache).
func setup(chapter: Node, d: Dictionary) -> void:
	ch = chapter
	id = str(d.get("id", ""))
	var p: Array = d.get("pos", [0, 0])
	position = Vector3(p[0], 0.0, p[1])
	_mat = Decor.flat(Color(0.62, 0.78, 0.95, 0.85), 0.2)
	_mat.emission_enabled = true
	_mat.emission = Color(0.55, 0.75, 1.0)
	_mat.emission_energy_multiplier = 0.15
	_figure = Decor.frozen_figure(self, Vector3.ZERO, float(d.get("rot", 0.0)), _mat,
			str(d.get("objet", "")), float(d.get("penche", 0.0)))
	if d.get("accroupi", false):
		_figure.scale = Vector3(0.8, 0.55, 0.8)    # un enfant, accroupi
	interactable = Interactable.new()
	interactable.id = id
	interactable.prompt = "Écouter l'écho"
	_figure.add_child(interactable)
	interactable.activated.connect(_on_activated)

	hidden_in = str(d.get("cache", ""))
	whisper_range = float(d.get("portee_murmure", whisper_range))
	if hidden_in != "":
		_build_whisper()
		if not GameState.flags.get("trouve_" + id, false):
			_figure.visible = false


func is_found() -> bool:
	return _figure.visible


func _physics_process(delta: float) -> void:
	if ch == null:
		return
	if ch.player.current_target == interactable:
		ch._first_help("echo")
	if hidden_in == "" or ch.busy:
		return
	var pos: Vector3 = ch.player.global_position
	var d := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
	# Entrée dans la cachette : la statue apparaît.
	if not _figure.visible:
		if ch.zone_id == hidden_in:
			_reveal()
		elif d < whisper_range and _armed:
			_armed = false
			_whisper()
		elif d > whisper_range + 1.5:
			_armed = true


func _reveal() -> void:
	_figure.visible = true
	GameState.flags["trouve_" + id] = true
	_figure.scale.y *= 0.2
	var target_y := 0.55 if _figure.scale.x < 0.9 else 1.0
	create_tween().tween_property(_figure, "scale:y", target_y, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulse(2.0)


# ---------------------------------------------------------------- Murmure

func _build_whisper() -> void:
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 54
	_label.outline_size = 10
	_label.modulate = Color(0.85, 0.92, 1.0, 0.0)
	_label.outline_modulate = Color(0.05, 0.08, 0.15, 0.0)
	_label.position = Vector3(0, 2.4, 0)
	_label.pixel_size = 0.01
	add_child(_label)
	# Halo au sol + petite lumière, éteints au repos.
	var disc := CylinderMesh.new()
	disc.top_radius = 0.9
	disc.bottom_radius = 0.9
	disc.height = 0.02
	disc.radial_segments = 32
	_halo_mat = Decor.glow(Color(0.7, 0.85, 1.0), 2.0)
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.albedo_color.a = 0.0
	_halo = Decor.mesh(self, disc, Vector3(0, 0.14, 0), _halo_mat, Vector3.ZERO, Vector3.ONE, false)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.7, 0.85, 1.0)
	_light.omni_range = 3.5
	_light.light_energy = 0.0
	_light.position = Vector3(0, 0.8, 0)
	add_child(_light)


func _whisper() -> void:
	whispers += 1
	var line: Dictionary = Textes.data().get("echos", {}).get(id, {})
	_label.text = str(line.get("murmure", "…"))
	var t := create_tween()
	t.tween_property(_label, "modulate:a", 0.9, 0.8)
	t.parallel().tween_property(_label, "outline_modulate:a", 0.6, 0.8)
	t.tween_interval(2.6)
	t.tween_property(_label, "modulate:a", 0.0, 1.2)
	t.parallel().tween_property(_label, "outline_modulate:a", 0.0, 1.2)
	_pulse(4.0)


## Le halo pulse doucement pendant `duration` secondes, puis s'éteint.
func _pulse(duration: float) -> void:
	if _halo_mat == null:
		return
	var t := create_tween()
	var beats := maxi(1, int(duration / 1.3))
	for k in beats:
		t.tween_property(_halo_mat, "albedo_color:a", 0.45, 0.65)
		t.parallel().tween_property(_light, "light_energy", 1.4, 0.65)
		t.parallel().tween_property(_halo, "scale", Vector3(1.25, 1, 1.25), 0.65)
		t.tween_property(_halo_mat, "albedo_color:a", 0.1, 0.65)
		t.parallel().tween_property(_light, "light_energy", 0.3, 0.65)
		t.parallel().tween_property(_halo, "scale", Vector3.ONE, 0.65)
	t.tween_property(_halo_mat, "albedo_color:a", 0.0, 0.6)
	t.parallel().tween_property(_light, "light_energy", 0.0, 0.6)


# ---------------------------------------------------------------- Écho

func _on_activated(_node) -> void:
	if ch.busy or ch.ui.busy:
		return
	var echos: Dictionary = Textes.data().get("echos", {})
	var line: Dictionary = echos.get(id, {})
	if line.is_empty():
		return
	ch.busy = true
	ch.player.can_move = false
	create_tween().tween_property(_mat, "emission_energy_multiplier", 2.5, 0.6)
	await ch.ui.say(str(line.get("qui", "")), str(line.get("texte", "")), Color(0.85, 0.9, 1.0))
	create_tween().tween_property(_mat, "emission_energy_multiplier", 0.4, 1.0)
	GameState.flags["echo_" + id] = true
	# Ce qui a été dit à l'oral s'écrit dans le carnet, en langage courant.
	var note := str(line.get("carnet", ""))
	if note != "" and not GameState.heard.any(func(h): return h.get("texte", "") == note):
		GameState.heard.append({"texte": note, "qui": str(line.get("carnet_qui", line.get("qui", "")))})
		ch.carnet.refresh()
		ch.ui.toast("Noté dans le carnet : « %s »" % note)
	# Tous les échos entendus : Tav n'aime pas ça.
	var heard := 0
	var total := 0
	for k in echos:
		if k.begins_with("_"):
			continue
		total += 1
		if GameState.flags.get("echo_" + k, false):
			heard += 1
	if heard >= total and not GameState.flags.get("cinq_echos_vu", false):
		GameState.flags["cinq_echos_vu"] = true
		var tav_line := str(Textes.data().get("tav", {}).get("cinq_echos", ""))
		if tav_line != "":
			await ch.ui.say("Voix", tav_line, ch.TAV_VOICE)
	GameState.save()
	ch.busy = false
	ch.player.can_move = true
