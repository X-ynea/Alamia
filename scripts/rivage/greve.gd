class_name Greve
extends Node3D
## Sous-zone 1.4 : la grève collante, au nord-est, derrière la porte de glace.
## Une plage de grains collants qu'on traverse en suivant les traces exactes du
## rongeur, sur un chemin en S, jusqu'au phare (1.4.1, phare.gd).
## - Hors des traces, l'Âme ralentit, jusqu'à s'arrêter et geler sur place
##   (la mort) ; de retour à temps sur les traces, l'Âme repart normalement.
## - Si l'on attend trop, un coup de vent efface les traces : le rongeur crie,
##   saute, agacé, puis revient remontrer le chemin.
## - Au milieu, le chemin se divise : des traces anciennes, pâles et givrées,
##   mènent à une impasse. Il faut suivre les fraîches.
## - Deux couloirs de boules de neige, qui dévalent les dunes vers la mer.
## - Une petite flamme bleue, loin du chemin ; deux âmes figées sans écho.
## - Le rongeur attend au pied du phare ; il repart devant l'Âme à la descente.
## Au retour, après la cloche de brume : fuir le crabe (crabe.gd), qui sent la
## flamme de l'Âme, en se cachant (tonneaux, caisses, barque retournée).
## Réglages validés par l'autrice le 8 déc. (vent 16 s, gel 5 s, anciennes
## traces sûres mais en impasse, crabe de 6 m qui sent à 18 m et voit à 8 m,
## cloche toutes les 6 s, poursuite abandonnée si l'Âme passe dans la baie).
## Réglages : data/rivage.json → « greve » ; sons : data/sons.json → « greve »,
## « crabe », « cachette », « phare ».

const ZONE := "greve"
const ZONES := ["greve", "phare"]
const PRINT_STEP := 0.45

var ch: Node
var data: Dictionary
var phare: Phare
var crab: CrabeGeant
var rongeur: Rongeur
var boules: Array = []
var lueur: Lueur
var cachettes: Array = []        # [{node, spot (Interactable), pos}]

# Le chemin du rongeur (traces fraîches) et les traces anciennes.
var path: Array = []             # Vector3
var arcs: Array = []             # abscisse (mètres) de chaque point
var length := 0.0
var old_path: Array = []
var width := 1.0                 # demi-largeur de la bande sûre autour des traces
var revealed_lo := 0.0           # partie du chemin où les traces fraîches sont visibles
var revealed_hi := 0.0
var guide_dir := 1               # 1 : vers le phare ; -1 : on redescend
var rongeur_s := 0.0             # où en est le rongeur sur le chemin
var rongeur_mode := ""           # « » (pas encore), « rejoint », « guide », « gronde »

# Les grains collants.
var stick := 0.0                 # 0 : libre ; 1 : gel sur place (la mort)
var collant_s := 5.0
var _frost: ColorRect

# Le vent.
var vent_s := 16.0
var wind_t := 0.0
var _best_s := 0.0
var gusts := 0                   # coups de vent (tests)

# La cloche et le crabe.
var bell_active := false
var strokes := 0
var _stroke_t := 0.0
var interval := 6.0
var coups := 5
var crab_path: Array = []        # du Nœud au pied du phare (Vector3)
var crab_slow := 1.4             # vitesse de l'aller et du retour
var flair_m := 18.0
var vue_m := 8.0
var trail: Array = []            # le chemin de l'Âme depuis la cloche
var _trail_i := 0
var _crab_i := 0
var _crab_wait := 0.0
var _crab_busy := false
var kills := 0                   # morts par le crabe (tests)

# La cachette.
var hidden: Dictionary = {}      # la cachette où est l'Âme ({} : dehors)
var _hide_layer: CanvasLayer
var _hide_black: ColorRect
var _hide_flame: Control
var _hide_hint: Label
var _hide_busy := false

var _prints: Dictionary = {}     # case (int) → MeshInstance3D
var _print_mat: StandardMaterial3D
var _old_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _rolls: Dictionary = {}
var _crunch := 0.0
var _last_pos := Vector3.INF
var _gel_played := false
var _beat_phase := 0.0
var _wait_call := 0.0
var _was_here := false
var _cam_base := Vector3(14, 16, 14)
var _respawn_set := false


func setup(chapter: Node) -> void:
	ch = chapter
	data = Textes.rivage().get("greve", {})
	if data.is_empty():
		return
	_rng.seed = 1404
	for p in data.get("chemin", []):
		path.append(Vector3(float(p[0]), 0.0, float(p[1])))
	arcs = [0.0]
	for i in range(1, path.size()):
		arcs.append(arcs[i - 1] + path[i - 1].distance_to(path[i]))
	length = arcs.back()
	for p in data.get("anciennes_traces", []):
		old_path.append(Vector3(float(p[0]), 0.0, float(p[1])))
	width = float(data.get("largeur", width))
	collant_s = float(data.get("collant_s", collant_s))
	vent_s = float(data.get("vent_s", vent_s))
	_print_mat = Decor.flat(Color(0.3, 0.27, 0.24))
	_old_mat = Decor.glow(Color(0.62, 0.8, 1.0), 0.5)
	_build_decor()
	_build_old_prints()
	_build_boules()
	_build_statues()
	_build_cachettes()
	var l: Dictionary = data.get("lueur", {})
	if not l.is_empty():
		lueur = Lueur.new()
		add_child(lueur)
		lueur.setup(ch, l)
	_build_crab()
	phare = Phare.new()
	phare.name = "Phare"
	add_child(phare)
	phare.setup(ch, self, data.get("phare", {}))
	phare.bell_started.connect(_on_bell)
	_build_frost_overlay()
	_build_hide_overlay()
	rongeur = ch.epaves.rongeur if ch.epaves else null
	ch.revived.connect(_on_revived)
	_restore.call_deferred()


