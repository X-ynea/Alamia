class_name Player
extends CharacterBody3D
## Aël : l'âme sortie de la glace.
## Déplacement relatif à la caméra isométrique, interaction avec l'objet le plus proche.

signal target_changed(prompt: String)

const SPEED := 4.5
const GRAVITY := 20.0
const INTERACT_RADIUS := 1.8
const HALO_IDLE := 0.55    # opacité du halo au repos
const HALO_ACTIVE := 0.9   # … quand un objet est à portée

var camera: Camera3D
var can_move := false
var power := 0
var speed_mult := 1.0
var _motes: CPUParticles3D            # < 1 quand l'Âme gèle (golem du Gardien)
var current_target: Interactable = null

var _visual: Node3D
## Optionnel : fonction (Vector3) -> bool qui dit si l'on peut marcher à cet endroit
## (sinon Aël s'arrête au bord, par exemple au bord de l'eau).
var walkable: Callable
var _falling := false
var _heart_mat: StandardMaterial3D
var _heart: Node3D                 # la petite orbe bleue au cœur de l'Âme
var soul_near := 0.0               # 0 : aucune âme figée proche ; 1 : tout près
var _flicker := 0.0
var _light: OmniLight3D
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _halo_tween: Tween


func _ready() -> void:
	_build_body()


