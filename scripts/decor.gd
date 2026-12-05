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


## Sol d'une sous-zone : neige ou glace, avec falaises sur les côtés et
## veines de givre qui pulsent vers le Nœud.
static func ground(color: Color, ice := 0.0) -> ShaderMaterial:
	var m := snow(color, ice, 0.16)
	m.set_shader_parameter("cliff", 1.0)
	m.set_shader_parameter("veins", 1.0)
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
static var _drift_meshes: Array = []


## Forme de congère : une bosse allongée, bosselée et dissymétrique (lisse).
static func _drift_mesh(seed: int) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.9
	var lean := 0.25 + 0.2 * sin(seed)           # le vent a poussé la neige d'un côté
	for i in verts.size():
		var v := verts[i]
		var k := 1.0 + noise.get_noise_3dv(v * 1.3) * 0.55
		var w := v * k
		w.y = maxf(w.y, -0.15)
		w.y *= 1.0 - lean * clampf(w.x, 0.0, 1.0)   # pente douce d'un côté, raide de l'autre
		verts[i] = w
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	return st.commit()


static func drift(parent: Node3D, pos: Vector3, size: float, mat: Material, rng: RandomNumberGenerator) -> MeshInstance3D:
	if _drift_meshes.is_empty():
		for k in 6:
			_drift_meshes.append(_drift_mesh(900 + k * 31))
	var s := Vector3(rng.randf_range(1.0, 2.0), rng.randf_range(0.45, 0.8), rng.randf_range(0.8, 1.5)) * size
	var root := MeshInstance3D.new()
	root.mesh = _drift_meshes[rng.randi() % _drift_meshes.size()]
	root.material_override = mat
	root.position = pos + Vector3(0, -0.1 * size, 0)
	root.rotation.y = rng.randf_range(0, TAU)
	root.scale = s
	parent.add_child(root)
	# Parfois une seconde bosse, plus petite, collée à la première.
	if rng.randf() < 0.6:
		var m2 := MeshInstance3D.new()
		m2.mesh = _drift_meshes[rng.randi() % _drift_meshes.size()]
		m2.material_override = mat
		m2.position = Vector3(rng.randf_range(-0.7, 0.7), 0.0, rng.randf_range(-0.6, 0.6))
		m2.rotation.y = rng.randf_range(0, TAU)
		m2.scale = Vector3(0.55, 0.75, 0.5)
		root.add_child(m2)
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


## Une barque de pêcheur : coque en bois effilée aux deux bouts, bancs,
## plat-bord plus clair ; prise dans la glace (ou retournée), un peu de neige.
## `tilt` : roulis (la barque penche sur le côté). `solid` : on ne la traverse pas.
static var _hull_mesh: ArrayMesh

static func _hull() -> ArrayMesh:
	if _hull_mesh:
		return _hull_mesh
	const L := 3.8
	const W := 1.45
	const D := 0.62
	const N := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in N + 1:
		var t := float(i) / N
		var e := 2.0 * t - 1.0                    # -1 (poupe) … 1 (proue)
		var hw := W * 0.5 * pow(maxf(0.0, 1.0 - e * e), 0.55)
		var z := e * L * 0.5
		var keel := 0.22 * pow(absf(e), 3.0)      # la quille remonte aux bouts
		var gun := D + 0.16 * e * e               # le plat-bord aussi
		rows.append([
			Vector3(-hw, gun, z), Vector3(-hw * 0.72, keel + 0.18, z), Vector3(0, keel, z),
			Vector3(hw * 0.72, keel + 0.18, z), Vector3(hw, gun, z)])
	for i in N:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for k in 4:
			st.add_vertex(a[k]); st.add_vertex(b[k]); st.add_vertex(b[k + 1])
			st.add_vertex(a[k]); st.add_vertex(b[k + 1]); st.add_vertex(a[k + 1])
	st.generate_normals()
	_hull_mesh = st.commit()
	return _hull_mesh


