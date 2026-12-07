class_name GolemGardien
extends Node3D
## A4 : l'âme du Gardien de la Vertu, corrompue par Tav après la Léthargie.
## Un grand golem de glace (environ 6 m), couvert de pics. Il erre lentement
## dans le village en laissant des empreintes de givre.
## - À moins de « aura » mètres (2 m), l'Âme gèle peu à peu : ses pas ralentissent,
##   le givre gagne l'écran ; plus l'Âme est près, plus ça va vite. Au gel complet,
##   l'Âme perd des flammes (« gel » dans rivage.json → vie → degats).
## - S'il touche une créature, la créature gèle aussitôt (l'Âme : échec ; le rongeur :
##   figé un moment).
## - Il traque l'Âme dans le village (voir « Traque » plus bas).
## - De temps en temps un pic s'use ; quand il lui en manque trop, il va manger
##   un bloc de glace pour les faire repousser. C'est le moment de passer.
##   Faire craquer un bloc l'attire aussi, même en pleine course.
## Réglages : data/rivage.json → « gardien_corrompu ».

const MONSTER := "personnages/golem_gardien.glb"     # le monstre de glace de l'autrice (animé)
const HEIGHT := 6.0
const ZONES := ["village"]          # dans la maison, les murs protègent

var ch: Node
var home := Vector3.ZERO
var wander := 6.0
var speed := 0.8
var aura := 2.0
var body_radius := 1.5
var freeze := 0.0                   # gel de l'Âme, de 0 à 1
var eating := false

var _body: Node3D
var _spikes: Array = []             # pics (MeshInstance3D) ; cachés quand perdus
var _target := Vector3.ZERO
var _foods: Array = []              # {node, pos, ready_at}
var _shed_timer := 14.0
var _eat_timer := 0.0
var _food: Dictionary = {}
var _trail: Array = []
var _trail_mat: StandardMaterial3D
var _ice_mat: StandardMaterial3D
var _step := 0.0
var _rng := RandomNumberGenerator.new()
var _frost: ColorRect
var _rongeur_frozen := 0.0
var _core_light: OmniLight3D
var _prisoner: Node3D              # le Gardien pris dans la glace (modèle)


func setup(chapter: Node, d: Dictionary) -> void:
	ch = chapter
	_rng.seed = 4444
	var p: Array = d.get("pos", [-22, 21])
	home = Vector3(p[0], 0.1, p[1])
	position = home
	wander = float(d.get("errance", wander))
	speed = float(d.get("vitesse", speed))
	aura = float(d.get("aura", aura))
	_build_body()
	for f in d.get("nourriture", []):
		var fp := Vector3(f[0], 0.1, f[1])
		var n := Models.spawn(get_parent(), "glace/bloc_glace_1.glb", fp, _rng.randf() * TAU, 0.75)
		if n == null:
			n = Decor.chunk(get_parent(), fp, 0.8, _ice_mat, _rng)
		var food := {"node": n, "pos": fp, "ready_at": 0.0}
		_foods.append(food)
		# Le joueur peut faire craquer le bloc : le bruit attire le Gardien,
		# qui vient le manger au lieu de poursuivre l'Âme.
		var it := Interactable.new()
		it.id = "glace_appat"
		it.prompt = "Faire craquer la glace"
		it.position = Vector3(0, 0.8, 0)
		n.add_child(it)
		it.activated.connect(func(_x): lure(food))
	_setup_hunt(d)
	_build_frost_overlay()


# ---------------------------------------------------------------- Corps