func _build_body() -> void:
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.2
	col.shape = shape
	col.position = Vector3(0, 0.6, 0)
	add_child(col)

	_visual = Node3D.new()
	add_child(_visual)

	# Le cœur : une lueur bleue qui grandit avec la puissance absorbée.
	_heart_mat = StandardMaterial3D.new()
	_heart_mat.albedo_color = Color(0.4, 0.75, 1.0)
	_heart_mat.emission_enabled = true
	_heart_mat.emission = Color(0.35, 0.7, 1.0)
	_heart_mat.emission_energy_multiplier = 1.0
	# Le modèle animé de l'autrice ; sinon l'ancien modèle ; sinon la version en code.
	if not _build_animated() and not _build_model():
		_build_code_body()

	# Halo bleuté au sol : on repère Aël d'un coup d'œil, même sur la neige.
	var halo_mat := StandardMaterial3D.new()
	_halo_mat = halo_mat
	halo_mat.albedo_color = Color(0.25, 0.55, 1.0, HALO_IDLE)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var halo := MeshInstance3D.new()
	var halo_mesh := CylinderMesh.new()
	halo_mesh.top_radius = 0.6
	halo_mesh.bottom_radius = 0.6
	halo_mesh.height = 0.02
	halo_mesh.radial_segments = 24
	halo.mesh = halo_mesh
	halo.material_override = halo_mat
	halo.position = Vector3(0, 0.03, 0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	_halo = halo
	halo.visible = false     # plus de disque bleu au sol : seule la lumière douce reste

	# Petites lueurs qui montent autour de l'Âme, comme une braise froide.
	var motes := CPUParticles3D.new()
	_motes = motes
	motes.amount = maxi(1, Options.particles(14))
	motes.emitting = Options.particles(14) > 0
	motes.lifetime = 1.8
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.35
	motes.direction = Vector3.UP
	motes.spread = 25.0
	motes.initial_velocity_min = 0.2
	motes.initial_velocity_max = 0.45
	motes.gravity = Vector3.ZERO
	motes.scale_amount_min = 0.6
	motes.scale_amount_max = 1.2
	var mote := SphereMesh.new()
	mote.radius = 0.025
	mote.height = 0.05
	mote.radial_segments = 4
	mote.rings = 2
	var mote_mat := StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.albedo_color = Color(0.6, 0.85, 1.0)
	mote.material = mote_mat
	motes.mesh = mote
	motes.position = Vector3(0, 0.6, 0)
	_visual.add_child(motes)

	_light = OmniLight3D.new()
	_light.light_color = Color(0.5, 0.8, 1.0)
	_light.light_energy = 0.6
	_light.omni_range = 2.5
	_light.position = Vector3(0, 0.9, 0)
	add_child(_light)


const MODEL := "res://assets/models/rivage/personnages/ael.glb"   # modèle Meshy de l'autrice
const MODEL_SCALE := 1.2
## Aël animé (squelette Mixamo de l'autrice) : 1,62 m dans le fichier, ramené
## à la taille de l'ancien modèle (1,2 m). Ses animations :
## « inactif_11 » (de base, en boucle), « inactif » (après un long moment sans
## bouger), et des morts (« mort », « mort_en_arriere », « mort_blessure »,
## « mort_dans_le_dos », « mort_lente_arriere », « chute », « effondrement_cote »).
const ANIMATED := "res://assets/models/rivage/personnages/ael_anime.glb"
const ANIMATED_SCALE := 1.2 / 1.62
const IDLE_LONG := 14.0            # secondes sans bouger avant « inactif »
var anim: AnimationPlayer
var _still_t := 0.0
var _dead := false


## Aël animé : le modèle, son cœur-flamme (repris de l'ancien modèle) accroché
## à la poitrine (il suit le corps pendant les morts), et « inactif_11 ».
func _build_animated() -> bool:
	if not ResourceLoader.exists(ANIMATED):
		return false
	var model := (load(ANIMATED) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * ANIMATED_SCALE
	_visual.add_child(model)
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if aps.is_empty() or sks.is_empty():
		model.queue_free()
		return false
	anim = aps[0]
	for n in ["inactif_11", "inactif"]:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n == "inactif_11" else Animation.LOOP_NONE
	for n in anim.get_animation_list():
		if n.begins_with("mort") or n in ["chute", "effondrement_cote"]:
			anim.get_animation(n).loop_mode = Animation.LOOP_NONE
	anim.animation_finished.connect(func(n):
		if n == "inactif" and not _dead:
			anim.play("inactif_11", 0.5))
	anim.play("inactif_11")
	# Le cœur : celui de l'ancien modèle, sur la poitrine, accroché au buste.
	var sk: Skeleton3D = sks[0]
	var bone := sk.find_bone("mixamorig_Spine2")
	var heart_src: Node3D = null
	if ResourceLoader.exists(MODEL):
		var old := (load(MODEL) as PackedScene).instantiate() as Node3D
		heart_src = old.find_child("coeur_flamme", true, false) as Node3D
		if heart_src:
			heart_src.get_parent().remove_child(heart_src)
			var core := old.find_child("coeur_noyau", true, false) as Node3D
			if core:
				core.get_parent().remove_child(core)
				heart_src.add_child(core)
				core.transform = Transform3D(Basis(), Vector3(0, -0.012, 0.008))
		old.free()
	if heart_src == null or bone < 0:
		_add_code_heart(model)
		return true
	var att := BoneAttachment3D.new()
	att.bone_name = "mixamorig_Spine2"
	sk.add_child(att)
	att.add_child(heart_src)
	# Place voulue, dans le repère du modèle (1,62 m de haut, face vers +Z).
	var want := Transform3D(Basis.from_scale(Vector3.ONE * 1.62), Vector3(0.05, 1.17, 0.15))
	var sk_in_model := Transform3D()
	var n: Node = sk
	while n != model and n is Node3D:
		sk_in_model = (n as Node3D).transform * sk_in_model
		n = n.get_parent()
	heart_src.transform = (sk_in_model * sk.get_bone_global_rest(bone)).affine_inverse() * want
	(heart_src as MeshInstance3D).material_override = _heart_mat
	_heart = heart_src
	return true


## Il ne bouge plus depuis un moment : « inactif » (une fois), puis retour à
## « inactif_11 ».
func _update_idle(delta: float, moving: bool) -> void:
	if anim == null or _dead:
		return
	if moving:
		_still_t = 0.0
		if anim.current_animation == "inactif":
			anim.play("inactif_11", 0.3)
		return
	_still_t += delta
	if _still_t > IDLE_LONG and anim.current_animation == "inactif_11" and anim.has_animation("inactif"):
		_still_t = -8.0
		anim.play("inactif", 0.5)


## La mort qui va avec ce qui a tué Aël (« gardien », « gel », « griffes »,
## « boule »…) ; frappé de dos : la mort « dans le dos ».
func death_anim(cause: String) -> String:
	var from_behind := false
	if _last_hit_from != Vector3.INF:
		var to_hit := _last_hit_from - global_position
		to_hit.y = 0.0
		var facing := Vector3(sin(_visual.rotation.y), 0, cos(_visual.rotation.y))
		from_behind = to_hit.length() > 0.01 and facing.dot(to_hit.normalized()) < -0.3
	var n := "mort"
	match cause:
		"gardien", "gardien_furieux": n = "mort_en_arriere"
		"gel": n = "mort_lente_arriere"
		"griffes": n = "mort_dans_le_dos" if from_behind else "mort_blessure"
		"boule": n = "mort_dans_le_dos" if from_behind else "chute"
		_: n = "mort_dans_le_dos" if from_behind else "mort"
	return n if anim and anim.has_animation(n) else "mort"


var _last_hit_from := Vector3.INF


## Aël, modèle de l'autrice : manteau blanc-bleu ; le cœur en forme de flamme
## (« coeur_flamme ») pulse, avec un noyau blanc (« coeur_noyau »).
func _build_model() -> bool:
	if not ResourceLoader.exists(MODEL):
		return false
	var scene := load(MODEL) as PackedScene
	if scene == null:
		return false
	var model := scene.instantiate() as Node3D
	model.scale = Vector3.ONE * MODEL_SCALE
	_visual.add_child(model)
	# Les couleurs du manteau sont dans les sommets : on s'assure qu'elles servent d'albédo.
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("coeur"):
			continue
		for k in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(k)
			var has_colors: bool = not (mi.mesh is ArrayMesh) or \
					(mi.mesh.surface_get_format(k) & Mesh.ARRAY_FORMAT_COLOR) != 0
			if m is BaseMaterial3D and has_colors:
				var m2 := m.duplicate() as BaseMaterial3D
				m2.vertex_color_use_as_albedo = true
				mi.set_surface_override_material(k, m2)
	var flame := model.find_child("coeur_flamme", true, false)
	if flame is MeshInstance3D:
		flame.material_override = _heart_mat
		_heart = flame
	else:
		_add_code_heart(model)
	# Une petite lumière bleue sur la poitrine, pour que le cœur rayonne.
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.45, 0.75, 1.0)
	glow.light_energy = 0.5
	glow.omni_range = 1.2
	glow.position = Vector3(0, 0.6, 0.25) * MODEL_SCALE
	_visual.add_child(glow)
	return true


## Modèle sans cœur : on lui en pose un (orbe bleue et noyau blanc) sur la
## poitrine, aux trois cinquièmes de sa hauteur, contre l'avant du corps.
func _add_code_heart(model: Node3D) -> void:
	var box := AABB()
	var first := true
	var inv := _visual.global_transform.affine_inverse()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var h := box.size.y if not first else 1.2
	var front := box.end.z if not first else 0.2
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	orb.mesh = sm
	orb.material_override = _heart_mat
	orb.position = Vector3(box.get_center().x if not first else 0.0, box.position.y + h * 0.6, front * 0.85)
	_visual.add_child(orb)
	var core := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.028
	cm.height = 0.056
	core.mesh = cm
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.92, 0.97, 1.0)
	core.material_override = core_mat
	orb.add_child(core)
	_heart = orb


