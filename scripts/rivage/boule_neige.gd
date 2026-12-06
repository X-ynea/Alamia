class_name BouleNeige
extends Node3D
## Boule de neige (A3) : elle roule d'un point à un autre en grossissant,
## puis s'effrite et se reforme au départ. Elle écrase l'Âme au contact.
## Quand l'Âme est proche, elle dévie lentement vers l'Âme (elle « sent » sa présence),
## mais elle ne peut pas tourner vite : on l'esquive en changeant de côté.

var from := Vector3.ZERO
var to := Vector3.ZERO
var speed := 3.0
var pause := 1.0
var radius := 0.35
var curve := 1.2                 # écart maximal à la ligne droite (mètres)
var _side := 1.0                 # de quel côté elle s'écarte (change à chaque passage)
var _phase := 0.0
var _rng := RandomNumberGenerator.new()
var target: Callable             # () -> Vector3 ou null : ce qu'elle poursuit
var chase_range := 7.0
var chase_speed := 1.3           # m/s de déviation latérale maximale
var chase_max := 3.0
var _chase := 0.0

var _t := 0.0                    # progression 0 → 1
var _wait := 0.0
var _ball: MeshInstance3D


func _ready() -> void:
	_rng.randomize()
	_ball = Decor.mesh(self, Decor.sphere_mesh(1.0, 16, 10), Vector3.ZERO, Decor.snow(Color(0.8, 0.85, 0.93), 0.0, 0.18, 0.4))
	reset()


func reset() -> void:
	_t = 0.0
	_side = -1.0 if _rng.randf() < 0.5 else 1.0
	_phase = _rng.randf() * TAU
	_wait = pause
	_chase = 0.0
	_ball.visible = false
	position = from


func active() -> bool:
	return _ball.visible


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_ball.visible = true
		return
	var length := from.distance_to(to)
	_t += speed * delta / maxf(length, 0.1)
	if _t >= 1.0:
		reset()
		return
	radius = lerpf(0.35, 1.0, _t)
	var before := position
	_steer(delta)
	position = path_point(_t) + _side_dir() * _chase
	_ball.scale = Vector3.ONE * radius
	_ball.position.y = radius
	# Elle roule : rotation autour de l'axe perpendiculaire au mouvement.
	var step := position - before
	if step.length() > 0.0001:
		var dir := step.normalized()
		_ball.rotate(Vector3(dir.z, 0, -dir.x), step.length() / radius)


func _side_dir() -> Vector3:
	var dir := (to - from).normalized()
	return Vector3(-dir.z, 0, dir.x)


## Poursuite : elle glisse de côté vers l'Âme, sans dépasser chase_speed.
func _steer(delta: float) -> void:
	var goal := 0.0
	if target.is_valid():
		var p = target.call()
		if p is Vector3:
			var d := Vector2(p.x - position.x, p.z - position.z).length()
			var ahead: float = (p - position).dot((to - from).normalized())
			if d < chase_range and ahead > -0.5:
				var base := path_point(_t)
				goal = clampf((p - base).dot(_side_dir()), -chase_max, chase_max)
	_chase = move_toward(_chase, goal, chase_speed * delta * (1.0 if goal != 0.0 else 0.5))


## Point du trajet (t de 0 à 1) : une grande courbe et de petites déviations.
func path_point(t: float) -> Vector3:
	var dir := (to - from).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var off := sin(t * PI) * curve * _side + sin(t * TAU * 2.2 + _phase) * 0.3 * sin(t * PI)
	return from.lerp(to, t) + side * off


## Éclate (frappée par le bloc à griffes) : un nuage de neige, puis elle se reforme.
func burst() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	if Options.particles(30) <= 0:      # options : pas de particules
		p.free()
		reset()
		return
	p.amount = Options.particles(30)
	p.lifetime = 0.9
	p.explosiveness = 0.9
	p.spread = 180.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -6, 0)
	var flake := Decor.sphere_mesh(0.08, 4, 2)
	flake.material = Decor.flat(Color(0.9, 0.94, 1.0))
	p.mesh = flake
	p.position = global_position + Vector3(0, radius, 0)
	get_parent().add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
	reset()
