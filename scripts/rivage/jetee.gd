class_name Jetee
extends Node3D
## Sous-zone 1.3.1 : la jetée d'Ilo, à l'est du port.
## Une longue jetée de pierre, étroite, bordée de deux parapets bas. Au bout,
## la statue d'Ilo, la main tendue vers sa barque ; une brèche dans la glace
## barre le chemin.
## - Une boule de neige (A3) se forme en haut d'une pente, au port, dévale
##   jusqu'à la mer et s'y brise, puis se reforme, sans fin. Aël pousse une
##   planche (un bordage tombé) en travers de son chemin : la boule la cogne et
##   tourne vers la jetée. Les parapets la guident comme une gouttière : elle
##   file tout droit en grossissant. Assez grosse, elle se tasse dans la brèche
##   et gèle : un pont. Si elle touche Aël, une flamme s'éteint et elle éclate.
##   On s'abrite derrière, à l'entrée, ou dans la niche du parapet nord.
## - La première fois qu'Aël avance sur la jetée : l'ombre immense du crabe
##   monte de la mer, s'arrête sous Aël devant la brèche, puis passe sous la
##   glace du port et file vers la baie. Tav : « Ce n'est rien. »
## - Toucher la main d'Ilo : le flash d'Ilo (flash_ilo.gd). Après le flash,
##   dans sa barque : la pièce d'Alkka, « Ilo, du Rivage. » et le texte caché C.
## Réglages : data/rivage.json → « jetee » ; sons : data/sons.json → « jetee ».

const ZONE := "jetee"
const Z_MID := 20.0

var ch: Node
var data: Dictionary
var ball: Node3D                  # la boule de neige
var _ball_mesh: MeshInstance3D
var ball_radius := 0.35
var _path: Array = []             # points du trajet de la boule en cours
var _seg := 0                     # segment en cours
var _seg_t := 0.0
var _wait := 0.0
var _onto_jetty := false          # cette boule a cogné la planche
var _dist := 0.0                  # distance roulée depuis le haut de la pente
var _settling := false            # la boule se tasse dans la brèche
var _roll: AudioStreamPlayer3D
var plank: Node3D
var plank_spot: Interactable
var plank_placed := false
var plank_broken := false
var filled := false               # la brèche est comblée
var _breach_body: StaticBody3D
var _breach_fill: MeshInstance3D
var ilo_spot: Interactable
var barque_spot: Interactable
var crab_shadow: Node3D
var crab_seen := false
var _hidden_labels: Array = []
var _rng := RandomNumberGenerator.new()
var _far_crack_t := 60.0
var present_nodes: Array = []     # brèche, statue d'Ilo, barque, talus, planche : présent seulement


func setup(chapter: Node) -> void:
	ch = chapter
	data = Textes.rivage().get(ZONE, {})
	if data.is_empty():
		return
	_rng.seed = 1331
	filled = GameState.flags.get("breche_comblee", false)
	plank_broken = filled
	crab_seen = GameState.flags.get("crabe_jetee_vu", false)
	_build_jetty()
	var n0 := get_child_count()
	_build_breach()
	_build_slope()
	_build_plank()
	_build_ilo()
	for c in get_children().slice(n0):
		if not (c is StaticBody3D):
			present_nodes.append(c)
	_build_ball()
	_build_crab_shadow()
	_far_crack_t = ch.sfx.random_delay("port.glace_lointaine", Vector2(40, 90))


func _v(p: Array, y := 0.1) -> Vector3:
	return Vector3(float(p[0]), y, float(p[1]))


func _lane() -> Array:
	return data.get("allee", [18.2, 21.8])


# ---------------------------------------------------------------- Décor