## Partie chargée : en haut du phare, sur le bon étage ; le rongeur au bon endroit.
func _restore() -> void:
	if ch.zone_id == Phare.ZONE and phare.inside(ch.player.global_position):
		var k := int(GameState.flags.get("phare_etage", 0))
		if k > 0:
			var p: Vector3 = ch.player.global_position
			ch.player.global_position = Vector3(p.x, phare.floor_y(k) + 0.05, p.z)
			ch._snap_camera()
	_reset_guide(ch.zone_id == Phare.ZONE)


## Le rongeur et les traces, au départ : au début de la grève (on monte) ou au
## pied du phare (on redescend).
func _reset_guide(at_phare: bool) -> void:
	_clear_prints()
	if at_phare:
		guide_dir = -1
		rongeur_s = length
		revealed_lo = length
		revealed_hi = length
		rongeur_mode = "guide"
		if rongeur and ch.zone_id in ZONES:
			rongeur.position = _point_at(length)
	else:
		guide_dir = 1
		rongeur_s = 0.0
		revealed_lo = 0.0
		revealed_hi = 0.0
		rongeur_mode = ""
	_best_s = rongeur_s
	wind_t = 0.0


# ---------------------------------------------------------------- Chemin

func _point_at(s: float) -> Vector3:
	s = clampf(s, 0.0, length)
	for i in range(1, path.size()):
		if s <= arcs[i]:
			var seg: float = arcs[i] - arcs[i - 1]
			var t: float = 0.0 if seg < 0.001 else (s - arcs[i - 1]) / seg
			return path[i - 1].lerp(path[i], t)
	return path.back()


## Point du chemin le plus proche : [abscisse, distance à plat].
func nearest(pos: Vector3) -> Array:
	var p := Vector2(pos.x, pos.z)
	var best_d := INF
	var best_s := 0.0
	for i in range(1, path.size()):
		var a := Vector2(path[i - 1].x, path[i - 1].z)
		var b := Vector2(path[i].x, path[i].z)
		var ab := b - a
		var t := 0.0 if ab.length_squared() < 0.0001 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best_d:
			best_d = d
			best_s = arcs[i - 1] + (arcs[i] - arcs[i - 1]) * t
	return [best_s, best_d]


static func _dist_to_polyline(pos: Vector3, pts: Array) -> float:
	var p := Vector2(pos.x, pos.z)
	var best := INF
	for i in range(1, pts.size()):
		var a := Vector2(pts[i - 1].x, pts[i - 1].z)
		var b := Vector2(pts[i].x, pts[i].z)
		var ab := b - a
		var t := 0.0 if ab.length_squared() < 0.0001 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


## Vrai si l'Âme est sur des traces (fraîches et visibles, ou anciennes).
func on_tracks(pos: Vector3) -> bool:
	if Vector2(pos.x - path[0].x, pos.z - path[0].z).length() < 2.5:
		return true            # l'entrée de la grève, au pied de la porte de glace
	if Vector2(pos.x - path.back().x, pos.z - path.back().z).length() < 2.0:
		return true            # le pied du phare
	var n := nearest(pos)
	if n[1] <= width and n[0] >= revealed_lo - 0.4 and n[0] <= revealed_hi + 0.4:
		return true
	return not old_path.is_empty() and _dist_to_polyline(pos, old_path) <= width


# ---------------------------------------------------------------- Chaque image

func _physics_process(delta: float) -> void:
	if ch == null or path.is_empty():
		return
	var here: bool = ch.zone_id == ZONE and not ch.in_flash
	if not here:
		if _was_here:
			ch.player.speed_mult = 1.0
			stick = 0.0
			_set_frost(0.0)
		_was_here = false
		return
	_was_here = true
	var pos: Vector3 = ch.player.global_position
	var active: bool = not ch.busy and ch.player.can_move and hidden.is_empty()
	if active and not on_tracks(pos):
		stick = minf(1.0, stick + delta / collant_s)
		_crunch_steps(pos)
	else:
		stick = maxf(0.0, stick - delta * 0.8)
		_gel_played = false
	# Les grains retiennent l'Âme (golem_gardien.gd règle aussi la vitesse, avant nous).
	ch.player.speed_mult = 1.0 - 0.88 * stick
	_set_frost(stick)
	if stick > 0.55 and not _gel_played:
		_gel_played = true
		ch.sfx.play("greve.gel")
	if stick >= 1.0 and active:
		stick = 0.0
		ch.last_hurt = "gel"
		ch.player._last_hit_from = Vector3.INF
		ch.fail("mort")


func _crunch_steps(pos: Vector3) -> void:
	if _last_pos == Vector3.INF:
		_last_pos = pos
	_crunch += pos.distance_to(_last_pos)
	_last_pos = pos
	if _crunch >= 0.6:
		_crunch = 0.0
		ch.sfx.play("greve.grains", -1, false, 0.1, lerpf(-4.0, 2.0, stick))


