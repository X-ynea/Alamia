class_name Port
extends Node3D
## Sous-zone 1.3 : le port et ses cloches, à l'est du village.
## Un lieu sans vent : seulement les vagues, au large. Le monde s'y est arrêté
## d'un coup, en plein geste (une amarre gelée en l'air, un seau renversé, un
## nœud à moitié fait), et c'était il y a très longtemps (séchoirs vides,
## lanterne noircie, bois gris et fendu, neige jusqu'aux genoux des statues).
## - Le bassin, entre le quai et la jetée : une glace claire et sombre, sans
##   neige, où l'on voit les barques prises dessous. On y marche sans danger.
## - Le beffroi et ses trois cloches (petite, moyenne, grande), chacune avec
##   son glyphe. Chaque coup fait craquer la plaque de la rivière, au nord
##   (porte_glace.gd). Trois coups : bon ordre (soleil, mer, Vertu, appris
##   auprès du Gardien pendant le flash d'Ilo) → la plaque tombe en pont ;
##   sinon le gel la répare, le givre retombe et le Gardien rugit au village.
## - La stèle du port (« La Vertu veille sur chacun. »), le texte caché A à son pied.
## Réglages : data/rivage.json → « port » ; sons : data/sons.json → « port ».

const ZONES := ["port", "jetee", "porte"]     # sous-zones sans vent, avec les vagues
const BELL_SIZES := [0.62, 0.86, 1.12]        # petite, moyenne, grande
const BELL_OFFSETS := [-1.45, 0.0, 1.55]      # le long du cadre (x)

var ch: Node
var data: Dictionary
var porte: PorteGlace
var bells: Array = []             # {pivot, mat, spot}
var bell_spots: Array = []        # Interactable de chaque cloche
var stele: Interactable
var sequence: Array = []          # cloches sonnées depuis le dernier essai
var errors := 0                   # erreurs d'affilée (remis à zéro à la mort d'Aël)
var locked := false               # pendant qu'un essai se termine
var _hidden_labels: Array = []
var _waves: AudioStreamPlayer
var _waves_on := false
var _creak_t := 6.0
var _rng := RandomNumberGenerator.new()
var _frost_fx: CPUParticles3D
var present_nodes: Array = []     # ce qui n'existe que dans le présent (glace, usure, statues)
var past_nodes: Array = []        # ce qui n'existe que dans le flash d'Ilo (eau, séchoirs pleins…)
var flash: FlashIlo               # 1.3.2 : le flash d'Ilo
var _lantern_light: OmniLight3D


func setup(chapter: Node) -> void:
	ch = chapter
	data = Textes.rivage().get("port", {})
	if data.is_empty():
		return
	_rng.seed = 1303
	var n0 := get_child_count()
	_build_basin()
	present_nodes.append_array(get_children().slice(n0))
	_build_quay()
	_build_belfry(_v(data.get("beffroi", [34.4, 8.6])))
	_build_stele(_v(data.get("stele", [20.6, 12.6])))
	_build_ilo_mooring(_v(data.get("ilo_amarre", [37.4, 14.4])))
	n0 = get_child_count()
	_build_statues()
	_build_props()
	present_nodes.append_array(get_children().slice(n0))
	n0 = get_child_count()
	_build_past()
	past_nodes.append_array(get_children().slice(n0))
	for n in past_nodes:
		if n is Node3D:
			n.visible = false
	porte = PorteGlace.new()
	add_child(porte)
	porte.setup(ch, self)
	# Le compte des erreurs repart à zéro après la mort d'Aël.
	ch.revived.connect(func(_kind: String): reset_errors())
	flash = FlashIlo.new()
	add_child(flash)
	flash.setup(ch, self)
	_creak_t = ch.sfx.random_delay("port.barque_craque", Vector2(7, 16))


func _v(p: Array, y := 0.1) -> Vector3:
	return Vector3(float(p[0]), y, float(p[1]))


func in_port_area() -> bool:
	return ch != null and ch.zone_id in ZONES


# ---------------------------------------------------------------- Décor