## Les parapets de pierre, avec une ouverture pour la niche (un vieil escalier
## d'amarrage qui descend vers la glace du bassin), et des bittes d'amarrage.
func _build_jetty() -> void:
	var r: Array = Textes.rivage().get("sous_zones", []).filter(func(z): return z["id"] == ZONE)[0]["rect"]
	var x0: float = r[0]
	var x1: float = r[2]
	var lane := _lane()
	var niche: Array = data.get("niche", [45.4, 47.2])
	var stone := Decor.flat(Color(0.5, 0.5, 0.52), 0.95)
	var stone2 := Decor.flat(Color(0.44, 0.44, 0.47), 0.95)
	# Dallage de la jetée (pierres grises, un peu de neige entre elles).
	var x := x0 + 0.2
	while x < x1 - 0.2:
		var w := _rng.randf_range(0.9, 1.4)
		var slab := Decor.mesh(self, Decor.box_mesh(Vector3(w - 0.06, 0.05, float(lane[1]) - float(lane[0]) - 0.1)),
				Vector3(x + w * 0.5, 0.115, Z_MID), stone if _rng.randf() < 0.6 else stone2,
				Vector3(0, 0, _rng.randf_range(-0.01, 0.01)), Vector3.ONE, false)
		Models.snow(slab, _rng.randf_range(0.1, 0.4))
		x += w
	# Parapets bas (nord et sud) : on ne les franchit pas.
	for side in [0, 1]:
		var z: float = float(lane[side]) + (-0.2 if side == 0 else 0.2)
		var segs: Array = [[x0, x1]]
		if side == 0:
			segs = [[x0, float(niche[0])], [float(niche[1]), x1]]
		for sg in segs:
			var a: float = sg[0]
			var b: float = sg[1]
			var cx := (a + b) * 0.5
			var wall := Decor.mesh(self, Decor.box_mesh(Vector3(b - a, 0.6, 0.42)), Vector3(cx, 0.4, z), stone)
			Models.snow(wall, 1.0)
			Models.solid_box(self, Vector3(cx, 0.1, z), Vector3(b - a, 1.6, 0.42))
	# Les rebords de part et d'autre des parapets ne se parcourent pas : on
	# ferme l'entrée du rebord sud, et la niche est close sur ses côtés.
	Models.solid_box(self, Vector3(x0 + 0.15, 0.1, (float(lane[1]) + 0.4 + float(r[3])) * 0.5),
			Vector3(0.3, 1.6, float(r[3]) - float(lane[1]) - 0.4))
	Models.solid_box(self, Vector3(x0 + 0.15, 0.1, (float(r[1]) + float(lane[0]) - 0.4) * 0.5),
			Vector3(0.3, 1.6, float(lane[0]) - 0.4 - float(r[1])))
	for nx in niche:
		var side := Decor.mesh(self, Decor.box_mesh(Vector3(0.3, 0.6, float(lane[0]) - float(r[1]))),
				Vector3(float(nx), 0.4, (float(r[1]) + float(lane[0])) * 0.5), stone)
		Models.snow(side, 1.0)
		Models.solid_box(self, Vector3(float(nx), 0.1, (float(r[1]) + float(lane[0])) * 0.5),
				Vector3(0.3, 1.6, float(lane[0]) - float(r[1])))
	# Les flancs de pierre de la jetée, jusque dans l'eau.
	for zz in [float(r[1]), float(r[3])]:
		Decor.mesh(self, Decor.box_mesh(Vector3(x1 - x0, 1.3, 0.3)), Vector3((x0 + x1) * 0.5, -0.5, zz), stone2)
	# La niche : le haut d'un vieil escalier d'amarrage qui descendait vers l'eau.
	var step := Decor.flat(Color(0.46, 0.46, 0.49), 0.95)
	for k in 3:
		var s := Decor.mesh(self, Decor.box_mesh(Vector3(float(niche[1]) - float(niche[0]) - 0.35, 0.1, 0.3)),
				Vector3((float(niche[0]) + float(niche[1])) * 0.5, 0.1 - k * 0.1, float(lane[0]) - 0.25 - k * 0.3), step)
		Models.snow(s, 0.8)
	# Bittes d'amarrage sur le rebord sud.
	for bx in [42.0, 50.0, 54.0, 61.0]:
		var n := Models.spawn(self, "objets/bitte_amarrage.glb", Vector3(bx, 0.1, (float(lane[1]) + float(r[3])) * 0.5 + 0.1), 0.0, 0.8)
		Models.snow(n, 0.6)