func _build_body() -> void:
	_ice_mat = StandardMaterial3D.new()
	_ice_mat.albedo_color = Color(0.62, 0.78, 0.94)
	_ice_mat.roughness = 0.3
	_ice_mat.metallic_specular = 0.7
	_ice_mat.emission_enabled = true
	_ice_mat.emission = Color(0.35, 0.55, 0.85)
	_ice_mat.emission_energy_multiplier = 0.25
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.36, 0.5, 0.7)
	dark.roughness = 0.4
	var spike_mat := StandardMaterial3D.new()
	spike_mat.albedo_color = Color(0.82, 0.92, 1.0)
	spike_mat.roughness = 0.15
	spike_mat.emission_enabled = true
	spike_mat.emission = Color(0.5, 0.7, 1.0)
	spike_mat.emission_energy_multiplier = 0.3
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.albedo_color = Color(0.75, 0.88, 1.0, 0.55)
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.roughness = 0.1
	_trail_mat.render_priority = -8

	_body = Node3D.new()
	add_child(_body)
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.75, 1.0)
	l.light_energy = 0.8
	l.omni_range = 5.0
	l.position = Vector3(0, 3.5, 1.5)
	add_child(l)
	_core_light = l
	# Le monstre de glace de l'autrice (Meshy, animé : un cri) ; sinon le golem
	# assemblé par la session scénario ; sinon, le golem en code ci-dessous.
	var monster := Models.spawn(_body, MONSTER, Vector3.ZERO)
	if monster:
		_setup_monster(monster)
		return
	# Jambes, bassin, torse massif, épaules, tête enfoncée, bras qui pendent.
	_chunk(Vector3(-0.75, 0.75, 0), Vector3(1.0, 1.6, 1.0), dark, 11)
	_chunk(Vector3(0.75, 0.75, 0), Vector3(1.0, 1.6, 1.0), dark, 12)
	_chunk(Vector3(0, 1.9, 0), Vector3(2.4, 1.2, 1.7), _ice_mat, 13)
	_chunk(Vector3(0, 3.4, 0.05), Vector3(3.2, 2.4, 2.2), _ice_mat, 14)
	_chunk(Vector3(-1.75, 4.2, 0), Vector3(1.3, 1.1, 1.3), _ice_mat, 15)
	_chunk(Vector3(1.75, 4.2, 0), Vector3(1.3, 1.1, 1.3), _ice_mat, 16)
	var head := _chunk(Vector3(0, 4.95, 0.45), Vector3(1.1, 0.95, 1.0), dark, 17)
	_chunk(Vector3(-2.0, 2.7, 0.25), Vector3(0.9, 2.4, 0.9), _ice_mat, 18)
	_chunk(Vector3(2.0, 2.7, 0.25), Vector3(0.9, 2.4, 0.9), _ice_mat, 19)
	_chunk(Vector3(-2.05, 1.3, 0.35), Vector3(1.1, 0.9, 1.1), dark, 20)
	_chunk(Vector3(2.05, 1.3, 0.35), Vector3(1.1, 0.9, 1.1), dark, 21)
	# Deux yeux froids, enfoncés.
	var eye := Decor.glow(Color(0.6, 0.85, 1.0), 2.5)
	Decor.mesh(head, Decor.sphere_mesh(0.09), Vector3(-0.2, 0.05, 0.47), eye)
	Decor.mesh(head, Decor.sphere_mesh(0.09), Vector3(0.2, 0.05, 0.47), eye)
	# Pics de glace sur le dos, les épaules et les bras.
	var spots := [[0, 4.6, -1.0, -0.6, 0], [-0.8, 4.3, -1.0, -0.7, -0.3], [0.8, 4.3, -1.0, -0.7, 0.3],
			[-0.5, 3.4, -1.15, -1.0, -0.2], [0.5, 3.4, -1.15, -1.0, 0.2], [0, 2.7, -1.1, -1.2, 0],
			[-1.9, 4.8, 0, 0, -0.5], [1.9, 4.8, 0, 0, 0.5], [-1.6, 4.9, -0.4, -0.4, -0.3],
			[1.6, 4.9, -0.4, -0.4, 0.3], [-2.4, 3.2, 0, 0.2, -1.2], [2.4, 3.2, 0, 0.2, 1.2],
			[-0.3, 5.4, -0.2, -0.3, -0.2], [0.35, 5.35, -0.1, -0.3, 0.25]]
	for s in spots:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = _rng.randf_range(0.14, 0.24)
		cone.height = _rng.randf_range(0.9, 1.6)
		cone.radial_segments = 5
		var pivot := Node3D.new()
		pivot.position = Vector3(s[0], s[1], s[2])
		pivot.rotation = Vector3(s[3], 0, -s[4])
		_body.add_child(pivot)
		var m := Decor.mesh(pivot, cone, Vector3(0, cone.height * 0.45, 0), spike_mat)
		m.set_meta("base_scale", Vector3.ONE)
		_spikes.append(m)


var _skel: Skeleton3D
var _bones := {}                  # nom → [index, rotation de repos]
var _anim: AnimationPlayer
var _anim_name := ""
var _scream_cd := 4.0
var _gaits := {}                  # allure → {vitesse au sol (m/s), instants des pas (0..1)}
var _gait := ""                   # allure jouée en ce moment
var _gait_prev := 0.0             # position (0..1) dans le cycle à l'image précédente
var _step_quiet := 0.0            # atténuation des pas (dB) : il cherche en silence


## Mesure une allure (animation sur place) : de combien un pied recule pendant
## un cycle (→ vitesse au sol, pour que les pieds ne glissent pas), et quand
## chaque pied touche le sol (→ calage des sons de pas).
func _measure_gait(n: String) -> Dictionary:
	var a := _anim.get_animation(n)
	var res := {"vitesse": float({"marche": 1.6, "course": 4.0, "marche_regard": 0.9}.get(n, 1.5)), "pas": [0.0, 0.5]}
	if _skel == null or not _skel.is_inside_tree() or a.length <= 0.0:
		return res
	var feet: Array = []
	for fn in ["LeftFoot", "RightFoot"]:
		var i := _skel.find_bone(fn)
		if i >= 0:
			feet.append(i)
	if feet.size() < 2:
		return res
	var to_me: Transform3D = global_transform.affine_inverse() * _skel.global_transform
	# Un échantillon toutes les deux images (une longue animation peut
	# contenir plusieurs cycles de pas).
	var samples := clampi(int(a.length * 15.0), 32, 400)
	var zs: Array = [[], []]
	_anim.play(n)
	for k in samples:
		_anim.seek(a.length * k / samples, true)
		for j in 2:
			var o: Vector3 = to_me * _skel.get_bone_global_pose(feet[j]).origin
			zs[j].append(o.z)
	_anim.stop()
	# Chaque pied posé = le pied le plus en avant (puis il recule sous le corps).
	var steps: Array = []
	var stride := 0.0
	for j in 2:
		var z: Array = zs[j]
		var mean := 0.0
		for v in z:
			mean += float(v)
		mean /= samples
		var hi := -INF
		for v in z:
			hi = maxf(hi, float(v))
		for k in samples:
			var zk: float = z[k]
			var prev: float = z[(k - 1 + samples) % samples]
			var next: float = z[(k + 1) % samples]
			if zk - mean > 0.3 * (hi - mean) and zk > prev and zk >= next:
				steps.append(float(k) / samples)
				stride += zk - mean
	if steps.is_empty():
		return res
	# Distance parcourue par cycle de l'animation : à chaque pas, le pied
	# avant recule d'environ deux fois son avance sur la moyenne.
	var travel := 2.0 * stride
	res["vitesse"] = maxf(0.1, travel / a.length)
	steps.sort()
	res["pas"] = steps
	print("[golem] allure ", n, " : ", snappedf(float(res["vitesse"]), 0.01), " m/s, ", steps.size(), " pas par cycle")
	return res