## Densité des lueurs autour de l'Âme (options : particules).
func set_particles(n: int) -> void:
	if _motes:
		_motes.amount = maxi(1, n)
		_motes.emitting = n > 0


## Ancienne version faite en code (cape, capuche, orbe), gardée en secours.
func _build_code_body() -> void:
	# Corps : une cape translucide, sans traits marqués.
	var ghost := StandardMaterial3D.new()
	ghost.albedo_color = Color(0.93, 0.96, 1.0, 0.92)
	ghost.emission_enabled = true  # Aël luit légèrement, pour se détacher de la neige
	ghost.emission = Color(0.55, 0.75, 1.0)
	ghost.emission_energy_multiplier = 0.9
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.roughness = 0.6
	ghost.render_priority = 5       # toujours par-dessus les fissures et l'écume
	ghost.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS

	var cloak := MeshInstance3D.new()
	var cloak_mesh := CylinderMesh.new()
	cloak_mesh.top_radius = 0.16
	cloak_mesh.bottom_radius = 0.42
	cloak_mesh.height = 1.0
	cloak_mesh.radial_segments = 8
	cloak.mesh = cloak_mesh
	cloak.material_override = ghost
	cloak.position = Vector3(0, 0.5, 0)
	_visual.add_child(cloak)

	var hood := MeshInstance3D.new()
	var hood_mesh := SphereMesh.new()
	hood_mesh.radius = 0.24
	hood_mesh.height = 0.48
	hood_mesh.radial_segments = 8
	hood_mesh.rings = 4
	hood.mesh = hood_mesh
	hood.material_override = ghost
	hood.position = Vector3(0, 1.12, 0)
	_visual.add_child(hood)

	# Sous la capuche : une ombre profonde, sans visage.
	var shadow := StandardMaterial3D.new()
	shadow.albedo_color = Color(0.08, 0.1, 0.16)
	shadow.roughness = 1.0
	var face := MeshInstance3D.new()
	var face_mesh := SphereMesh.new()
	face_mesh.radius = 0.15
	face_mesh.height = 0.26
	face_mesh.radial_segments = 10
	face_mesh.rings = 5
	face.mesh = face_mesh
	face.material_override = shadow
	face.position = Vector3(0, 1.1, 0.17)
	face.scale = Vector3(1.0, 1.0, 0.55)
	_visual.add_child(face)
	# Ourlet de la cape : des pointes qui flottent un peu.
	for k in 8:
		var a := TAU * k / 8.0
		var tip := MeshInstance3D.new()
		var tip_mesh := PrismMesh.new()
		tip_mesh.size = Vector3(0.24, 0.16, 0.04)
		tip.mesh = tip_mesh
		tip.material_override = ghost
		tip.position = Vector3(sin(a) * 0.4, 0.02, cos(a) * 0.4)
		tip.rotation = Vector3(PI, a, 0.0)
		_visual.add_child(tip)


	# Le cœur : une petite orbe bleue qui pulse, plus vite et plus fort quand
	# une âme figée est proche (statues, murmures, l'enfant caché).
	_heart = MeshInstance3D.new()
	var orb := SphereMesh.new()
	orb.radius = 0.075
	orb.height = 0.15
	orb.radial_segments = 12
	orb.rings = 6
	_heart.mesh = orb
	_heart.material_override = _heart_mat
	_heart.position = Vector3(0, 0.76, 0.2)
	_visual.add_child(_heart)
	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.035
	core_mesh.height = 0.07
	core.mesh = core_mesh
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.9, 0.97, 1.0)
	core.material_override = core_mat
	_heart.add_child(core)