## La brèche : un trou dans la glace où l'on voit l'eau noire, des bords
## déchiquetés. On ne passe pas tant qu'elle n'est pas comblée.
func _build_breach() -> void:
	var b: Array = data.get("breche", [57.2, 59.4])
	var lane := _lane()
	var cx := (float(b[0]) + float(b[1])) * 0.5
	var w := float(b[1]) - float(b[0])
	var d := float(lane[1]) - float(lane[0])
	var water := Decor.flat(Color(0.02, 0.05, 0.09), 0.05)
	Decor.mesh(self, Decor.box_mesh(Vector3(w, 0.02, d - 0.1)), Vector3(cx, 0.15, Z_MID), water, Vector3.ZERO, Vector3.ONE, false)
	var ice := Decor.snow(Color(0.6, 0.78, 0.95), 1.0, 0.08)
	for k in 10:
		var side := -1.0 if k % 2 == 0 else 1.0
		Decor.chunk(self, Vector3(cx + side * (w * 0.5 + _rng.randf_range(-0.1, 0.2)), 0.12,
				float(lane[0]) + 0.2 + _rng.randf() * (d - 0.4)), _rng.randf_range(0.25, 0.45), ice, _rng)
	# Le comblement : une masse de neige tassée, gelée.
	_breach_fill = Decor.mesh(self, Decor.sphere_mesh(1.0, 12, 6), Vector3(cx, 0.1, Z_MID),
			Decor.snow(Color(0.74, 0.84, 0.95), 0.6, 0.1), Vector3.ZERO, Vector3(w * 0.62, 0.22, d * 0.5), false)
	_breach_fill.visible = filled
	if not filled:
		_breach_body = StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(w, 2.0, d)
		col.shape = shape
		col.position = Vector3(0, 1.0, 0)
		_breach_body.add_child(col)
		_breach_body.position = Vector3(cx, 0.0, Z_MID)
		add_child(_breach_body)


## La pente, au port : un talus de neige où les boules se forment.
func _build_slope() -> void:
	var top := _v(data.get("pente", [30.5, 15.0]), 0.0)
	var mat := Decor.snow(Color(0.76, 0.81, 0.9), 0.0, 0.12, 1.0)
	var mound := Decor.mesh(self, Decor.sphere_mesh(1.0, 14, 8), top + Vector3(-1.2, 0.0, -1.4), mat,
			Vector3(0, 0.6, 0), Vector3(3.2, 1.5, 2.6))
	mound.name = "Pente"
	Models.solid(self, top + Vector3(-1.4, 0, -1.6), 1.6, 2.0)
	Decor.drift(self, top + Vector3(-2.6, 0.1, 0.4), 1.0, mat, _rng)


## La planche (un bordage de barque tombé), au bas de la pente.
func _build_plank() -> void:
	var p: Dictionary = data.get("planche", {})
	var rest: Array = p.get("repos", [33.2, 25.2, -30])
	plank = Node3D.new()
	plank.name = "Planche"
	add_child(plank)
	var n := Models.spawn(plank, "deco/planche.glb", Vector3.ZERO, 0.0, 1.0)
	if n == null:
		Decor.mesh(plank, Decor.box_mesh(Vector3(2.4, 0.12, 0.32)), Vector3(0, 0.08, 0), Decor.flat(Color(0.42, 0.36, 0.3)))
	else:
		n.scale = Vector3(1.6, 1.0, 1.0)
	_place_plank(rest)
	plank_spot = Interactable.new()
	plank_spot.id = "planche"
	plank_spot.prompt = "Pousser la planche"
	plank_spot.position = Vector3(0, 0.0, 0.6)
	plank.add_child(plank_spot)
	plank_spot.activated.connect(_on_plank)
	if plank_broken:
		plank.visible = false
		plank_spot.enabled = false


func _place_plank(p: Array) -> void:
	plank.position = _v(p, 0.1)
	plank.rotation.y = deg_to_rad(float(p[2]))


