class_name Models
extends RefCounted
## Modèles 3D du Rivage (assets/models/rivage/) : chargement, pose dans le
## monde, collisions simples, et maisons assemblées avec le kit du village.
## Tous les modèles ont l'origine au centre de la base, en mètres.

const ROOT := "res://assets/models/rivage/"
const KIT := ROOT + "village/kit_village_pecheurs.glb"

static var _scenes: Dictionary = {}
static var _kit: Node3D
static var _kit_parts: Dictionary = {}


static func scene(path: String) -> PackedScene:
	var full := path if path.begins_with("res://") else ROOT + path
	if not _scenes.has(full):
		_scenes[full] = load(full) if ResourceLoader.exists(full) else null
	return _scenes[full]


static func exists(path: String) -> bool:
	return scene(path) != null


## Pose un modèle. `radius` > 0 : un cylindre de collision (on ne le traverse pas).
static func spawn(parent: Node3D, path: String, pos: Vector3, rot_y := 0.0, scale := 1.0,
		radius := 0.0, height := 2.0) -> Node3D:
	var ps := scene(path)
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scale
	parent.add_child(n)
	_optimize(n, path, scale)
	if radius > 0.0:
		solid(parent, pos, radius, height)
	return n


static var _snow_mat: ShaderMaterial


## De la neige sur le dessus du modèle (toutes ses pièces).
static func snow(n: Node3D, amount := 1.0) -> Node3D:
	if n == null:
		return null
	if _snow_mat == null:
		_snow_mat = ShaderMaterial.new()
		_snow_mat.shader = load("res://shaders/snow_cap.gdshader")
	var m := _snow_mat
	if amount != 1.0:
		m = _snow_mat.duplicate()
		m.set_shader_parameter("amount", amount)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = m
	return n


## Statue : on cache la dalle de glace (qui ne va pas avec le sol) ; les
## cristaux à ses pieds restent, sans ombre.
static func clean_statue(n: Node3D) -> Node3D:
	if n == null:
		return null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var nm := str(mi.name).to_lower()
		if "socle" in nm:
			mi.visible = false
		elif "cristal" in nm or "eclat" in nm:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			_tint_ice(mi)
	return n


## Teinte bleu glace (comme les blocs de glace) sur une statue.
static func _tint_ice(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	for k in mi.mesh.get_surface_count():
		var m: Material = mi.get_active_material(k)
		if m is BaseMaterial3D:
			var m2 := m.duplicate() as BaseMaterial3D
			m2.albedo_color = Color(0.74, 0.9, 1.0)
			# Fissures peintes en couleurs de sommets (statue du Gardien) : on les garde.
			if mi.mesh is ArrayMesh and (mi.mesh.surface_get_format(k) & Mesh.ARRAY_FORMAT_COLOR) != 0:
				m2.vertex_color_use_as_albedo = true
			m2.emission_enabled = true
			m2.emission = Color(0.25, 0.42, 0.6)
			m2.emission_energy_multiplier = 0.35
			m2.roughness = 0.35
			mi.set_surface_override_material(k, m2)


## Distances d'affichage (depuis la caméra, qui est à ~25 m de l'Âme).
const SMALL_RANGE := 42.0
const LARGE_RANGE := 62.0
static var _sizes: Dictionary = {}


## Ombres et distance d'affichage selon la taille du modèle : pas d'ombre
## sous 1 m, et les petits objets disparaissent (en fondu) plus tôt.
static func _optimize(n: Node3D, path: String, scale: float) -> void:
	if not _sizes.has(path):
		var box := AABB()
		var first := true
		var inv := n.global_transform.affine_inverse()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			if not mi.is_inside_tree():
				continue
			var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		_sizes[path] = box.size if not first else Vector3.ONE
	var size: Vector3 = _sizes[path] * scale
	var biggest := maxf(size.x, maxf(size.y, size.z))
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		if biggest < 1.0:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = SMALL_RANGE if biggest < 1.6 else LARGE_RANGE
		g.visibility_range_end_margin = 4.0
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## Un obstacle invisible (cylindre).
static func solid(parent: Node3D, pos: Vector3, radius: float, height := 2.0) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	col.position = Vector3(0, height * 0.5, 0)
	body.add_child(col)
	body.position = pos
	parent.add_child(body)


## Un obstacle invisible (boîte), tourné.
static func solid_box(parent: Node3D, pos: Vector3, size: Vector3, rot_y := 0.0) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = Vector3(0, size.y * 0.5, 0)
	body.add_child(col)
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)