## Le bassin : de l'eau très sombre en profondeur, des barques prises dedans,
## et par-dessus une glace claire et polie, avec des bulles prises dedans.
func _build_basin() -> void:
	var r: Array = data.get("bassin", [38, 5, 54, 16])
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	var c := Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5)
	var size := Vector2(x1 - x0, z1 - z0)
	# Le fond : presque noir, un peu bleu.
	Decor.mesh(self, Decor.box_mesh(Vector3(size.x, 0.4, size.y)), c + Vector3(0, -1.9, 0),
			Decor.flat(Color(0.02, 0.05, 0.09)), Vector3.ZERO, Vector3.ONE, false)
	# L'eau prise, sombre, de plus en plus claire vers la surface.
	for k in 3:
		var a := 0.35 - k * 0.08
		var m := Decor.flat(Color(0.06 + k * 0.05, 0.14 + k * 0.06, 0.22 + k * 0.07, a), 0.1)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		Decor.mesh(self, PlaneMesh.new(), c + Vector3(0, -1.2 + k * 0.38, 0), m,
				Vector3.ZERO, Vector3(size.x * 0.5, 1, size.y * 0.5), false)
	# Barques prises dans la glace : la coque se voit sous la surface.
	for b in data.get("barques_prises", []):
		var n := Models.spawn(self, "objets/barque_a.glb" if _rng.randf() < 0.5 else "objets/barque_b.glb",
				Vector3(b[0], -0.7, b[1]), deg_to_rad(float(b[2])))
		if n:
			n.rotation.z = _rng.randf_range(-0.18, 0.18)
			n.rotation.x = _rng.randf_range(-0.1, 0.1)
	# La glace elle-même : claire, polie, presque noire en profondeur.
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.1, 0.17, 0.26, 0.74)
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice.roughness = 0.04
	ice.metallic = 0.25
	ice.metallic_specular = 0.9
	ice.rim_enabled = true
	ice.rim = 0.35
	var slab := Decor.mesh(self, Decor.box_mesh(Vector3(size.x, 0.1, size.y)), c + Vector3(0, 0.05, 0), ice,
			Vector3.ZERO, Vector3.ONE, false)
	slab.name = "GlaceClaire"
	# Bulles prises dans la glace, et quelques traînées de givre polies par le vent.
	var bubble := Decor.glow(Color(0.8, 0.9, 1.0, 0.6), 0.4)
	for k in int(size.x * size.y * 0.6):
		var p := Vector3(_rng.randf_range(x0 + 0.3, x1 - 0.3), _rng.randf_range(-0.25, 0.06), _rng.randf_range(z0 + 0.3, z1 - 0.3))
		Decor.mesh(self, Decor.sphere_mesh(_rng.randf_range(0.015, 0.05), 6, 3), p, bubble, Vector3.ZERO, Vector3.ONE, false)
	var streak := Decor.flat(Color(0.85, 0.92, 1.0, 0.18), 0.3)
	for k in 14:
		var p := Vector3(_rng.randf_range(x0 + 1, x1 - 1), 0.105, _rng.randf_range(z0 + 1, z1 - 1))
		Decor.mesh(self, Decor.box_mesh(Vector3(_rng.randf_range(1.5, 4.0), 0.005, _rng.randf_range(0.06, 0.2))), p,
				streak, Vector3(0, _rng.randf_range(-0.5, 0.5) + 0.6, 0), Vector3.ONE, false)
	# Les bords côté mer : un rebord de glace bosselé, puis la mer libre.
	var shards := ["glace/glace_2_eclats.glb", "glace/glace_1.glb", "glace/glace_2.glb", "glace/glace_3_pics.glb"]
	var edge: Array = []
	var x := x0
	while x < x1:
		edge.append(Vector3(x, -0.02, z0 - 0.2))
		x += _rng.randf_range(0.8, 1.4)
	var z := z0
	while z < z1:
		edge.append(Vector3(x1 + 0.2, -0.02, z))
		z += _rng.randf_range(0.8, 1.4)
	for e in edge:
		var n := Models.spawn(self, shards[_rng.randi() % shards.size()], e + Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2)),
				_rng.randf() * TAU, _rng.randf_range(0.22, 0.38))
		if n == null:
			Decor.chunk(self, e, _rng.randf_range(0.3, 0.6), Decor.snow(Color(0.55, 0.7, 0.86), 1.0, 0.08), _rng)


