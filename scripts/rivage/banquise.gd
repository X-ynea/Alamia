class_name Banquise
extends Node3D
## Étape 1 : la banquise. L'Âme s'éveille sur la mer gelée. Le rongeur gris
## la guide vers la côte ; la glace ne tient que sur ses traces : ailleurs,
## elle se fissure sous les pas, puis cède.

const ZONE := "banquise"

var ch: Node                    # le chapitre (chapitre1.gd)
var data: Dictionary            # data/rivage.json → « banquise »
var path: Array = []            # chemin du rongeur (Vector3)
var width := 2.2                # demi-largeur de la bande sûre autour des traces
var break_time := 1.4           # secondes hors des traces avant que la glace cède
var rongeur: Rongeur
var stress := 0.0               # 0 = intacte, 1 = elle cède sous l'Âme
const MAX_CRACKS := 80

var _cracks: Array = []         # fissures laissées sur la glace : {mesh, mat, pos, amount}
var _current: Dictionary = {}   # fissure sous l'Âme en ce moment
var _crack_shader: Shader
var _tracks_len := 0.0          # longueur déjà tracée du chemin
var _last_print := Vector3.INF
var _print_side := 1.0
var _print_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


func setup(chapter: Node) -> void:
	ch = chapter
	data = Textes.rivage().get("banquise", {})
	for p in data.get("chemin", []):
		path.append(Vector3(p[0], 0.0, p[1]))
	width = float(data.get("largeur", width))
	break_time = float(data.get("temps_rupture", break_time))
	_rng.seed = 1701
	# Traces du rongeur : sombres, avec une faible lueur bleue pour bien les suivre.
	_print_mat = Decor.flat(Color(0.36, 0.43, 0.56))
	_build_decor()

	_crack_shader = load("res://shaders/crack.gdshader")

	rongeur = Rongeur.new()
	add_child(rongeur)
	rongeur.start(path, ch.player)
	rongeur.moved.connect(_on_rongeur_moved)
	rongeur.arrived.connect(_on_rongeur_arrived)
	rongeur.cried.connect(_on_rongeur_cry)
	# Partie chargée : le rongeur reprend où il en était, traces comprises.
	var saved := int(GameState.flags.get("rongeur_banquise", 0))
	if saved > 0:
		rongeur.jump_to(saved)
		for i in saved:
			_draw_tracks(path[i], path[i + 1])


## Points du chemin déjà tracés par le rongeur (les traces visibles).
func _safe_segments() -> Array:
	var segs: Array = []
	for i in rongeur.index:
		segs.append([path[i], path[i + 1]])
	if rongeur.index < path.size() - 1:
		segs.append([path[rongeur.index], rongeur.position])
	return segs


## Distance (à plat) entre une position et les traces du rongeur.
func distance_to_tracks(pos: Vector3) -> float:
	var p := Vector2(pos.x, pos.z)
	var best := Vector2(path[0].x, path[0].z).distance_to(p)
	for s in _safe_segments():
		var a := Vector2(s[0].x, s[0].z)
		var b := Vector2(s[1].x, s[1].z)
		var ab := b - a
		var t := 0.0 if ab.length_squared() < 0.0001 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


func is_safe(pos: Vector3) -> bool:
	return distance_to_tracks(pos) <= width


## Hors des traces, la glace se fend là où l'Âme marche ; les fissures restent
## sur la glace et grossissent tant que l'Âme ne revient pas sur le chemin,
## jusqu'à ce que la glace cède.
func _physics_process(delta: float) -> void:
	if ch == null or ch.zone_id != ZONE or ch.busy or not ch.player.can_move:
		return
	var pos: Vector3 = ch.player.global_position
	pos.y = 0.0
	if is_safe(pos):
		stress = maxf(0.0, stress - delta * 0.6)
		_current = {}
		return
	stress = minf(1.0, stress + delta / break_time)
	_crack_steps(pos, delta)
	if _current.is_empty() or pos.distance_to(_current["pos"]) > 1.1:
		_current = _new_crack(pos)
	_grow(_current, stress)
	if stress >= 1.0:
		_break_ice(_current)


## Profondeur des fissures sous l'Âme (pour les tests et les captures).
var crack: float:
	get:
		return stress