func _process(delta: float) -> void:
	if ch == null or path.is_empty() or ch.in_flash:
		return
	var in_here: bool = ch.zone_id in ZONES
	_update_rongeur(delta, in_here)
	_update_boules(delta)
	_update_wind(delta)
	_update_bell(delta)
	_update_crab(delta)
	_update_heart(delta)
	# Où l'Âme revient après un échec : en haut du phare dès que la lampe est
	# rallumée ou que la cloche a sonné une fois.
	if in_here or (ch.zone_id == "porte" and crab and not crab.is_home()):
		if GameState.flags.get("cloche_phare_sonnee", false) or GameState.flags.get("phare_allume", false):
			ch.respawn_at = phare.top_spot()
			_respawn_set = true
	elif _respawn_set:
		# Ailleurs, on revient au début de la sous-zone, comme d'habitude.
		_respawn_set = false
		if ch.respawn_at == phare.top_spot():
			ch.respawn_at = Vector3.INF
	if ch.zone_id == Phare.ZONE and not GameState.flags.get("phare_atteint", false):
		GameState.flags["phare_atteint"] = true
	# L'Âme est passée dans le phare : à la sortie, le rongeur redescendra
	# devant l'Âme.
	if guide_dir == 1 and rongeur_s >= length - 0.1 and phare.inside(ch.player.global_position):
		guide_dir = -1


## Le rongeur : il rejoint le début du chemin, puis avance devant l'Âme en
## laissant des traces ; il attend quand l'Âme tarde à venir.
func _update_rongeur(delta: float, in_here: bool) -> void:
	if rongeur == null:
		return
	if not in_here:
		if rongeur.has_meta("en_balade") and str(rongeur.get_meta("en_balade")) == "greve":
			rongeur.remove_meta("en_balade")
		if ch.zone_id != "porte":
			_reset_guide(false)
		return
	rongeur.set_meta("en_balade", "greve")
	rongeur.active = false
	if ch.busy:
		return
	var p: Vector3 = ch.player.global_position
	var near := Vector2(p.x - rongeur.position.x, p.z - rongeur.position.z).length() < Rongeur.WAIT_DISTANCE
	match rongeur_mode:
		"", "rejoint":
			# Il rejoint son chemin (il arrive de la porte de glace, ou revient après un coup de vent).
			var goal := _point_at(rongeur_s)
			if Vector2(rongeur.position.x - goal.x, rongeur.position.z - goal.z).length() > 0.25:
				rongeur.trot_to(goal, delta)
			else:
				rongeur_mode = "guide"
				_reveal(rongeur_s, rongeur_s)
		"guide":
			var inside_tower := phare.inside(p)
			var go := near and not inside_tower and ((guide_dir == 1 and rongeur_s < length) or (guide_dir == -1 and rongeur_s > 0.0))
			if go:
				rongeur_s = clampf(rongeur_s + Rongeur.SPEED * delta * guide_dir, 0.0, length)
				rongeur.trot_to(_point_at(rongeur_s), delta)
				_reveal(minf(revealed_lo, rongeur_s), maxf(revealed_hi, rongeur_s))
				_wait_call = 0.0
			else:
				var look := p - rongeur.position
				look.y = 0.0
				rongeur._face(look, delta, 3.0)
				rongeur.trot_to(rongeur.position, delta)
				_wait_call += delta
				if _wait_call > 7.0 and not inside_tower and ch.zone_id == ZONE:
					_wait_call = 0.0
					_rongeur_cry()
					rongeur.call_hop()


func _rongeur_cry() -> void:
	ch.sfx.play("banquise.rongeur", -1, false, 0.1)


# ---------------------------------------------------------------- Traces

## Les traces fraîches visibles : de `lo` à `hi` (mètres le long du chemin).
func _reveal(lo: float, hi: float) -> void:
	revealed_lo = clampf(lo, 0.0, length)
	revealed_hi = clampf(hi, 0.0, length)
	var a := int(revealed_lo / PRINT_STEP)
	var b := int(revealed_hi / PRINT_STEP)
	for k in range(a, b + 1):
		if not _prints.has(k):
			_prints[k] = _footprint(k)
	for k in _prints.keys():
		if k < a or k > b:
			_fade_print(_prints[k])
			_prints.erase(k)


func _footprint(k: int) -> MeshInstance3D:
	var s := k * PRINT_STEP
	var p := _point_at(s)
	var q := _point_at(s + 0.1)
	var dir := (q - p).normalized() if q.distance_to(p) > 0.001 else Vector3(0, 0, -1)
	var side := Vector3(-dir.z, 0, dir.x) * 0.13 * (1.0 if k % 2 == 0 else -1.0)
	return Decor.mesh(self, Decor.sphere_mesh(1.0, 6, 3), p + side + Vector3(0, 0.12, 0), _print_mat,
			Vector3(0, atan2(dir.x, dir.z), 0), Vector3(0.08, 0.02, 0.12), false)


func _fade_print(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi):
		return
	var t := create_tween()
	t.tween_interval(_rng.randf_range(0.0, 0.6))
	t.tween_property(mi, "scale", Vector3(0.01, 0.005, 0.01), 0.5)
	t.tween_callback(mi.queue_free)


func _clear_prints() -> void:
	for k in _prints.keys():
		if is_instance_valid(_prints[k]):
			_prints[k].queue_free()
	_prints.clear()


func print_count() -> int:
	return _prints.size()


## Les anciennes traces du rongeur : pâles, givrées, bleutées, bien visibles.
## Elles mènent à une impasse.
func _build_old_prints() -> void:
	if old_path.size() < 2:
		return
	var side := 1.0
	for i in range(1, old_path.size()):
		var a: Vector3 = old_path[i - 1]
		var b: Vector3 = old_path[i]
		var n := maxi(1, int(a.distance_to(b) / PRINT_STEP))
		var dir := (b - a).normalized()
		for k in n:
			var p := a.lerp(b, float(k) / n) + Vector3(-dir.z, 0, dir.x) * 0.13 * side
			side = -side
			Decor.mesh(self, Decor.sphere_mesh(1.0, 6, 3), p + Vector3(0, 0.12, 0), _old_mat,
					Vector3(0, atan2(dir.x, dir.z), 0), Vector3(0.09, 0.025, 0.13), false)
	# L'impasse : du givre en étoile, au milieu des grains.
	var end: Vector3 = old_path.back()
	for k in 5:
		Decor.chunk(self, end + Vector3(_rng.randf_range(-0.8, 0.8), 0.05, _rng.randf_range(-0.8, 0.8)),
				_rng.randf_range(0.15, 0.3), Decor.snow(Color(0.7, 0.85, 1.0), 1.0, 0.06), _rng)