## Le quai : des planches grises et fendues le long du bassin, mal enneigées.
func _build_quay() -> void:
	var r: Array = data.get("bassin", [38, 5, 54, 16])
	var wood := Decor.flat(Color(0.47, 0.46, 0.45), 0.95)
	var dark := Decor.flat(Color(0.33, 0.32, 0.32), 0.95)
	var zq: float = r[1]
	while zq < float(r[3]) - 0.1:
		var w := _rng.randf_range(0.26, 0.34)
		var plank := Decor.mesh(self, Decor.box_mesh(Vector3(_rng.randf_range(2.4, 2.9), 0.06, w - 0.04)),
				Vector3(36.6 + _rng.randf_range(-0.12, 0.12), 0.13, zq + w * 0.5),
				wood if _rng.randf() < 0.75 else dark, Vector3(0, _rng.randf_range(-0.02, 0.02), _rng.randf_range(-0.02, 0.02)))
		Models.snow(plank, _rng.randf_range(0.2, 0.6))
		zq += w
	# Pilotis du quai, qui descendent dans la glace du bassin.
	var post := Decor.flat(Color(0.3, 0.27, 0.25), 0.95)
	for k in 6:
		var p := Vector3(38.1, -0.3, float(r[1]) + 1.0 + k * 1.9)
		Decor.mesh(self, CylinderMesh.new(), p, post, Vector3.ZERO, Vector3(0.22, 0.85, 0.22))


