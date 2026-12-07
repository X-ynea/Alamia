class_name FlashIlo
extends Node3D
## Sous-zone 1.3.2 : le flash d'Ilo. Aël touche la main d'Ilo, au bout de la
## jetée : l'image se fige, le givre gagne l'écran puis recule, et les couleurs
## chaudes du soir reviennent. C'est le même port, vivant, le soir de l'arrivée
## de l'étranger. Personne ne voit Aël : c'est un souvenir. Tav se tait.
## 1. Ilo, au beffroi, va sonner les cloches du soir. Une barque inconnue
##    arrive du sud, à contre-jour ; le port se tait, les têtes se tournent.
##    L'étranger (jamais de visage) monte sur le quai et parle à Ilo. La main
##    d'Ilo retombe : on n'entend jamais le bon ordre. La pièce d'Alkka.
## 2. Ilo cache la pièce dans sa barque, puis court chez le Gardien. Aël le
##    suit librement ; s'il traîne, un villageois arrête Ilo. Près des filets,
##    des enfants chantonnent la comptine.
## 3. Chez le Gardien : la fresque intacte, l'ordre (soleil, mer, Vertu), qui
##    entre dans le carnet. Le Gardien prend sa lanterne et sort : au seuil,
##    l'image se fige, les couleurs se vident. À sa place se dresse le golem.
## Personnages provisoires (statues réchauffées, silhouettes en code) en
## attendant les modèles animés de l'autrice.
## Réglages : data/rivage.json → « flash_ilo » ; textes : data/textes.json → « flash_ilo ».

const ILO_VOICE := Color(0.98, 0.82, 0.55)
const STRANGER_VOICE := Color(1.0, 0.66, 0.42)
const GARDIEN_VOICE := Color(0.8, 0.84, 0.9)
const VILLAGE_VOICE := Color(0.95, 0.9, 0.8)

var ch: Node
var port: Node
var data: Dictionary
var texts: Dictionary
var active := false               # le souvenir est en cours
var step := ""                    # « arrivee », « course », « maison », « fin »
var ilo: Node3D
var stranger: Node3D
var stranger_boat: Node3D
var gardien: Node3D
var _lantern: Node3D
var _living: Array = []           # habitants du souvenir (copies vivantes des statues)
var _children: Array = []
var _houses: Array = []
var _overlay: ColorRect
var _fx: ShaderMaterial
var _sounds: Array = []           # ambiance du village vivant
var _theme: AudioStreamPlayer
var _saved_light: Dictionary = {}
var _hidden: Array = []           # nœuds du présent cachés pendant le souvenir
var _route_i := 0
var _villager_i := 0
var _held_by: Node3D = null       # le villageois qui retient Ilo
var _comptine_t := 0.0
var _comptine_said := false
var _cut_hidden: Array = []
var _rng := RandomNumberGenerator.new()
var _gull_t := 12.0


func setup(chapter: Node, owner_port: Node) -> void:
	ch = chapter
	port = owner_port
	data = Textes.rivage().get("flash_ilo", {})
	texts = Textes.data().get("flash_ilo", {})
	_rng.seed = 1332
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx = ShaderMaterial.new()
	_fx.shader = load("res://shaders/flash_ecran.gdshader")
	_overlay.material = _fx
	_overlay.visible = false
	layer.add_child(_overlay)
	set_process(false)


func _v(p: Array, y := 0.1) -> Vector3:
	return Vector3(float(p[0]), y, float(p[1]))


func _name(who: String) -> String:
	return str(texts.get("noms", {}).get(who, who))


func _voice(who: String) -> Color:
	match who:
		"ilo": return ILO_VOICE
		"etranger": return STRANGER_VOICE
		"gardien": return GARDIEN_VOICE
	return VILLAGE_VOICE


## Pendant le souvenir, on ne marche que sur le port, la jetée et le village
## (et jamais sur l'eau du bassin, qui n'est pas gelée).
func walkable(pos: Vector3) -> bool:
	var allowed: Array = data.get("limites", ["port", "jetee", "village", "gardien"])
	var z: String = ch.zone_at(pos)
	if not (z in allowed):
		return false
	if z == "port":
		var b: Array = Textes.rivage().get("port", {}).get("bassin", [38, 5, 54, 16])
		if pos.x >= float(b[0]) and pos.z >= float(b[1]) and pos.z <= float(b[3]):
			return false
	return true