func _new_crack(pos: Vector3) -> Dictionary:
	var mat := ShaderMaterial.new()
	mat.shader = _crack_shader
	mat.render_priority = -10      # dessinée avant l'Âme (sinon la fissure passe par-dessus)
	mat.set_shader_parameter("seed", _rng.randf() * 100.0)
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mi := Decor.mesh(self, q, Vector3(pos.x, 0.115 + 0.0004 * _cracks.size(), pos.z), mat,
			Vector3(-PI / 2.0, _rng.randf() * TAU, 0), Vector3.ONE, false)
	var c := {"mesh": mi, "mat": mat, "pos": pos, "amount": 0.0}
	_cracks.append(c)
	# La glace craque de plus en plus fort tant que l'Âme reste hors des traces.
	if _cracks.size() > MAX_CRACKS:
		var old: Dictionary = _cracks.pop_front()
		old["mesh"].queue_free()
	return c


func _grow(c: Dictionary, amount: float) -> void:
	if amount <= c["amount"]:
		return
	c["amount"] = amount
	c["mat"].set_shader_parameter("amount", amount)
	var size := lerpf(1.4, 4.2, amount)
	c["mesh"].scale = Vector3(size, size, size)


## La glace cède : un trou d'eau, une éclaboussure, l'Âme tombe.
func _break_ice(c: Dictionary) -> void:
	c["mat"].set_shader_parameter("broken", 1.0)
	_splash(c["pos"])
	ch.sfx.stop_key("banquise.glace_craque")    # plus de craquement une fois la glace brisée
	ch.sfx.play("banquise.glace_cede")
	get_tree().create_timer(0.35).timeout.connect(func(): ch.sfx.play("banquise.plouf"))
	stress = 0.0
	_current = {}
	ch.fail("chute")