## Joue une allure, accordée à la vitesse au sol `v` (m/s).
func _play_gait(n: String, v: float) -> void:
	if _anim == null or not _gaits.has(n):
		return
	if _gait != n or not _anim.is_playing() or _anim.current_animation != n:
		_gait = n
		_anim.play(n, 0.3)
		_gait_prev = 0.0
	_anim.speed_scale = clampf(v / float(_gaits[n]["vitesse"]), 0.3, 2.5)
	# Un son à chaque pied posé.
	var length := _anim.current_animation_length
	if length <= 0.0:
		return
	var ph := _anim.current_animation_position / length
	for f in _gaits[n]["pas"]:
		var fp: float = f
		var crossed := (_gait_prev < fp and ph >= fp) if ph >= _gait_prev else (fp > _gait_prev or ph >= fp)
		if crossed:
			_footstep()
			_drop_trail()
	_gait_prev = ph


## Immobile (il écoute, il attend) : pose de repos, plus de pas.
func _stand() -> void:
	if _anim == null:
		return
	if _gait != "":
		_rest_pose()


## Le modèle de l'autrice (6 m de haut), figé sur la
## première image de son cri (il crie quand l'Âme approche, ou en mangeant).
func _setup_monster(m: Node3D) -> void:
	# Le fichier fait déjà 6 m (racine à 0,024 : armature Mixamo en centimètres).
	var sks := m.find_children("*", "Skeleton3D", true, false)
	if not sks.is_empty():
		_skel = sks[0]
		for bn in ["Hips", "LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg", "LeftArm", "RightArm",
				"LeftForeArm", "RightForeArm", "Spine", "Spine01", "Head"]:
			var i := _skel.find_bone(bn)
			if i >= 0:
				_bones[bn] = [i, _skel.get_bone_rest(i).basis.get_rotation_quaternion()]
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_anim = aps[0]
		_anim_name = "cri" if _anim.has_animation("cri") else ""
		if _anim_name == "":
			for n in _anim.get_animation_list():
				if n != "RESET" and not (n in ["marche", "course", "marche_regard"]):
					_anim_name = n
		if _anim_name != "":
			_anim.get_animation(_anim_name).loop_mode = Animation.LOOP_NONE
		for n in ["marche", "course", "marche_regard"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
				_gaits[n] = _measure_gait(n)
		_rest_pose()
		_anim.animation_finished.connect(func(n):
			if n == _anim_name:
				_rest_pose())
	# Pics « virtuels » : invisibles sur le modèle (il a les siens), ils servent
	# à compter ceux qu'il perd.
	var spike_mat := StandardMaterial3D.new()
	spike_mat.albedo_color = Color(0.82, 0.92, 1.0)
	spike_mat.roughness = 0.15
	for k2 in 14:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = _rng.randf_range(0.14, 0.24)
		cone.height = _rng.randf_range(0.9, 1.5)
		cone.radial_segments = 5
		var a := TAU * k2 / 14.0
		var sp := MeshInstance3D.new()
		sp.mesh = cone
		sp.material_override = spike_mat
		sp.transparency = 1.0
		sp.position = Vector3(cos(a) * 1.1, _rng.randf_range(2.6, 5.2), sin(a) * 0.8 - 0.3)
		sp.rotation = Vector3(-0.5, a, 0)
		sp.set_meta("base_scale", Vector3.ONE)
		sp.set_meta("virtual", true)
		_body.add_child(sp)
		_spikes.append(sp)


func _rest_pose() -> void:
	if _anim == null or _anim_name == "":
		return
	_gait = ""
	_anim.speed_scale = 1.0
	_anim.play(_anim_name)
	_anim.seek(0.0, true)
	_anim.pause()


func scream(force := false) -> void:
	if _anim == null or _anim_name == "" or (_scream_cd > 0.0 and not force):
		return
	_scream_cd = 15.0
	_gait = ""
	_anim.speed_scale = 1.0
	_anim.play(_anim_name)
	_anim.seek(0.0, true)


func _chunk(pos: Vector3, size: Vector3, mat: Material, seed: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Decor._rock_mesh(900 + seed)
	mi.material_override = mat
	mi.position = pos
	mi.scale = size
	_body.add_child(mi)
	return mi


## Givre sur les bords de l'écran quand l'Âme gèle.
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
	# Sous le givre : les bords de l'écran s'assombrissent quand il traque l'Âme.
	_dark = ColorRect.new()
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dm := ShaderMaterial.new()
	dm.shader = load("res://shaders/vignette_traque.gdshader")
	_dark.material = dm
	_dark.visible = false
	layer.add_child(_dark)
	layer.add_child(_frost)


## Vignette sombre : il cherche (un peu), il poursuit (plus), il court ou
## attaque (beaucoup) ; rien pendant sa ronde tranquille.
var _dark: ColorRect
var dark := 0.0


func _update_dark(delta: float) -> void:
	var want := 0.0
	if (ch.zone_id in ZONES or charging) and not ch.busy:
		if running or charging or is_attacking():
			want = 0.9
		elif mode == Mode.HUNT:
			want = 0.6
		elif mode == Mode.SEARCH or mode == Mode.LISTEN or mode == Mode.GO_LAST:
			want = 0.5
	dark = move_toward(dark, want, delta * 1.2)
	_dark.visible = dark > 0.01
	(_dark.material as ShaderMaterial).set_shader_parameter("amount", dark)


func spikes_left() -> int:
	var n := 0
	for s in _spikes:
		if s.visible:
			n += 1
	return n


# ---------------------------------------------------------------- Traque

## Il traque l'Âme dans le village, sans jamais en sortir :
## - il marche vers l'Âme, plus lentement que l'Âme (environ 58 % de la vitesse de l'Âme) ;
## - près de son « point sensible » (le seuil de sa maison, quand l'Âme
##   veut y entrer), il s'arrête, rugit (figé pendant tout le cri), puis court
##   (110 % de la vitesse de l'Âme) pendant 6 s au plus, ou jusqu'à ce que
##   l'Âme soit loin (15 m) ou à l'abri ;
## - dans la maison, l'Âme est à l'abri : il s'arrête au seuil et regarde dedans ;
## - hors du village, il fait demi-tour et erre près de chez lui ;
## - pendant un écho (ou toute scène), il ne bouge plus.
const WALK_SPEED := 2.6
const RUN_SPEED := 4.95
const RUN_TIME := 6.0
const RUN_LOSE := 15.0
const HOT_RADIUS := 6.0
const MARGIN := 2.0                   # il reste à 2 m des bords du village
var _watch := Vector3.INF            # il regarde vers ce point, immobile (registre lu)
var _hots: Array = []                # points sensibles
var _armed: Array = []               # un point ne relance la course qu'une fois qu'on s'en est éloigné
var _threshold := Vector3(-28.2, 0.1, 20.0)
var _area := Rect2(-28, 7, 41, 29)   # le village, moins la marge
var _roar_t := 0.0                   # figé tant que > 0 (pendant le cri)
var _charge_after := false
var running := false
var _run_t := 0.0
var _idle_t := 0.0
var _step_count := 0
var _feet: Array = []                # deux lecteurs 3D pour les pas (ils se chevauchent en courant)
var _foot_i := 0
var obstacles: Array = []            # [centre (Vector2), rayon] : statues, ruines
var focus: Node3D                    # ce que regarde la caméra pendant le plan d'arrivée


func _setup_hunt(d: Dictionary) -> void:
	focus = Node3D.new()
	focus.position = Vector3(0, 2.6, 0)
	add_child(focus)
	for h in d.get("points_sensibles", [[-27.0, 20.0]]):
		_hots.append(Vector3(h[0], 0.1, h[1]))
		_armed.append(true)
	var t: Array = d.get("seuil", [-28.2, 20.0])
	_threshold = Vector3(t[0], 0.1, t[1])
	var r: Array = ch.zone_data("village").get("rect", [-30, 5, 15, 38]) if ch.has_method("zone_data") else [-30, 5, 15, 38]
	_area = Rect2(r[0] + MARGIN, r[1] + MARGIN, r[2] - r[0] - 2.0 * MARGIN, r[3] - r[1] - 2.0 * MARGIN)
	for k in 2:
		var a := AudioStreamPlayer3D.new()
		a.max_distance = 40.0          # audible de loin, nettement plus fort de près
		a.unit_size = 5.0
		a.bus = &"Effets"
		a.position = Vector3(0, 0.5, 0)
		add_child(a)
		_feet.append(a)
	_pick_target()


## Un point au hasard autour de chez lui (quand l'Âme n'est pas dans le village).
func _pick_target() -> void:
	var a := _rng.randf() * TAU
	_target = _clamp(home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.0, wander))


func _clamp(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, _area.position.x, _area.end.x), p.y, clampf(p.z, _area.position.y, _area.end.y))