# ---------------------------------------------------------------- Entrée

func start() -> void:
	if active or ch.busy:
		return
	active = true
	step = "arrivee"
	ch.busy = true
	ch.player.can_move = false
	ch.player.velocity = Vector3.ZERO
	# L'image se fige : le givre gagne l'écran depuis les bords.
	_overlay.visible = true
	_fx.set_shader_parameter("warm", 0.0)
	_fx.set_shader_parameter("desat", 0.0)
	_fx.set_shader_parameter("core", 0.0)
	_fx.set_shader_parameter("edge", 1.3)
	ch.sfx.play("flash_ilo.entree")
	ch.create_tween().tween_property(ch.music, "volume_db", -60.0, 1.0)
	var t := create_tween()
	t.tween_method(func(v): _fx.set_shader_parameter("edge", v), 1.3, -0.1, 0.9).set_trans(Tween.TRANS_SINE)
	await t.finished
	ch.in_flash = true
	_fx.set_shader_parameter("core", 1.5)
	_fx.set_shader_parameter("edge", 1.5)
	_enter_past()
	await get_tree().create_timer(0.3).timeout
	# Les couleurs chaudes reviennent d'un coup ; le givre recule vers le centre.
	_fx.set_shader_parameter("warm", 0.55)
	var t2 := create_tween()
	t2.tween_method(func(v): _fx.set_shader_parameter("core", v), 1.5, -0.1, 1.4).set_trans(Tween.TRANS_SINE)
	await t2.finished
	set_process(true)
	await _arrival()


## Le monde du présent s'efface, celui du soir apparaît.
func _enter_past() -> void:
	port.set_era(true)
	if ch.jetee:
		ch.jetee.set_era(true)
	_hidden.clear()
	var hab := ch.get_node_or_null("Habillage")
	if hab:
		_hide(hab)
	for e in ch.echos.values():
		_hide(e)
	for m in get_tree().get_nodes_in_group("ames"):
		_hide(m)
	if ch.golem:
		_hide(ch.golem)
		ch.golem.set_process(false)
		ch.golem.set_physics_process(false)
	_fresco_era(true)
	if ch.snow_fx:
		ch.snow_fx.emitting = false
	_build_people()
	_build_houses()
	# La lumière du soir.
	_saved_light = {
		"sun_color": ch.sun.light_color, "sun_energy": ch.sun.light_energy, "sun_rot": ch.sun.rotation_degrees,
		"ambient": ch.env.ambient_light_color, "fog": ch.env.fog_light_color, "fog_d": ch.env.fog_density,
		"bg": ch.env.background_color,
	}
	ch.sun.light_color = Color(1.0, 0.7, 0.48)
	ch.sun.light_energy = 1.25
	ch.sun.rotation_degrees = Vector3(-16, 205, 0)
	ch.env.ambient_light_color = Color(0.8, 0.68, 0.62)
	ch.env.fog_light_color = Color(0.98, 0.8, 0.66)
	ch.env.fog_density = 0.0026
	ch.env.background_color = Color(0.86, 0.66, 0.55)
	# Le village vivant : voix, rires, cordages, et les vagues.
	for k in ["flash_ilo.village", "flash_ilo.vagues"]:
		var p: AudioStreamPlayer = ch.sfx.loop(k)
		if p:
			_sounds.append(p)
	if ch.wind:
		ch.wind.volume_db = -60.0


func _hide(n: Node) -> void:
	if n is Node3D and (n as Node3D).visible:
		(n as Node3D).visible = false
		_hidden.append(n)


## La fresque, chez le Gardien : intacte pendant le souvenir.
func _fresco_era(past: bool) -> void:
	if ch.maison == null or ch.maison.fresque == null:
		return
	var root: Node = ch.maison.fresque.get_parent()
	for c in root.get_children():
		if c is Label3D:
			if c in ch.maison._hidden_labels:
				(c as Label3D).visible = not past
			continue
		if c is Interactable:
			continue
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is StandardMaterial3D:
			continue           # la peinture
		if c is Node3D:
			(c as Node3D).visible = not past


