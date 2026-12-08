class_name CrabeGeant
extends Node3D
## Le crabe géant (A9), gardien de la baie et du récif du Nœud. Il ne sent pas
## des pas (l'Âme n'en fait pas) : il sent la flamme de l'Âme.
##
## PROVISOIRE : le modèle du dépôt (crabe_glace) n'est pas riggé. En attendant
## le modèle riggé et animé de l'autrice (marcher, courir, rugir, frapper ;
## facultatif : sortir de la glace), tout est animé en code sur le modèle figé :
## le corps tangue et rebondit en marchant, se cabre pour rugir, se dresse puis
## s'abat pour frapper.
##
## États (`state`) :
## - « noeud »   : chez lui, au récif du Nœud (il respire, se balance un peu).
## - « vient »   : il longe les rochers du rivage nord jusqu'au pied du phare.
## - « attend »  : devant le phare, une ou deux secondes.
## - « suit »    : il a senti la flamme : il prend le même chemin que l'Âme, à sa vitesse.
## - « charge »  : il voit l'Âme : il court, plus vite que l'Âme.
## - « frappe »  : il frappe le phare (la cloche se tait), ou l'Âme.
## - « retour »  : il rentre au Nœud.
## Le comportement (qui décide quoi) est piloté par la grève (greve.gd).

signal stepped(pos: Vector3, running: bool)

const MODEL := "personnages/crabe_glace.glb"   # largeur 3 m à l'échelle 1, regarde vers +Z

var state := "noeud"
var home := Vector3.ZERO
var home_rot := 0.0
var body_radius := 2.2           # contact (mètres, à plat)
var speed := 1.4                 # vitesse actuelle (m/s)
var scale_k := 2.0

var _body: Node3D                # ce qui tangue, se cabre, frappe
var _model: Node3D
var _gait := 0.0                 # 0 : immobile, 1 : marche, 2 : course
var _t := 0.0
var _step_acc := 0.0
var _acting := false             # rugir / frapper : le corps est animé par une tween
var _target_gait := 0.0


func setup(pos: Vector3, rot_y: float, k: float) -> void:
	home = pos
	home_rot = rot_y
	scale_k = k
	position = pos
	rotation.y = rot_y
	body_radius = 1.1 * k
	_body = Node3D.new()
	add_child(_body)
	_model = Models.spawn(_body, MODEL, Vector3.ZERO, 0.0, k)
	if _model == null:
		_model = _code_crab()
		_model.scale = Vector3.ONE * k
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Crabe de secours, en formes simples, si le modèle manque.
func _code_crab() -> Node3D:
	var root := Node3D.new()
	_body.add_child(root)
	var shell := Decor.snow(Color(0.42, 0.55, 0.7), 1.0, 0.1)
	Decor.mesh(root, Decor.sphere_mesh(1.0, 14, 7), Vector3(0, 0.55, 0), shell, Vector3.ZERO, Vector3(1.4, 0.45, 1.0))
	for side in [-1.0, 1.0]:
		Decor.mesh(root, Decor.sphere_mesh(1.0, 8, 5), Vector3(side * 0.9, 0.55, 1.1), shell, Vector3.ZERO, Vector3(0.35, 0.25, 0.45))
		for k in 3:
			Decor.mesh(root, Decor.box_mesh(Vector3(1.1, 0.12, 0.14)), Vector3(side * 1.4, 0.3, -0.4 + k * 0.4), shell,
					Vector3(0, 0, side * -0.5))
	return root


func is_home() -> bool:
	return state == "noeud"


func flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Avance vers `goal` (à plat) à la vitesse `speed` ; vrai quand il y est.
func walk_to(goal: Vector3, delta: float, running := false) -> bool:
	var to := goal - position
	to.y = 0.0
	_target_gait = 2.0 if running else 1.0
	var step := speed * delta
	if to.length() <= step:
		position = Vector3(goal.x, position.y, goal.z)
		return true
	position += to.normalized() * step
	face(to, delta, 3.0 if not running else 5.0)
	_step_acc += step
	var stride := 0.9 * scale_k * (1.3 if running else 1.0)
	if _step_acc >= stride:
		_step_acc = 0.0
		stepped.emit(global_position, running)
	return false


func stop() -> void:
	_target_gait = 0.0


func face(dir: Vector3, delta: float, turn := 3.0) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(turn * delta, 0.0, 1.0))


## Le crabe rentre chez lui, sous la glace du récif : il s'enfonce un peu,
## et reprend sa pose de départ.
func go_home_instant() -> void:
	state = "noeud"
	position = home
	rotation.y = home_rot
	_target_gait = 0.0
	_gait = 0.0
	_acting = false
	if _body:
		_body.position = Vector3.ZERO
		_body.rotation = Vector3.ZERO
		_body.scale = Vector3.ONE


func _process(delta: float) -> void:
	_t += delta
	if _acting or _body == null:
		return
	_gait = move_toward(_gait, _target_gait, delta * 3.0)
	if _gait < 0.05:
		# Au repos : il respire, se balance un peu.
		_body.position = Vector3(0, 0, 0)
		_body.rotation = Vector3(0, 0, sin(_t * 0.7) * 0.03)
		_body.scale = Vector3(1.0, 1.0 + sin(_t * 1.3) * 0.025, 1.0)
		return
	# Marche (ou course) : le corps rebondit à chaque pas et tangue d'un côté à l'autre.
	var freq := 5.0 if _gait < 1.5 else 9.0
	var amp := clampf(_gait, 0.0, 2.0)
	var ph := _t * freq
	_body.position = Vector3(0, absf(sin(ph)) * 0.08 * scale_k * amp * 0.5, 0)
	_body.rotation = Vector3(sin(ph * 2.0) * 0.025 * amp, sin(ph * 0.5) * 0.06, sin(ph) * 0.05 * amp)
	_body.scale = Vector3.ONE


## Il se cabre, l'avant levé, et tremble : le rugissement.
func roar() -> void:
	_acting = true
	var t := create_tween()
	t.tween_property(_body, "rotation", Vector3(-0.45, 0, 0), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_body, "position", Vector3(0, 0.35 * scale_k, 0), 0.45)
	for k in 8:
		t.tween_property(_body, "rotation:z", 0.05 if k % 2 == 0 else -0.05, 0.08)
	t.parallel().tween_property(_body, "scale", Vector3(1.06, 1.06, 1.06), 0.3)
	t.tween_property(_body, "rotation", Vector3.ZERO, 0.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_body, "position", Vector3.ZERO, 0.5)
	t.parallel().tween_property(_body, "scale", Vector3.ONE, 0.5)
	await t.finished
	_acting = false


## Il se dresse puis s'abat devant lui (le phare, ou l'Âme). `hit` est appelé
## au moment de l'impact.
func strike(hit: Callable = Callable()) -> void:
	_acting = true
	var t := create_tween()
	t.tween_property(_body, "rotation", Vector3(-0.6, 0, 0), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_body, "position", Vector3(0, 0.6 * scale_k, -0.2 * scale_k), 0.5)
	t.tween_interval(0.15)
	t.tween_property(_body, "rotation", Vector3(0.22, 0, 0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(_body, "position", Vector3(0, -0.05 * scale_k, 0.35 * scale_k), 0.16)
	if hit.is_valid():
		t.tween_callback(hit)
	t.tween_interval(0.35)
	t.tween_property(_body, "rotation", Vector3.ZERO, 0.6).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_body, "position", Vector3.ZERO, 0.6)
	await t.finished
	_acting = false


func is_acting() -> bool:
	return _acting