## Ilo, au bout de la jetée, la main tendue vers sa barque (statue provisoire).
func _build_ilo() -> void:
	var p := _v(data.get("ilo", [63.4, 20.0]))
	var bp: Array = data.get("barque_ilo", [64.4, 25.4, 80])
	var boat_pos := _v(bp, -0.35)
	var rot := Models.facing(boat_pos - p) + PI
	var st := Models.clean_statue(Models.spawn(self, "statues/statue_pecheur.glb", p, rot + PI, 1.0, 0.45, 2.0))
	Port.own_meshes(st)
	if st == null:
		Decor.frozen_figure(self, p, rot, Decor.snow(Color(0.7, 0.85, 1.0), 1.0))
	Decor.drift(self, p + Vector3(0, 0.05, 0), 0.5, Decor.snow(Color(0.74, 0.79, 0.88), 0.0, 0.12, 1.0), _rng)
	ilo_spot = Interactable.new()
	ilo_spot.id = "ilo"
	ilo_spot.prompt = "Toucher la main d'Ilo"
	ilo_spot.position = p + (boat_pos - p).normalized() * 0.9
	add_child(ilo_spot)
	ilo_spot.activated.connect(_on_ilo)
	# Sa barque, prise dans la glace au pied de la jetée.
	var boat := Models.spawn(self, "objets/barque_b.glb", boat_pos, deg_to_rad(float(bp[2])))
	if boat:
		boat.rotation.z = 0.08
		Models.snow(boat, 0.8)
	Decor.mesh(self, Decor.box_mesh(Vector3(4.0, 0.1, 3.0)), boat_pos + Vector3(0, 0.2, 0),
			Decor.snow(Color(0.55, 0.7, 0.86), 1.0, 0.08), Vector3(0, deg_to_rad(float(bp[2])), 0), Vector3.ONE, false)
	# Le nom gravé sur le plat-bord, et le texte caché C à l'intérieur.
	var lane := _lane()
	var c := str(Inscriptions.data().get("textes_caches", {}).get("C", {}).get("glyphes", ""))
	var hidden := Label3D.new()
	hidden.text = c
	hidden.font = load(Inscriptions.FONT_PATH)
	hidden.font_size = 96
	hidden.pixel_size = 0.0016
	hidden.modulate = Color(0.25, 0.2, 0.18, 0.0)
	hidden.position = boat_pos + Vector3(0, 0.5, 0)
	hidden.rotation.x = -PI / 2.0
	add_child(hidden)
	_hidden_labels.append(hidden)
	barque_spot = Interactable.new()
	barque_spot.id = "barque_ilo"
	barque_spot.prompt = "Fouiller la barque"
	barque_spot.position = Vector3(boat_pos.x, 0.1, float(lane[1]) - 0.3)
	add_child(barque_spot)
	barque_spot.activated.connect(_on_barque)
	refresh()


## Après le flash, la barque peut être fouillée (une fois).
func refresh() -> void:
	if barque_spot:
		barque_spot.enabled = GameState.flags.get("flash_ilo", false) and not ("piece_alkka" in GameState.items)
	if ilo_spot:
		ilo_spot.enabled = filled


## Le présent, ou le soir du flash d'Ilo (pas de brèche, pas de statue).
func set_era(past: bool) -> void:
	for n in present_nodes:
		if is_instance_valid(n) and n is Node3D:
			n.visible = not past
	if past:
		_ball_mesh.visible = false


# ---------------------------------------------------------------- La boule

func _build_ball() -> void:
	ball = Node3D.new()
	ball.name = "Boule"
	add_child(ball)
	_ball_mesh = Decor.mesh(ball, Decor.sphere_mesh(1.0, 16, 10), Vector3.ZERO, Decor.snow(Color(0.8, 0.85, 0.93), 0.0, 0.18, 0.4))
	_reset_ball()


func _reset_ball() -> void:
	_onto_jetty = false
	_settling = false
	_dist = 0.0
	_seg = 0
	_seg_t = 0.0
	_wait = float(data.get("boule", {}).get("pause", 2.5))
	ball_radius = float(data.get("boule", {}).get("rayon", [0.35, 1.25])[0])
	_ball_mesh.visible = false
	_path = _sea_path()
	ball.position = _path[0]