static func boat(parent: Node3D, pos: Vector3, rot_y: float, overturned: bool, solid := true, tilt := 0.0) -> Node3D:
	var wood := flat(Color(0.33, 0.24, 0.18), 0.95)
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trim := flat(Color(0.5, 0.42, 0.34), 0.9)
	var snow_mat := snow(Color(0.74, 0.8, 0.9), 0.0, 0.1, 0.4)
	var root := Node3D.new()
	root.position = pos
	root.rotation = Vector3(0, rot_y, tilt)
	parent.add_child(root)
	var hull := Node3D.new()
	if overturned:
		hull.rotation.z = PI
		hull.position.y = 0.72
	else:
		hull.position.y = -0.12                  # enfoncée dans la glace
	root.add_child(hull)
	var m := MeshInstance3D.new()
	m.mesh = _hull()
	m.material_override = wood
	hull.add_child(m)
	# Plat-bord (liseré clair) et bancs.
	for side in [-1.0, 1.0]:
		mesh(hull, box_mesh(Vector3(0.06, 0.06, 2.6)), Vector3(0.69 * side, 0.64, 0), trim, Vector3(0, -0.09 * side, 0))
	for z in [-0.7, 0.5]:
		mesh(hull, box_mesh(Vector3(1.3, 0.06, 0.24)), Vector3(0, 0.46, z), trim)
	# Neige : au fond de la barque, ou sur la coque retournée.
	if overturned:
		mesh(root, sphere_mesh(1.0, 12, 6), Vector3(0, 0.74, 0), snow_mat, Vector3.ZERO, Vector3(0.38, 0.09, 1.3))
	else:
		mesh(root, sphere_mesh(1.0, 12, 6), Vector3(0, 0.18, 0), snow_mat, Vector3.ZERO, Vector3(0.5, 0.12, 1.2))
	# Stalactites le long du plat-bord.
	if not overturned:
		var irng := RandomNumberGenerator.new()
		irng.seed = int(absf(pos.x) * 131.0 + absf(pos.z) * 17.0)
		for side in [-1.0, 1.0]:
			icicles(hull, Vector3(0.74 * side, 0.6, 0), 2.4, irng, PI / 2.0)
	# Glace prise contre la coque.
	mesh(root, sphere_mesh(1.0, 12, 4), Vector3(0, 0.1, 0), snow(Color(0.6, 0.74, 0.88), 1.0, 0.08), Vector3.ZERO, Vector3(1.0, 0.08, 2.1))
	if solid:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.5, 1.2, 3.8)
		col.shape = shape
		col.position = Vector3(0, 0.6, 0)
		body.add_child(col)
		root.add_child(body)
	return root


# ---------------------------------------------------------------- Petits objets

static var _stone_mats: Array = []
static var _tuft_mat: StandardMaterial3D
static var _cap_mat: ShaderMaterial
static var _icicle_mat: StandardMaterial3D


static func _stones() -> Array:
	if _stone_mats.is_empty():
		for c in [Color(0.3, 0.31, 0.36), Color(0.38, 0.38, 0.42), Color(0.33, 0.3, 0.3)]:
			_stone_mats.append(flat(c, 0.95))
		_cap_mat = snow(Color(0.8, 0.85, 0.93), 0.0, 0.1)
	return _stone_mats


static var _rock_meshes: Array = []
static var _rock_mat: ShaderMaterial


## Forme de rocher irrégulière : une sphère grossière déformée, à facettes.
static func _rock_mesh(seed: int) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 8
	sphere.rings = 5
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 1.6
	var moved := PackedVector3Array()
	for v in verts:
		var k := 1.0 + noise.get_noise_3dv(v * 2.0) * 0.45
		var w := v * k
		w.y = maxf(w.y, -0.22)              # base aplatie, posée au sol
		w.y *= 0.8
		moved.append(w)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx:
		st.add_vertex(moved[i])          # sommets séparés : facettes nettes
	st.generate_normals()
	return st.commit()


## Un rocher sculpté, pierre veinée et neige sur le dessus.
static func rock(parent: Node3D, pos: Vector3, size: float, rng: RandomNumberGenerator) -> Node3D:
	if _rock_meshes.is_empty():
		for k in 5:
			_rock_meshes.append(_rock_mesh(300 + k * 17))
		_rock_mat = ShaderMaterial.new()
		_rock_mat.shader = load("res://shaders/rock.gdshader")
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rng.randf() * TAU
	parent.add_child(root)
	var s := Vector3(rng.randf_range(0.9, 1.5), rng.randf_range(0.6, 1.1), rng.randf_range(0.8, 1.3)) * size
	var m := MeshInstance3D.new()
	m.mesh = _rock_meshes[rng.randi() % _rock_meshes.size()]
	m.material_override = _rock_mat
	m.scale = s
	m.position.y = s.y * 0.12
	m.rotation = Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
	root.add_child(m)
	if rng.randf() < 0.6:   # un caillou à côté
		var m2 := MeshInstance3D.new()
		m2.mesh = _rock_meshes[rng.randi() % _rock_meshes.size()]
		m2.material_override = _rock_mat
		m2.scale = s * rng.randf_range(0.3, 0.5)
		m2.position = Vector3(s.x * 0.6, 0.0, s.z * 0.35)
		m2.rotation.y = rng.randf() * TAU
		root.add_child(m2)
	return root


## Une touffe d'herbe sèche prise dans le givre (une touche chaude).
static func tuft(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator, scale_f := 1.0) -> Node3D:
	if _tuft_mat == null:
		_tuft_mat = flat(Color(0.62, 0.5, 0.32), 0.9)
		_tuft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	for k in rng.randi_range(5, 9):
		var blade := CylinderMesh.new()
		blade.top_radius = 0.0
		blade.bottom_radius = 0.035
		blade.height = rng.randf_range(0.3, 0.6) * scale_f
		blade.radial_segments = 3
		var a := rng.randf() * TAU
		var m := mesh(root, blade, Vector3(cos(a), 0, sin(a)) * 0.06 + Vector3(0, blade.height * 0.5, 0), _tuft_mat,
				Vector3(rng.randf_range(-0.45, 0.45), a, rng.randf_range(-0.45, 0.45)), Vector3.ONE, false)
		m.position.y = blade.height * 0.45
	return root


