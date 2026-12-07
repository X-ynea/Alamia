class_name PorteGlace
extends Node3D
## Sous-zone 1.3.3 : la porte de glace, une rivière au nord du port.
## Dans le présent, l'eau a débordé en gelant : des éclats de glace entassés
## sur les rives font une barrière naturelle entre le port et la grève. Au
## centre, une grosse plaque de glace se dresse presque à la verticale (un bloc
## soulevé par la crue et figé, pas un mur construit). Du vieux pont, il reste
## deux poteaux pris dans la glace et des bouts de corde effilochés.
## - À chaque coup de cloche (port.gd) : une craquelure, deux nouvelles
##   fissures sur la plaque, du givre qui tombe.
## - Mauvais ordre : le gel répare la plaque, les fissures se referment.
## - Bon ordre : la plaque bascule à la renverse en travers de la rivière et
##   fait pont.
## Réglages : data/rivage.json → « porte ».

var ch: Node
var port: Node
var data: Dictionary
var open := false                 # la plaque est tombée : on passe
var plate_pivot: Node3D           # pied de la plaque (côté port) : elle bascule autour
var _slab: MeshInstance3D
var _gap_body: StaticBody3D       # ce qui bloque le passage tant que la plaque est debout
var _cracks: Array = []           # fissures visibles (MeshInstance3D)
var _crack_mat: StandardMaterial3D
var _plate_size := Vector3(3.6, 4.4, 0.55)
var _rng := RandomNumberGenerator.new()
var _frost_fx: CPUParticles3D


func setup(chapter: Node, owner_port: Node) -> void:
	ch = chapter
	port = owner_port
	data = Textes.rivage().get("porte", {})
	if data.is_empty():
		return
	_rng.seed = 1333
	_plate_size = Vector3(float(data.get("largeur_plaque", 3.6)), float(data.get("hauteur_plaque", 4.4)), 0.55)
	_crack_mat = Decor.glow(Color(0.85, 0.95, 1.0, 0.95), 0.6)
	_crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_build_river()
	_build_plate()
	_build_old_bridge()
	if GameState.flags.get("porte_ouverte", false):
		_lay_flat()


func _river() -> Array:
	return data.get("riviere", [14, -1.6, 38, 1.6])


func _plate_x() -> float:
	return float(data.get("plaque", [26.4, 2.0])[0])


# ---------------------------------------------------------------- Décor

func _build_river() -> void:
	var r := _river()
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	# L'eau gelée de la rivière, plus sombre que le sol, avec des veines.
	var ice := Decor.snow(Color(0.42, 0.56, 0.74), 1.0, 0.06, 1.0)
	Decor.mesh(self, Decor.box_mesh(Vector3(x1 - x0, 0.06, z1 - z0)), Vector3((x0 + x1) * 0.5, 0.11, (z0 + z1) * 0.5), ice,
			Vector3.ZERO, Vector3.ONE, false)
	# Les éclats entassés sur les deux rives (la barrière).
	var shards := ["glace/glace_2_eclats.glb", "glace/glace_3_pics.glb", "glace/glace_2.glb", "glace/glace_1.glb",
			"glace/bloc_glace_1.glb", "glace/glace_4_cubes.glb", "glace/stalagmite.glb", "glace/glace_5.glb"]
	var gap := _plate_size.x * 0.5 + 0.3
	var px := _plate_x()
	for bank in [z0 - 0.2, z1 + 0.2]:
		var x := x0 + 0.4
		while x < x1:
			if absf(x - px) > gap:
				var n := Models.spawn(self, shards[_rng.randi() % shards.size()],
						Vector3(x + _rng.randf_range(-0.2, 0.2), 0.05, bank + _rng.randf_range(-0.35, 0.35)),
						_rng.randf() * TAU, _rng.randf_range(0.32, 0.55))
				if n == null:
					Decor.chunk(self, Vector3(x, 0.2, bank), _rng.randf_range(0.5, 0.9),
							Decor.snow(Color(0.6, 0.78, 0.95), 1.0, 0.08), _rng)
			x += _rng.randf_range(0.7, 1.2)
	# On ne traverse pas : deux murs invisibles de part et d'autre de la plaque,
	# et un troisième à la place de la plaque, retiré quand elle tombe.
	var zc := (z0 + z1) * 0.5
	var depth := z1 - z0 + 0.6
	Models.solid_box(self, Vector3(((x0 - 6.0) + (px - gap)) * 0.5, 0.0, zc), Vector3((px - gap) - (x0 - 6.0), 3.0, depth))
	Models.solid_box(self, Vector3(((px + gap) + (x1 + 6.0)) * 0.5, 0.0, zc), Vector3((x1 + 6.0) - (px + gap), 3.0, depth))
	_gap_body = StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(gap * 2.0 + 0.2, 3.0, depth)
	col.shape = shape
	col.position = Vector3(0, 1.5, 0)
	_gap_body.add_child(col)
	_gap_body.position = Vector3(px, 0.0, zc)
	add_child(_gap_body)