func _sea_path() -> Array:
	return [_v(data.get("pente", [30.5, 15.0]), 0.0), _v(data.get("mer", [38.9, 28.9]), 0.0)]


## Point du chemin de la pente où la planche se trouve (projection).
func _plank_hit_point() -> Vector3:
	var a := _v(data.get("pente", [30.5, 15.0]), 0.0)
	var b := _v(data.get("mer", [38.9, 28.9]), 0.0)
	var p := Vector3(plank.position.x, 0.0, plank.position.z)
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a + ab * t - ab.normalized() * 0.5


func active() -> bool:
	return _ball_mesh.visible


func _process(delta: float) -> void:
	if ch == null or ch.player == null:
		return
	_update_hidden(delta)
	_update_far_cracks(delta)
	_update_ball(delta)
	if not crab_seen and not ch.busy and ch.player.can_move and ch.zone_id == ZONE \
			and ch.player.global_position.x >= float(data.get("crabe", {}).get("declenche_x", 50.0)):
		crab_seen = true
		_crab_passes()


func _update_hidden(delta: float) -> void:
	var p: Vector3 = ch.player.global_position
	for l in _hidden_labels:
		var lab: Label3D = l
		var show: bool = GameState.flags.get("flash_ilo", false) \
				and Vector2(p.x - lab.global_position.x, p.z - lab.global_position.z).length() < 3.2
		lab.modulate.a = move_toward(lab.modulate.a, 0.8 if show else 0.0, delta * 1.5)


## Après la jetée, de temps en temps, un craquement au loin sous la glace.
func _update_far_cracks(delta: float) -> void:
	if not crab_seen or ch.in_flash or not (ch.zone_id in Port.ZONES):
		return
	_far_crack_t -= delta
	if _far_crack_t <= 0.0:
		_far_crack_t = ch.sfx.random_delay("port.glace_lointaine", Vector2(40, 90))
		ch.sfx.play("port.glace_lointaine", -1, false, 0.0)


func _update_ball(delta: float) -> void:
	if ch.in_flash:
		_ball_mesh.visible = false
		return
	if _settling:
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_ball_mesh.visible = true
			_path = _sea_path()
			if plank_placed and not plank_broken:
				_path = [_path[0], _plank_hit_point()]
		return
	var b: Dictionary = data.get("boule", {})
	var speed := float(b.get("vitesse_jetee" if _onto_jetty else "vitesse_pente", 3.2))
	var a: Vector3 = _path[_seg]
	var c: Vector3 = _path[_seg + 1]
	var length := maxf(a.distance_to(c), 0.05)
	var before := ball.position
	_seg_t += speed * delta / length
	if _seg_t >= 1.0:
		ball.position = c
		_end_of_segment()
		return
	ball.position = a.lerp(c, _seg_t)
	# Elle grossit en roulant ; elle descend du talus au début.
	var radii: Array = b.get("rayon", [0.35, 1.25])
	_dist += ball.position.distance_to(before)
	var travelled := _dist
	ball_radius = lerpf(float(radii[0]), float(radii[1]), clampf(travelled / 34.0, 0.0, 1.0))
	var drop := clampf(1.0 - travelled / 3.0, 0.0, 1.0) * 1.1
	_ball_mesh.scale = Vector3.ONE * ball_radius
	_ball_mesh.position.y = ball_radius + 0.1 + drop
	var step := ball.position - before
	if step.length() > 0.0001:
		var dir := step.normalized()
		_ball_mesh.rotate(Vector3(dir.z, 0, -dir.x), step.length() / ball_radius)
	# Elle écrase l'Âme au contact.
	var pp: Vector3 = ch.player.global_position
	if Vector2(pp.x - ball.position.x, pp.z - ball.position.z).length() < ball_radius + 0.35:
		if ch.hurt("boule", ball.position):
			_burst()


