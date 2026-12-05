class_name BlocGriffes
extends Node3D
## Bloc de glace à griffes (A2) : immobile. Quand quelque chose entre dans sa
## zone de détection, il se prépare (il tremble et luit), puis des pieux de
## glace jaillissent tout autour jusqu'à sa portée. Ensuite il lui faut du
## temps pour se reprendre : c'est le moment de passer.

signal struck(center: Vector3, reach: float)
signal winding                  # il se prépare à frapper (avertissement)

enum State { IDLE, WINDUP, STRIKE, RECOVER }

var detection := 3.4
var reach := 2.7
var windup_time := 0.7
var recover_time := 2.4
var state := State.IDLE
var targets: Callable           # () -> Array de Vector3 : ce qu'il peut sentir

var _timer := 0.0
var _block: MeshInstance3D
var _spikes: Array = []
var _ring_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _block_mat: Material


func _ready() -> void:
	_block_mat = Decor.snow(Color(0.5, 0.66, 0.84), 1.0, 0.1)
	_block = Decor.mesh(self, Decor.box_mesh(Vector3(1.6, 2.1, 1.6)), Vector3(0, 1.05, 0), _block_mat,
			Vector3(0.05, 0.4, -0.04))
	_eye_mat = Decor.glow(Color(0.6, 0.85, 1.0), 0.6)
	Decor.mesh(_block, Decor.sphere_mesh(0.09), Vector3(-0.3, 0.45, 0.81), _eye_mat)
	Decor.mesh(_block, Decor.sphere_mesh(0.09), Vector3(0.3, 0.45, 0.81), _eye_mat)
	var spike_mat := Decor.snow(Color(0.7, 0.84, 0.96), 1.0, 0.05)
	for k in 10:
		var ang := TAU * k / 10.0
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.22
		cone.height = 1.0
		cone.radial_segments = 5
		var pivot := Node3D.new()
		pivot.rotation.y = ang
		add_child(pivot)
		var spike := Decor.mesh(pivot, cone, Vector3(0, 0.3, 0.9), spike_mat, Vector3(1.25, 0, 0))
		_spikes.append(spike)
	# Cercle discret au sol : la portée de ses pieux.
	_ring_mat = Decor.flat(Color(0.75, 0.88, 1.0, 0.18))
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ring := CylinderMesh.new()
	ring.top_radius = reach
	ring.bottom_radius = reach
	ring.height = 0.02
	ring.radial_segments = 40
	Decor.mesh(self, ring, Vector3(0, 0.13, 0), _ring_mat, Vector3.ZERO, Vector3.ONE, false)
	_set_spikes(0.0)
	# On ne traverse pas le bloc.
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = 2.2
	col.shape = shape
	col.position = Vector3(0, 1.1, 0)
	body.add_child(col)
	add_child(body)


## Remet le bloc au repos (après un échec de l'Âme).
func calm() -> void:
	state = State.IDLE
	_timer = 0.0
	_set_spikes(0.0)
	_eye_mat.emission_energy_multiplier = 0.6
	_ring_mat.albedo_color.a = 0.18


func _set_spikes(out: float) -> void:
	# out = 0 : pieux rentrés contre le bloc ; 1 : déployés jusqu'à la portée.
	for s in _spikes:
		s.position.z = lerpf(0.9, reach - 0.4, out)
		s.scale = Vector3.ONE * lerpf(0.55, 1.3, out)


func _process(delta: float) -> void:
	_timer -= delta
	match state:
		State.IDLE:
			_block.position.x = 0.0
			if _something_near(detection):
				state = State.WINDUP
				winding.emit()
				_timer = windup_time
		State.WINDUP:
			# Il tremble et ses yeux s'allument : avertissement.
			_block.position.x = sin(Time.get_ticks_msec() * 0.06) * 0.05
			_eye_mat.emission_energy_multiplier = lerpf(0.6, 4.0, 1.0 - _timer / windup_time)
			_ring_mat.albedo_color.a = lerpf(0.18, 0.5, 1.0 - _timer / windup_time)
			if _timer <= 0.0:
				state = State.STRIKE
				_timer = 0.12
				_set_spikes(1.0)
				struck.emit(global_position, reach)
		State.STRIKE:
			if _timer <= 0.0:
				state = State.RECOVER
				_timer = recover_time
		State.RECOVER:
			_block.position.x = 0.0
			var t := 1.0 - _timer / recover_time
			_set_spikes(1.0 - clampf(t * 2.5, 0.0, 1.0))
			_eye_mat.emission_energy_multiplier = lerpf(0.1, 0.6, t)
			_ring_mat.albedo_color.a = 0.08
			if _timer <= 0.0:
				state = State.IDLE
				_set_spikes(0.0)
				_ring_mat.albedo_color.a = 0.18


func _something_near(d: float) -> bool:
	if not targets.is_valid():
		return false
	for p in targets.call():
		var v: Vector3 = p
		if Vector2(v.x - global_position.x, v.z - global_position.z).length() < d:
			return true
	return false


func is_recovering() -> bool:
	return state == State.RECOVER