func _process(delta: float) -> void:
	# L'orbe du cœur pulse doucement ; près d'une âme figée, plus vite et plus fort.
	if _heart == null:
		return
	var nearest := INF
	for n in get_tree().get_nodes_in_group("ames"):
		var d := Vector2(n.global_position.x - global_position.x, n.global_position.z - global_position.z).length()
		nearest = minf(nearest, d)
	var target := 1.0 - clampf((nearest - 1.5) / 5.0, 0.0, 1.0) if nearest < INF else 0.0
	soul_near = lerpf(soul_near, target, 1.0 - exp(-delta * 3.0))
	_flicker += delta * lerpf(2.2, 7.0, soul_near)
	var beat := 0.5 + 0.5 * sin(_flicker * 2.0)
	heart_boost = maxf(0.0, heart_boost - delta * 0.8)
	if _heart_scale == Vector3.ZERO:
		_heart_scale = _heart.scale
	_heart.scale = _heart_scale * (1.0 + beat * lerpf(0.08, 0.35, soul_near) + heart_boost * 0.6)
	if not _falling and _visual.scale.y > 0.5:
		_heart_mat.emission_energy_multiplier = (1.0 + power * 1.5) * (1.0 + beat * lerpf(0.3, 2.5, soul_near)) * (1.0 + heart_boost * 3.0)


## Une flamme rallumée : le cœur-flamme pulse fort un instant.
var heart_boost := 0.0
var _heart_scale := Vector3.ZERO   # taille de repos du cœur (il bat autour)


func heart_pulse() -> void:
	heart_boost = 1.0


## Où est le cœur (pour la flamme qui s'envole vers l'âtre) ; on peut le cacher.
func heart_position() -> Vector3:
	return _heart.global_position if _heart else global_position + Vector3(0, 0.8, 0)


func set_heart_visible(v: bool) -> void:
	if _heart:
		_heart.visible = v


func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	if can_move and camera:
		var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var forward := -camera.global_transform.basis.z
		forward.y = 0
		forward = forward.normalized()
		var right := camera.global_transform.basis.x
		right.y = 0
		right = right.normalized()
		dir = right * input.x - forward * input.y
		if dir.length() > 1.0:
			dir = dir.normalized()

	velocity.x = dir.x * SPEED * speed_mult
	velocity.z = dir.z * SPEED * speed_mult
	_limit_to_walkable(delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if dir.length() > 0.05:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(dir.x, dir.z), 12.0 * delta)

	_update_idle(delta, dir.length() > 0.05)
	# Petit flottement : Aël ne marche pas tout à fait.
	if not _falling and not _dead:
		_visual.position.y = 0.05 + sin(Time.get_ticks_msec() / 400.0) * 0.04

	_update_target()


## Empêche de sortir des zones praticables, en glissant le long du bord.
func _limit_to_walkable(delta: float) -> void:
	if not walkable.is_valid() or (velocity.x == 0.0 and velocity.z == 0.0):
		return
	var look := maxf(delta * 3.0, 0.08)
	if walkable.call(global_position + Vector3(velocity.x, 0, velocity.z) * look):
		return
	if walkable.call(global_position + Vector3(velocity.x, 0, 0) * look):
		velocity.z = 0.0
	elif walkable.call(global_position + Vector3(0, 0, velocity.z) * look):
		velocity.x = 0.0
	else:
		velocity.x = 0.0
		velocity.z = 0.0