func _end_of_segment() -> void:
	_seg += 1
	_seg_t = 0.0
	if _seg < _path.size() - 1:
		return
	var end: Vector3 = _path[_path.size() - 1]
	if not _onto_jetty and plank_placed and not plank_broken and end.distance_to(_sea_path()[1]) > 1.0:
		# Elle cogne la planche et tourne vers la jetée.
		_onto_jetty = true
		ch.sfx.play_at("jetee.boule_planche", ball.position, 26.0)
		var b: Array = data.get("breche", [57.2, 59.4])
		_path = [ball.position, Vector3(38.6, 0.0, Z_MID), Vector3(float(b[0]) + 0.6, 0.0, Z_MID)]
		_seg = 0
		return
	if _onto_jetty:
		_reach_breach()
	else:
		ch.sfx.play_at("jetee.boule_mer", ball.position, 26.0)
		_burst()


## Au bout de la jetée : assez grosse, la boule comble la brèche et gèle.
func _reach_breach() -> void:
	var need := float(data.get("boule", {}).get("rayon_breche", 1.0))
	if filled or ball_radius < need:
		_burst()
		return
	filled = true
	_settling = true
	GameState.flags["breche_comblee"] = true
	GameState.save()
	ch.sfx.play_at("jetee.breche_gele", ball.position, 30.0)
	var b: Array = data.get("breche", [57.2, 59.4])
	var target := Vector3((float(b[0]) + float(b[1])) * 0.5, 0.0, Z_MID)
	var t := create_tween()
	t.tween_property(ball, "position", target, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_ball_mesh, "scale", Vector3(ball_radius * 1.1, ball_radius * 0.35, ball_radius), 0.6)
	await t.finished
	_breach_fill.visible = true
	_breach_fill.scale = Vector3(0.1, 0.1, 0.1)
	var w := float(b[1]) - float(b[0])
	var d := float(_lane()[1]) - float(_lane()[0])
	create_tween().tween_property(_breach_fill, "scale", Vector3(w * 0.62, 0.22, d * 0.5), 0.8)
	if _breach_body:
		_breach_body.queue_free()
		_breach_body = null
	# Le choc a fendu la vieille planche : les boules suivantes vont à la mer.
	plank_broken = true
	plank_placed = false
	plank_spot.enabled = false
	ch.sfx.play_at("jetee.boule_planche", plank.global_position, 26.0)
	create_tween().tween_property(plank, "scale", Vector3(1, 0.05, 1), 0.6)
	refresh()
	_reset_ball()


## La boule éclate : un nuage de neige, puis elle se reforme en haut.
func _burst() -> void:
	ch.sfx.play_at("jetee.boule_eclate", ball.position, 26.0)
	if Options.particles(30) > 0:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.amount = Options.particles(30)
		p.lifetime = 0.9
		p.explosiveness = 0.9
		p.spread = 180.0
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 3.5
		p.gravity = Vector3(0, -6, 0)
		var flake := Decor.sphere_mesh(0.08, 4, 2)
		flake.material = Decor.flat(Color(0.9, 0.94, 1.0))
		p.mesh = flake
		p.position = ball.position + Vector3(0, ball_radius, 0)
		add_child(p)
		p.emitting = true
		get_tree().create_timer(1.5).timeout.connect(p.queue_free)
	_reset_ball()


func _on_plank(_node) -> void:
	if ch.busy or plank_broken:
		return
	plank_placed = not plank_placed
	var p: Dictionary = data.get("planche", {})
	var to: Array = p.get("posee" if plank_placed else "repos", [33.2, 25.2, -30])
	ch.sfx.play_at("jetee.planche", plank.global_position, 20.0)
	var t := create_tween().set_parallel(true)
	t.tween_property(plank, "position", _v(to, 0.1), 0.8).set_trans(Tween.TRANS_SINE)
	t.tween_property(plank, "rotation:y", deg_to_rad(float(to[2])), 0.8).set_trans(Tween.TRANS_SINE)


## Une boule proche : on ne sauvegarde pas.
func save_blocked() -> String:
	if active() and ch.player and ball.position.distance_to(ch.player.global_position) < 7.0:
		return "Une boule de neige approche."
	return ""