## Des stalactites de glace qui pendent sous un rebord (le long de l'axe x local).
static func icicles(parent: Node3D, pos: Vector3, length: float, rng: RandomNumberGenerator, rot_y := 0.0) -> Node3D:
	if _icicle_mat == null:
		_icicle_mat = flat(Color(0.75, 0.88, 1.0, 0.85), 0.2)
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var n := int(length / 0.18)
	for k in n:
		if rng.randf() < 0.3:
			continue
		var c := CylinderMesh.new()
		c.top_radius = rng.randf_range(0.02, 0.045)
		c.bottom_radius = 0.0
		c.height = rng.randf_range(0.12, 0.4)
		c.radial_segments = 4
		mesh(root, c, Vector3(-length * 0.5 + k * 0.18, -c.height * 0.5, 0), _icicle_mat, Vector3.ZERO, Vector3.ONE, false)
	return root


# ---------------------------------------------------------------- Épaves

static var _wood_mat: StandardMaterial3D
static var _dark_mat: StandardMaterial3D
static var _rope_mat: StandardMaterial3D
static var _snowcap_mat: ShaderMaterial


static func _wreck_mats() -> void:
	if _wood_mat:
		return
	_wood_mat = flat(Color(0.36, 0.27, 0.2), 0.95)
	_dark_mat = flat(Color(0.18, 0.17, 0.18), 0.6)
	_rope_mat = flat(Color(0.58, 0.5, 0.36), 0.95)
	_snowcap_mat = snow(Color(0.8, 0.85, 0.93), 0.0, 0.1)


## Une rame abandonnée, à moitié dans la neige.
static func oar(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> Node3D:
	_wreck_mats()
	var root := Node3D.new()
	root.position = pos
	root.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.12, 0.12))
	parent.add_child(root)
	mesh(root, box_mesh(Vector3(0.07, 0.07, 2.0)), Vector3(0, 0.08, 0), _wood_mat)
	mesh(root, box_mesh(Vector3(0.22, 0.04, 0.55)), Vector3(0, 0.07, 1.2), _wood_mat)
	mesh(root, sphere_mesh(1.0, 8, 4), Vector3(0, 0.1, 0.5), _snowcap_mat, Vector3.ZERO, Vector3(0.12, 0.04, 0.5))
	return root


## Un tonneau, debout ou couché, cerclé de fer, un peu de neige dessus.
static func barrel(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> Node3D:
	_wreck_mats()
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rng.randf() * TAU
	parent.add_child(root)
	var lying := rng.randf() < 0.45
	var body := Node3D.new()
	body.position.y = 0.3 if lying else 0.36
	body.rotation.z = PI / 2.0 if lying else 0.0
	root.add_child(body)
	var c := CylinderMesh.new()
	c.top_radius = 0.26
	c.bottom_radius = 0.26
	c.height = 0.72
	c.radial_segments = 10
	mesh(body, c, Vector3.ZERO, _wood_mat)
	var bulge := CylinderMesh.new()
	bulge.top_radius = 0.3
	bulge.bottom_radius = 0.3
	bulge.height = 0.36
	bulge.radial_segments = 10
	mesh(body, bulge, Vector3.ZERO, _wood_mat)
	for y in [-0.27, 0.27]:
		var hoop := CylinderMesh.new()
		hoop.top_radius = 0.285
		hoop.bottom_radius = 0.285
		hoop.height = 0.05
		hoop.radial_segments = 10
		mesh(body, hoop, Vector3(0, y, 0), _dark_mat)
	mesh(root, sphere_mesh(1.0, 10, 4), Vector3(0, 0.62 if lying else 0.73, 0), _snowcap_mat, Vector3.ZERO,
			Vector3(0.25, 0.06, 0.25 if not lying else 0.33))
	return root


## Un rouleau de cordage gelé.
static func rope_coil(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> Node3D:
	_wreck_mats()
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	for k in 3:
		var t := TorusMesh.new()
		t.inner_radius = 0.16 + k * 0.03
		t.outer_radius = 0.24 + k * 0.03
		t.rings = 12
		t.ring_segments = 5
		mesh(root, t, Vector3(rng.randf_range(-0.03, 0.03), 0.04 + k * 0.06, rng.randf_range(-0.03, 0.03)), _rope_mat,
				Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)))
	return root


## Une planche ou un morceau de coque planté de travers dans la neige.
static func plank(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> Node3D:
	_wreck_mats()
	var root := Node3D.new()
	root.position = pos
	root.rotation = Vector3(rng.randf_range(0.5, 1.0), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
	parent.add_child(root)
	var l := rng.randf_range(0.8, 1.6)
	mesh(root, box_mesh(Vector3(0.28, 0.05, l)), Vector3(0, 0, l * 0.3), _wood_mat)
	if rng.randf() < 0.5:
		mesh(root, box_mesh(Vector3(0.28, 0.05, l * 0.8)), Vector3(0.3, 0, l * 0.25), _wood_mat, Vector3(0, 0.1, 0))
	return root
