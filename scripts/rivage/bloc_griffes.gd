class_name BlocGriffes
extends Node3D
## Bloc de glace à griffes (A2) : immobile. Quand quelque chose entre dans sa
## zone de détection, il se prépare (il tremble et luit), puis des pieux de
## glace jaillissent tout autour jusqu'à sa portée. Ensuite il lui faut du
## temps pour se reprendre : c'est le moment de passer.
## Au début il dort sous la neige : quand l'Âme arrive en vue, il sort du sol.

signal struck(center: Vector3, reach: float)
signal winding                  # il se prépare à frapper (avertissement)
signal emerging                 # il sort de sous la neige

enum State { BURIED, RISING, IDLE, WINDUP, STRIKE, RECOVER }

var detection := 3.4
var reach := 2.7
var windup_time := 0.7
var recover_time := 2.4
var state := State.BURIED
var wake_distance := 9.0
var player: Node3D              # celui qui le réveille (l'Âme)
const RISE_TIME := 1.4
const BURIED_Y := -2.4
var targets: Callable           # () -> Array de Vector3 : ce qu'il peut sentir

var _timer := 0.0
var _block: Node3D
var _spikes: Array = []
var _eye_mat: StandardMaterial3D
var _block_mat: Material
var _root: Node3D


func _ready() -> void:
	_root = Node3D.new()
	_root.position.y = BURIED_Y
	_root.visible = false
	add_child(_root)
	_eye_mat = Decor.glow(Color(0.6, 0.85, 1.0), 0.6)
	# Le bloc de l'autrice (glace avec sa griffe) ; sinon un cube avec deux yeux.
	var model := Models.spawn(_root, "personnages/glace_griffe.glb", Vector3.ZERO, 0.4, 1.15)
	if model:
		_block = Node3D.new()
		_root.add_child(_block)
		model.reparent(_block)
		# Une lueur froide au cœur du bloc, qui s'allume quand il se prépare.
		var glow := MeshInstance3D.new()
		glow.mesh = Decor.sphere_mesh(0.12)
		glow.material_override = _eye_mat
		glow.position = Vector3(0, 0.9, 0.6)
		_block.add_child(glow)
	else:
		_block_mat = Decor.snow(Color(0.5, 0.66, 0.84), 1.0, 0.1)
		_block = Decor.mesh(_root, Decor.box_mesh(Vector3(1.6, 2.1, 1.6)), Vector3(0, 1.05, 0), _block_mat,
				Vector3(0.05, 0.4, -0.04))
		Decor.mesh(_block, Decor.sphere_mesh(0.09), Vector3(-0.3, 0.45, 0.81), _eye_mat)
		Decor.mesh(_block, Decor.sphere_mesh(0.09), Vector3(0.3, 0.45, 0.81), _eye_mat)
	var spike_mat := Decor.snow(Color(0.7, 0.84, 0.96), 1.0, 0.05)
	for k in 8:
		var ang := TAU * k / 8.0
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.22
		cone.height = 1.0
		cone.radial_segments = 5
		var pivot := Node3D.new()
		pivot.rotation.y = ang
		_root.add_child(pivot)
		# Les griffes de l'autrice, penchées vers l'extérieur ; sinon un pic de glace.
		var claw := Models.spawn(pivot, "personnages/griffes_glace.glb", Vector3(0, 0.0, 0.9), 0.0, 0.7)
		if claw:
			claw.rotation.x = 0.55
			_spikes.append(claw)
			continue
		var spike := Decor.mesh(pivot, cone, Vector3(0, 0.3, 0.9), spike_mat, Vector3(1.25, 0, 0))
		_spikes.append(spike)
	_set_spikes(REST)
	# On ne traverse pas le bloc.
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = 2.2
	col.shape = shape
	col.position = Vector3(0, 1.1, 0)
	body.add_child(col)
	_root.add_child(body)


## Sortie du sol : le bloc pousse la neige et monte en tremblant.
func emerge() -> void:
	if state != State.BURIED:
		return
	state = State.RISING
	_timer = RISE_TIME
	_root.visible = true
	emerging.emit()
	var p := CPUParticles3D.new()
	p.one_shot = true
	if Options.particles(40) <= 0:      # options : pas de particules
		p.free()
		return
	p.amount = Options.particles(40)
	p.lifetime = 1.2
	p.explosiveness = 0.7
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -5, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.9
	var flake := Decor.sphere_mesh(0.07, 4, 2)
	flake.material = Decor.flat(Color(0.9, 0.94, 1.0))
	p.mesh = flake
	p.position = Vector3(0, 0.1, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func is_awake() -> bool:
	return state != State.BURIED and state != State.RISING


## Remet le bloc au repos (après un échec de l'Âme).
func calm() -> void:
	if not is_awake():
		return
	state = State.IDLE
	_timer = 0.0
	_set_spikes(REST)
	_eye_mat.emission_energy_multiplier = 0.6


## Au repos, les griffes dépassent du bloc : on voit tout de suite qu'il est
## dangereux. Elles ne disparaissent qu'après une attaque, le temps de repousser.
const REST := 0.3


func _set_spikes(out: float, grow := 1.0) -> void:
	# out = 0 : griffes contre le bloc ; 1 : déployées jusqu'à la portée.
	# grow = 0 : griffes cassées (repoussent jusqu'à 1).
	for s in _spikes:
		s.position.z = lerpf(0.9, reach - 0.4, out)
		s.scale = Vector3.ONE * lerpf(0.55, 1.3, out) * grow
		s.visible = grow > 0.02


func _process(delta: float) -> void:
	_timer -= delta
	match state:
		State.BURIED:
			if player != null and is_instance_valid(player) and player.is_visible_in_tree():
				var v := player.global_position
				if Vector2(v.x - global_position.x, v.z - global_position.z).length() < wake_distance:
					emerge()
		State.RISING:
			var k := 1.0 - maxf(_timer, 0.0) / RISE_TIME
			_root.position.y = lerpf(BURIED_Y, 0.0, 1.0 - pow(1.0 - k, 2.0))
			_root.position.x = sin(Time.get_ticks_msec() * 0.05) * 0.06 * (1.0 - k)
			_eye_mat.emission_energy_multiplier = lerpf(0.0, 0.6, k)
			if _timer <= 0.0:
				_root.position = Vector3.ZERO
				state = State.IDLE
		State.IDLE:
			_block.position.x = 0.0
			if _something_near(detection):
				state = State.WINDUP
				winding.emit()
				_timer = windup_time
		State.WINDUP:
			# Il tremble et ses yeux s'allument : avertissement.
			_block.position.x = sin(Time.get_ticks_msec() * 0.06) * 0.05
			var k := 1.0 - _timer / windup_time
			_eye_mat.emission_energy_multiplier = lerpf(0.6, 4.0, k)
			_set_spikes(lerpf(REST, 0.05, k))     # il ramasse ses griffes avant de frapper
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
			# Les griffes se brisent après la frappe, puis repoussent lentement.
			_set_spikes(REST, smoothstep(0.15, 1.0, t))
			_eye_mat.emission_energy_multiplier = lerpf(0.1, 0.6, t)
			if _timer <= 0.0:
				state = State.IDLE
				_set_spikes(REST)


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
