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


## Un Alamien figé dans la glace : silhouette simple, translucide.
## `prop` : « harpon », « rame » ou « » ; `lean` : penché en avant (en marche).
static func frozen_figure(parent: Node3D, pos: Vector3, rot_y: float, mat: Material, prop := "", lean := 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var body := Node3D.new()
	body.rotation.x = lean
	root.add_child(body)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.34
	cyl.height = 1.25
	cyl.radial_segments = 10
	mesh(body, cyl, Vector3(0, 0.62, 0), mat)
	mesh(body, sphere_mesh(0.21, 10, 6), Vector3(0, 1.45, 0.02), mat)
	# Bras tendu vers l'avant, qui tient l'objet.
	var arm := mesh(body, box_mesh(Vector3(0.12, 0.12, 0.62)), Vector3(0.24, 1.08, 0.28), mat, Vector3(-0.3, 0, 0))
	if prop == "harpon":
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.025
		shaft.bottom_radius = 0.025
		shaft.height = 2.2
		shaft.radial_segments = 6
		mesh(body, shaft, Vector3(0.3, 1.05, 0.45), mat, Vector3(1.2, 0, 0))
		var tip := CylinderMesh.new()
		tip.top_radius = 0.0
		tip.bottom_radius = 0.06
		tip.height = 0.25
		tip.radial_segments = 6
		mesh(body, tip, Vector3(0.3, 1.5, 1.42), mat, Vector3(1.2, 0, 0))
	elif prop == "rame":
		mesh(body, box_mesh(Vector3(0.05, 0.05, 1.6)), Vector3(0.3, 1.2, 0.35), mat, Vector3(-0.9, 0, 0))
		mesh(body, box_mesh(Vector3(0.05, 0.22, 0.45)), Vector3(0.3, 1.85, 0.95), mat, Vector3(-0.9, 0, 0))
	# Collision : on ne traverse pas une statue.
	var solid := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	col.shape = shape
	col.position = Vector3(0, 0.9, 0)
	solid.add_child(col)
	root.add_child(solid)
	return root


## Une barque prise dans la glace (ou retournée), avec de la neige dessus.
## `solid` : on ne peut pas la traverser.
static func boat(parent: Node3D, pos: Vector3, rot_y: float, overturned: bool, solid := true, tilt := 0.0) -> Node3D:
	var wood := flat(Color(0.4, 0.42, 0.48), 0.95)
	var snow_mat := snow(Color(0.7, 0.76, 0.86), 0.0, 0.1, 0.6)
	var root := Node3D.new()
	root.position = pos
	root.rotation = Vector3(0, rot_y, tilt)
	parent.add_child(root)
	var hull := Node3D.new()
	hull.rotation.z = PI if overturned else 0.0
	hull.position.y = 0.45 if overturned else 0.25
	root.add_child(hull)
	mesh(hull, box_mesh(Vector3(1.5, 0.12, 3.6)), Vector3(0, -0.25, 0), wood)
	mesh(hull, box_mesh(Vector3(0.12, 0.55, 3.6)), Vector3(-0.72, 0.0, 0), wood, Vector3(0, 0, 0.18))
	mesh(hull, box_mesh(Vector3(0.12, 0.55, 3.6)), Vector3(0.72, 0.0, 0), wood, Vector3(0, 0, -0.18))
	var bow := PrismMesh.new()
	bow.size = Vector3(1.5, 0.9, 0.6)
	mesh(hull, bow, Vector3(0, 0.0, 2.05), wood, Vector3(-PI / 2.0, 0, 0))
	mesh(hull, box_mesh(Vector3(1.4, 0.08, 0.3)), Vector3(0, 0.05, 0.3), wood)
	# Neige accumulée dessus.
	var cap := sphere_mesh(1.0, 12, 6)
	mesh(root, cap, Vector3(0, 0.75 if overturned else 0.25, 0), snow_mat, Vector3.ZERO, Vector3(0.7, 0.18, 1.6))
	if solid:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.6, 1.4, 4.4)
		col.shape = shape
		col.position = Vector3(0, 0.7, 0.2)
		body.add_child(col)
		root.add_child(body)
	return root