# ---------------------------------------------------------------- Le vent

## Si l'Âme n'avance plus sur le chemin, un coup de vent balaie la grève et
## efface les traces (sauf sous l'Âme) ; le rongeur crie, saute, puis revient.
func _update_wind(delta: float) -> void:
	if ch.zone_id != ZONE or ch.busy or not hidden.is_empty() or rongeur_mode != "guide":
		wind_t = 0.0
		return
	var p: Vector3 = ch.player.global_position
	var n := nearest(p)
	if n[1] < width + 0.5 and (n[0] - _best_s) * guide_dir > 0.6:
		_best_s = n[0]
		wind_t = 0.0
		return
	wind_t += delta
	if wind_t >= vent_s:
		gust()


func gust() -> void:
	wind_t = 0.0
	gusts += 1
	var p: Vector3 = ch.player.global_position
	var s: float = nearest(p)[0]
	ch.sfx.play("greve.rafale")
	_gust_fx(p)
	_reveal(s - 1.2, s + 1.2)
	_best_s = s
	if rongeur:
		# Agacé : un petit cri, un saut, puis il revient remontrer le chemin.
		_rongeur_cry()
		rongeur.call_hop()
		rongeur_s = s
		rongeur_mode = "rejoint"


func _gust_fx(p: Vector3) -> void:
	if Options.particles(200) <= 0:
		return
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.amount = Options.particles(200)
	fx.lifetime = 1.6
	fx.explosiveness = 0.6
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fx.emission_box_extents = Vector3(10, 0.6, 10)
	fx.direction = Vector3(-1, 0.05, 0.2)
	fx.spread = 8.0
	fx.initial_velocity_min = 9.0
	fx.initial_velocity_max = 14.0
	fx.gravity = Vector3.ZERO
	var grain := Decor.sphere_mesh(0.03, 4, 2)
	grain.material = Decor.flat(Color(0.86, 0.84, 0.78))
	fx.mesh = grain
	fx.position = p + Vector3(6, 0.6, 0)
	add_child(fx)
	fx.emitting = true
	get_tree().create_timer(2.5).timeout.connect(fx.queue_free)


# ---------------------------------------------------------------- Boules

func _build_boules() -> void:
	for d in data.get("boules", []):
		var b := BouleNeige.new()
		b.from = Vector3(float(d["de"][0]), 0.1, float(d["de"][1]))
		b.to = Vector3(float(d["a"][0]), 0.1, float(d["a"][1]))
		b.speed = float(d.get("vitesse", 3.0))
		b.pause = float(d.get("pause", 1.5))
		b.curve = float(d.get("courbe", 0.3))
		add_child(b)
		boules.append(b)


func _update_boules(_delta: float) -> void:
	var here: bool = ch.zone_id == ZONE and not ch.busy
	var p: Vector3 = ch.player.global_position
	for b in boules:
		var bb: BouleNeige = b
		var pl: AudioStreamPlayer = _rolls.get(bb)
		var d := Vector2(bb.global_position.x - p.x, bb.global_position.z - p.z).length()
		if here and bb.active() and d < 30.0:
			if pl == null:
				pl = ch.sfx.loop("epaves.boule_roule")
				_rolls[bb] = pl
			if pl:
				pl.volume_db = ch.sfx.base_db("epaves.boule_roule") + linear_to_db(clampf(bb.radius, 0.3, 1.0)) - clampf(d - 3.0, 0.0, 30.0) * 0.8
		elif pl:
			pl.queue_free()
			_rolls.erase(bb)
		if here and hidden.is_empty() and bb.active() and d < bb.radius + 0.3:
			if ch.hurt("boule", bb.global_position):
				bb.burst()
				ch.sfx.play("epaves.boule_eclate")


# ---------------------------------------------------------------- Décor