# ---------------------------------------------------------------- Le crabe

## L'ombre du crabe géant : une carapace et des pattes, bien plus grande qu'une
## barque. Elle passe sous la glace et l'eau : la terre du quai la cache.
func _build_crab_shadow() -> void:
	crab_shadow = Node3D.new()
	crab_shadow.name = "OmbreCrabe"
	crab_shadow.visible = false
	add_child(crab_shadow)
	# L'ombre : le modèle du crabe vu du dessus, aplati et obscurci (bleu
	# presque noir, opaque : la glace et l'eau par-dessus l'adoucissent).
	var dark := Decor.flat(Color(0.008, 0.02, 0.045), 1.0)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var glint := Decor.glow(Color(0.25, 0.45, 0.85, 0.0), 1.2)
	glint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var shape := _flat_crab(dark, 0.0)
	if shape == null:
		_code_crab_shadow(dark)
		var g := Decor.mesh(crab_shadow, Decor.sphere_mesh(1.0, 14, 5), Vector3(0, 0.05, 0), glint,
				Vector3.ZERO, Vector3(2.4, 0.1, 1.6), false)
		g.set_meta("mat", glint)
	else:
		# Le reflet bleu de la carapace, un instant, sous la glace : la même
		# silhouette, un peu plus petite, juste au-dessus.
		var g2 := _flat_crab(glint, 0.04, 0.85)
		g2.set_meta("mat", glint)
	crab_shadow.get_child(crab_shadow.get_child_count() - 1).name = "Reflet"


