class_name Decor
extends RefCounted
## Petits outils pour construire le décor en formes simples, avec des
## matériaux un peu plus travaillés que des couleurs unies.

const SNOW_SHADER := preload("res://shaders/snow.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")


static func snow(color: Color, ice := 0.0, variation := 0.12, ripples := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SNOW_SHADER
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("ice", ice)
	m.set_shader_parameter("variation", variation)
	m.set_shader_parameter("ripples", ripples)
	return m


static func water() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	return m


static func flat(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func glow(color: Color, energy := 1.5) -> StandardMaterial3D:
	var m := flat(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func mesh(parent: Node3D, m: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO,
		scale := Vector3.ONE, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scale
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func sphere_mesh(r: float, segments := 8, rings := 5) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segments
	s.rings = rings
	return s


## Un bloc de glace ou de neige irrégulier (boîte basculée et étirée).
static func chunk(parent: Node3D, pos: Vector3, size: float, mat: Material, rng: RandomNumberGenerator) -> MeshInstance3D:
	var s := Vector3(rng.randf_range(0.7, 1.6), rng.randf_range(0.35, 0.9), rng.randf_range(0.7, 1.6)) * size
	var rot := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0, TAU), rng.randf_range(-0.35, 0.35))
	return mesh(parent, box_mesh(Vector3.ONE), pos + Vector3(0, s.y * 0.25, 0), mat, rot, s)


## Une congère : demi-sphère aplatie.
static func drift(parent: Node3D, pos: Vector3, size: float, mat: Material, rng: RandomNumberGenerator) -> MeshInstance3D:
	var s := Vector3(rng.randf_range(1.0, 2.0), rng.randf_range(0.5, 0.85), rng.randf_range(0.8, 1.5)) * size
	var root := mesh(parent, sphere_mesh(1.0, 16, 8), pos + Vector3(0, -0.2 * size, 0), mat, Vector3(0, rng.randf_range(0, TAU), 0), s)
	# Une petite bosse à côté, pour casser la forme trop ronde.
	mesh(root, sphere_mesh(1.0, 12, 6), Vector3(rng.randf_range(-0.6, 0.6), 0.1, rng.randf_range(-0.5, 0.5)), mat,
			Vector3.ZERO, Vector3(0.55, 0.7, 0.55))
	return root
