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

const ECHOS_FOR_TAV := 5          # échos entendus avant la réplique de Tav

var id := ""
var ch: Node
var interactable: Interactable
var hidden_in := ""              # sous-zone de la cachette ("" : statue visible)
var whisper_range := 5.5
var whispers := 0                # nombre de murmures déjà entendus (tests)

var _mat: StandardMaterial3D
var _figure: Node3D
var _armed := true               # le murmure se redéclenche après s'être éloigné
var _halo: MeshInstance3D
var _halo_mat: ShaderMaterial
var _light: OmniLight3D


## `d` : une entrée de data/rivage.json (id, pos, rot, objet, penche, accroupi, cache).
func setup(chapter: Node, d: Dictionary) -> void:
	ch = chapter
	add_to_group("ames")
	id = str(d.get("id", ""))
	var p: Array = d.get("pos", [0, 0])
	position = Vector3(p[0], 0.0, p[1])
	_figure = _build_statue(d)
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


## La statue de l'autrice (modèle choisi par la pose), avec un voile lumineux
## par-dessus qui s'allume quand on écoute l'écho. Sinon, la silhouette en code.
func _build_statue(d: Dictionary) -> Node3D:
	var model := str(d.get("modele", ""))
	if model == "":
		var obj := str(d.get("objet", ""))
		model = "statues/statue_accroupi.glb" if d.get("accroupi", false) \
				else "statues/statue_pecheuse.glb" if obj == "harpon" \
				else "statues/statue_villageoise.glb" if obj == "rame" else "statues/statue_villageois.glb"
	# Lueur ajoutée par-dessus le modèle (mélange additif) : 0,15 au repos.
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color.BLACK
	_mat.emission_enabled = true
	_mat.emission = Color(0.35, 0.55, 0.9)
	_mat.emission_energy_multiplier = 0.15
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var holder := Node3D.new()
	add_child(holder)
	var st := Models.clean_statue(Models.spawn(holder, model, Vector3.ZERO, float(d.get("rot", 0.0))))
	if st == null:
		holder.queue_free()
		var m := Decor.flat(Color(0.62, 0.78, 0.95, 0.85), 0.2)
		m.emission_enabled = true
		m.emission = Color(0.55, 0.75, 1.0)
		_mat = m
		var f := Decor.frozen_figure(self, Vector3.ZERO, float(d.get("rot", 0.0)), m,
				str(d.get("objet", "")), float(d.get("penche", 0.0)))
		if d.get("accroupi", false):
			f.scale = Vector3(0.8, 0.55, 0.8)
		return f
	for mi in st.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = _mat
	return holder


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
	var target_y := _figure.scale.y
	_figure.scale.y *= 0.2
	create_tween().tween_property(_figure, "scale:y", target_y, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulse(2.0)


# ---------------------------------------------------------------- Murmure

func _build_whisper() -> void:
	# Halo au sol (dégradé doux) + petite lumière, éteints au repos.
	var disc := QuadMesh.new()
	disc.size = Vector2(3.2, 3.2)
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = load("res://shaders/halo.gdshader")
	_halo_mat.set_shader_parameter("intensity", 0.0)
	_halo = Decor.mesh(self, disc, Vector3(0, 0.15, 0), _halo_mat, Vector3(-PI / 2.0, 0, 0), Vector3.ONE, false)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.7, 0.85, 1.0)
	_light.omni_range = 3.5
	_light.light_energy = 0.0
	_light.position = Vector3(0, 0.8, 0)
	add_child(_light)


## Murmure : des bribes de la phrase dans l'encart de dialogue habituel
## (sans bloquer l'Âme), et le halo qui pulse à l'endroit de la cachette.
func _whisper() -> void:
	whispers += 1
	# La toute première fois : un appel d'enfant, tout bas, venu de la cachette.
	if not GameState.flags.get("appel_" + id, false) and Sfx.has_key(ch.sfx, "village.enfant_appel"):
		GameState.flags["appel_" + id] = true
		ch.sfx.play("village.enfant_appel")
	var line: Dictionary = Textes.data().get("echos", {}).get(id, {})
	if not ch.ui.busy:
		ch.ui.say(str(line.get("murmure_qui", "Une petite voix")), str(line.get("murmure", "…")), Color(0.78, 0.84, 0.95), true)
	_pulse(4.0)


func _set_halo(v: float) -> void:
	_halo_mat.set_shader_parameter("intensity", v)


## Le halo apparaît une seule fois, doucement, puis s'efface (pas de clignotement).
func _pulse(duration: float) -> void:
	if _halo_mat == null:
		return
	var t := create_tween()
	t.tween_method(_set_halo, 0.0, 0.6, 1.6).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_light, "light_energy", 1.0, 1.6)
	t.tween_interval(maxf(0.5, duration - 3.6))
	t.tween_method(_set_halo, 0.6, 0.0, 2.0).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_light, "light_energy", 0.0, 2.0)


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
	ch.sfx.play("village.echo_statue")
	await ch.ui.say(str(line.get("qui", "")), str(line.get("texte", "")), Color(0.85, 0.9, 1.0))
	create_tween().tween_property(_mat, "emission_energy_multiplier", 0.4, 1.0)
	# La première fois seulement, l'écho rallume une flamme.
	var first: bool = not GameState.flags.get("echo_" + id, false)
	GameState.flags["echo_" + id] = true
	if first and ch.has_method("gain_flame"):
		ch.gain_flame(1)
	# Ce qui a été dit à l'oral s'écrit dans le carnet, en langage courant.
	var note := str(line.get("carnet", ""))
	if note != "" and not GameState.heard.any(func(h): return h.get("texte", "") == note):
		GameState.heard.append({"texte": note, "qui": str(line.get("carnet_qui", line.get("qui", "")))})
		ch.carnet.refresh()
		ch.notify_learned("Noté dans le carnet : « %s »" % note)
	# Cinq échos entendus : Tav n'aime pas ça. (Le seuil reste à cinq même
	# s'il en manque un en jeu, comme l'écho du phare à venir.)
	var heard := 0
	for k in echos:
		if not k.begins_with("_") and GameState.flags.get("echo_" + k, false):
			heard += 1
	if heard >= ECHOS_FOR_TAV and not GameState.flags.get("cinq_echos_vu", false):
		GameState.flags["cinq_echos_vu"] = true
		var tav_line := str(Textes.data().get("tav", {}).get("cinq_echos", ""))
		if tav_line != "":
			await ch.ui.say("Voix", tav_line, ch.TAV_VOICE)
	GameState.save()
	ch.busy = false
	ch.player.can_move = true
