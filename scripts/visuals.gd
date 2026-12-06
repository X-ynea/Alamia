class_name Visuals
## Effets visuels légers, pensés pour la version Web (rendu « Compatibility ») :
## shaders sans texture ni lecture de l'écran, peu de particules.
##   - glace des statues et du mur (fresnel, veines, paillettes) ;
##   - ombres douces sous les silhouettes (à la place du SSAO, absent sur le Web) ;
##   - grain du sol (bruit en texture, une seule fois pour tout le décor) ;
##   - paillettes de neige au sol, brume basse, colonne de lumière du Nœud ;
##   - neige soufflée au ras du sol ;
##   - étalonnage des couleurs propre à chaque époque.

const ICE_SHADER := preload("res://shaders/ice.gdshader")
const SPARKLE_SHADER := preload("res://shaders/snow_sparkle.gdshader")
const MIST_SHADER := preload("res://shaders/mist.gdshader")
const SHAFT_SHADER := preload("res://shaders/light_shaft.gdshader")

static var _blob_mat: StandardMaterial3D
static var _ground_tex: NoiseTexture2D


## Libère les ressources partagées (fermeture du jeu, fin des tests).
static func release() -> void:
	_blob_mat = null
	_ground_tex = null


## Version allégée : navigateur ou téléphone (moins de particules).
static func is_light() -> bool:
	return OS.has_feature("web") or OS.has_feature("mobile")


static func ice_material(tint: Color, alpha := 0.9, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ICE_SHADER
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("deep", tint.darkened(0.7))
	m.set_shader_parameter("alpha", alpha)
	m.set_shader_parameter("glow", glow)
	return m


## Ombre douce et ronde, posée au sol sous un objet.
static func blob_shadow(parent: Node3D, radius: float, pos := Vector3.ZERO) -> MeshInstance3D:
	if _blob_mat == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.albedo_texture = tex
		_blob_mat.albedo_color = Color(0.05, 0.08, 0.16, 0.45)
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = _blob_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, 0.015, 0)
	parent.add_child(mi)
	return mi


## Grain doux pour le sol et les falaises (neige tassée, herbe dans le passé).
## La couleur reste celle du matériau : le changement d'époque continue de marcher.
static func add_grain(m: StandardMaterial3D, scale := 0.12) -> void:
	if _ground_tex == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.02
		n.fractal_octaves = 3
		var g := Gradient.new()
		g.set_color(0, Color(0.88, 0.9, 0.94))
		g.set_color(1, Color(1.03, 1.03, 1.03))
		_ground_tex = NoiseTexture2D.new()
		_ground_tex.width = 256
		_ground_tex.height = 256
		_ground_tex.seamless = true
		_ground_tex.noise = n
		_ground_tex.color_ramp = g
	m.albedo_texture = _ground_tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)


static func snow_sparkle(parent: Node3D, size: Vector2, pos: Vector3) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = SPARKLE_SHADER
	var pm := PlaneMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi


## Nappe de brume ; renvoie son matériau pour en changer la couleur selon l'époque.
static func mist(parent: Node3D, size: Vector2, pos: Vector3, opacity := 0.35) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = MIST_SHADER
	m.set_shader_parameter("opacity", opacity)
	var pm := PlaneMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return m


static func light_shaft(parent: Node3D, pos: Vector3, color: Color, height := 7.0) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = SHAFT_SHADER
	m.set_shader_parameter("color", color)
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 0.7
	cm.height = height
	cm.radial_segments = 16
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, height * 0.5, 0)
	parent.add_child(mi)
	return mi


## Neige soufflée par le vent, au ras du sol (suit Aël comme la neige qui tombe).
static func drift_snow() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 30 if is_light() else 60
	p.lifetime = 2.5
	p.preprocess = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14, 0.15, 14)
	p.direction = Vector3(1.0, 0.05, 0.35)
	p.spread = 8.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 4.0
	p.particle_flag_align_y = true
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.3, Color(1, 1, 1, 0.55))
	ramp.add_point(0.7, Color(1, 1, 1, 0.55))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	var streak := BoxMesh.new()
	streak.size = Vector3(0.025, 0.35, 0.025)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.92, 0.96, 1.0)
	streak.material = m
	p.mesh = streak
	return p


## Étalonnage : présent froid et un peu désaturé, passé chaud mais doux.
static func grade(env: Environment, past: bool) -> void:
	env.adjustment_enabled = true
	if past:
		env.adjustment_brightness = 0.95
		env.adjustment_contrast = 1.1
		env.adjustment_saturation = 0.8
	else:
		env.adjustment_brightness = 0.88
		env.adjustment_contrast = 1.18
		env.adjustment_saturation = 1.05
