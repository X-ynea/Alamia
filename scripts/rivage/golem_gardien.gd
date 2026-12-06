class_name GolemGardien
extends Node3D
## A4 : l'âme du Gardien de la Vertu, corrompue par Tav après la Léthargie.
## Un grand golem de glace (environ 6 m), couvert de pics. Il erre lentement
## autour de la maison du Gardien en laissant une traînée de glace.
## - À moins de « aura » mètres (2 m), l'Âme gèle peu à peu : elle ralentit, le
##   givre gagne l'écran ; plus elle est près, plus ça va vite. Gelée tout à
##   fait : elle perd des flammes (« gel » dans rivage.json → vie → degats).
## - S'il touche une créature, elle gèle aussitôt (l'Âme : échec ; le rongeur :
##   figé un moment).
## - Il n'attaque pas : il vagabonde, et de temps en temps un pic se détache.
##   Quand il lui en manque trop, il va manger un bloc de glace pour les
##   faire repousser. C'est le moment de passer.
## Réglages : data/rivage.json → « gardien_corrompu ».

const MONSTER := "personnages/gardien_village/gardien_village.fbx"
const MONSTER_TEX := "res://assets/models/rivage/personnages/gardien_village/gardien_village.jpg"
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
var _walked := 0.0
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
		_foods.append({"node": n, "pos": fp, "ready_at": 0.0})
	_pick_target()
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
	var model := Models.spawn(_body, "personnages/golem_gardien.glb", Vector3.ZERO)
	if model:
		# La racine du fichier est à l'échelle 6 alors que ses pièces sont déjà
		# en mètres : on ramène le golem à ses 6 m.
		var root := model.find_child("golem_gardien", true, false) as Node3D
		if root and root.scale.y > 2.0:
			root.scale = Vector3.ONE
		for k in range(1, 15):
			var p := model.find_child("pic_%d" % k, true, false) as Node3D
			if p:
				p.set_meta("base_scale", p.scale)
				_spikes.append(p)
		_prisoner = model.find_child("gardien_prisonnier", true, false) as Node3D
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


var _anim: AnimationPlayer
var _anim_name := ""
var _scream_cd := 4.0


## Le modèle de l'autrice : texture de couleur, mis à 6 m de haut, figé sur la
## première image de son cri (il crie quand l'Âme approche, ou en mangeant).
func _setup_monster(m: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(MONSTER_TEX):
		mat.albedo_texture = load(MONSTER_TEX)
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.5, 0.85)
	mat.emission_energy_multiplier = 0.15
	var box := AABB()
	var first := true
	var inv := m.global_transform.affine_inverse()
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if not first and box.size.y > 0.01:
		var k := HEIGHT / box.size.y
		m.scale *= k
		m.position.y = -box.position.y * k
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_anim = aps[0]
		for n in _anim.get_animation_list():
			if n != "RESET":
				_anim_name = n
		if _anim_name != "":
			_anim.get_animation(_anim_name).loop_mode = Animation.LOOP_NONE
			_rest_pose()
			_anim.animation_finished.connect(func(_n): _rest_pose())
	# Pics « virtuels » : invisibles sur le modèle (il a les siens), ils servent
	# à compter ceux qu'il perd ; un éclat de glace tombe de leur place.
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
	_anim.play(_anim_name)
	_anim.seek(0.0, true)
	_anim.pause()


func scream() -> void:
	if _anim == null or _anim_name == "" or _scream_cd > 0.0:
		return
	_scream_cd = 15.0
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
	layer.add_child(_frost)


func spikes_left() -> int:
	var n := 0
	for s in _spikes:
		if s.visible:
			n += 1
	return n


# ---------------------------------------------------------------- Vie

func _pick_target() -> void:
	var a := _rng.randf() * TAU
	_target = home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.0, wander)


func _process(delta: float) -> void:
	if ch == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	_scream_cd -= delta
	if _anim and _near_player(6.0):
		scream()
	if eating:
		_eat(delta)
	else:
		# Un pic se détache de temps en temps ; trop peu de pics : il va manger.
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


func _walk(delta: float) -> void:
	var to := _target - position
	to.y = 0.0
	var reach := 1.6 if not _food.is_empty() else 0.4
	if to.length() < reach:
		if not _food.is_empty():
			eating = true
			_eat_timer = 4.0
			scream()
			return
		_pick_target()
		return
	var step := minf(speed * delta, to.length())
	position += to.normalized() * step
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), delta * 1.2)
	# Pas lourds : il tangue d'un pied sur l'autre.
	_step += delta * speed * 2.2
	_body.rotation.z = sin(_step) * 0.05
	_body.position.y = absf(sin(_step)) * 0.08
	_walked += step
	if _walked > 0.9:
		_walked = 0.0
		_drop_trail()


func _shed() -> void:
	var visible_spikes := _spikes.filter(func(s): return s.visible)
	if visible_spikes.is_empty():
		return
	var s: Node3D = visible_spikes[_rng.randi() % visible_spikes.size()]
	s.visible = false
	# Le pic tombe et se brise au sol.
	var shard := s.duplicate() as Node3D
	shard.visible = true
	if shard is GeometryInstance3D:
		(shard as GeometryInstance3D).transparency = 0.0
	get_parent().add_child(shard)
	shard.global_transform = s.global_transform
	var land := Vector3(shard.global_position.x + _rng.randf_range(-1, 1), 0.3, shard.global_position.z + _rng.randf_range(-1, 1))
	var tw := create_tween()
	tw.tween_property(shard, "global_position", land, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(shard, "rotation:x", 1.4, 0.7)
	tw.tween_interval(6.0)
	tw.tween_property(shard, "scale", shard.scale * 0.01, 1.5)
	tw.tween_callback(shard.queue_free)
	if ch.sfx and _near_player(10.0):
		ch.sfx.play("banquise.glace_craque", -1, false, 0.1, -4.0)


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


func _drop_trail() -> void:
	var q := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = _rng.randf_range(0.7, 1.0)
	disc.bottom_radius = disc.top_radius
	disc.height = 0.02
	disc.radial_segments = 9
	q.mesh = disc
	q.material_override = _trail_mat.duplicate()
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(q)
	q.global_position = Vector3(global_position.x, 0.125, global_position.z)
	q.rotation.y = _rng.randf() * TAU
	_trail.append({"node": q, "age": 0.0})
	if _trail.size() > 40:
		_trail.pop_front()["node"].queue_free()


func _fade_trail(delta: float) -> void:
	for i in range(_trail.size() - 1, -1, -1):
		var e: Dictionary = _trail[i]
		e["age"] += delta
		var a := clampf(1.0 - (float(e["age"]) - 20.0) / 10.0, 0.0, 1.0)
		(e["node"].material_override as StandardMaterial3D).albedo_color.a = 0.55 * a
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
		# Il touche l'Âme : elle gèle aussitôt.
		freeze = 1.0
		_apply_freeze()
		ch.hurt("gardien", global_position)
		return
	if active and d < aura:
		var k := 1.0 - d / aura
		freeze = minf(1.0, freeze + delta * lerpf(0.2, 1.1, k))
	else:
		freeze = maxf(0.0, freeze - delta * 0.45)
	_apply_freeze()
	if freeze >= 1.0 and active:
		if ch.hurt("gel", global_position):
			freeze = 0.45


func _apply_freeze() -> void:
	ch.player.speed_mult = 1.0 - 0.75 * freeze
	_frost.visible = freeze > 0.01
	(_frost.material as ShaderMaterial).set_shader_parameter("amount", freeze)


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
