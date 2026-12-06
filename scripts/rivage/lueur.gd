class_name Lueur
extends Node3D
## Une petite flamme bleue qui flotte, cachée dans un coin. Aël la ramasse en
## passant tout près : une flamme se rallume. Elle ne revient jamais (sauvegardé).
## Placement : data/habillage.json → « lueurs ».

const PICK := 2.2                   # distance de ramassage (au sol)

var ch: Node
var id := ""
var taken := false
var _orb: MeshInstance3D
var _light: OmniLight3D
var _base_y := 0.5
var _t := 0.0


func setup(chapter: Node, d: Dictionary) -> void:
	ch = chapter
	id = str(d.get("id", ""))
	var p: Array = d["pos"]
	_base_y = float(d.get("y", 0.5))
	position = Vector3(p[0], _base_y, p[1])
	_t = randf() * TAU
	if GameState.flags.get("lueur_" + id, false):
		taken = true
		visible = false
		set_process(false)
		return
	_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.2
	sm.radial_segments = 8
	sm.rings = 4
	_orb.mesh = sm
	_orb.material_override = Decor.glow(Color(0.5, 0.8, 1.0), 3.5)
	_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_orb)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.45, 0.72, 1.0)
	_light.light_energy = 0.7
	_light.omni_range = 1.8
	add_child(_light)


func _process(delta: float) -> void:
	if taken or ch == null:
		return
	_t += delta
	position.y = _base_y + sin(_t * 1.6) * 0.08
	_orb.scale = Vector3.ONE * (1.0 + sin(_t * 5.0) * 0.12)
	_light.light_energy = 0.6 + sin(_t * 3.3) * 0.15
	if ch.busy:
		return
	var p: Vector3 = ch.player.global_position
	if Vector2(p.x - position.x, p.z - position.z).length() < PICK:
		take()


func take() -> void:
	if taken:
		return
	taken = true
	GameState.flags["lueur_" + id] = true
	ch.gain_flame(1)
	var t := create_tween()
	t.tween_property(self, "global_position", ch.player.heart_position(), 0.45).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_orb, "scale", Vector3.ONE * 0.2, 0.45)
	t.tween_callback(queue_free)