func _build_decor() -> void:
	var zone: Dictionary = ch.zone_data(ZONE)
	if zone.is_empty():
		return
	var r: Array = zone["rect"]
	# Les grains collants : de petits cristaux pâles semés partout, loin des traces.
	var grain := Decor.flat(Color(0.86, 0.82, 0.72), 0.6)
	var grain2 := Decor.snow(Color(0.78, 0.8, 0.86), 1.0, 0.1)
	for k in 420:
		var p := Vector3(_rng.randf_range(r[0] + 0.3, r[2] - 0.3), 0.12, _rng.randf_range(r[1] + 0.3, r[3] - 0.3))
		if _near(p, path, 0.9) or _near(p, old_path, 0.9):
			continue
		var m := Decor.mesh(self, Decor.sphere_mesh(1.0, 5, 3), p, grain if _rng.randf() < 0.6 else grain2,
				Vector3(0, _rng.randf() * TAU, 0), Vector3(0.12, 0.04, 0.1) * _rng.randf_range(0.6, 1.6), false)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Les dunes, à l'est : longues congères d'où roulent les boules.
	var dune := Decor.snow(Color(0.86, 0.84, 0.8), 0.0, 0.12, 1.0)
	var dx0 := float(data.get("dunes_x", 58.0))
	var z := float(r[1]) + 4.0           # pas au pied du phare
	while z < float(r[3]) - 2.0:
		Decor.drift(self, Vector3(_rng.randf_range(dx0 + 0.8, float(r[2]) - 0.6), 0.05, z), _rng.randf_range(1.1, 1.8), dune, _rng)
		z += _rng.randf_range(1.6, 2.6)
	# Les rochers du rivage nord, où passe le crabe (on n'y marche pas).
	var rr: Array = data.get("rochers", [28, -53, 52, -40.4])
	var rock_mat := Decor.snow(Color(0.5, 0.52, 0.58), 0.0, 0.3, 1.0)
	Decor.mesh(self, Decor.box_mesh(Vector3(rr[2] - rr[0], 1.6, rr[3] - rr[1])),
			Vector3((rr[0] + rr[2]) * 0.5, 0.02 - 0.8, (rr[1] + rr[3]) * 0.5), rock_mat)
	var x := float(rr[0]) + 0.5
	while x < float(rr[2]):
		for row in 2:
			var pz := lerpf(float(rr[1]) + 1.0, float(rr[3]) - 0.6, _rng.randf())
			if row == 0:
				pz = float(rr[1]) + _rng.randf_range(0.0, 2.5)
			if _near(Vector3(x, 0, pz), crab_path_points(), 2.4):
				continue
			if Models.snow(Models.spawn(self, "rochers/rochers_%d.glb" % _rng.randi_range(1, 4), Vector3(x, 0.0, pz),
					_rng.randf() * TAU, _rng.randf_range(0.7, 1.3))) == null:
				Decor.rock(self, Vector3(x, 0.0, pz), _rng.randf_range(0.6, 1.2), _rng)
		x += _rng.randf_range(1.0, 1.8)


## Le chemin du crabe, lu dans les données (aussi avant que le crabe existe).
func crab_path_points() -> Array:
	var pts: Array = []
	for p in data.get("crabe", {}).get("chemin", []):
		pts.append(Vector3(float(p[0]), 0.1, float(p[1])))
	return pts


func _near(p: Vector3, pts: Array, d: float) -> bool:
	return pts.size() >= 2 and _dist_to_polyline(p, pts) < d


## Deux âmes figées sans écho, dans des gestes du quotidien, prises dans les
## grains du côté de la baie (PROVISOIRE : statues existantes, en attendant
## les poses de l'autrice).
func _build_statues() -> void:
	var drift := Decor.snow(Color(0.8, 0.78, 0.72), 0.0, 0.12, 1.0)
	for s in data.get("statues", []):
		var p: Array = s["pos"]
		var pos := Vector3(float(p[0]), 0.1, float(p[1]))
		var rot := deg_to_rad(float(s.get("rot", 0))) + PI
		var holder := Node3D.new()
		holder.position = pos
		add_child(holder)
		var st := Models.clean_statue(Models.spawn(holder, str(s["modele"]), Vector3.ZERO, rot, float(s.get("echelle", 1.0))))
		Port.own_meshes(st)
		Models.solid(self, pos, 0.45, 2.0)
		Decor.drift(self, pos + Vector3(0, 0.05, 0), _rng.randf_range(0.5, 0.7), drift, _rng)
		var fwd := Vector3(sin(rot + PI), 0, cos(rot + PI))
		var side := Vector3(fwd.z, 0, -fwd.x)
		match str(s.get("geste", "")):
			"coquillages":
				# Penchée vers le sol ; un panier à ses pieds, des coquillages.
				if st:
					st.rotation.x = -0.35
				var b := Models.spawn(self, "deco/seau.glb", pos + side * 0.5 + fwd * 0.2, rot)
				Models.snow(b, 0.5)
				var shell := Decor.flat(Color(0.9, 0.86, 0.8), 0.5)
				for k in 6:
					Decor.mesh(self, Decor.sphere_mesh(0.06, 6, 3), pos + fwd * _rng.randf_range(0.5, 1.2) + side * _rng.randf_range(-0.6, 0.6) + Vector3(0, 0.13, 0),
							shell, Vector3.ZERO, Vector3(1.0, 0.45, 1.2), false)
			"barque":
				# Il tire une barque sur la plage : penché en arrière, une corde tendue.
				if st:
					st.rotation.x = 0.18
				var boat_pos := pos - fwd * 3.0
				var boat := Models.spawn(self, "objets/barque_a.glb", boat_pos, rot + PI / 2.0, 1.0, 0.0)
				if boat:
					Models.snow(boat, 0.6)
					boat.rotation.z = 0.08
				else:
					Decor.boat(self, boat_pos, rot + PI / 2.0, false)
				Models.solid_box(self, boat_pos, Vector3(1.4, 1.0, 3.6), rot)
				var rope := Decor.flat(Color(0.6, 0.55, 0.45), 0.9)
				var a := pos + Vector3(0, 1.0, 0) - fwd * 0.25
				var b2 := boat_pos + Vector3(0, 0.6, 0) + fwd * 1.4
				var cord := Decor.mesh(self, Decor.box_mesh(Vector3(0.04, 0.04, a.distance_to(b2))), (a + b2) * 0.5, rope)
				cord.look_at(b2, Vector3.UP)


# ---------------------------------------------------------------- Cachettes