## Rotation (autour de y) pour qu'un modèle qui regarde vers `forward` (sa face
## avant) regarde dans la direction `dir`.
static func facing(dir: Vector3, forward := Vector3(0, 0, 1)) -> float:
	return atan2(dir.x, dir.z) - atan2(forward.x, forward.z)


# ---------------------------------------------------------------- Kit du village

## Une pièce du kit, par son nom (ex. « Wall_Wall »), sans sa position d'origine
## dans le fichier ni ses collisions (on pose nos propres obstacles).
static func kit_part(part: String) -> Node3D:
	if _kit == null:
		var ps := scene(KIT)
		if ps == null:
			return null
		_kit = ps.instantiate() as Node3D
		for c in _kit.find_children("*", "MeshInstance3D", true, false):
			if not _kit_parts.has(str(c.name)):
				_kit_parts[str(c.name)] = c
	var src: Node3D = _kit_parts.get(part)
	if src == null:
		return null
	var copy := src.duplicate() as Node3D
	copy.transform = Transform3D.IDENTITY
	for c in copy.find_children("*", "CollisionObject3D", true, false):
		c.get_parent().remove_child(c)
		c.free()
	return copy


## Libère le kit (à la sortie du chapitre).
static func release() -> void:
	if _kit:
		_kit.free()
	_kit = null
	_kit_parts.clear()
	_scenes.clear()


static func _put(root: Node3D, part: String, pos: Vector3, rot_y := 0.0, mirror := false) -> void:
	var p := kit_part(part)
	if p == null:
		return
	p.position = pos
	p.rotation.y = rot_y
	if mirror:
		p.scale.x = -1.0
	root.add_child(p)


## Une maison de pêcheur : `cells` modules de 2 m de large (dans le kit), 4 m
## de profondeur, toit à deux pentes ; porte au milieu de la façade.
## La façade regarde vers +Z (avant rotation) ; `s` : échelle (0,6 ≈ 2,4 m de haut).
static func house(parent: Node3D, pos: Vector3, rot_y: float, cells := 2, s := 0.6) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	root.scale = Vector3.ONE * s
	parent.add_child(root)
	var w := float(cells)              # demi-largeur (modules de 2 m)
	var door := cells / 2
	for i in cells:
		var x := -w + 1.0 + 2.0 * i
		# Façade (porte au milieu, fenêtres ailleurs) et mur du fond.
		_put(root, "Wall_Door_1" if i == door else "Wall_Window_1", Vector3(x, 0, 2), 0.0)
		_put(root, "Wall_Window_2" if i % 2 == 0 else "Wall_Wall", Vector3(x, 0, -2), PI)
		# Toit : deux pentes qui se rejoignent au faîte (z = 0).
		_put(root, "Roof_A", Vector3(x, 0, 2), 0.0)
		_put(root, "Roof_A_Edge", Vector3(x, 0, 2), 0.0)
		_put(root, "Roof_A_Ridge", Vector3(x, 0, 2), 0.0)
		_put(root, "Roof_A", Vector3(x, 0, -2), PI)
		_put(root, "Roof_A_Edge", Vector3(x, 0, -2), PI)
	# Pignons.
	for side in [-1.0, 1.0]:
		var rot := -PI / 2.0 if side < 0.0 else PI / 2.0
		for z in [1.0, -1.0]:
			_put(root, "Wall_Wall", Vector3(side * w, 0, z), rot)
			_put(root, "Wall_Roof_A_Tri", Vector3(side * w, 4, z), rot, (z > 0.0) == (side > 0.0))
	# Bouts du toit.
	_put(root, "Roof_A_Side_1", Vector3(-w, 0, 2), 0.0)
	_put(root, "Roof_A_Side_2", Vector3(w, 0, 2), 0.0)
	_put(root, "Roof_A_Side_2", Vector3(-w, 0, -2), PI)
	_put(root, "Roof_A_Side_1", Vector3(w, 0, -2), PI)
	# Poteaux d'angle.
	for c in [Vector3(-w, 0, 2), Vector3(w, 0, 2), Vector3(-w, 0, -2), Vector3(w, 0, -2)]:
		_put(root, "Walls_Pillar_Ext", c)
	solid_box(parent, pos, Vector3(2.0 * w * s + 0.2, 3.0, 4.0 * s + 0.2), rot_y)
	return root