## Le crabe de glace (modèle de l'autrice), aplati : environ 10 m de large.
func _flat_crab(mat: Material, y: float, k := 1.0) -> Node3D:
	var n := Models.spawn(crab_shadow, "personnages/crabe_glace.glb", Vector3(0, y, 0), 0.0)
	if n == null:
		return null
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		m.material_override = mat
		m.material_overlay = null
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 0.0
		var b: AABB = (n.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var width := maxf(box.size.x, box.size.z)
	var sc := 10.0 * k / maxf(width, 0.01)
	n.scale = Vector3(sc, 0.02, sc)
	n.position -= Vector3((box.position.x + box.size.x * 0.5) * sc, 0, (box.position.z + box.size.z * 0.5) * sc)
	return n


## Ombre de secours, en formes simples, si le modèle manque.
func _code_crab_shadow(dark: Material) -> void:
	Decor.mesh(crab_shadow, Decor.sphere_mesh(1.0, 16, 6), Vector3.ZERO, dark, Vector3.ZERO, Vector3(3.6, 0.2, 2.6), false)
	for side in [-1.0, 1.0]:
		for k in 4:
			var ang := deg_to_rad(-55.0 + k * 36.0)
			var leg := Decor.mesh(crab_shadow, Decor.box_mesh(Vector3(0.45, 0.1, 3.4)),
					Vector3(side * (2.6 + 1.2 * cos(ang)), 0, 1.6 * sin(ang)), dark,
					Vector3(0, side * (PI / 2.0 - ang * 0.6), 0), Vector3.ONE, false)
			leg.position += Vector3(side * 1.2, 0, 0)


func _crab_point(path: Array, t: float) -> Vector3:
	var total := 0.0
	for k in path.size() - 1:
		total += (path[k] as Vector3).distance_to(path[k + 1])
	var d := t * total
	for k in path.size() - 1:
		var l := (path[k] as Vector3).distance_to(path[k + 1])
		if d <= l or k == path.size() - 2:
			return (path[k] as Vector3).lerp(path[k + 1], clampf(d / maxf(l, 0.01), 0.0, 1.0))
		d -= l
	return path[path.size() - 1]


## L'ombre monte de la mer, s'arrête sous Aël devant la brèche, puis passe
## sous la glace du port et file vers la baie. Rien ne surgit.
func _crab_passes() -> void:
	GameState.flags["crabe_jetee_vu"] = true
	var c: Dictionary = data.get("crabe", {})
	var pts: Array = []
	for p in c.get("trajet", []):
		pts.append(Vector3(float(p[0]), -0.55, float(p[1])))
	if pts.size() < 3:
		return
	var stop := Vector3(float(c.get("arret", [56.2, 20])[0]), -0.55, float(c.get("arret", [56.2, 20])[1]))
	# On coupe le trajet à l'arrêt : avant (jusqu'à l'arrêt), après (depuis l'arrêt).
	var split := 3
	var before := pts.slice(0, split)
	before.append(stop)
	var after: Array = [stop]
	after.append_array(pts.slice(split))
	ch.busy = true
	ch.player.can_move = false
	ch.player.velocity = Vector3.ZERO
	crab_shadow.visible = true
	crab_shadow.position = before[0]
	ch.cam_focus = crab_shadow
	ch.cam_zoom = 17.0
	var water: AudioStreamPlayer = ch.sfx.play("jetee.crabe_eau")
	var rumble: AudioStreamPlayer = ch.sfx.play("jetee.crabe_craque")
	if rumble:
		rumble.pitch_scale = 0.55
	await _move_shadow(before, float(c.get("approche_s", 6.0)))
	# Un instant sous Aël : le reflet bleu de la carapace.
	var gm := crab_shadow.get_node("Reflet").get_meta("mat") as StandardMaterial3D
	var tw := create_tween()
	tw.tween_property(gm, "albedo_color:a", 0.45, 0.6)
	tw.tween_property(gm, "albedo_color:a", 0.0, 1.2)
	ch.cam_focus = null
	await get_tree().create_timer(float(c.get("pause_s", 2.5))).timeout
	ch.cam_focus = crab_shadow
	var rumble2: AudioStreamPlayer = ch.sfx.play("jetee.crabe_craque")
	if rumble2:
		rumble2.pitch_scale = 0.5
	await _move_shadow(after, float(c.get("depart_s", 11.0)))
	ch.sfx.play("jetee.crabe_vagues")
	crab_shadow.visible = false
	if water:
		ch.sfx.fade_out(water, 1.5)
	ch.cam_focus = null
	ch.cam_zoom = 14.0
	await get_tree().create_timer(0.8).timeout
	await ch.ui.say("Voix", str(Textes.tav("crabe_jetee")), ch.TAV_VOICE)
	GameState.save()
	ch.busy = false
	ch.player.can_move = true


func _move_shadow(path: Array, duration: float) -> void:
	var t := 0.0
	while t < 1.0:
		t = minf(1.0, t + get_process_delta_time() / maxf(duration, 0.1))
		var p := _crab_point(path, t)
		var ahead := _crab_point(path, minf(1.0, t + 0.02))
		if ahead.distance_to(p) > 0.01:
			crab_shadow.rotation.y = Models.facing(ahead - p, Vector3(0, 0, -1))
		crab_shadow.position = p
		await get_tree().process_frame


# ---------------------------------------------------------------- Ilo

func _on_ilo(_node) -> void:
	if ch.busy or ch.ui.busy:
		return
	if ch.port and ch.port.flash:
		ch.port.flash.start()


## Après le flash : la pièce d'Alkka, l'inscription « Ilo, du Rivage. » et le
## texte caché C. Tav : « Laisse ça. Ça ne t'apportera rien. »
func _on_barque(_node) -> void:
	if ch.busy or ch.ui.busy:
		return
	ch.busy = true
	barque_spot.enabled = false
	ch.sfx.play("jetee.piece")
	if not ("piece_alkka" in GameState.items):
		GameState.items.append("piece_alkka")
	ch.carnet.items = GameState.items
	ch.carnet.refresh()
	ch.notify_learned("Dans le carnet (Objets) : la pièce d'Alkka, frappée d'un symbole inconnu")
	ch.busy = false
	await ch.read_inscription("barque")
	ch.busy = true
	ch.player.can_move = false
	await get_tree().create_timer(0.6).timeout
	await ch.ui.say("Voix", str(Textes.tav("barque_ilo")), ch.TAV_VOICE)
	GameState.save()
	refresh()
	ch.busy = false
	ch.player.can_move = true