## Les cachettes : tonneaux, caisses, barque retournée. L'Âme s'y cache
## entièrement et ne bouge plus : l'écran devient noir, on ne voit plus que
## sa flamme, qui bat comme un cœur ; on n'entend plus que les pas du crabe.
func _build_cachettes() -> void:
	for d in data.get("cachettes", []):
		var p: Array = d["pos"]
		var pos := Vector3(float(p[0]), 0.1, float(p[1]))
		var rot := deg_to_rad(float(d.get("rot", 0)))
		var node: Node3D
		match str(d.get("type", "tonneau")):
			"barque":
				node = Models.spawn(self, "objets/barque_retournee.glb", pos, rot, 1.0)
				Models.solid_box(self, pos, Vector3(1.5, 1.0, 3.6), rot)
			"caisse":
				node = Models.spawn(self, "objets/caisse.glb", pos, rot, 1.3)
				Models.solid_box(self, pos, Vector3(1.1, 1.1, 1.1), rot)
			_:
				node = Models.spawn(self, "objets/tonneau.glb", pos, rot, 1.35)
				Models.solid(self, pos, 0.55, 1.4)
		if node:
			Models.snow(node, 0.6)
		else:
			node = Decor.barrel(self, pos, _rng)
		var spot := Interactable.new()
		spot.id = "cachette_%d" % cachettes.size()
		spot.prompt = "Se cacher"
		spot.position = pos + Vector3(0, 0.8, 0)
		add_child(spot)
		var c := {"node": node, "spot": spot, "pos": pos, "type": str(d.get("type", "tonneau"))}
		spot.activated.connect(func(_n): hide_in(c))
		cachettes.append(c)


func _build_hide_overlay() -> void:
	_hide_layer = CanvasLayer.new()
	_hide_layer.layer = 4
	add_child(_hide_layer)
	_hide_black = ColorRect.new()
	_hide_black.color = Color(0, 0, 0, 1)
	_hide_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hide_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hide_black.modulate.a = 0.0
	_hide_black.visible = false
	_hide_layer.add_child(_hide_black)
	_hide_flame = FlameView.new()
	_hide_flame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hide_flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hide_black.add_child(_hide_flame)
	_hide_hint = Label.new()
	_hide_hint.text = "E : sortir"
	_hide_hint.add_theme_font_size_override("font_size", 20)
	_hide_hint.add_theme_color_override("font_color", Color(0.55, 0.62, 0.75, 0.7))
	_hide_hint.anchor_left = 0.5
	_hide_hint.anchor_right = 0.5
	_hide_hint.anchor_top = 0.0
	_hide_hint.anchor_bottom = 0.0
	_hide_hint.offset_left = -80
	_hide_hint.offset_right = 80
	_hide_hint.offset_top = 90
	_hide_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hide_black.add_child(_hide_hint)


func hide_in(c: Dictionary) -> void:
	if ch.busy or not hidden.is_empty() or _hide_busy:
		return
	_hide_busy = true
	hidden = c
	ch.player.can_move = false
	ch.player.velocity = Vector3.ZERO
	stick = 0.0
	ch.sfx.play("cachette.entrer")
	_hide_black.visible = true
	var t := create_tween()
	t.tween_property(_hide_black, "modulate:a", 1.0, 0.45)
	await t.finished
	ch.player.visible = false
	# Plus de musique ni de vent : seulement les pas du crabe.
	create_tween().tween_property(ch.music, "volume_db", -80.0, 0.6)
	create_tween().tween_property(ch.wind, "volume_db", -80.0, 0.6)
	_hide_busy = false


func leave_hiding() -> void:
	if hidden.is_empty() or _hide_busy:
		return
	_hide_busy = true
	ch.sfx.play("cachette.sortir")
	ch.player.visible = true
	create_tween().tween_property(ch.music, "volume_db", ch.MUSIC_DB, 1.5)
	create_tween().tween_property(ch.wind, "volume_db", ch.WIND_DB, 1.5)
	var t := create_tween()
	t.tween_property(_hide_black, "modulate:a", 0.0, 0.4)
	await t.finished
	_hide_black.visible = false
	hidden = {}
	ch.player.can_move = true
	_hide_busy = false


func _unhandled_input(event: InputEvent) -> void:
	if not hidden.is_empty() and not _hide_busy and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		leave_hiding()


## La flamme de l'Âme dans le noir : elle bat comme un cœur.
class FlameView extends Control:
	var beat := 0.0          # 0 → 1 à chaque battement (décroît)
	var strength := 0.2      # 0 : crabe loin ; 1 : tout près

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var s := 26.0 * (1.0 + strength * 0.8) * (1.0 + beat * lerpf(0.15, 0.5, strength))
		var glow := 0.05 + 0.08 * beat + 0.06 * strength
		for k in 10:
			draw_circle(c, s * (3.2 - k * 0.27), Color(0.3, 0.55, 1.0, glow * 0.35))
		# Une goutte de flamme, la pointe en haut, qui ondule un peu.
		var wob := sin(Time.get_ticks_msec() * 0.006) * 0.08
		for layer in 2:
			var k := 1.0 if layer == 0 else 0.55
			var pts := PackedVector2Array()
			for i in 32:
				var a := float(i) / 32.0 * TAU
				var up := maxf(0.0, cos(a))
				var x := sin(a) * s * 0.62 * k * (1.0 - 0.85 * pow(up, 1.5))
				var y := -cos(a) * s * k * (1.9 if up > 0.0 else 0.9)
				pts.append(c + Vector2(x + wob * s * up * up, y + s * 0.35))
			draw_colored_polygon(pts, Color(0.5, 0.75, 1.0, 0.92) if layer == 0 else Color(0.9, 0.96, 1.0, 0.95))


# ---------------------------------------------------------------- Givre à l'écran

func _build_frost_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_frost = ColorRect.new()
	_frost.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/givre_ecran.gdshader")
	_frost.material = m
	_frost.visible = false
	layer.add_child(_frost)


func _set_frost(a: float) -> void:
	_frost.visible = a > 0.01
	(_frost.material as ShaderMaterial).set_shader_parameter("amount", a)