func _tav_line() -> void:
	if GameState.flags.get("tav_golem", false) or ch.busy or ch.ui.busy or not (ch.zone_id in ZONES):
		return
	var p: Vector3 = ch.player.global_position
	if Vector2(p.x - position.x, p.z - position.z).length() < 10.0:
		GameState.flags["tav_golem"] = true
		var line := str(Textes.data().get("tav", {}).get("golem", ""))
		if line != "":
			ch.ui.say("Voix", line, ch.TAV_VOICE, true)


## Le Gardien s'immobilise et regarde vers `point` (Vector3.INF : il reprend la traque).
func watch(point: Vector3) -> void:
	_watch = point
	if point != Vector3.INF:
		_stop_run()


func is_watching() -> bool:
	return _watch != Vector3.INF


## L'attaque : un coup de griffe montant, sur place (ancré au sol, comme
## pour le cri). L'impact tombe vers 1,2 s ; portée d'environ 5 m devant lui.
const ATTACK_RANGE := 4.5            # il attaque quand l'Âme est à cette distance
const ATTACK_REACH := 5.2            # le coup touche jusque-là, devant lui
const ATTACK_HIT_T := 1.2
var _attack_t := -1.0                # temps depuis le début de l'attaque (< 0 : pas d'attaque)
var _attack_len := 3.2
var _attack_hit := false
var _recover_t := 0.0                # après un coup réussi, il se fige un moment


func is_attacking() -> bool:
	return _attack_t >= 0.0


func attack(face: Vector3) -> void:
	var dir := face - position
	if Vector2(dir.x, dir.z).length() > 0.1:
		rotation.y = atan2(dir.x, dir.z)
	_stop_run()
	_attack_t = 0.0
	_attack_hit = false
	_attack_len = 1.6
	if _anim and _anim.has_animation("attaque"):
		_gait = ""
		_anim.speed_scale = 1.0
		_anim.play("attaque", 0.15)
		_attack_len = _anim.get_animation("attaque").length
	if ch.sfx:
		ch.sfx.play_at("golem.rugissement", global_position + Vector3(0, 4, 0), 45.0)