## Animation d'échec : l'Âme s'effondre et s'éteint. Avec le modèle animé,
## une mort qui dépend de la cause (voir death_anim).
func play_death(cause := "") -> void:
	if anim:
		_dead = true
		var n := death_anim(cause)
		var a := anim.get_animation(n)
		# Les longues morts sont jouées plus vite (3 s environ au plus).
		var speed := maxf(1.0, a.length / 3.2)
		anim.play(n, 0.15, speed)
		var dur := a.length / speed
		_visual.position.y = 0.0
		var d := create_tween().set_parallel(true)
		d.tween_property(_heart_mat, "emission_energy_multiplier", 8.0, 0.25)
		d.tween_property(_light, "light_energy", 0.0, dur)
		d.chain().tween_property(_heart_mat, "emission_energy_multiplier", 0.0, 0.6)
		await get_tree().create_timer(dur + 0.3).timeout
		return
	var t := create_tween().set_parallel(true)
	t.tween_property(_visual, "scale", Vector3(1.5, 0.05, 1.5), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(_visual, "rotation:y", _visual.rotation.y + TAU, 0.9)
	t.tween_property(_heart_mat, "emission_energy_multiplier", 8.0, 0.25)
	t.tween_property(_light, "light_energy", 0.0, 0.9)
	t.chain().tween_property(_heart_mat, "emission_energy_multiplier", 0.0, 0.3)
	await t.finished


## Chute dans l'eau quand la glace cède : l'Âme s'enfonce et s'éteint.
func play_fall() -> void:
	_falling = true
	var t := create_tween().set_parallel(true)
	t.tween_property(_visual, "position:y", -1.6, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(_visual, "scale", Vector3(0.7, 0.7, 0.7), 0.8)
	t.tween_property(_light, "light_energy", 0.0, 0.8)
	t.tween_property(_heart_mat, "emission_energy_multiplier", 0.0, 0.8)
	await t.finished


## Un coup : l'Âme recule un peu et clignote.
func play_hurt(from := Vector3.INF) -> void:
	_last_hit_from = from
	if from != Vector3.INF:
		var away := global_position - from
		away.y = 0.0
		if away.length() > 0.01:
			velocity = away.normalized() * 6.0
			var target := global_position + away.normalized() * 0.9
			if walkable.is_null() or walkable.call(target):
				create_tween().tween_property(self, "global_position", target, 0.18)
	var t := create_tween()
	for k in 4:
		t.tween_callback(_visual.hide)
		t.tween_interval(0.08)
		t.tween_callback(_visual.show)
		t.tween_interval(0.08)
	_heart_mat.emission_energy_multiplier = 5.0
	create_tween().tween_property(_heart_mat, "emission_energy_multiplier", 1.0 + power * 1.5, 0.6)


## L'Âme réapparaît, intacte.
func revive() -> void:
	_falling = false
	_dead = false
	_last_hit_from = Vector3.INF
	if anim:
		anim.play("inactif_11")
	_visual.position.y = 0.05
	_visual.scale = Vector3.ONE
	_light.light_energy = 0.6 + power * 0.6
	_heart_mat.emission_energy_multiplier = 1.0 + power * 1.5


func _update_target() -> void:
	var best: Interactable = null
	var best_d := INTERACT_RADIUS
	if can_move:
		for n in get_tree().get_nodes_in_group("interactable"):
			if not n.can_interact():
				continue
			var a := Vector2(global_position.x, global_position.z)
			var b := Vector2(n.global_position.x, n.global_position.z)
			var d := a.distance_to(b)
			if d < best_d:
				best = n
				best_d = d
	if best != current_target:
		current_target = best
		target_changed.emit(best.prompt if best else "")
		_set_halo_active(best != null)


## Le halo s'élargit et s'intensifie quand Aël peut interagir avec quelque chose.
func _set_halo_active(_active: bool) -> void:
	pass     # le halo au sol ne change plus : c'est le cœur qui réagit aux âmes


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and can_move and current_target:
		current_target.interact()
		get_viewport().set_input_as_handled()


func add_power() -> void:
	power += 1
	_light.light_energy = 0.6 + power * 0.6
	var t := create_tween()
	t.tween_property(_heart_mat, "emission_energy_multiplier", 6.0, 0.3)
	t.tween_property(_heart_mat, "emission_energy_multiplier", 1.0 + power * 1.5, 1.2)