# ---------------------------------------------------------------- Habitants

## Une personne vivante (provisoire) : le modèle de la statue, réchauffé.
func _person(model: String, pos: Vector3, rot: float, cloth: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot
	add_child(root)
	var n := Models.spawn(root, model, Vector3.ZERO, 0.0)
	Port.own_meshes(n)
	if n:
		var skin := Decor.flat(cloth, 0.85)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var nm := str(mi.name).to_lower()
			if "socle" in nm or "cristal" in nm or "eclat" in nm:
				(mi as MeshInstance3D).visible = false
			else:
				(mi as MeshInstance3D).material_override = skin
	else:
		Decor.mesh(root, CapsuleMesh.new(), Vector3(0, 0.9, 0), Decor.flat(cloth), Vector3.ZERO, Vector3(0.45, 0.9, 0.45))
	# Respiration : un léger mouvement (eux sont vivants).
	var t := root.create_tween().set_loops()
	t.tween_property(root, "scale:y", 1.015, 1.4 + _rng.randf() * 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(root, "scale:y", 1.0, 1.4 + _rng.randf() * 0.5).set_trans(Tween.TRANS_SINE)
	return root


func _build_people() -> void:
	var palette := [Color(0.62, 0.38, 0.3), Color(0.38, 0.44, 0.56), Color(0.55, 0.5, 0.34), Color(0.46, 0.34, 0.42),
			Color(0.36, 0.46, 0.38), Color(0.66, 0.52, 0.4)]
	var k := 0
	# Les âmes du village et du port, vivantes, à la place de leurs statues.
	var list: Array = []
	for s in Textes.load_json("res://data/habillage.json").get("statues", []):
		var p: Array = s["pos"]
		if float(p[1]) < 40.0:
			list.append(s)
	list.append_array(Textes.rivage().get("port", {}).get("statues", []))
	for s in list:
		var p: Array = s["pos"]
		var rot := deg_to_rad(float(s.get("rot", 0))) + PI
		_living.append(_person(str(s["modele"]), Vector3(p[0], 0.1, p[1]), rot, palette[k % palette.size()]))
		k += 1
	# Ilo, au beffroi, la main sur la corde de la première cloche.
	ilo = _person("statues/statue_pecheur.glb", _v(data.get("ilo_cloche", [35.9, 9.9])), PI, Color(0.72, 0.5, 0.22))
	var cap := Decor.mesh(ilo, Decor.sphere_mesh(0.17, 8, 4), Vector3(0, 1.72, 0), Decor.flat(Color(0.75, 0.22, 0.16)))
	cap.scale = Vector3(1, 0.6, 1)
	# Les enfants près des filets.
	for c in data.get("enfants", []):
		var child := _person("statues/statue_enfant_debout.glb", _v(c), _rng.randf() * TAU, palette[(k + 2) % palette.size()])
		child.scale = Vector3.ONE * 0.9
		_children.append(child)
		var hop := child.create_tween().set_loops()
		hop.tween_property(child, "position:y", 0.28, 0.32 + _rng.randf() * 0.1).set_trans(Tween.TRANS_SINE)
		hop.tween_property(child, "position:y", 0.1, 0.32).set_trans(Tween.TRANS_SINE)
		hop.tween_interval(_rng.randf_range(0.2, 0.9))
		k += 1
	# Le Gardien, chez lui, devant la fresque (provisoire : statue de garde).
	gardien = _person("statues/statue_garde.glb", _v(data.get("gardien", [-34.0, 17.4])), 0.0, Color(0.4, 0.42, 0.5))
	_lantern = Models.spawn(gardien, "objets/lanterne.glb", Vector3(0.45, 0.0, 0.25), 0.0, 0.8)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.68, 0.36)
	glow.light_energy = 1.2
	glow.omni_range = 5.0
	glow.position = Vector3(0.45, 0.6, 0.25)
	gardien.add_child(glow)
	# L'étranger et sa barque, au large, au sud.
	_build_stranger()


## L'étranger : une silhouette en manteau de voyage, la capuche rabattue. On
## ne voit jamais son visage : sous la capuche, il n'y a que de l'ombre.
func _build_stranger() -> void:
	stranger = Node3D.new()
	stranger.name = "Etranger"
	add_child(stranger)
	var coat := Decor.flat(Color(0.16, 0.14, 0.15), 0.95)
	var shadow := Decor.flat(Color(0.0, 0.0, 0.0))
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var body := CylinderMesh.new()
	body.top_radius = 0.22
	body.bottom_radius = 0.42
	body.height = 1.45
	Decor.mesh(stranger, body, Vector3(0, 0.75, 0), coat)
	Decor.mesh(stranger, Decor.sphere_mesh(0.28, 10, 6), Vector3(0, 1.62, -0.03), coat, Vector3.ZERO, Vector3(1.0, 1.15, 1.05))
	var hood := CylinderMesh.new()
	hood.top_radius = 0.0
	hood.bottom_radius = 0.2
	hood.height = 0.35
	Decor.mesh(stranger, hood, Vector3(0, 1.85, -0.12), coat, Vector3(-0.5, 0, 0))
	# Le creux de la capuche : de l'ombre, pas de visage.
	Decor.mesh(stranger, Decor.sphere_mesh(0.2, 10, 6), Vector3(0, 1.6, 0.14), shadow, Vector3.ZERO, Vector3(0.85, 0.95, 0.5), false)
	# Un liseré de lumière : il est à contre-jour.
	var rim := OmniLight3D.new()
	rim.light_color = Color(1.0, 0.55, 0.3)
	rim.light_energy = 1.4
	rim.omni_range = 2.2
	rim.position = Vector3(0, 1.5, -0.9)
	stranger.add_child(rim)
	stranger.visible = false
	# Sa barque : une autre forme que celles d'Alamia, et une voile d'une
	# couleur qu'on n'a jamais vue sur l'île.
	stranger_boat = Node3D.new()
	stranger_boat.name = "BarqueEtranger"
	add_child(stranger_boat)
	var shape := Node3D.new()           # la proue regarde vers l'avant (+z) : elle avance dans le bon sens
	shape.rotation.y = PI
	stranger_boat.add_child(shape)
	var hull := Decor.flat(Color(0.2, 0.17, 0.15), 0.9)
	Decor.mesh(shape, Decor.box_mesh(Vector3(1.4, 0.5, 4.2)), Vector3(0, 0.15, 0), hull)
	var prow := PrismMesh.new()
	prow.size = Vector3(1.4, 1.2, 0.5)
	Decor.mesh(shape, prow, Vector3(0, 0.15, -2.3), hull, Vector3(PI / 2.0, 0, 0))
	Decor.mesh(shape, CylinderMesh.new(), Vector3(0, 1.9, -0.3), hull, Vector3.ZERO, Vector3(0.07, 1.8, 0.07))
	var sc: Array = data.get("couleur_voile", [0.55, 0.12, 0.12])
	var sail := Decor.flat(Color(sc[0], sc[1], sc[2]), 0.8)
	sail.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sm := PrismMesh.new()
	sm.size = Vector3(1.8, 2.6, 0.03)
	sm.left_to_right = 0.0
	Decor.mesh(shape, sm, Vector3(0.0, 2.0, 0.3), sail, Vector3(0, PI / 2.0, 0))
	stranger_boat.visible = false


## Des maisons (le kit du village) là où, dans le présent, il n'y a que des ruines.
func _build_houses() -> void:
	for r in Textes.load_json("res://data/habillage.json").get("ruines", []):
		var p: Array = r["pos"]
		var h := Models.house(self, Vector3(p[0], 0.1, p[1]), deg_to_rad(float(r.get("rot", 0))), 2)
		if h:
			_houses.append(h)


# ---------------------------------------------------------------- 1. L'arrivée

func _say(line: Array, who_node: Node3D = null) -> void:
	var who := str(line[0])
	var marker: MeshInstance3D = null
	if who_node:
		var pm := PrismMesh.new()
		pm.size = Vector3(0.25, 0.3, 0.25)
		marker = Decor.mesh(who_node, pm, Vector3(0, 2.35, 0), Decor.glow(_voice(who), 1.5), Vector3(PI, 0, 0), Vector3.ONE, false)
	await ch.ui.say(_name(who), str(line[1]), _voice(who))
	if marker:
		marker.queue_free()


func _arrival() -> void:
	ch.cam_focus = ilo
	ch.cam_zoom = 11.0
	await get_tree().create_timer(1.6).timeout
	# Une barque inconnue arrive du sud, à contre-jour dans le soleil couchant.
	var path: Array = []
	for p in data.get("barque_etranger", []):
		path.append(_v(p, -0.25))
	stranger_boat.visible = true
	stranger_boat.position = path[0]
	stranger.visible = true
	ch.cam_focus = stranger_boat
	ch.cam_zoom = 15.0
	_theme = ch.sfx.loop("flash_ilo.theme_aleph")
	if _theme:
		_theme.bus = &"Musique"
		_theme.volume_db = -50.0
		create_tween().tween_property(_theme, "volume_db", ch.sfx.base_db("flash_ilo.theme_aleph"), 3.0)
	var hush := create_tween()
	for s in _sounds:
		hush.parallel().tween_property(s, "volume_db", -30.0, 8.0)
	_turn_heads(path[path.size() - 1], 6.0)
	await _move_along(stranger_boat, path, 3.0, func(): stranger.position = stranger_boat.position + Vector3(0, 0.3, 0.6))
	ch.sfx.play("flash_ilo.barque_quai")
	# L'étranger monte sur le quai.
	var quay := _v(data.get("etranger_quai", [37.2, 9.9]))
	await _move_along(stranger, [stranger.position, quay], 1.2)
	stranger.rotation.y = Models.facing(ilo.position - stranger.position)
	ilo.rotation.y = Models.facing(stranger.position - ilo.position)
	ch.cam_focus = ilo
	ch.cam_zoom = 8.5
	var lines: Array = texts.get("arrivee", [])
	for i in lines.size():
		var line: Array = lines[i]
		if i == 3:
			# Il lève les yeux vers les cloches.
			var look := create_tween()
			look.tween_property(stranger, "rotation:x", -0.18, 0.6)
		if i == 7:
			await get_tree().create_timer(1.2).timeout          # un silence
		if i == 8:
			var bow := create_tween()
			bow.tween_property(ilo, "rotation:x", 0.22, 0.7)    # il baisse la tête avec respect
		await _say(line, stranger if line[0] == "etranger" else ilo)
		if i == 3:
			stranger.rotation.x = 0.0
	ilo.rotation.x = 0.0
	# Sous le choc, la main d'Ilo retombe de la corde : il ne sonne jamais.
	var drop := create_tween()
	drop.tween_property(ilo, "position", ilo.position + Vector3(0, 0, 0.35), 0.6)
	await drop.finished
	# L'étranger rit doucement et lui tend la pièce d'Alkka.
	var coin := Decor.mesh(self, CylinderMesh.new(), stranger.position + Vector3(0, 1.1, 0), Decor.flat(Color(0.85, 0.7, 0.3), 0.3),
			Vector3(PI / 2.0, 0, 0), Vector3(0.09, 0.012, 0.09))
	await _say(texts.get("piece", ["etranger", ""]), stranger)
	ch.sfx.play("flash_ilo.piece")
	var give := create_tween()
	give.tween_property(coin, "position", ilo.position + Vector3(0, 1.0, 0), 0.8).set_trans(Tween.TRANS_SINE)
	await give.finished
	coin.reparent(ilo)
	# Il s'éloigne pour découvrir le reste de l'île et disparaît entre les maisons.
	var away: Array = [stranger.position]
	for p in data.get("etranger_depart", []):
		away.append(_v(p))
	_walk_away(stranger, away)
	ch.cam_focus = ilo
	await get_tree().create_timer(2.0).timeout
	# Ilo cache la pièce dans sa barque.
	var hide_at := _v(data.get("ilo_barque", [37.4, 13.9]))
	await _move_along(ilo, [ilo.position, hide_at], 1.6)
	ilo.rotation.y = Models.facing(Vector3(1, 0, 0))
	var bend := create_tween()
	bend.tween_property(ilo, "rotation:x", 0.45, 0.5)
	bend.tween_callback(coin.queue_free)
	bend.tween_property(ilo, "rotation:x", 0.0, 0.5)
	await bend.finished
	await _say(texts.get("ilo_part", ["ilo", ""]), ilo)
	# On le suit librement.
	if _theme:
		create_tween().tween_property(_theme, "volume_db", -60.0, 3.0)
	var back := create_tween()
	for s in _sounds:
		back.parallel().tween_property(s, "volume_db", ch.sfx.base_db(str(s.get_meta("key", ""))), 3.0)
	_turn_heads(Vector3.INF, 0.0)
	step = "course"
	_route_i = 0
	ch.cam_focus = null
	ch.cam_zoom = 14.0
	ch.busy = false
	ch.player.can_move = true


## Les têtes se tournent vers la mer (`to`), ou chacun reprend sa pose.
func _turn_heads(to: Vector3, duration: float) -> void:
	for p in _living:
		var n: Node3D = p
		if not n.has_meta("rot0"):
			n.set_meta("rot0", n.rotation.y)
		var goal: float = n.get_meta("rot0") if to == Vector3.INF else Models.facing(to - n.position)
		var t := create_tween()
		t.tween_interval(_rng.randf_range(0.0, duration * 0.6))
		t.tween_property(n, "rotation:y", goal, 1.2).set_trans(Tween.TRANS_SINE)


func _move_along(n: Node3D, path: Array, speed: float, each := Callable()) -> void:
	for k in range(1, path.size()):
		var a: Vector3 = n.position
		var b: Vector3 = path[k]
		var dir := b - a
		if Vector2(dir.x, dir.z).length() > 0.05:
			n.rotation.y = Models.facing(Vector3(dir.x, 0, dir.z))
		var t := create_tween()
		t.tween_property(n, "position", b, a.distance_to(b) / maxf(speed, 0.1))
		while t.is_running():
			if each.is_valid():
				each.call()
			await get_tree().process_frame


func _walk_away(n: Node3D, path: Array) -> void:
	await _move_along(n, path, 1.3)
	var fade := create_tween()
	fade.tween_property(n, "scale", Vector3(1, 1, 1) * 0.01, 0.4)
	await fade.finished
	n.visible = false


# ---------------------------------------------------------------- 2. La course

func _process(delta: float) -> void:
	if not active:
		return
	_gull_t -= delta
	if _gull_t <= 0.0:
		_gull_t = ch.sfx.random_delay("flash_ilo.mouettes", Vector2(10, 25))
		ch.sfx.play("flash_ilo.mouettes")
	_update_children(delta)
	if step == "course":
		_run_ilo(delta)
	elif step == "seuil":
		_wait_at_door()


## Ilo court vers la maison du Gardien. S'il distance trop Aël, un villageois
## l'arrête pour lui parler, jusqu'à ce qu'Aël le rejoigne.
func _run_ilo(delta: float) -> void:
	var route: Array = data.get("route_ilo", [])
	if _route_i >= route.size():
		step = "seuil"
		return
	var p: Vector3 = ch.player.global_position
	var far: bool = Vector2(p.x - ilo.position.x, p.z - ilo.position.z).length() > float(data.get("attente_m", 9.0))
	if _held_by:
		if not far and not ch.ui.busy:
			ch.ui.say(_name("ilo"), str(texts.get("ilo_repond", "")), ILO_VOICE, true)
			_held_by = null
		return
	if far:
		var near := _nearest_villager(ilo.position, 5.0)
		if near and _villager_i < 4:
			_held_by = near
			ilo.rotation.y = Models.facing(near.position - ilo.position)
			near.rotation.y = Models.facing(ilo.position - near.position)
			var lines: Array = texts.get("villageois", [])
			if not lines.is_empty() and not ch.ui.busy:
				ch.ui.say(_name("villageois"), str(lines[_villager_i % lines.size()]), VILLAGE_VOICE, true)
			_villager_i += 1
			return
	var goal := _v(route[_route_i])
	var dir := goal - ilo.position
	dir.y = 0.0
	var speed := 4.2 if not far else 2.0
	if dir.length() < 0.2:
		_route_i += 1
		return
	ilo.rotation.y = lerp_angle(ilo.rotation.y, Models.facing(dir), delta * 8.0)
	ilo.position += dir.normalized() * minf(speed * delta, dir.length())
	ilo.position.y = 0.1 + absf(sin(Time.get_ticks_msec() * 0.012)) * 0.08


func _nearest_villager(pos: Vector3, within: float) -> Node3D:
	var best: Node3D = null
	var bd := within
	for v in _living:
		var n: Node3D = v
		var d := Vector2(n.position.x - pos.x, n.position.z - pos.z).length()
		if d < bd and not n.has_meta("parle"):
			best = n
			bd = d
	if best:
		best.set_meta("parle", true)
	return best


## Les enfants jouent près des filets en chantonnant la comptine.
func _update_children(delta: float) -> void:
	if _children.is_empty():
		return
	var c: Vector3 = (_children[0] as Node3D).position
	var d: float = ch.player.global_position.distance_to(c)
	_comptine_t -= delta
	if d < 12.0 and _comptine_t <= 0.0:
		_comptine_t = 14.0
		ch.sfx.play_at("flash_ilo.comptine", c + Vector3(0, 1, 0), 20.0)
		if not _comptine_said and not ch.ui.busy:
			_comptine_said = true
			ch.ui.say("", "« %s »" % str(texts.get("comptine", "")), VILLAGE_VOICE, true)


# ---------------------------------------------------------------- 3. Chez le Gardien

## Ilo laisse la porte ouverte et attend sur le seuil, tant qu'Aël n'est pas
## assez près pour voir l'intérieur.
func _wait_at_door() -> void:
	var door := _v(data.get("seuil", [-28.9, 20.0]))
	var p: Vector3 = ch.player.global_position
	var sees: bool = ch.zone_id == "gardien" or Vector2(p.x - door.x, p.z - door.z).length() < float(data.get("vue_m", 6.5))
	ilo.rotation.y = Models.facing(p - ilo.position)
	if sees and not ch.busy and not ch.ui.busy:
		step = "maison"
		_in_the_house()


func _in_the_house() -> void:
	ch.busy = true
	ch.player.can_move = false
	ch.player.velocity = Vector3.ZERO
	# On voit l'intérieur : les murs côté caméra s'abaissent.
	for w in ch.maison._cut:
		if is_instance_valid(w) and w.visible:
			w.visible = false
			_cut_hidden.append(w)
	ch.cam_focus = gardien
	ch.cam_zoom = 9.0
	await _move_along(ilo, [ilo.position, _v(data.get("ilo_maison", [-32.6, 19.0]))], 2.2)
	ilo.rotation.y = Models.facing(gardien.position - ilo.position)
	gardien.rotation.y = Models.facing(ilo.position - gardien.position)
	for line in texts.get("gardien", []):
		await _say(line, gardien if line[0] == "gardien" else ilo)
	# Devant la fresque, il montre chaque image, de gauche à droite.
	gardien.rotation.y = Models.facing(Vector3(0, 0, -1))
	var words: Array = ["tal", "aR", "mau"]
	var root: Node3D = ch.maison.fresque.get_parent()
	var fl: Array = texts.get("fresque", [])
	for i in fl.size():
		var lab := _fresco_word(root, i)
		var pt := create_tween()
		pt.tween_property(gardien, "position:x", root.global_position.x + (i - 1) * 1.6, 0.6)
		if lab:
			pt.parallel().tween_property(lab, "modulate", Color(1.4, 1.1, 0.6, 1.0), 0.4)
		await _say(fl[i], gardien)
		if lab:
			lab.modulate = Color(0.35, 0.22, 0.14, 0.85)
	var fresh: Array = ch.carnet.learn_words(words)
	GameState.words = ch.carnet.known_words
	GameState.flags["ordre_cloches"] = true
	ch.carnet.set_flag("flash_ilo")
	GameState.flags["flash_ilo"] = true
	if not fresh.is_empty():
		ch.notify_learned(str(texts.get("carnet_ordre", "")))
	# Plus doucement, une main sur l'épaule d'Ilo.
	gardien.rotation.y = Models.facing(ilo.position - gardien.position)
	var lean := create_tween()
	lean.tween_property(gardien, "position", gardien.position.lerp(ilo.position, 0.35), 0.6)
	await lean.finished
	await _say(texts.get("va_sonner", ["gardien", ""]), gardien)
	# Ilo sort en courant ; le Gardien reste un instant face à la porte.
	var door := _v(data.get("seuil", [-28.9, 20.0]))
	_walk_away(ilo, [ilo.position, door, door + Vector3(6, 0, 1)])
	await get_tree().create_timer(1.4).timeout
	gardien.rotation.y = Models.facing(door - gardien.position)
	for line in texts.get("gardien_seul", []):
		await _say(line, gardien)
		await get_tree().create_timer(0.8).timeout
	# Il prend sa lanterne et sort, bras levé, pour vérifier qu'Ilo sonne bien.
	if _lantern:
		var lift := create_tween()
		lift.tween_property(_lantern, "position", Vector3(0.35, 1.9, 0.15), 0.6)
	await _move_along(gardien, [gardien.position, door + Vector3(-1.4, 0, 0), door], 1.4)
	await _leave_past(door)


func _fresco_word(root: Node3D, i: int) -> Label3D:
	var labels: Array = []
	for c in root.get_children():
		if c is Label3D and not (c in ch.maison._hidden_labels):
			labels.append(c)
	return labels[i] if i < labels.size() else null


# ---------------------------------------------------------------- Retour

## Au seuil : l'image se fige, les couleurs se vident d'un coup. Le port vivant
## laisse place au monde mort. À la place exacte du Gardien, le golem.
func _leave_past(door: Vector3) -> void:
	step = "fin"
	ch.sfx.play("flash_ilo.sortie")
	_fx.set_shader_parameter("desat", 1.0)
	_fx.set_shader_parameter("warm", 0.0)
	await get_tree().create_timer(0.7).timeout
	ch.sfx.play("flash_ilo.givre_forme")
	_exit_past()
	ch.in_flash = false
	# Le golem, bras levé dans la même pose, immobile : il s'éveille.
	if ch.golem:
		ch.golem.global_position = Vector3(door.x + 0.4, 0.0, door.z)
		ch.golem.rotation.y = Models.facing(Vector3(1, 0, 0))
		ch.golem.visible = true
	ch.cam_focus = null
	ch.cam_zoom = 14.0
	var t := create_tween()
	t.tween_method(func(v): _fx.set_shader_parameter("desat", v), 1.0, 0.0, 1.2)
	await t.finished
	_overlay.visible = false
	ch.busy = false
	ch.player.can_move = true
	# Le chantonnement de Tav reprend.
	ch.sfx.play("tav.fredonne")
	ch.create_tween().tween_property(ch.music, "volume_db", ch.MUSIC_DB, 3.0)
	ch.ui.say("Voix", str(Textes.tav("retour_flash")), ch.TAV_VOICE, true)
	if ch.jetee:
		ch.jetee.refresh()
		ch.jetee.ilo_spot.enabled = false
	GameState.save()
	active = false
	step = ""
	# Deux ou trois secondes immobile, le temps de s'éloigner ; puis il rugit.
	await get_tree().create_timer(2.6).timeout
	if ch.golem:
		ch.golem.set_process(true)
		ch.golem.set_physics_process(true)
		ch.golem.roar(ch.player.global_position)


func _exit_past() -> void:
	set_process(false)
	port.set_era(false)
	if ch.jetee:
		ch.jetee.set_era(false)
	for n in _hidden:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	_hidden.clear()
	for w in _cut_hidden:
		if is_instance_valid(w):
			w.visible = true
	_cut_hidden.clear()
	_fresco_era(false)
	for list in [_living, _children, _houses]:
		for n in list:
			if is_instance_valid(n):
				n.queue_free()
		list.clear()
	for n in [ilo, stranger, stranger_boat, gardien]:
		if is_instance_valid(n):
			n.queue_free()
	for s in _sounds:
		if is_instance_valid(s):
			s.queue_free()
	_sounds.clear()
	if _theme:
		_theme.queue_free()
		_theme = null
	if ch.snow_fx:
		ch.snow_fx.emitting = Options.particles(500) > 0
	if not _saved_light.is_empty():
		ch.sun.light_color = _saved_light["sun_color"]
		ch.sun.light_energy = _saved_light["sun_energy"]
		ch.sun.rotation_degrees = _saved_light["sun_rot"]
		ch.env.ambient_light_color = _saved_light["ambient"]
		ch.env.fog_light_color = _saved_light["fog"]
		ch.env.fog_density = _saved_light["fog_d"]
		ch.env.background_color = _saved_light["bg"]