func _update_attack(delta: float) -> void:
	if _attack_t < 0.0:
		return
	_attack_t += delta
	var hit_t := ATTACK_HIT_T if _attack_len > 2.0 else _attack_len * 0.5
	if not _attack_hit and _attack_t >= hit_t:
		_attack_hit = true
		var p: Vector3 = ch.player.global_position
		var to := Vector3(p.x - position.x, 0, p.z - position.z)
		var fwd := Vector3(sin(rotation.y), 0, cos(rotation.y))
		var in_front := to.length() < body_radius + 0.8 or (to.length() < ATTACK_REACH and fwd.dot(to.normalized()) > 0.3)
		var kind := "gardien_furieux" if charging else "gardien"
		if charging and in_front and ch.maison and ch.maison.fresque:
			# Après cette mort-là, l'Âme revient devant la fresque de sa maison.
			var f: Vector3 = ch.maison.fresque.global_position
			ch.respawn_at = Vector3(f.x, 0.1, f.z + 1.3)
		if in_front and (ch.zone_id in ZONES or charging) and ch.hurt(kind, global_position):
			# Touché : il se fige un moment, le temps de fuir.
			_recover_t = _rng.randf_range(1.0, 2.0)
			freeze = maxf(freeze, 0.35)
			if charging:
				_end_charge()
		elif charging:
			ch.respawn_at = Vector3.INF
	if _attack_t >= _attack_len:
		_attack_t = -1.0
		_rest_pose()
		if _recover_t <= 0.0:
			_recover_t = 0.5


## Trois erreurs d'affilée au port (port.gd) : furieux, il franchit les
## poteaux et les filets, court vers l'Âme et éteint toutes ses flammes d'un
## coup (« gardien_furieux »). L'Âme revient devant la fresque de sa maison ;
## lui reste figé un moment près de la barrière, puis rentre au village.
const CHARGE_SPEED := 5.7
const CHARGE_TIME := 15.0
var charging := false
var _charge_t := 0.0


func charge_port() -> void:
	if charging or eating:
		return
	_stop_run()
	_watch = Vector3.INF
	charging = true
	_charge_t = CHARGE_TIME
	roar(ch.player.global_position, false)


func _end_charge() -> void:
	charging = false
	_recover_t = maxf(_recover_t, 4.0)
	_lost = false
	_last_seen = Vector3.INF
	_set_mode(Mode.WANDER)
	_pick_target()


func _charge(delta: float) -> void:
	_charge_t -= delta
	var p: Vector3 = ch.player.global_position
	var to := Vector3(p.x - position.x, 0, p.z - position.z)
	if _charge_t <= 0.0 or not ch.player.can_move:
		_end_charge()
		return
	if to.length() < ATTACK_RANGE:
		attack(p)
		return
	var dir := _steer(to.normalized())
	position += dir * minf(CHARGE_SPEED * delta, to.length())
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 5.0)
	if _gaits.has("course"):
		_play_gait("course", CHARGE_SPEED)
	else:
		_step += delta * PI / 0.5
		_pose_walk(_step, 1.4)


## Pendant son cri, il ne bouge pas d'un pouce (ni pas, ni rotation).
func is_screaming() -> bool:
	return _roar_t > 0.0 or (_anim != null and _anim_name != "" and _anim.is_playing() and _anim.current_animation == _anim_name)


## Il s'arrête, se tourne vers `face` et rugit ; s'il doit courir ensuite,
## la course commence à la fin du cri.
func roar(face := Vector3.INF, then_run := false, sound := true) -> void:
	if face != Vector3.INF:
		var dir := face - position
		if Vector2(dir.x, dir.z).length() > 0.1:
			rotation.y = atan2(dir.x, dir.z)
	_pose_walk(_step, 0.0)
	scream(true)
	_roar_t = 2.3
	if _anim and _anim_name != "":
		_roar_t = maxf(_roar_t, _anim.get_animation(_anim_name).length)
	_charge_after = then_run
	if sound and ch.sfx:
		ch.sfx.play_at("golem.rugissement", global_position + Vector3(0, 4, 0), 45.0)


func _stop_run() -> void:
	running = false
	_run_t = 0.0
	_charge_after = false


func _turn_to(dir: Vector3, delta: float, speed_rad := 0.8) -> void:
	if dir.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * speed_rad)
	_pose_walk(_step, 0.0)
	_body.rotation.x = move_toward(_body.rotation.x, 0.0, delta)


func _process(delta: float) -> void:
	if ch == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	_scream_cd -= delta
	if _roar_t > 0.0:
		_roar_t -= delta
		if _roar_t <= 0.0 and _charge_after:
			_charge_after = false
			running = true
			_run_t = RUN_TIME
	_update_attack(delta)
	_update_dark(delta)
	if eating:
		_eat(delta)
	else:
		# Un pic s'use de temps en temps ; trop peu de pics : il va manger.
		_shed_timer -= delta
		if _shed_timer <= 0.0:
			_shed_timer = _rng.randf_range(10.0, 18.0)
			_shed()
		if spikes_left() <= _spikes.size() / 2 and _food.is_empty():
			_food = _nearest_food()
			if not _food.is_empty():
				_target = _food["pos"]
		_walk(delta)
	# Respiration lente, lueur des yeux.
	_body.scale = Vector3(1.0, 1.0 + sin(t * 0.9) * 0.012, 1.0)
	_ice_mat.emission_energy_multiplier = 0.25 + 0.1 * sin(t * 1.3)
	# Quand il mange, le Gardien prisonnier luit plus fort dans la glace.
	_core_light.light_energy = move_toward(_core_light.light_energy, 2.2 if eating else 0.8, delta * 1.5)
	for f in _foods:
		if not f["node"].visible and t >= float(f["ready_at"]):
			f["node"].visible = true
	_fade_trail(delta)
	if _rongeur_frozen > 0.0:
		_rongeur_frozen -= delta
		if _rongeur_frozen <= 0.0:
			_thaw_rongeur()


enum Mode { WANDER, HUNT, LISTEN, SEARCH, GO_LAST }
const SEARCH_SPEED := 1.1
var mode := Mode.WANDER
var _mode_t := 0.0
var _listen_cd := 16.0
var _last_seen := Vector3.INF
var _lost := false                   # il a perdu l'Âme de vue (il cherche l'Âme)
var sees := false