func _splash(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = maxi(1, Options.particles(40))
	p.lifetime = 1.1
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -12, 0)
	var drop := SphereMesh.new()
	drop.radius = 0.06
	drop.height = 0.12
	drop.radial_segments = 4
	drop.rings = 2
	drop.material = Decor.glow(Color(0.75, 0.88, 1.0), 0.3)
	p.mesh = drop
	p.position = pos + Vector3(0, 0.2, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _on_rongeur_moved(pos: Vector3) -> void:
	if _last_print == Vector3.INF:
		_last_print = path[0]
	if pos.distance_to(_last_print) >= 0.45:
		_footprint(pos, (pos - _last_print).normalized())
		_last_print = pos


var _wait_call := 0.0


## Le rongeur attend l'Âme : si l'Âme tarde, il pousse un petit cri et fait un bond.
func _process(delta: float) -> void:
	if ch == null or rongeur == null or not rongeur.active or rongeur.at_end() or ch.busy or not ch.player.can_move:
		_wait_call = 0.0
		return
	var p: Vector3 = ch.player.global_position
	var d := Vector2(p.x - rongeur.position.x, p.z - rongeur.position.z).length()
	if d < Rongeur.WAIT_DISTANCE:
		_wait_call = 0.0
		return
	_wait_call += delta
	if _wait_call > 6.0:
		_wait_call = 0.0
		_on_rongeur_cry()
		rongeur.call_hop()


var _last_step := Vector3.INF
var _walked := 0.0
var _still := 0.0


## Un petit craquement à chaque pas hors des traces (et de temps en temps si
## l'Âme reste immobile), de plus en plus fort à mesure que la glace cède.
func _crack_steps(pos: Vector3, delta: float) -> void:
	if _last_step == Vector3.INF:
		_last_step = pos
	_walked += pos.distance_to(_last_step)
	_last_step = pos
	_still += delta
	if _walked >= 0.55 or _still >= 0.9:
		_walked = 0.0
		_still = 0.0
		ch.sfx.play("banquise.glace_craque", -1, false, 0.08, lerpf(-6.0, 2.0, stress))


func _on_rongeur_cry() -> void:
	ch.sfx.play("banquise.rongeur", -1, false, 0.1)


func _on_rongeur_arrived(i: int) -> void:
	if _rng.randf() < 0.35:
		_on_rongeur_cry()
	GameState.flags["rongeur_banquise"] = i
	if i >= path.size() - 1:
		GameState.flags["banquise_finie"] = true


## Traces déjà faites (au chargement d'une partie).
func _draw_tracks(a: Vector3, b: Vector3) -> void:
	var n := int(a.distance_to(b) / 0.45)
	for k in n:
		_footprint(a.lerp(b, float(k) / max(n, 1)), (b - a).normalized())
	_last_print = b


func _footprint(pos: Vector3, dir: Vector3) -> void:
	var side := Vector3(-dir.z, 0, dir.x) * 0.14 * _print_side
	_print_side = -_print_side
	Decor.mesh(self, Decor.sphere_mesh(1.0, 6, 3), pos + side + Vector3(0, 0.14, 0), _print_mat,
			Vector3(0, atan2(dir.x, dir.z), 0), Vector3(0.08, 0.02, 0.12), false)


# ---------------------------------------------------------------- Décor

func _build_decor() -> void:
	var zone: Dictionary = ch.zone_data(ZONE)
	var r: Array = zone["rect"]
	var snow := Decor.snow(Color(0.68, 0.75, 0.86), 0.0, 0.14, 1.0)
	var ice := Decor.snow(Color(0.55, 0.72, 0.88), 1.0, 0.08)
	var dark_ice := Decor.flat(Color(0.5, 0.66, 0.82, 0.9), 0.3)

	# Crêtes de pression : rangées de blocs de glace soulevés, loin des traces.
	for ridge in 7:
		var start := Vector3(_rng.randf_range(r[0], r[2]), 0, _rng.randf_range(r[1], r[3]))
		var dir := Vector3(cos(_rng.randf() * TAU), 0, sin(_rng.randf() * TAU))
		for k in 9:
			var p := start + dir * k * 0.9 + Vector3(_rng.randf_range(-0.3, 0.3), 0, _rng.randf_range(-0.3, 0.3))
			if not _inside(p, r, 1.0) or _near_path(p, width + 1.6):
				continue
			Decor.chunk(self, p, _rng.randf_range(0.5, 1.1), ice if _rng.randf() < 0.6 else dark_ice, _rng)

	# Morceaux de glace bleue plantés de travers, comme poussés par la mer.
	for k in 14:
		var p := Vector3(_rng.randf_range(r[0], r[2]), 0.0, _rng.randf_range(r[1], r[3]))
		if _near_path(p, width + 1.2) or not _inside(p, r, 1.0):
			continue
		var g: Node3D = Models.spawn(self, ["glace/glace_1.glb", "glace/glace_2.glb", "glace/glace_5.glb",
				"glace/glace_3_pics.glb", "glace/stalagmite.glb", "glace/bloc_glace_2.glb"][_rng.randi() % 6],
				p + Vector3(0, 0.08, 0), _rng.randf() * TAU, _rng.randf_range(0.22, 0.4))
		if g:
			g.rotation.x = _rng.randf_range(-0.2, 0.2)
			continue
		var shard := CylinderMesh.new()
		shard.top_radius = 0.0
		shard.bottom_radius = _rng.randf_range(0.15, 0.35)
		shard.height = _rng.randf_range(0.6, 1.4)
		shard.radial_segments = 4
		Decor.mesh(self, shard, p + Vector3(0, shard.height * 0.35, 0), dark_ice,
				Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5)))

	# Congères et éclats de glace.
	for k in 26:
		var p := Vector3(_rng.randf_range(r[0], r[2]), 0.05, _rng.randf_range(r[1], r[3]))
		if _near_path(p, width + 1.0):
			continue
		if _rng.randf() < 0.6:
			Decor.drift(self, p, _rng.randf_range(0.8, 1.8), snow, _rng)
		else:
			Decor.chunk(self, p, _rng.randf_range(0.2, 0.45), ice, _rng)

	# Icebergs dans la mer, autour de la banquise.
	for k in 9:
		var ang := _rng.randf_range(0.0, PI)
		var p := Vector3(cos(ang) * _rng.randf_range(26, 40), -1.2, 78 + sin(ang) * _rng.randf_range(20, 30))
		var size := _rng.randf_range(2.0, 4.5)
		Decor.mesh(self, Decor.box_mesh(Vector3.ONE), p, ice,
				Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15)),
				Vector3(size * _rng.randf_range(0.8, 1.6), size * _rng.randf_range(0.4, 0.8), size))


func _inside(p: Vector3, r: Array, margin: float) -> bool:
	return p.x > r[0] + margin and p.x < r[2] - margin and p.z > r[1] + margin and p.z < r[3] - margin


func _near_path(p: Vector3, d: float) -> bool:
	var q := Vector2(p.x, p.z)
	for i in path.size() - 1:
		var a := Vector2(path[i].x, path[i].z)
		var b := Vector2(path[i + 1].x, path[i + 1].z)
		var ab := b - a
		var t := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if q.distance_to(a + ab * t) < d:
			return true
	return false