## Le beffroi : un cadre de bois sur un socle de pierre, trois cloches vertes
## de vert-de-gris sous le givre, et la lanterne éteinte depuis toujours.
## Provisoire (en code) en attendant le modèle de l'autrice.
func _build_belfry(pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Beffroi"
	root.position = pos
	add_child(root)
	var stone := Decor.flat(Color(0.44, 0.45, 0.48), 0.95)
	var wood := Decor.flat(Color(0.4, 0.37, 0.35), 0.95)
	Decor.mesh(root, Decor.box_mesh(Vector3(5.2, 0.35, 1.5)), Vector3(0, 0.12, 0), stone)
	for sx in [-2.45, 2.45]:
		Decor.mesh(root, Decor.box_mesh(Vector3(0.32, 3.8, 0.32)), Vector3(sx, 2.0, 0), wood)
	var beam := Decor.mesh(root, Decor.box_mesh(Vector3(5.4, 0.3, 0.38)), Vector3(0, 3.75, 0), wood)
	Models.snow(beam, 1.0)
	# Petit toit à deux pans au-dessus du cadre.
	var roof := Decor.flat(Color(0.34, 0.31, 0.3), 0.95)
	for side in [-1.0, 1.0]:
		var pan := Decor.mesh(root, Decor.box_mesh(Vector3(5.8, 0.1, 0.7)), Vector3(0, 4.3, side * 0.3), roof,
				Vector3(side * 0.7, 0, 0))
		Models.snow(pan, 1.0)
	Models.solid_box(self, pos, Vector3(5.2, 2.0, 1.4))
	# La lanterne, noircie et fendue, au sommet.
	var lantern := Models.spawn(root, "deco/lanterne_metal.glb", Vector3(0, 4.55, 0), 0.3, 0.8)
	if lantern:
		var soot := Decor.flat(Color(0.08, 0.08, 0.09), 0.8)
		for mi in lantern.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = soot
	else:
		Decor.mesh(root, Decor.box_mesh(Vector3(0.3, 0.42, 0.3)), Vector3(0, 4.75, 0), Decor.flat(Color(0.08, 0.08, 0.09)))
	if lantern:
		present_nodes.append(lantern)
	# La lanterne allumée (dans le flash seulement).
	var lit := Decor.mesh(root, Decor.box_mesh(Vector3(0.28, 0.38, 0.28)), Vector3(0, 4.72, 0), Decor.glow(Color(1.0, 0.72, 0.38), 2.2))
	past_nodes.append(lit)
	_lantern_light = OmniLight3D.new()
	_lantern_light.light_color = Color(1.0, 0.68, 0.36)
	_lantern_light.light_energy = 1.6
	_lantern_light.omni_range = 9.0
	_lantern_light.position = Vector3(0, 4.6, 0.4)
	root.add_child(_lantern_light)
	past_nodes.append(_lantern_light)
	# Stalactites de plusieurs mètres sous la poutre et le toit.
	var c0 := root.get_child_count()
	Decor.icicles(root, Vector3(0, 3.58, 0.22), 5.0, _rng)
	Decor.icicles(root, Vector3(0, 3.9, 0.95), 5.6, _rng)
	for k in 4:
		var c := CylinderMesh.new()
		c.top_radius = _rng.randf_range(0.05, 0.08)
		c.bottom_radius = 0.0
		c.height = _rng.randf_range(1.2, 2.2)
		c.radial_segments = 5
		Decor.mesh(root, c, Vector3(_rng.randf_range(-2.6, 2.6), 4.1 - c.height * 0.5, 0.98),
				Decor.flat(Color(0.75, 0.88, 1.0, 0.85), 0.2), Vector3.ZERO, Vector3.ONE, false)
	present_nodes.append_array(root.get_children().slice(c0))
	# Les trois cloches et leur glyphe gravé sur le cadre, côté quai (sud).
	for i in 3:
		var s: float = BELL_SIZES[i]
		var x: float = BELL_OFFSETS[i]
		var pivot := Node3D.new()
		pivot.position = Vector3(x, 3.55, -0.05)
		root.add_child(pivot)
		var bronze := StandardMaterial3D.new()
		bronze.albedo_color = Color(0.32, 0.5, 0.44)
		bronze.metallic = 0.45
		bronze.roughness = 0.55
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.14 * s
		cyl.bottom_radius = 0.44 * s
		cyl.height = 0.78 * s
		cyl.radial_segments = 14
		var bell := Decor.mesh(pivot, cyl, Vector3(0, -0.06 - cyl.height * 0.5, 0), bronze)
		Models.snow(bell, 0.9)
		# Le battant.
		Decor.mesh(pivot, Decor.sphere_mesh(0.07 * s, 6, 4), Vector3(0, -cyl.height - 0.02, 0), Decor.flat(Color(0.25, 0.3, 0.28)))
		# Le glyphe, gravé sur une petite planche clouée au cadre, sous la poutre.
		Decor.mesh(root, Decor.box_mesh(Vector3(0.62, 0.36, 0.05)), Vector3(x, 3.33, 0.22), wood)
		var glyph := _glyph_label(Inscriptions.bell_word(i), 0.0042, Color(0.86, 0.92, 1.0))
		glyph.position = Vector3(x, 3.33, 0.25)
		root.add_child(glyph)
		var spot := Interactable.new()
		spot.id = "cloche_%d" % i
		spot.prompt = "Sonner la cloche"
		spot.position = Vector3(x, 0.0, 1.25)
		root.add_child(spot)
		spot.activated.connect(_on_bell.bind(i))
		bells.append({"pivot": pivot, "mat": bronze})
		bell_spots.append(spot)
	# Le givre qui retombe sur les cloches (mauvais ordre).
	_frost_fx = CPUParticles3D.new()
	_frost_fx.emitting = false
	_frost_fx.one_shot = true
	_frost_fx.amount = 90
	_frost_fx.lifetime = 2.2
	_frost_fx.explosiveness = 0.7
	_frost_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_frost_fx.emission_box_extents = Vector3(2.4, 0.2, 0.4)
	_frost_fx.direction = Vector3(0, -1, 0)
	_frost_fx.spread = 15.0
	_frost_fx.initial_velocity_min = 0.2
	_frost_fx.initial_velocity_max = 0.6
	_frost_fx.gravity = Vector3(0, -1.2, 0)
	var flake := SphereMesh.new()
	flake.radius = 0.03
	flake.height = 0.06
	flake.radial_segments = 4
	flake.rings = 2
	flake.material = Decor.glow(Color(0.9, 0.95, 1.0), 0.6)
	_frost_fx.mesh = flake
	_frost_fx.position = Vector3(0, 4.0, 0)
	root.add_child(_frost_fx)


func _glyph_label(text: String, pixel: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load(Inscriptions.FONT_PATH)
	l.font_size = 96
	l.pixel_size = pixel
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	return l


## La stèle du port : « La Vertu veille sur chacun. » Tav la lit sans mentir.
## À son pied, sous le givre, le texte caché A (jamais traduit).
func _build_stele(pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Stele"
	root.position = pos
	root.rotation.y = 0.35
	add_child(root)
	var stone := Decor.flat(Color(0.5, 0.52, 0.57), 0.95)
	var slab := Decor.mesh(root, Decor.box_mesh(Vector3(1.3, 1.9, 0.38)), Vector3(0, 0.95, 0), stone)
	Models.snow(slab, 1.0)
	Decor.mesh(root, Decor.box_mesh(Vector3(1.6, 0.25, 0.7)), Vector3(0, 0.12, 0.05), stone)
	Models.solid_box(self, pos, Vector3(1.4, 2.0, 0.6), 0.35)
	var glyphs := _glyph_label(str(Inscriptions.entry("stele").get("glyphes", "")), 0.0028, Color(0.24, 0.27, 0.33))
	glyphs.position = Vector3(0, 1.2, 0.2)
	glyphs.autowrap_mode = TextServer.AUTOWRAP_WORD
	glyphs.width = 380
	root.add_child(glyphs)
	# Texte caché A, sous le givre, sur le socle.
	var a := str(Inscriptions.data().get("textes_caches", {}).get("A", {}).get("glyphes", ""))
	var hidden := _glyph_label(a, 0.0016, Color(0.25, 0.38, 0.55, 0.0))
	hidden.position = Vector3(0, 0.2, 0.41)
	hidden.rotation.x = -0.5
	root.add_child(hidden)
	_hidden_labels.append(hidden)
	present_nodes.append(hidden)
	var frost := Decor.snow(Color(0.8, 0.86, 0.95), 0.4, 0.1)
	present_nodes.append(Decor.mesh(root, Decor.box_mesh(Vector3(1.5, 0.08, 0.3)), Vector3(0, 0.26, 0.36), frost, Vector3(-0.3, 0, 0)))
	stele = Interactable.new()
	stele.id = "stele"
	stele.prompt = "Lire l'inscription"
	stele.position = Vector3(0, 0.0, 1.0)
	root.add_child(stele)
	stele.activated.connect(_on_stele)


## La place d'Ilo, vide : un poteau où son nom est gravé, un bout de corde pourrie.
func _build_ilo_mooring(pos: Vector3) -> void:
	var p := Models.spawn(self, "objets/bitte_amarrage.glb", pos, 0.0, 1.0, 0.25, 1.2)
	if p == null:
		Decor.mesh(self, CylinderMesh.new(), pos + Vector3(0, 0.45, 0), Decor.flat(Color(0.3, 0.27, 0.25)),
				Vector3.ZERO, Vector3(0.3, 0.45, 0.3))
	else:
		Models.snow(p, 0.6)
	var name_l := _glyph_label("ilo", 0.0022, Color(0.22, 0.19, 0.17))
	name_l.position = pos + Vector3(0, 0.55, 0.24)
	add_child(name_l)
	# Le bout de corde pourrie qui pend vers la glace.
	var rope := Decor.flat(Color(0.42, 0.38, 0.32), 0.95)
	present_nodes.append(Decor.mesh(self, CylinderMesh.new(), pos + Vector3(0.35, 0.3, 0.05), rope, Vector3(0, 0, 1.1), Vector3(0.04, 0.3, 0.04)))


## Les âmes figées en plein geste. Les corps ne bougent jamais.
## Modèles provisoires (statues existantes) en attendant ceux de l'autrice.
func _build_statues() -> void:
	var drift_mat := Decor.snow(Color(0.74, 0.79, 0.88), 0.0, 0.12, 1.0)
	for s in data.get("statues", []):
		var p: Array = s["pos"]
		var pos := Vector3(p[0], 0.1, p[1])
		var rot := deg_to_rad(float(s.get("rot", 0))) + PI
		var st := Models.clean_statue(Models.spawn(self, str(s["modele"]), pos, rot, float(s.get("echelle", 1.0)), 0.45, 2.0))
		own_meshes(st)
		# La neige est montée jusqu'aux genoux, en couches tassées.
		Decor.drift(self, pos + Vector3(0, 0.05, 0), _rng.randf_range(0.55, 0.75), drift_mat, _rng)
		var fwd := Vector3(sin(rot + PI), 0, cos(rot + PI))      # vers où la statue regarde
		var side := Vector3(fwd.z, 0, -fwd.x)
		match str(s.get("geste", "")):
			"amarre":
				_frozen_rope(pos + Vector3(0, 1.55, 0) + fwd * 0.4, pos + fwd * 3.6 + Vector3(0, 0.15, 0), 1.3)
			"noeud":
				var b := Models.spawn(self, "objets/bitte_amarrage.glb", pos + fwd * 0.9, 0.0, 1.0, 0.25, 1.2)
				if b:
					Models.snow(b, 0.6)
				_frozen_rope(pos + fwd * 0.9 + Vector3(0, 0.45, 0), pos + fwd * 2.6 + Vector3(0, -0.2, 0), 0.25)
			"filet":
				var net := ShaderMaterial.new()
				net.shader = load("res://shaders/net.gdshader")
				var n := Decor.mesh(self, Decor.box_mesh(Vector3(1.6, 0.9, 0.02)), pos + fwd * 0.75 + Vector3(0, 0.75, 0), net,
						Vector3(-0.5, rot, 0))
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"caisse":
				var c := Models.spawn(self, "objets/caisse.glb", pos + fwd * 0.8 + Vector3(0, 0.0, 0), rot, 0.9, 0.4, 1.0)
				Models.snow(c, 0.8)
			"rames":
				for k in 2:
					var o := Models.spawn(self, "objets/rame.glb", pos + side * (0.5 + k * 0.25) + fwd * 0.3 + Vector3(0, 0.9, 0), rot)
					if o:
						o.rotation = Vector3(-1.1, rot, 0.2 + k * 0.1)
			"panier":
				var b2 := Models.spawn(self, "deco/seau.glb", pos + side * 0.45 + Vector3(0, 0.6, 0), rot)
				Models.snow(b2, 0.6)
		if st == null:
			Decor.frozen_figure(self, pos, rot, Decor.snow(Color(0.7, 0.85, 1.0), 1.0))


## Ses propres maillages : sans ça, une statue qui partage son modèle avec une
## statue d'écho laisse le moteur se plaindre (« material is null ») quand le
## chapitre est libéré.
static func own_meshes(n: Node3D) -> void:
	if n == null:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh:
			m.mesh = m.mesh.duplicate()


## Une corde gelée en arc, figée en l'air (elle ne retombera jamais).
func _frozen_rope(a: Vector3, b: Vector3, lift: float) -> void:
	var rope := Decor.flat(Color(0.6, 0.58, 0.52), 0.9)
	var frost := Decor.snow(Color(0.8, 0.88, 0.98), 1.0, 0.05)
	var n := 14
	var prev := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) + Vector3(0, sin(t * PI) * lift, 0)
		var mid := (prev + p) * 0.5
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.03
		cm.height = prev.distance_to(p)
		cm.radial_segments = 5
		seg.mesh = cm
		seg.material_override = rope if k % 3 else frost
		add_child(seg)
		seg.position = mid
		seg.look_at_from_position(mid, p, Vector3.UP if absf((p - prev).normalized().y) < 0.95 else Vector3.RIGHT)
		seg.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		prev = p


## Séchoirs vides (il ne reste que les crochets), caisses, la barque effondrée
## sous la neige, le seau renversé et sa langue de glace.
func _build_props() -> void:
	for s in data.get("sechoirs", []):
		var n := Models.spawn(self, "objets/sechoir_vide.glb", _v(s), deg_to_rad(float(s[2])), 1.0, 0.6, 2.0)
		Models.snow(n, 0.8)
	for c in data.get("caisses", []):
		var n := Models.spawn(self, "objets/caisse.glb", _v(c), deg_to_rad(float(c[2])), 0.9, 0.4, 1.0)
		Models.snow(n, 1.0)
	var be: Array = data.get("barque_effondree", [])
	if be.size() == 3:
		var pos := _v(be)
		var n := Models.spawn(self, "objets/barque_retournee.glb", pos, deg_to_rad(float(be[2])), 1.0, 1.1, 1.0)
		if n:
			n.rotation.z = 0.12
			n.position.y = -0.12
			Models.snow(n, 1.0)
		var drift_mat := Decor.snow(Color(0.74, 0.79, 0.88), 0.0, 0.12, 1.0)
		Decor.drift(self, pos + Vector3(0.9, 0.05, 0.6), 0.6, drift_mat, _rng)
	var sp: Array = data.get("seau", [])
	if sp.size() == 2:
		var pos := _v(sp)
		var bucket := Models.spawn(self, "deco/seau.glb", pos + Vector3(0, 0.15, 0), 0.4)
		if bucket:
			bucket.rotation = Vector3(0, 0.4, PI / 2.0 - 0.15)
		# L'eau figée en une langue de glace, du seau jusqu'au bord du quai.
		var tongue := Decor.snow(Color(0.62, 0.8, 0.95), 1.0, 0.05)
		Decor.mesh(self, Decor.sphere_mesh(1.0, 10, 6), pos + Vector3(0.9, 0.12, 0.25), tongue,
				Vector3(0, -0.25, 0), Vector3(1.3, 0.06, 0.32), false)
	# Congères et neige tassée au pied des murs et des poteaux.
	var drift_mat2 := Decor.snow(Color(0.72, 0.78, 0.88), 0.0, 0.14, 1.0)
	for k in 10:
		var p := Vector3(_rng.randf_range(16.5, 36.0), 0.1, _rng.randf_range(14.0, 29.0))
		Decor.drift(self, p, _rng.randf_range(0.5, 1.0), drift_mat2, _rng)


## Le port du flash d'Ilo, le soir de l'arrivée de l'étranger : l'eau du
## bassin n'est pas gelée, les barques flottent (celle d'Ilo à sa place, au
## sud du quai), les séchoirs sont pleins.
func _build_past() -> void:
	var r: Array = data.get("bassin", [38, 5, 54, 16])
	var water := Decor.mesh(self, PlaneMesh.new(), Vector3((float(r[0]) + float(r[2])) * 0.5, -0.25, (float(r[1]) + float(r[3])) * 0.5),
			Decor.water(), Vector3.ZERO, Vector3((float(r[2]) - float(r[0])) * 0.5, 1, (float(r[3]) - float(r[1])) * 0.5), false)
	water.name = "EauDuSoir"
	for b in data.get("barques_prises", []).slice(0, 2):
		Models.spawn(self, "objets/barque_a.glb", Vector3(b[0], -0.3, b[1]), deg_to_rad(float(b[2])))
	var ia: Array = data.get("ilo_amarre", [37.4, 14.4])
	var ilo_boat := Models.spawn(self, "objets/barque_b.glb", Vector3(float(ia[0]) + 2.0, -0.3, float(ia[1]) + 0.4), deg_to_rad(80.0))
	if ilo_boat:
		ilo_boat.name = "BarqueIloSoir"
	for sp in data.get("sechoirs", []):
		Models.spawn(self, "objets/sechoir_poissons.glb", _v(sp), deg_to_rad(float(sp[2])), 1.0)


## Le présent (glace, usure, âmes figées) ou le soir du flash d'Ilo.
func set_era(past: bool) -> void:
	for n in present_nodes:
		if is_instance_valid(n) and n is Node3D:
			n.visible = not past
	for n in past_nodes:
		if is_instance_valid(n) and n is Node3D:
			n.visible = past
	if porte:
		porte.set_era(past)


# ---------------------------------------------------------------- Jeu

func _process(delta: float) -> void:
	if ch == null or ch.player == null:
		return
	_update_ambience(delta)
	var p: Vector3 = ch.player.global_position
	for l in _hidden_labels:
		var lab: Label3D = l
		var d := Vector2(p.x - lab.global_position.x, p.z - lab.global_position.z).length()
		lab.modulate.a = move_toward(lab.modulate.a, 0.75 if d < 2.2 else 0.0, delta * 1.5)


## Pas de vent au port : seulement les vagues, et les barques qui craquent.
func _update_ambience(delta: float) -> void:
	var here: bool = in_port_area() and not ch.in_flash
	if here != _waves_on:
		_waves_on = here
		if ch.wind:
			ch.create_tween().tween_property(ch.wind, "volume_db", -60.0 if here else ch.WIND_DB, 2.0)
		if here:
			if _waves == null:
				_waves = ch.sfx.loop("port.vagues")
				if _waves:
					_waves.volume_db = -60.0
			if _waves:
				ch.create_tween().tween_property(_waves, "volume_db", ch.sfx.base_db("port.vagues"), 2.0)
		elif _waves:
			ch.create_tween().tween_property(_waves, "volume_db", -60.0, 2.0)
	if not here:
		return
	_creak_t -= delta
	if _creak_t <= 0.0:
		_creak_t = ch.sfx.random_delay("port.barque_craque", Vector2(7, 16))
		var b: Array = data.get("barques_prises", [])
		if not b.is_empty():
			var bp: Array = b[_rng.randi() % b.size()]
			ch.sfx.play_at("port.barque_craque", Vector3(bp[0], 0.0, bp[1]), 22.0)


func _on_stele(_node) -> void:
	if ch.busy:
		return
	await ch.read_inscription("stele")


func _on_bell(_node, i: int) -> void:
	if ch.busy or ch.ui.busy or locked:
		return
	ring(i)


## Un coup de cloche. Il résonne trop longtemps, et la mer en renvoie l'écho
## avec un léger retard. La plaque de la rivière craque à chaque coup.
func ring(i: int, quiet := false) -> void:
	var bell: Dictionary = bells[i]
	var pivot: Node3D = bell["pivot"]
	var m: StandardMaterial3D = bell["mat"]
	m.emission_enabled = true
	m.emission = Color(0.7, 0.9, 0.8)
	m.emission_energy_multiplier = 0.8
	create_tween().tween_property(m, "emission_energy_multiplier", 0.0, 1.6)
	var swing := create_tween()
	swing.tween_property(pivot, "rotation:x", 0.38, 0.15)
	swing.tween_property(pivot, "rotation:x", -0.3, 0.3)
	swing.tween_property(pivot, "rotation:x", 0.16, 0.3)
	swing.tween_property(pivot, "rotation:x", -0.06, 0.3)
	swing.tween_property(pivot, "rotation:x", 0.0, 0.3)
	ch.sfx.play("port.cloche_%d" % i)
	var echo_s := float(data.get("echo_s", 0.9))
	get_tree().create_timer(echo_s).timeout.connect(func(): ch.sfx.play("port.cloche_echo_%d" % i))
	if quiet or porte == null or porte.open:
		return
	porte.crack(int(Textes.rivage().get("porte", {}).get("fissures_par_coup", 2)))
	sequence.append(i)
	if sequence.size() >= 3:
		_judge()


## Trois coups : la Vertu juge l'ordre.
func _judge() -> void:
	locked = true
	var tried := sequence.duplicate()
	sequence.clear()
	var order: Array = []
	for k in data.get("ordre", [2, 0, 1]):
		order.append(int(k))
	var good: bool = GameState.flags.get("ordre_cloches", false) and tried == order
	await get_tree().create_timer(1.4).timeout
	if good:
		errors = 0
		# La mer renvoie l'écho de la troisième, puis une seconde de silence.
		await get_tree().create_timer(1.0).timeout
		await porte.fall()
		GameState.flags["porte_ouverte"] = true
		GameState.save()
		await ch.ui.say("Voix", str(Textes.tav("porte_ouverte")), ch.TAV_VOICE)
		locked = false
		return
	# Mauvais ordre : le gel répare la plaque, le givre retombe sur les cloches,
	# et le Gardien répond depuis le village (il ne vient pas).
	errors += 1
	porte.repair()
	ch.sfx.play("port.givre_retombe")
	_frost_fx.restart()
	_frost_fx.emitting = true
	await get_tree().create_timer(1.3).timeout
	if errors >= int(data.get("erreurs_max", 3)):
		# Trois erreurs d'affilée : le Gardien perd patience. Il franchit la
		# barrière du port et court vers Aël (golem_gardien.gd → charge_port).
		locked = false
		if ch.golem:
			ch.golem.charge_port()
		return
	ch.sfx.play("port.gardien_lointain")
	if not GameState.flags.get("cloches_tot_dit", false):
		GameState.flags["cloches_tot_dit"] = true
		await get_tree().create_timer(1.2).timeout
		await ch.ui.say("Voix", str(Textes.tav("cloches_tot")), ch.TAV_VOICE)
	locked = false


## Aël est mort (ou la partie reprend) : le compte des erreurs repart à zéro.
func reset_errors() -> void:
	errors = 0
	sequence.clear()
	if porte and not porte.open:
		porte.repair(true)