## Voit-il l'Âme ? (rien entre ses yeux et l'Âme : ruine, statue, mur…)
func _line_of_sight(p: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.3, 0), p + Vector3(0, 0.9, 0))
	q.exclude = [ch.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _set_mode(m: Mode, t := 0.0) -> void:
	mode = m
	_mode_t = t


func _walk(delta: float) -> void:
	# Pendant le cri et l'attaque : figé, ancré au sol.
	if is_screaming() or is_attacking():
		return
	# Lecture du registre : immobile, tourné lentement vers sa maison.
	if _watch != Vector3.INF:
		_stand()
		_turn_to(_watch - position, delta, 0.6)
		return
	# Écho, inscription, échec… : il attend la fin de la scène.
	if ch.busy:
		_stand()
		_turn_to(Vector3.ZERO, delta)
		return
	# Après un coup : figé un moment.
	if _recover_t > 0.0:
		_recover_t -= delta
		_stand()
		return
	if charging:
		_charge(delta)
		return
	# Tav, la première fois que l'Âme approche : « Laisse-le. »
	_tav_line()
	var p: Vector3 = ch.player.global_position
	var dp := Vector2(p.x - position.x, p.z - position.z).length()
	var hunting: bool = ch.zone_id in ZONES and ch.player.can_move
	var sheltered: bool = ch.zone_id == "gardien"
	sees = hunting and _line_of_sight(p)
	if sees:
		_last_seen = _clamp(Vector3(p.x, 0.1, p.z))
	if running:
		_run_t -= delta
		if _run_t <= 0.0 or not hunting or dp > RUN_LOSE:
			_stop_run()
	# Points sensibles : l'Âme s'en approche → il rugit, puis court.
	for i in _hots.size():
		var dh := Vector2(p.x - _hots[i].x, p.z - _hots[i].z).length()
		if dh > HOT_RADIUS + 3.0:
			_armed[i] = true
		elif dh < HOT_RADIUS and _armed[i] and hunting and not running and _food.is_empty():
			_armed[i] = false
			_lost = false
			_set_mode(Mode.HUNT)
			roar(p, true)
			return
	# Que fait-il ?
	if not _food.is_empty():
		pass
	elif running:
		_set_mode(Mode.HUNT)
	elif hunting and sees:
		if _lost:
			# Il retrouve l'Âme : il rugit, puis reprend la traque.
			_lost = false
			_set_mode(Mode.HUNT)
			roar(p, false)
			return
		if mode == Mode.WANDER or mode == Mode.GO_LAST:
			_set_mode(Mode.HUNT)
		if mode == Mode.HUNT:
			# De temps en temps, il s'arrête et écoute (ses pas se taisent).
			_listen_cd -= delta
			if _listen_cd <= 0.0:
				_listen_cd = _rng.randf_range(14.0, 24.0)
				_set_mode(Mode.LISTEN, _rng.randf_range(2.0, 4.0))
	elif hunting and _last_seen != Vector3.INF and mode != Mode.SEARCH and mode != Mode.LISTEN:
		# Plus de ligne de vue : il va là où il a vu l'Âme pour la dernière fois.
		if mode != Mode.GO_LAST:
			_lost = true
			_set_mode(Mode.GO_LAST)
	elif sheltered:
		_lost = false
		_last_seen = Vector3.INF
		_set_mode(Mode.WANDER)
	elif not hunting and mode != Mode.WANDER:
		_lost = false
		_last_seen = Vector3.INF
		_set_mode(Mode.WANDER)
		_pick_target()

	var v := speed
	var gait := "marche_regard"
	var reach := 0.4
	_step_quiet = 0.0
	if not _food.is_empty():
		_target = _food["pos"]
		reach = 1.6
		v = RUN_SPEED if running else WALK_SPEED
		gait = "course" if running else "marche"
	elif sheltered:
		# L'Âme est dans la maison : il s'arrête au seuil et regarde dedans.
		_target = _threshold
		v = WALK_SPEED
		gait = "marche"
		if Vector2(_threshold.x - position.x, _threshold.z - position.z).length() < 0.5:
			_stand()
			_turn_to(Vector3(-1, 0, 0), delta, 1.5)
			return
	else:
		match mode:
			Mode.HUNT:
				if dp < ATTACK_RANGE and sees and _food.is_empty():
					attack(p)
					return
				_target = _clamp(Vector3(p.x, position.y, p.z))
				reach = body_radius * 0.6
				v = RUN_SPEED if running else WALK_SPEED
				gait = "course" if running else "marche"
			Mode.LISTEN:
				_mode_t -= delta
				_stand()
				_turn_to(Vector3.ZERO, delta)
				if _mode_t <= 0.0:
					_set_mode(Mode.SEARCH, _rng.randf_range(3.0, 4.5))
				return
			Mode.SEARCH:
				# Il cherche, plus lent, en regardant autour de lui.
				_mode_t -= delta
				v = SEARCH_SPEED
				_step_quiet = -8.0
				if _lost and _last_seen != Vector3.INF:
					if position.distance_to(_target) < 0.8:
						var a := _rng.randf() * TAU
						_target = _clamp(_last_seen + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.0, 3.0))
				else:
					_target = _clamp(Vector3(p.x, position.y, p.z))
				if _mode_t <= 0.0:
					if _lost:
						# L'Âme reste introuvable : il reprend sa ronde.
						_lost = false
						_last_seen = Vector3.INF
						_set_mode(Mode.WANDER)
						_pick_target()
					else:
						_set_mode(Mode.HUNT)
			Mode.GO_LAST:
				_target = _last_seen
				v = WALK_SPEED
				gait = "marche"
				if position.distance_to(_last_seen) < 1.0:
					_target = position
					_set_mode(Mode.SEARCH, _rng.randf_range(5.0, 7.0))
			Mode.WANDER:
				_step_quiet = -4.0
	var to := _target - position
	to.y = 0.0
	if to.length() < reach:
		if not _food.is_empty():
			eating = true
			_eat_timer = 4.0
			_stop_run()
			scream()
			return
		_stand()
		if mode == Mode.HUNT:
			_turn_to(to, delta, 2.0)
			return
		if mode == Mode.WANDER:
			# Errance : il souffle un peu, puis repart.
			_idle_t -= delta
			_turn_to(Vector3.ZERO, delta)
			if _idle_t <= 0.0:
				_idle_t = _rng.randf_range(1.5, 3.5)
				_pick_target()
		return
	var dir := _steer(to.normalized())
	var step := minf(v * delta, to.length())
	# Hors du village (après une charge vers le port) : il y rentre à pied.
	position = _clamp(position + dir * step) if _area.has_point(Vector2(position.x, position.z)) else position + dir * step
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * (4.0 if running else 2.0))
	if _gaits.has(gait):
		_play_gait(gait, v)
		_body.rotation.x = move_toward(_body.rotation.x, 0.0, delta)
		return
	# Sans animations : marche faite en code, un pas par seconde (presque deux en courant).
	var cadence := 1.0 / 0.55 if running else (1.0 if v >= WALK_SPEED * 0.9 else 0.6)
	_step += delta * PI * cadence
	var n := int(_step / PI)
	if n != _step_count:
		_step_count = n
		_footstep()
		_drop_trail()
	_pose_walk(_step, 1.35 if running else 1.0)
	# En courant, il se penche en avant.
	_body.rotation.x = move_toward(_body.rotation.x, 0.22 if running else 0.0, delta * 0.8)