# ---------------------------------------------------------------- La cloche

## La cloche de brume, lancée : elle sonne seule, un coup après l'autre. Au
## premier coup, le crabe rugit au loin et se met en route.
func _on_bell() -> void:
	if bell_active or not crab.is_home():
		return
	bell_active = true
	strokes = 0
	_stroke_t = 0.0
	GameState.flags["cloche_phare_sonnee"] = true
	trail.clear()
	_trail_i = 0
	_stroke()


func _update_bell(delta: float) -> void:
	if not bell_active:
		return
	_stroke_t += delta
	if _stroke_t >= interval:
		_stroke_t = 0.0
		_stroke()


func _stroke() -> void:
	strokes += 1
	phare.swing_bell()
	var d := Vector2(ch.player.global_position.x - phare.center.x, ch.player.global_position.z - phare.center.z).length()
	if hidden.is_empty():
		ch.sfx.play("phare.cloche_brume", -1, false, 0.0, -clampf(d - 8.0, 0.0, 60.0) * 0.25)
	if strokes == 1:
		_crab_start()


# ---------------------------------------------------------------- Le crabe

## Le crabe vit au récif du Nœud (habillage.gd l'y a posé) : on reprend ce
## crabe-là, et on le remplace par le nôtre, qui sait marcher.
func _build_crab() -> void:
	var c: Dictionary = data.get("crabe", {})
	interval = float(c.get("cloche_s", interval))
	coups = int(c.get("coups", coups))
	flair_m = float(c.get("flair_m", flair_m))
	vue_m = float(c.get("vue_m", vue_m))
	var home := Vector3(11, 0.1, -47)
	var rot := 0.0
	var hab: Node = ch.get_node_or_null("Habillage")
	if hab and hab.get("crab") is Node3D:
		var old: Node3D = hab.crab
		home = Vector3(old.position.x, 0.1, old.position.z)
		rot = old.rotation.y
		old.visible = false
		hab.crab = null              # habillage.gd ne l'anime plus : c'est le nôtre
	crab = CrabeGeant.new()
	crab.name = "Crabe"
	add_child(crab)
	crab.setup(home, rot, float(c.get("echelle", 2.0)))
	crab.stepped.connect(_on_crab_step)
	crab_path = [home]
	crab_path.append_array(crab_path_points())
	var total := 0.0
	for i in range(1, crab_path.size()):
		total += crab_path[i - 1].distance_to(crab_path[i])
	crab_slow = total / maxf(1.0, interval * (coups - 1))


func crab_state() -> String:
	return crab.state if crab else ""


func _crab_start() -> void:
	crab.state = "vient"
	crab.speed = crab_slow
	_crab_i = 1
	ch.sfx.play("crabe.rugit_loin")
	crab.roar()
	await get_tree().create_timer(1.4).timeout
	if crab.state != "noeud" and hidden.is_empty():
		ch.ui.say("Voix", str(Textes.tav("cloche_phare")), ch.TAV_VOICE, true)


## La flamme de l'Âme peut-elle être sentie ? Pas dans une cachette, ni derrière
## les murs du phare.
func _flame_exposed() -> bool:
	return hidden.is_empty() and not phare.inside(ch.player.global_position) and not ch.busy \
			and ch.zone_id in ["greve", "phare", "porte"]


func _update_crab(delta: float) -> void:
	if crab == null or _crab_busy:
		return
	var p: Vector3 = ch.player.global_position
	var d := crab.flat_distance(p)
	# Le chemin de l'Âme, pour que le crabe le suive.
	if bell_active or crab.state in ["suit", "charge"]:
		if not phare.inside(p) and (trail.is_empty() or trail.back().distance_to(Vector3(p.x, 0.1, p.z)) > 0.6):
			trail.append(Vector3(p.x, 0.1, p.z))
	if crab.state != "noeud" and _flame_exposed() and d < 20.0 and not GameState.flags.get("tav_devant_crabe", false) and not ch.ui.busy:
		GameState.flags["tav_devant_crabe"] = true
		ch.ui.say("Voix", str(Textes.tav("devant_crabe")), ch.TAV_VOICE, true)
	match crab.state:
		"vient":
			if _crab_i >= crab_path.size():
				crab.stop()
				crab.state = "attend"
				_crab_wait = float(data.get("crabe", {}).get("attente_s", 1.5))
				crab.face(phare.center - crab.position, 1.0, 1.0)
			elif crab.walk_to(crab_path[_crab_i], delta):
				_crab_i += 1
		"attend":
			_crab_wait -= delta
			if _crab_wait <= 0.0:
				if _flame_exposed() and d < flair_m:
					_crab_follow(true)
				else:
					_crab_strike_phare()
		"suit":
			if not _flame_exposed() or d > flair_m * 1.6:
				_crab_go_home()
				return
			if d < vue_m:
				crab.state = "charge"
				ch.sfx.play("crabe.rugit")
				return
			crab.speed = Player.SPEED * float(data.get("crabe", {}).get("suivi_k", 1.0))
			# Il prend le même chemin que l'Âme.
			while _trail_i < trail.size() - 1 and crab.flat_distance(trail[_trail_i]) < 0.8:
				_trail_i += 1
			var goal: Vector3 = trail[_trail_i] if _trail_i < trail.size() else Vector3(p.x, 0.1, p.z)
			crab.walk_to(goal, delta)
		"charge":
			if not _flame_exposed():
				_crab_go_home()
				return
			crab.speed = Player.SPEED * float(data.get("crabe", {}).get("course_k", 1.45))
			crab.walk_to(Vector3(p.x, 0.1, p.z), delta, true)
			if crab.flat_distance(p) < crab.body_radius:
				_crab_kill()
		"retour":
			# S'il sent la flamme derrière lui (l'Âme l'a rattrapé), il fait demi-tour.
			if _flame_exposed() and d < flair_m:
				_crab_follow(d >= vue_m)
				return
			crab.speed = crab_slow
			if _crab_i < 0:
				crab.stop()
				crab.go_home_instant()
				bell_active = false
				trail.clear()
			elif crab.walk_to(crab_path[_crab_i], delta):
				_crab_i -= 1