## La grosse plaque, presque verticale, un peu de travers, sur la rive côté port.
func _build_plate() -> void:
	var p: Array = data.get("plaque", [26.4, 2.0])
	plate_pivot = Node3D.new()
	plate_pivot.name = "Plaque"
	plate_pivot.position = Vector3(p[0], 0.1, p[1])
	plate_pivot.rotation = Vector3(-0.12, 0.08, 0.04)
	add_child(plate_pivot)
	var ice := Decor.snow(Color(0.58, 0.76, 0.94), 1.0, 0.1)
	_slab = Decor.mesh(plate_pivot, Decor.box_mesh(_plate_size), Vector3(0, _plate_size.y * 0.5, 0), ice)
	# Des bords irréguliers : quelques blocs collés, des stalactites sur la crête.
	for k in 5:
		Decor.chunk(plate_pivot, Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(0.2, _plate_size.y), _rng.randf_range(-0.1, 0.1)),
				_rng.randf_range(0.4, 0.8), ice, _rng)
	Decor.icicles(plate_pivot, Vector3(0, _plate_size.y - 0.05, _plate_size.z * 0.5 + 0.02), _plate_size.x * 0.8, _rng)
	# Le givre qui tombe de la plaque à chaque coup.
	_frost_fx = CPUParticles3D.new()
	_frost_fx.emitting = false
	_frost_fx.one_shot = true
	_frost_fx.amount = 60
	_frost_fx.lifetime = 1.8
	_frost_fx.explosiveness = 0.8
	_frost_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_frost_fx.emission_box_extents = Vector3(_plate_size.x * 0.5, 0.3, 0.3)
	_frost_fx.direction = Vector3(0, -1, 0)
	_frost_fx.initial_velocity_min = 0.3
	_frost_fx.initial_velocity_max = 0.9
	_frost_fx.gravity = Vector3(0, -2.0, 0)
	var flake := SphereMesh.new()
	flake.radius = 0.035
	flake.height = 0.07
	flake.radial_segments = 4
	flake.rings = 2
	flake.material = Decor.glow(Color(0.9, 0.95, 1.0), 0.6)
	_frost_fx.mesh = flake
	_frost_fx.position = Vector3(0, _plate_size.y, 0.3)
	plate_pivot.add_child(_frost_fx)


## Du vieux pont de bois et de corde, il ne reste que deux poteaux pris dans la
## glace et des bouts de corde effilochés qui pendent au-dessus du vide.
func _build_old_bridge() -> void:
	var rope := Decor.flat(Color(0.5, 0.46, 0.38), 0.95)
	for p in data.get("poteaux", []):
		var pos := Vector3(p[0], 0.1, p[1])
		var n := Models.spawn(self, "deco/poteau_corde.glb", pos, _rng.randf() * TAU, 1.0, 0.2, 1.6)
		if n == null:
			Decor.mesh(self, CylinderMesh.new(), pos + Vector3(0, 0.7, 0), Decor.flat(Color(0.32, 0.28, 0.25)),
					Vector3.ZERO, Vector3(0.22, 0.7, 0.22))
		else:
			Models.snow(n, 0.6)
		Decor.chunk(self, pos + Vector3(0, 0.05, 0), 0.6, Decor.snow(Color(0.6, 0.78, 0.95), 1.0, 0.08), _rng)
		for k in 2:
			Decor.mesh(self, CylinderMesh.new(), pos + Vector3(_rng.randf_range(-0.1, 0.1), 0.9, -0.45 - k * 0.2), rope,
					Vector3(_rng.randf_range(0.5, 0.9), 0, _rng.randf_range(-0.2, 0.2)), Vector3(0.025, 0.45, 0.025), false)


## Dans le flash : la rivière coule tranquillement sous un petit pont de bois
## et de corde. Dans le présent : la glace, la plaque, les poteaux.
var _past: Array = []

func set_era(past: bool) -> void:
	if _past.is_empty():
		_build_past()
	for c in get_children():
		if c is StaticBody3D:
			continue
		if c is Node3D:
			(c as Node3D).visible = (c in _past) == past