## Contourne les statues et les ruines plutôt que de passer au travers.
func _steer(dir: Vector3) -> Vector3:
	var here := Vector2(position.x, position.z)
	var d2 := Vector2(dir.x, dir.z)
	for o in obstacles:
		var c: Vector2 = o[0]
		var r: float = float(o[1]) + body_radius
		var off := here - c
		var dist := off.length()
		if dist < 0.01 or dist > r + 1.5:
			continue
		# Seulement si l'obstacle est devant.
		if off.dot(d2) > 0.0 and dist > r:
			continue
		var away := off / dist
		var tangent := Vector2(-away.y, away.x)
		if tangent.dot(d2) < 0.0:
			tangent = -tangent
		var k := clampf((r + 1.5 - dist) / 1.5, 0.0, 1.0)
		d2 = (d2 + tangent * k * 1.5 + away * (2.0 if dist < r else 0.3) * k).normalized()
	return Vector3(d2.x, 0, d2.y)


func _footstep() -> void:
	if _feet.is_empty() or ch.sfx == null or ch.sfx.muted:
		return
	var e: Dictionary = ch.sfx.entry("golem.pas")
	var files: Array = e.get("fichiers", [])
	if files.is_empty():
		return
	var a: AudioStreamPlayer3D = _feet[_foot_i]
	_foot_i = (_foot_i + 1) % _feet.size()
	a.stream = load(str(files[_rng.randi() % files.size()]))
	a.volume_db = float(e.get("volume_db", 0.0)) + _step_quiet
	a.pitch_scale = (1.15 if running else 1.0) + _rng.randf_range(-0.05, 0.05)
	a.play()


## Marche faite en code sur le squelette (le modèle n'a qu'un cri) :
## cuisses et bras qui balancent, genoux qui plient, buste qui tangue.
func _pose_walk(phase: float, amount: float) -> void:
	if not _gaits.is_empty():
		return
	if _skel == null or (_anim and _anim.is_playing()):
		_body.rotation.z = sin(phase) * 0.05 * amount
		_body.position.y = absf(sin(phase)) * 0.08 * amount
		return
	var s := sin(phase) * amount
	var c := cos(phase) * amount
	_bone("LeftUpLeg", Vector3.RIGHT, -0.45 * s)
	_bone("RightUpLeg", Vector3.RIGHT, 0.45 * s)
	_bone("LeftLeg", Vector3.RIGHT, 0.55 * maxf(0.0, c))
	_bone("RightLeg", Vector3.RIGHT, 0.55 * maxf(0.0, -c))
	_bone("LeftArm", Vector3.RIGHT, 0.3 * s)
	_bone("RightArm", Vector3.RIGHT, -0.3 * s)
	_bone("LeftForeArm", Vector3.RIGHT, -0.2 - 0.1 * s)
	_bone("RightForeArm", Vector3.RIGHT, -0.2 + 0.1 * s)
	_bone("Spine", Vector3.UP, 0.08 * s)
	_bone("Hips", Vector3.FORWARD, 0.04 * s)
	_body.position.y = absf(s) * 0.06


func _bone(bone_name: String, axis: Vector3, angle: float) -> void:
	if not _bones.has(bone_name):
		return
	var b: Array = _bones[bone_name]
	_skel.set_bone_pose_rotation(b[0], b[1] * Quaternion(axis, angle))


## Attirer le Gardien vers un bloc de glace : il lâche l'Âme et vient manger
## (même en pleine course : il y court).
func lure(f: Dictionary) -> void:
	if not f["node"].visible or eating:
		return
	_food = f
	_target = f["pos"]
	scream()
	if ch.sfx:
		ch.sfx.play("banquise.glace_craque", -1, false, 0.1, 2.0)
	if ch.has_method("notify_learned") and not GameState.flags.get("aide_golem_appat", false):
		GameState.flags["aide_golem_appat"] = true