## Il a senti la flamme : il hurle et prend le même chemin que l'Âme.
func _crab_follow(roar: bool) -> void:
	crab.state = "suit"
	_trail_i = 0
	# Il part du bout du chemin de l'Âme le plus proche de lui.
	var best := INF
	for i in trail.size():
		var dd := crab.flat_distance(trail[i])
		if dd < best:
			best = dd
			_trail_i = i
	if roar:
		_crab_busy = true
		crab.stop()
		ch.sfx.play("crabe.rugit")
		await crab.roar()
		_crab_busy = false


## Il ne sent rien : il frappe le phare pour faire taire la cloche, puis rentre.
func _crab_strike_phare() -> void:
	crab.state = "frappe"
	_crab_busy = true
	crab.face(phare.center - crab.position, 1.0, 1.0)
	await crab.strike(func():
		ch.sfx.play("crabe.frappe_phare", -1, false, 0.0, -clampf(crab.flat_distance(ch.player.global_position) - 10.0, 0.0, 50.0) * 0.3)
		bell_active = false
		_shake(0.35))
	_crab_busy = false
	if crab.state == "frappe":
		_crab_go_home()


func _crab_go_home() -> void:
	crab.state = "retour"
	# Il rejoint son chemin là où il en est le plus près, et le remonte jusqu'au Nœud.
	var best := INF
	_crab_i = crab_path.size() - 1
	for i in crab_path.size():
		var dd := crab.flat_distance(crab_path[i])
		if dd < best:
			best = dd
			_crab_i = i


## Il voit l'Âme et fonce : un seul coup.
func _crab_kill() -> void:
	crab.state = "frappe"
	_crab_busy = true
	crab.stop()
	crab.face(ch.player.global_position - crab.position, 1.0, 1.0)
	await crab.strike(func():
		ch.sfx.play("crabe.frappe")
		_shake(0.25)
		if ch.hurt("crabe", crab.global_position):
			kills += 1)
	_crab_busy = false
	if crab.state == "frappe" and not ch.busy:
		crab.state = "suit"          # le coup n'a pas porté : il continue


func _on_crab_step(pos: Vector3, running: bool) -> void:
	var d := Vector2(pos.x - ch.player.global_position.x, pos.z - ch.player.global_position.z).length()
	if d > 45.0:
		return
	var off := -clampf(d - 5.0, 0.0, 40.0) * 0.6 + (3.0 if not hidden.is_empty() else 0.0)
	ch.sfx.play("crabe.course" if running else "crabe.pas", -1, false, 0.08, off)


## La flamme de l'Âme bat comme un cœur : plus fort, plus grande et plus
## brillante quand le crabe approche ; elle faiblit quand il s'éloigne.
func _update_heart(delta: float) -> void:
	var k := 0.0
	if crab and not crab.is_home():
		var d := crab.flat_distance(ch.player.global_position)
		k = clampf(1.0 - (d - 4.0) / 30.0, 0.0, 1.0)
	var rate := lerpf(0.9, 2.6, k)
	_beat_phase += delta * rate
	var fv := _hide_flame as FlameView
	fv.strength = lerpf(fv.strength, k, 1.0 - exp(-delta * 2.0))
	fv.beat = maxf(0.0, fv.beat - delta * 2.5)
	if _beat_phase >= 1.0:
		_beat_phase = 0.0
		fv.beat = 1.0
		if k > 0.05 and hidden.is_empty():
			ch.player.heart_boost = maxf(ch.player.heart_boost, lerpf(0.2, 1.0, k))


func _shake(amount: float) -> void:
	var t := create_tween()
	for k in 6:
		t.tween_property(ch, "cam_offset", _cam_base + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-1, 1)) * amount, 0.05)
	t.tween_property(ch, "cam_offset", _cam_base, 0.1)


# ---------------------------------------------------------------- Échec

## Après un échec : la cloche se tait, le crabe repart du Nœud ; les traces et
## le rongeur repartent du début (ou du pied du phare).
func _on_revived(_kind: String) -> void:
	stick = 0.0
	_set_frost(0.0)
	hidden = {}
	_hide_black.visible = false
	_hide_black.modulate.a = 0.0
	ch.player.visible = true
	if crab and not crab.is_home():
		crab.go_home_instant()
	_crab_busy = false
	bell_active = false
	strokes = 0
	trail.clear()
	for b in boules:
		b.reset()
	var top: bool = ch.zone_id == Phare.ZONE or phare.inside(ch.player.global_position)
	if ch.zone_id in ZONES or ch.zone_id == "porte":
		_reset_guide(top)
		if rongeur and not top and ch.zone_id == ZONE:
			rongeur.position = _point_at(0.0)


# ---------------------------------------------------------------- Sauvegarde

## Pourquoi on ne peut pas sauvegarder ici ("" : on peut).
func save_blocked() -> String:
	if crab and not crab.is_home():
		return "Le crabe rôde."
	if not hidden.is_empty():
		return "Pas depuis une cachette."
	if ch.zone_id == ZONE and (stick > 0.02 or not on_tracks(ch.player.global_position)):
		return "Les grains collent trop ici."
	return ""