func _build_past() -> void:
	var r := _river()
	var n0 := get_child_count()
	Decor.mesh(self, PlaneMesh.new(), Vector3((float(r[0]) + float(r[2])) * 0.5, -0.05, (float(r[1]) + float(r[3])) * 0.5),
			Decor.water(), Vector3.ZERO, Vector3((float(r[2]) - float(r[0])) * 0.5, 1, (float(r[3]) - float(r[1])) * 0.5), false)
	var px := _plate_x()
	var wood := Decor.flat(Color(0.55, 0.42, 0.3), 0.9)
	var rope := Decor.flat(Color(0.7, 0.62, 0.46), 0.9)
	var z0 := float(r[1]) - 0.6
	var z1 := float(r[3]) + 0.6
	var z := z0
	while z < z1:
		Decor.mesh(self, Decor.box_mesh(Vector3(1.6, 0.07, 0.24)), Vector3(px, 0.2 + 0.08 * sin((z - z0) / (z1 - z0) * PI), z), wood)
		z += 0.3
	for side in [-0.85, 0.85]:
		for zz in [z0, z1]:
			Decor.mesh(self, CylinderMesh.new(), Vector3(px + side, 0.6, zz), wood, Vector3.ZERO, Vector3(0.12, 0.55, 0.12))
		Decor.mesh(self, Decor.box_mesh(Vector3(0.04, 0.04, z1 - z0)), Vector3(px + side, 0.85, (z0 + z1) * 0.5), rope)
	_past.append_array(get_children().slice(n0))


# ---------------------------------------------------------------- Jeu

## Un coup de cloche : une craquelure, `n` nouvelles fissures, du givre qui tombe.
func crack(n := 2) -> void:
	if open:
		return
	ch.sfx.play_at("port.craquelure", plate_pivot.global_position + Vector3(0, 2, 0), 30.0)
	_frost_fx.restart()
	_frost_fx.emitting = true
	for k in n:
		_add_crack()


## Une fissure : une ligne brisée, de la crête ou d'un bord vers l'intérieur.
func _add_crack() -> void:
	var half := Vector2(_plate_size.x * 0.5, _plate_size.y)
	var start := Vector2(_rng.randf_range(-half.x * 0.9, half.x * 0.9), half.y - 0.05)
	if _rng.randf() < 0.4:
		start = Vector2(half.x * (1.0 if _rng.randf() < 0.5 else -1.0) * 0.98, _rng.randf_range(0.8, half.y - 0.4))
	var root := Node3D.new()
	root.position = Vector3(0, 0, _plate_size.z * 0.5 + 0.012)
	_slab.get_parent().add_child(root)
	var p := start
	var dir := (Vector2(_rng.randf_range(-0.6, 0.6), half.y * 0.45) - p).normalized()
	var segs := _rng.randi_range(4, 7)
	for s in segs:
		var seg_len := _rng.randf_range(0.25, 0.55)
		dir = dir.rotated(_rng.randf_range(-0.6, 0.6)).normalized()
		var q := p + dir * seg_len
		q.x = clampf(q.x, -half.x + 0.05, half.x - 0.05)
		q.y = clampf(q.y, 0.1, half.y - 0.02)
		var mid := (p + q) * 0.5
		var m := Decor.mesh(root, Decor.box_mesh(Vector3(p.distance_to(q), 0.035 + 0.02 * (1.0 - float(s) / segs), 0.01)),
				Vector3(mid.x, mid.y, 0), _crack_mat, Vector3(0, 0, (q - p).angle()), Vector3.ONE, false)
		m.scale = Vector3(0.01, 1, 1)
		var t := create_tween()
		t.tween_interval(s * 0.04)
		t.tween_property(m, "scale:x", 1.0, 0.12)
		p = q
	_cracks.append(root)


## Le gel revient réparer la plaque : les fissures se referment.
func repair(instant := false) -> void:
	var list := _cracks.duplicate()
	_cracks.clear()
	for c in list:
		var node: Node3D = c
		if instant:
			node.queue_free()
			continue
		var t := create_tween()
		t.tween_interval(_rng.randf_range(0.0, 0.5))
		t.tween_property(node, "scale", Vector3(1, 0.02, 1), 0.9).set_trans(Tween.TRANS_SINE)
		t.tween_callback(node.queue_free)


func crack_count() -> int:
	return _cracks.size()


## Le bon ordre : la plaque bascule à la renverse en travers de la rivière et
## devient un pont.
func fall() -> void:
	if open:
		return
	open = true
	ch.sfx.play("port.plaque_tombe")
	var t := create_tween()
	t.tween_property(plate_pivot, "rotation", Vector3(-0.32, 0.08, 0.04), 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(plate_pivot, "rotation", Vector3(-PI / 2.0, 0.03, 0.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(plate_pivot, "position:y", 0.02, 0.08)
	t.tween_property(plate_pivot, "position:y", 0.1, 0.18)
	await t.finished
	_frost_fx.restart()
	_frost_fx.emitting = true
	repair()
	if _gap_body:
		_gap_body.queue_free()
		_gap_body = null


## Partie chargée après l'ouverture : la plaque est déjà couchée.
func _lay_flat() -> void:
	open = true
	plate_pivot.rotation = Vector3(-PI / 2.0, 0.03, 0.0)
	if _gap_body:
		_gap_body.queue_free()
		_gap_body = null