## Un pic s'use (rien ne tombe : on ne voit que sa faim grandir) ; trop de
## pics usés, et il part manger de la glace.
func _shed() -> void:
	var visible_spikes := _spikes.filter(func(sp): return sp.visible)
	if visible_spikes.is_empty():
		return
	(visible_spikes[_rng.randi() % visible_spikes.size()] as Node3D).visible = false


func _nearest_food() -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for f in _foods:
		if not f["node"].visible:
			continue
		var d := position.distance_to(f["pos"])
		if d < bd:
			bd = d
			best = f
	return best


## Il croque le bloc de glace ; ses pics repoussent un à un.
func _eat(delta: float) -> void:
	_eat_timer -= delta
	var n: Node3D = _food["node"]
	n.scale = Vector3.ONE * 0.75 * clampf(_eat_timer / 4.0, 0.05, 1.0)
	_body.rotation.x = 0.25 + sin(Time.get_ticks_msec() / 160.0) * 0.04     # penché sur sa proie
	if fmod(_eat_timer, 0.8) < delta and ch.sfx and _near_player(12.0):
		ch.sfx.play("banquise.glace_craque", -1, false, 0.15, -2.0)
	if _eat_timer <= 0.0:
		n.visible = false
		n.scale = Vector3.ONE * 0.75
		_food["ready_at"] = Time.get_ticks_msec() / 1000.0 + 45.0
		_food = {}
		eating = false
		_body.rotation.x = 0.0
		regrow()
		_pick_target()


## Tous ses pics repoussent, un à un.
func regrow() -> void:
	var k := 0
	for s in _spikes:
		if not s.visible:
			var base: Vector3 = s.get_meta("base_scale", Vector3.ONE)
			s.visible = true
			s.scale = base * 0.05
			create_tween().tween_property(s, "scale", base, 1.2).set_delay(k * 0.25)
			k += 1


var _foot := 1.0
var _print_mat: ShaderMaterial


## Une empreinte de givre à chaque pas, à gauche puis à droite.
func _drop_trail() -> void:
	if _print_mat == null:
		_print_mat = ShaderMaterial.new()
		_print_mat.shader = load("res://shaders/givre_pas.gdshader")
	_foot = -_foot
	var q := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.4)
	q.mesh = quad
	q.material_override = _print_mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(q)
	var side := global_transform.basis.x.normalized() * 0.75 * _foot
	q.global_position = Vector3(global_position.x + side.x, 0.118, global_position.z + side.z)
	q.rotation = Vector3(-PI / 2.0, rotation.y + _rng.randf_range(-0.2, 0.2), 0)
	q.set_instance_shader_parameter("amount", 1.0)
	_trail.append({"node": q, "age": 0.0})
	if _trail.size() > 30:
		_trail.pop_front()["node"].queue_free()


func _fade_trail(delta: float) -> void:
	for i in range(_trail.size() - 1, -1, -1):
		var e: Dictionary = _trail[i]
		e["age"] += delta
		var a := clampf(1.0 - (float(e["age"]) - 14.0) / 8.0, 0.0, 1.0)
		(e["node"] as GeometryInstance3D).set_instance_shader_parameter("amount", a)
		if a <= 0.0:
			e["node"].queue_free()
			_trail.remove_at(i)


func _near_player(d: float) -> bool:
	var p: Vector3 = ch.player.global_position
	return Vector2(p.x - position.x, p.z - position.z).length() < d


# ---------------------------------------------------------------- Gel

func _physics_process(delta: float) -> void:
	if ch == null:
		return
	_touch_rongeur()
	var active: bool = ch.zone_id in ZONES and not ch.busy and ch.player.can_move
	var p: Vector3 = ch.player.global_position
	var d := Vector2(p.x - position.x, p.z - position.z).length() - body_radius
	if active and d < 0.0:
		# Il touche l'Âme : un coup (3 flammes) et un gel brutal.
		freeze = maxf(freeze, 0.6)
		_frost_vis = 1.0
		_apply_freeze()
		ch.hurt("gardien", global_position)
		return
	if active and d < aura:
		var k := 1.0 - d / aura
		freeze = minf(1.0, freeze + delta * lerpf(0.2, 1.1, k))
	else:
		freeze = maxf(0.0, freeze - delta * 0.45)
	# Givre à l'écran : rien au-delà de 12 m, puis il monte sur les bords
	# jusqu'au contact ; il s'efface doucement quand on s'éloigne.
	var near := clampf(1.0 - d / (FROST_FROM - body_radius), 0.0, 1.0) if active else 0.0
	_frost_vis = move_toward(_frost_vis, maxf(freeze, near * 0.8), delta * (0.9 if near * 0.8 > _frost_vis else 0.5))
	_apply_freeze()
	if freeze >= 1.0 and active:
		if ch.hurt("gel", global_position):
			freeze = 0.45


const FROST_FROM := 12.0
var _frost_vis := 0.0


func _apply_freeze() -> void:
	ch.player.speed_mult = 1.0 - 0.75 * freeze
	var a := maxf(freeze, _frost_vis)
	_frost.visible = a > 0.01
	(_frost.material as ShaderMaterial).set_shader_parameter("amount", a)


## Le rongeur gèle s'il passe trop près (il dégèle au bout d'un moment).
func _touch_rongeur() -> void:
	var r: Node3D = ch.epaves.rongeur if ch.epaves else null
	if r == null or not r.visible or _rongeur_frozen > 0.0:
		return
	var d := Vector2(r.global_position.x - position.x, r.global_position.z - position.z).length()
	if d < body_radius + 0.4:
		_rongeur_frozen = 8.0
		r.set_process(false)
		for mi in r.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = _trail_mat


func _thaw_rongeur() -> void:
	var r: Node3D = ch.epaves.rongeur if ch.epaves else null
	if r == null:
		return
	r.set_process(true)
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = null
