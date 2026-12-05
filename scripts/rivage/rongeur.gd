class_name Rongeur
extends Node3D
## Le rongeur gris (A10). Il guide l'Âme : il attend qu'elle approche, puis
## file jusqu'au point suivant de son chemin en laissant des traces.

signal moved(pos: Vector3)      # à chaque pas (pour poser les traces)
signal arrived(index: int)      # arrivé à un point du chemin
signal cried                    # petit cri (bruitage)

const SPEED := 5.0
const WAIT_DISTANCE := 5.0      # l'Âme doit être à cette distance pour qu'il reparte

var path: Array = []            # points (Vector3) du chemin
var index := 0                  # dernier point atteint
var active := false             # suit le joueur ?
var target_node: Node3D         # l'Âme

var _body: Node3D
var _acting := false            # petite scène en cours : _process ne touche à rien
var _moving := false
var _hop := 0.0
var _still := 0.0               # depuis combien de temps il est arrêté


func _ready() -> void:
	_build()


const MODEL := "res://assets/models/rivage/rat.glb"   # « Low Poly Rat », Mathilde_Lea, CC-BY 4.0
const MODEL_SCALE := 2.2

var _model: Node3D               # le modèle, dans _body (qui saute, se penche…)
var _gait := 0.0                 # 0 : à l'arrêt, 1 : en pleine course (pour adoucir)
var _turn := 0.0                 # vitesse de virage (inclinaison dans les virages)


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var scene := load(MODEL) as PackedScene
	_model = scene.instantiate() if scene else Node3D.new()
	# Le modèle regarde vers −X : on le tourne pour qu'il regarde vers +Z (l'avant).
	_model.rotation.y = PI / 2.0
	_model.scale = Vector3.ONE * MODEL_SCALE
	_model.position.y = 0.12          # les pattes posées sur la neige, pas dedans
	_body.add_child(_model)


## Course par bonds : le corps saute, se cabre puis plonge à chaque bond,
## s'étire en l'air, et se penche dans les virages.
func _animate_run(delta: float, running: bool) -> void:
	_gait = move_toward(_gait, 1.0 if running else 0.0, delta * 6.0)
	var phase := _hop * 15.0
	var bound := absf(sin(phase))
	_body.position.y = bound * 0.07 * _gait
	_body.rotation.x = -cos(phase) * 0.22 * _gait * signf(sin(phase))
	_body.rotation.z = clampf(-_turn * 0.25, -0.35, 0.35) * _gait
	var stretch := 1.0 + bound * 0.12 * _gait
	var breathe := 1.0 + sin(_hop * 9.0) * 0.02 * (1.0 - _gait)
	_body.scale = Vector3(1.0 / sqrt(stretch), breathe, stretch)


## Se tourner vers une direction, en retenant la vitesse de virage.
func _face(dir: Vector3, delta: float, speed := 10.0) -> void:
	var before := _body.rotation.y
	_body.rotation.y = lerp_angle(before, atan2(dir.x, dir.z), speed * delta)
	_turn = lerpf(_turn, angle_difference(before, _body.rotation.y) / maxf(delta, 0.001), 0.2)


func start(points: Array, follow: Node3D) -> void:
	path = points
	target_node = follow
	index = 0
	position = path[0]
	active = true


## Place le rongeur directement à un point du chemin (chargement d'une partie).
func jump_to(i: int) -> void:
	index = clampi(i, 0, path.size() - 1)
	position = path[index]
	_moving = false


func is_running() -> bool:
	return _moving or (_gait > 0.5 and not _acting)


func _player_near() -> bool:
	if target_node == null:
		return false
	var d := Vector2(target_node.global_position.x - global_position.x, target_node.global_position.z - global_position.z).length()
	return d < WAIT_DISTANCE


func at_end() -> bool:
	return index >= path.size() - 1 and not _moving


func _process(delta: float) -> void:
	_hop += delta
	if _acting:
		return
	if not active or path.is_empty():
		return
	if not _moving and index < path.size() - 1 and _player_near():
		_moving = true
	if _moving:
		var goal: Vector3 = path[index + 1]
		var to := goal - position
		to.y = 0
		var step := SPEED * delta
		if to.length() <= step:
			position = goal
			index += 1
			# L'Âme est toujours là : il enchaîne sans s'arrêter (pas d'à-coup).
			_moving = index < path.size() - 1 and _player_near()
			_still = 0.0
			arrived.emit(index)
		else:
			position += to.normalized() * step
			_face(to, delta)
		moved.emit(position)
		_animate_run(delta, true)
	else:
		# À l'arrêt : après un instant, il se tourne vers l'Âme et frémit.
		_still += delta
		if target_node and _still > 0.6:
			var look := target_node.global_position - global_position
			_face(look, delta, 3.0)
		_animate_run(delta, false)


## « Viens ! » : un petit bond sur place, quand l'Âme tarde à le suivre.
func call_hop() -> void:
	if _acting:
		return
	_acting = true
	var t := create_tween()
	t.tween_property(_body, "position:y", 0.3, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(_body, "position:y", 0.0, 0.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func(): _acting = false)


## Compagnon : il trottine vers un point (la trace de l'Âme), sans chemin fixe.
func trot_to(goal: Vector3, delta: float) -> void:
	var to := goal - position
	to.y = 0
	if to.length() < 0.15:
		_animate_run(delta, false)
		return
	var step := minf(SPEED * 1.3 * delta, to.length())
	position += to.normalized() * step
	_face(to, delta)
	_animate_run(delta, true)


## Rencontre : il se tourne vers l'Âme, pousse un petit cri (deux sauts sur
## place, oreilles dressées), regarde vers le nord, sautille dans cette
## direction, puis se retourne vers l'Âme : il l'invite à le suivre.
func greet() -> void:
	_acting = true
	_moving = false
	var to_player := 0.0
	if target_node:
		var v := target_node.global_position - global_position
		to_player = atan2(v.x, v.z)
	var north := to_player
	if path.size() > index + 1:
		var w: Vector3 = path[index + 1] - position
		north = atan2(w.x, w.z)
	var t := create_tween()
	t.tween_property(_body, "rotation:y", to_player, 0.4)
	t.tween_interval(0.3)
	for k in 2:   # le petit cri : deux sauts vifs
		t.tween_callback(cried.emit)
		t.tween_property(_body, "scale", Vector3(1.15, 0.8, 1.15), 0.08)
		t.tween_property(_body, "position:y", 0.35, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(_body, "scale", Vector3(0.9, 1.2, 0.9), 0.14)
		t.tween_property(_body, "position:y", 0.0, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(_body, "scale", Vector3.ONE, 0.14)
	t.tween_interval(0.35)
	t.tween_property(_body, "rotation:y", north, 0.35)
	for k in 2:   # quelques bonds vers le nord…
		t.tween_property(_body, "position", Vector3(sin(north), 0.25, cos(north)) * Vector3(0.25 * (k + 1), 1, 0.25 * (k + 1)), 0.16)
		t.tween_property(_body, "position:y", 0.0, 0.14)
	t.tween_interval(0.25)
	t.tween_property(_body, "rotation:y", to_player, 0.3)   # … et il se retourne : « viens »
	t.tween_interval(0.7)
	t.tween_property(_body, "position", Vector3.ZERO, 0.3)
	await t.finished
	_acting = false
