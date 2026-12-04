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
var crack := 0.0                # 0 = intacte, 1 = elle cède

var _crack_mesh: MeshInstance3D
var _crack_mat: ShaderMaterial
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
	_print_mat = Decor.glow(Color(0.3, 0.5, 0.8), 0.7)
	_build_decor()

	# Fissures sous les pas : un disque plat avec un shader.
	_crack_mat = ShaderMaterial.new()
	_crack_mat.shader = load("res://shaders/crack.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(4.5, 4.5)
	_crack_mesh = Decor.mesh(self, q, Vector3.ZERO, _crack_mat, Vector3(-PI / 2.0, 0, 0), Vector3.ONE, false)
	_crack_mesh.visible = false

	rongeur = Rongeur.new()
	add_child(rongeur)
	rongeur.start(path, ch.player)
	rongeur.moved.connect(_on_rongeur_moved)
	rongeur.arrived.connect(_on_rongeur_arrived)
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


func _physics_process(delta: float) -> void:
	if ch == null or ch.zone_id != ZONE or ch.busy or not ch.player.can_move:
		_set_crack(maxf(0.0, crack - delta * 2.0))
		return
	var pos: Vector3 = ch.player.global_position
	if is_safe(pos):
		_set_crack(maxf(0.0, crack - delta * 2.0))
	else:
		if crack == 0.0:
			_crack_mesh.global_position = Vector3(pos.x, 0.12, pos.z)
			_crack_mat.set_shader_parameter("seed", _rng.randf() * 100.0)
		_set_crack(crack + delta / break_time)
		if crack >= 1.0:
			_set_crack(0.0)
			ch.fail()


func _set_crack(v: float) -> void:
	crack = v
	_crack_mesh.visible = crack > 0.0
	_crack_mat.set_shader_parameter("amount", crack)


func _on_rongeur_moved(pos: Vector3) -> void:
	if _last_print == Vector3.INF:
		_last_print = path[0]
	if pos.distance_to(_last_print) >= 0.45:
		_footprint(pos, (pos - _last_print).normalized())
		_last_print = pos


func _on_rongeur_arrived(i: int) -> void:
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
	var side := Vector3(-dir.z, 0, dir.x) * 0.09 * _print_side
	_print_side = -_print_side
	Decor.mesh(self, Decor.sphere_mesh(1.0, 6, 3), pos + side + Vector3(0, 0.14, 0), _print_mat,
			Vector3(0, atan2(dir.x, dir.z), 0), Vector3(0.08, 0.015, 0.12), false)


# ---------------------------------------------------------------- Décor

func _build_decor() -> void:
	var zone: Dictionary = ch.zone_data(ZONE)
	var r: Array = zone["rect"]
	var snow := Decor.snow(Color(0.62, 0.7, 0.82), 0.0, 0.14)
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
		var p := Vector3(cos(ang) * _rng.randf_range(26, 40), -0.4, 78 + sin(ang) * _rng.randf_range(20, 30))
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
