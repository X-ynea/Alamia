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


func _ready() -> void:
	_build()


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	scale = Vector3.ONE * 1.05
	var fur := Decor.flat(Color(0.47, 0.47, 0.5), 1.0)
	var fur_dark := Decor.flat(Color(0.36, 0.36, 0.4), 1.0)
	var belly := Decor.flat(Color(0.78, 0.76, 0.74), 1.0)
	var pink := Decor.flat(Color(0.86, 0.62, 0.62), 0.8)
	var eye := Decor.flat(Color(0.04, 0.04, 0.06), 0.15)
	var shine := Decor.glow(Color(1, 1, 1), 1.2)
	# Corps rond en poire, dos plus sombre, ventre clair.
	Decor.mesh(_body, Decor.sphere_mesh(1.0, 14, 8), Vector3(0, 0.19, -0.03), fur, Vector3.ZERO, Vector3(0.2, 0.17, 0.27))
	Decor.mesh(_body, Decor.sphere_mesh(1.0, 12, 6), Vector3(0, 0.25, -0.06), fur_dark, Vector3.ZERO, Vector3(0.15, 0.1, 0.2))
	Decor.mesh(_body, Decor.sphere_mesh(1.0, 12, 6), Vector3(0, 0.13, 0.03), belly, Vector3.ZERO, Vector3(0.15, 0.1, 0.2))
	# Tête, museau pointu, truffe rose.
	Decor.mesh(_body, Decor.sphere_mesh(1.0, 12, 8), Vector3(0, 0.29, 0.22), fur, Vector3.ZERO, Vector3(0.13, 0.12, 0.14))
	Decor.mesh(_body, Decor.sphere_mesh(1.0, 10, 6), Vector3(0, 0.26, 0.33), belly, Vector3(-0.2, 0, 0), Vector3(0.07, 0.065, 0.09))
	Decor.mesh(_body, Decor.sphere_mesh(0.025, 8, 4), Vector3(0, 0.27, 0.42), pink)
	for side in [-1.0, 1.0]:
		# Grands yeux brillants, avec un reflet.
		Decor.mesh(_body, Decor.sphere_mesh(0.03, 10, 6), Vector3(0.072 * side, 0.33, 0.3), eye)
		Decor.mesh(_body, Decor.sphere_mesh(0.009, 6, 3), Vector3(0.078 * side, 0.343, 0.325), shine)
		# Grandes oreilles rondes, intérieur rose.
		var ear := Node3D.new()
		ear.position = Vector3(0.085 * side, 0.41, 0.17)
		ear.rotation = Vector3(-0.25, 0.35 * side, 0.35 * side)
		_body.add_child(ear)
		Decor.mesh(ear, Decor.sphere_mesh(1.0, 10, 5), Vector3.ZERO, fur, Vector3.ZERO, Vector3(0.075, 0.08, 0.025))
		Decor.mesh(ear, Decor.sphere_mesh(1.0, 10, 5), Vector3(0, 0.0, 0.012), pink, Vector3.ZERO, Vector3(0.05, 0.055, 0.015))
		# Moustaches.
		for k in 2:
			Decor.mesh(_body, Decor.box_mesh(Vector3(0.12, 0.004, 0.004)), Vector3(0.09 * side, 0.27 - k * 0.018, 0.38), eye,
					Vector3(0, -0.25 * side, 0.12 * side * (1 - 2 * k)), Vector3.ONE, false)
		# Pattes.
		Decor.mesh(_body, Decor.sphere_mesh(1.0, 8, 4), Vector3(0.09 * side, 0.03, 0.14), pink, Vector3.ZERO, Vector3(0.035, 0.025, 0.05))
		Decor.mesh(_body, Decor.sphere_mesh(1.0, 8, 4), Vector3(0.11 * side, 0.03, -0.14), fur_dark, Vector3.ZERO, Vector3(0.045, 0.03, 0.06))
	# Longue queue fine qui ondule.
	for k in 9:
		var t := float(k) / 8.0
		Decor.mesh(_body, Decor.sphere_mesh(1.0, 6, 3), Vector3(0.06 * sin(t * 3.0), 0.1 + 0.07 * sin(t * 2.2), -0.28 - t * 0.38), pink,
				Vector3.ZERO, Vector3.ONE * (0.024 - t * 0.012))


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


func at_end() -> bool:
	return index >= path.size() - 1 and not _moving


func _process(delta: float) -> void:
	_hop += delta
	if _acting:
		return
	if not active or path.is_empty():
		return
	if not _moving and index < path.size() - 1 and target_node:
		var d := Vector2(target_node.global_position.x - global_position.x, target_node.global_position.z - global_position.z).length()
		if d < WAIT_DISTANCE:
			_moving = true
	if _moving:
		var goal: Vector3 = path[index + 1]
		var to := goal - position
		to.y = 0
		var step := SPEED * delta
		if to.length() <= step:
			position = goal
			index += 1
			_moving = false
			arrived.emit(index)
		else:
			position += to.normalized() * step
			_body.rotation.y = lerp_angle(_body.rotation.y, atan2(to.x, to.z), 10.0 * delta)
		moved.emit(position)
		_body.position.y = absf(sin(_hop * 14.0)) * 0.08
	else:
		# À l'arrêt : il se tourne vers l'Âme et frémit.
		if target_node:
			var look := target_node.global_position - global_position
			_body.rotation.y = lerp_angle(_body.rotation.y, atan2(look.x, look.z), 3.0 * delta)
		_body.position.y = 0.0
		_body.scale = Vector3.ONE * (1.0 + sin(_hop * 9.0) * 0.015)


## Compagnon : il trottine vers un point (la trace de l'Âme), sans chemin fixe.
func trot_to(goal: Vector3, delta: float) -> void:
	var to := goal - position
	to.y = 0
	if to.length() < 0.15:
		_body.position.y = 0.0
		return
	var step := minf(SPEED * 1.3 * delta, to.length())
	position += to.normalized() * step
	_body.rotation.y = lerp_angle(_body.rotation.y, atan2(to.x, to.z), 10.0 * delta)
	_body.position.y = absf(sin(_hop * 14.0)) * 0.08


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
