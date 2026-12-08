class_name Phare
extends Node3D
## Sous-zone 1.4.1 : le phare, au bout de la grève collante, face à la baie.
## Une tour de pierre et trois salles rondes empilées, reliées par un escalier
## en colimaçon :
## 0. l'entrée : la porte et le début de l'escalier (le rongeur attend dehors) ;
## 1. la salle de vie du gardien du phare : un lit, un petit bureau où le
##    journal du phare est ouvert (data/inscriptions.json → « journal ») ;
## 2. le sommet : la lampe éteinte, la cloche de brume, et la statue du gardien
##    du phare, qui porte l'écho (data/textes.json → echos.gardien_phare).
## - La lampe : l'Âme peut lui donner sa flamme (comme à l'âtre du Gardien) :
##   toutes ses flammes reviennent, la lumière se voit de loin, et c'est un
##   point de sauvegarde.
## - La cloche de brume : une fois lancée, elle sonne seule (greve.gd s'occupe
##   du crabe qu'elle appelle).
##
## PROVISOIRE : la tour, les salles, la lampe et la cloche sont en formes simples
## (en attendant les modèles de l'autrice) ; le mobilier reprend les modèles de
## la maison du Gardien.
## Validé par l'autrice le 8 déc. : l'escalier se monte d'une pression (fondu).
## Réglages : data/rivage.json → greve → « phare ».

signal bell_started
signal lamp_lit

const ZONE := "phare"
const FLOORS := 3

var ch: Node
var greve: Node
var data: Dictionary
var center := Vector3(60, 0, -48)
var r_out := 3.6
var r_in := 3.15
var floor_h := 5.0
var door_angle := -0.62          # direction de la porte (atan2(x, z)), vers le sud-ouest
var floor_roots: Array = []      # un Node3D par salle (murs, plancher, mobilier)
var current_floor := -1          # salle où est l'Âme (-1 : dehors)
var lamp_on := false
var bell: Node3D                 # la cloche (elle se balance à chaque coup)
var bell_spot: Interactable
var lamp_spot: Interactable
var journal_spot: Interactable
var echo_statue: EchoStatue
var stairs: Array = []           # [Interactable, étage, monte ?]
var flame_orb: Node3D            # la flamme en vol vers la lampe (captures)

var _walls: Array = []           # {mesh, floor, out (Vector2), h}
var _windows: Array = []         # {mesh, floor, out} : cachées avec le mur abaissé
var _cut_k := 0.0
var _rng := RandomNumberGenerator.new()
var _lamp_glass: StandardMaterial3D
var _lamp_light: OmniLight3D
var _lamp_far: OmniLight3D
var _beam: Node3D
var _room_lights: Array = []
var _stone: Material
var _stone2: Material


func setup(chapter: Node, owner_greve: Node, d: Dictionary) -> void:
	ch = chapter
	greve = owner_greve
	data = d
	_rng.seed = 4401
	var c: Array = d.get("tour", [60, -48])
	center = Vector3(float(c[0]), 0.0, float(c[1]))
	r_out = float(d.get("rayon", r_out))
	r_in = r_out - 0.45
	floor_h = float(d.get("hauteur_salle", floor_h))
	door_angle = float(d.get("porte_angle", door_angle))
	_stone = Decor.snow(Color(0.56, 0.56, 0.58), 0.0, 0.14)
	_stone2 = Decor.snow(Color(0.5, 0.5, 0.53), 0.0, 0.14)
	for k in FLOORS:
		var root := Node3D.new()
		root.name = "Salle%d" % k
		add_child(root)
		floor_roots.append(root)
		var l := OmniLight3D.new()
		l.light_color = Color(0.75, 0.82, 1.0)
		l.light_energy = 0.0
		l.omni_range = r_in * 2.2
		l.position = center + Vector3(0, floor_y(k) + 2.6, 0)
		root.add_child(l)
		_room_lights.append(l)
	_build_walls()
	_build_floors()
	_build_door()
	_build_stairs()
	_build_entree()
	_build_salle_de_vie()
	_build_sommet()
	if GameState.flags.get("phare_allume", false):
		_light_lamp(true)


## Hauteur du plancher d'une salle.
func floor_y(k: int) -> float:
	return 0.1 + k * floor_h


## Un point de la salle, par angle (atan2(x, z) : 0 = sud, PI = nord) et rayon.
func at(angle: float, radius: float, k: int, dy := 0.0) -> Vector3:
	return center + Vector3(sin(angle) * radius, floor_y(k) + dy, cos(angle) * radius)


## Vrai si l'Âme est dans la tour (à plat).
func inside(p: Vector3) -> bool:
	return Vector2(p.x - center.x, p.z - center.z).length() < r_in + 0.15


## La salle où se trouve une position (-1 : dehors).
func floor_of(p: Vector3) -> int:
	if not inside(p):
		return -1
	return clampi(int(round((p.y - 0.1) / floor_h)), 0, FLOORS - 1)


## Où l'Âme réapparaît en haut du phare (lampe rallumée, ou cloche sonnée).
func top_spot() -> Vector3:
	return at(-0.4, 1.7, FLOORS - 1, 0.05)


# ---------------------------------------------------------------- Tour

## Les murs : un anneau de pierres par salle (avec une porte en bas). Le
## sommet n'a qu'un muret, surmonté de vitres, sous un toit conique.
func _build_walls() -> void:
	var n := 24
	var body := StaticBody3D.new()
	add_child(body)
	var r_mid := (r_out + r_in) * 0.5
	var seg_w := TAU * r_mid / n * 1.04
	var door_half := 0.95 / r_mid
	for k in FLOORS:
		var top := k == FLOORS - 1
		var h := 1.15 if top else floor_h
		for i in n:
			var a := (i + 0.5) * TAU / n + door_angle
			if k == 0 and absf(angle_difference(a, door_angle)) < door_half:
				continue
			var out := Vector2(sin(a), cos(a))
			var pos := center + Vector3(out.x * r_mid, floor_y(k) - 0.1 + h * 0.5, out.y * r_mid)
			var mat := _stone if (i + k) % 3 != 0 else _stone2
			var mi := Decor.mesh(floor_roots[k], Decor.box_mesh(Vector3(seg_w, h, r_out - r_in)), pos, mat, Vector3(0, a, 0))
			_walls.append({"mesh": mi, "floor": k, "out": out, "h": h, "y0": floor_y(k) - 0.1})
			var col := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(seg_w, floor_h if not top else 3.6, r_out - r_in)
			col.shape = bs
			col.position = Vector3(pos.x, floor_y(k) - 0.1 + bs.size.y * 0.5, pos.z)
			col.rotation.y = a
			body.add_child(col)
	# Le sommet : vitres (la lampe se verra de loin), montants de fer, toit.
	var k2 := FLOORS - 1
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.82, 0.95, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	glass.metallic = 0.3
	var iron := Decor.flat(Color(0.2, 0.22, 0.26), 0.6)
	var glass_h := 2.4
	for i in n:
		var a := (i + 0.5) * TAU / n + door_angle
		var out := Vector2(sin(a), cos(a))
		var pos := center + Vector3(out.x * (r_in + 0.15), floor_y(k2) + 1.05 + glass_h * 0.5, out.y * (r_in + 0.15))
		var g := Decor.mesh(floor_roots[k2], Decor.box_mesh(Vector3(seg_w, glass_h, 0.04)), pos, glass, Vector3(0, a, 0), Vector3.ONE, false)
		_walls.append({"mesh": g, "floor": k2, "out": out, "h": glass_h, "y0": floor_y(k2) + 1.05})
		if i % 3 == 0:
			var post := Decor.mesh(floor_roots[k2], Decor.box_mesh(Vector3(0.08, glass_h, 0.08)),
					center + Vector3(out.x * (r_in + 0.2), floor_y(k2) + 1.05 + glass_h * 0.5, out.y * (r_in + 0.2)), iron)
			_walls.append({"mesh": post, "floor": k2, "out": out, "h": glass_h, "y0": floor_y(k2) + 1.05})
	var roof := CylinderMesh.new()
	roof.top_radius = 0.15
	roof.bottom_radius = r_out + 0.3
	roof.height = 2.0
	roof.radial_segments = 24
	var roof_mi := Decor.mesh(floor_roots[k2], roof, center + Vector3(0, floor_y(k2) + 1.05 + glass_h + 1.0, 0),
			Decor.snow(Color(0.3, 0.32, 0.38), 0.0, 0.1))
	_walls.append({"mesh": roof_mi, "floor": k2, "out": Vector2(0, 0), "h": 0.0, "roof": true})
	# Une galerie de pierre qui déborde sous les vitres.
	var ledge := CylinderMesh.new()
	ledge.top_radius = r_out + 0.35
	ledge.bottom_radius = r_out + 0.1
	ledge.height = 0.25
	ledge.radial_segments = 24
	Decor.mesh(floor_roots[k2], ledge, center + Vector3(0, floor_y(k2) - 0.05, 0), _stone2)
	# Petites fenêtres sombres sur la façade (côté baie et côté grève).
	var dark := Decor.flat(Color(0.05, 0.06, 0.09), 0.5)
	for k in FLOORS - 1:
		for a in [door_angle + 1.3, door_angle - 1.7, door_angle + PI]:
			var out := Vector2(sin(a), cos(a))
			var win := Decor.mesh(floor_roots[k], Decor.box_mesh(Vector3(0.45, 0.8, 0.06)),
					center + Vector3(out.x * (r_out + 0.01), floor_y(k) + 2.6, out.y * (r_out + 0.01)), dark, Vector3(0, a, 0), Vector3.ONE, false)
			_windows.append({"mesh": win, "floor": k, "out": out})


## Les planchers des salles du haut (celui de l'entrée est le sol de la grève).
func _build_floors() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var wood := Decor.flat(Color(0.36, 0.3, 0.26), 0.9)
	for k in range(0, FLOORS):
		var disc := CylinderMesh.new()
		disc.top_radius = r_in
		disc.bottom_radius = r_in
		disc.height = 0.22 if k > 0 else 0.04
		disc.radial_segments = 24
		Decor.mesh(floor_roots[k], disc, center + Vector3(0, floor_y(k) - disc.height * 0.5 + (0.02 if k == 0 else 0.0), 0),
				_stone2 if k != 1 else wood, Vector3.ZERO, Vector3.ONE, false)
		if k == 0:
			continue
		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = r_in + 0.1
		cs.height = 0.22
		col.shape = cs
		col.position = center + Vector3(0, floor_y(k) - 0.11, 0)
		body.add_child(col)


func _build_door() -> void:
	var wood := Decor.flat(Color(0.32, 0.25, 0.2), 0.9)
	var out := Vector2(sin(door_angle), cos(door_angle))
	var side := Vector2(out.y, -out.x)
	var base := center + Vector3(out.x * r_out, 0.1, out.y * r_out)
	for s in [-1.0, 1.0]:
		Decor.mesh(floor_roots[0], Decor.box_mesh(Vector3(0.18, 2.3, 0.5)), base + Vector3(side.x * s * 0.85, 1.15, side.y * s * 0.85),
				wood, Vector3(0, door_angle, 0))
	Decor.mesh(floor_roots[0], Decor.box_mesh(Vector3(1.9, 0.22, 0.55)), base + Vector3(0, 2.35, 0), wood, Vector3(0, door_angle, 0))
	# Le battant, entrouvert vers l'intérieur.
	var leaf := Decor.mesh(floor_roots[0], Decor.box_mesh(Vector3(0.08, 2.1, 1.4)),
			base - Vector3(out.x, 0, out.y) * 0.55 + Vector3(side.x * 0.75, 1.05, side.y * 0.75), wood, Vector3(0, door_angle + 1.1, 0))
	leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## L'escalier en colimaçon, contre le mur : une volée par salle, du nord vers
## l'ouest. On monte au pied de la volée (nord), on arrive à l'ouest.
const STAIR_FROM := -2.9
const STAIR_TO := -1.6

func _build_stairs() -> void:
	var stone := Decor.snow(Color(0.5, 0.49, 0.5), 0.0, 0.1)
	for k in FLOORS - 1:
		var steps := 16
		for i in steps:
			var t := float(i + 1) / steps
			var a := lerpf(STAIR_FROM, STAIR_TO, t)
			var p := at(a, r_in - 0.55, k, t * floor_h - 0.06)
			Decor.mesh(floor_roots[k], Decor.box_mesh(Vector3(1.0, 0.14, 0.42)), p, stone, Vector3(0, a + PI / 2.0, 0))
		# Le pilier central de la volée (le noyau de l'escalier, contre le mur).
		var post := CylinderMesh.new()
		post.top_radius = 0.07
		post.bottom_radius = 0.07
		post.height = floor_h
		Decor.mesh(floor_roots[k], post, at(STAIR_FROM, r_in - 1.1, k, floor_h * 0.5), stone)
		_stair_spot(at(STAIR_FROM, r_in - 1.2, k, 0.8), k, true)
	for k in range(1, FLOORS):
		_stair_spot(at(STAIR_TO, r_in - 1.2, k, 0.8), k, false)


func _stair_spot(pos: Vector3, k: int, up: bool) -> void:
	var it := Interactable.new()
	it.id = "escalier_%d_%s" % [k, "monte" if up else "descend"]
	it.prompt = "Monter l'escalier" if up else "Descendre l'escalier"
	it.position = pos
	floor_roots[k].add_child(it)
	it.activated.connect(func(_n): climb(k, up))
	stairs.append([it, k, up])


## Monter ou descendre d'une salle (fondu au noir, puis on arrive en haut ou
## en bas de la volée).
func climb(k: int, up: bool) -> void:
	if ch.busy:
		return
	var to := k + (1 if up else -1)
	if to < 0 or to >= FLOORS:
		return
	ch.busy = true
	ch.player.can_move = false
	await ch.ui.fade(1.0, 0.35, Color.BLACK)
	var dest := at(STAIR_TO, r_in - 1.4, to, 0.05) if up else at(STAIR_FROM, r_in - 1.45, to, 0.05)
	ch.player.global_position = dest
	ch.player.velocity = Vector3.ZERO
	_update_floor(true)
	ch._snap_camera()
	await get_tree().create_timer(0.15).timeout
	await ch.ui.fade(0.0, 0.45, Color.BLACK)
	ch.busy = false
	ch.player.can_move = true


# ---------------------------------------------------------------- Salles

func _put(k: int, path: String, pos: Vector3, rot := 0.0, scale := 1.0, solid := Vector3.ZERO) -> Node3D:
	var n := Models.spawn(floor_roots[k], path, pos, rot, scale)
	if n == null:
		return null
	Models.snow(n, 0.35)
	if solid != Vector3.ZERO:
		Models.solid_box(floor_roots[k], Vector3(pos.x, pos.y, pos.z), solid, rot)
	return n


## L'entrée : tonneaux, cordages, une lanterne éteinte au pied de l'escalier.
func _build_entree() -> void:
	_put(0, "objets/tonneau.glb", at(1.6, r_in - 0.6, 0), 0.3, 0.9, Vector3(0.7, 1.0, 0.7))
	_put(0, "objets/tonneau.glb", at(2.0, r_in - 0.55, 0), 1.1, 0.85, Vector3(0.7, 1.0, 0.7))
	_put(0, "objets/cordage_enroule.glb", at(2.6, r_in - 0.7, 0), 0.4)
	_put(0, "objets/lanterne.glb", at(STAIR_FROM + 0.45, r_in - 0.5, 0), 0.0, 1.0)
	_put(0, "objets/caisse.glb", at(-2.0, r_in - 0.6, 0), 0.5, 0.8, Vector3(0.8, 0.8, 0.8))


## La salle de vie du gardien du phare : un lit, un petit bureau, un tabouret,
## une étagère, et le journal du phare ouvert sur le bureau.
func _build_salle_de_vie() -> void:
	var k := 1
	_put(k, "maison/lit.glb", at(1.9, r_in - 1.1, k), 1.9 + PI / 2.0, 0.85, Vector3(1.0, 0.8, 2.0))
	_put(k, "maison/bibliotheque.glb", at(2.9, r_in - 0.45, k), 2.9 + PI, 0.75)
	var desk_a := -0.55
	var desk := at(desk_a, r_in - 0.9, k)
	_put(k, "objets/table.glb", desk, desk_a, 0.8, Vector3(1.2, 0.9, 0.8))
	_put(k, "objets/tabouret.glb", at(desk_a, r_in - 1.8, k), 0.3, 0.9)
	_put(k, "maison/pile_livres.glb", desk + Vector3(0.25, 0.72, 0.1), 0.6, 0.5)
	# Le journal ouvert (en code) : deux pages claires, une écriture serrée.
	var page := Decor.flat(Color(0.86, 0.82, 0.72), 0.95)
	var ink := Decor.flat(Color(0.15, 0.16, 0.22), 0.9)
	var book := Node3D.new()
	book.position = desk + Vector3(-0.15, 0.74, 0.0)
	book.rotation.y = desk_a
	floor_roots[k].add_child(book)
	for s in [-1.0, 1.0]:
		Decor.mesh(book, Decor.box_mesh(Vector3(0.22, 0.02, 0.3)), Vector3(s * 0.115, 0.0, 0), page, Vector3(0, 0, s * 0.06), Vector3.ONE, false)
		for line in 6:
			Decor.mesh(book, Decor.box_mesh(Vector3(0.16, 0.005, 0.008)), Vector3(s * 0.115, 0.015 + 0.004 * s, -0.1 + line * 0.04), ink,
					Vector3(0, 0, s * 0.06), Vector3.ONE, false)
	journal_spot = Interactable.new()
	journal_spot.id = "journal"
	journal_spot.prompt = "Lire le journal du phare"
	journal_spot.position = desk + Vector3(0, 0.8, 0)
	floor_roots[k].add_child(journal_spot)
	journal_spot.activated.connect(_on_journal)


## Le sommet : la lampe au centre, la cloche de brume, et le gardien du phare
## figé en train de nettoyer la vitre de la lampe, tourné vers le sud.
func _build_sommet() -> void:
	var k := FLOORS - 1
	var iron := Decor.flat(Color(0.22, 0.24, 0.28), 0.5)
	var brass := Decor.flat(Color(0.55, 0.46, 0.28), 0.45)
	# La lampe : un socle, une grande lanterne à vitres.
	var base := CylinderMesh.new()
	base.top_radius = 0.45
	base.bottom_radius = 0.55
	base.height = 0.8
	Decor.mesh(floor_roots[k], base, center + Vector3(0, floor_y(k) + 0.4, 0), _stone2)
	Models.solid(floor_roots[k], center + Vector3(0, floor_y(k), 0), 0.7, 2.5)
	_lamp_glass = StandardMaterial3D.new()
	_lamp_glass.albedo_color = Color(0.75, 0.85, 0.95, 0.35)
	_lamp_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lamp_glass.emission_enabled = true
	_lamp_glass.emission = Color(0.55, 0.8, 1.0)
	_lamp_glass.emission_energy_multiplier = 0.0
	var glass := CylinderMesh.new()
	glass.top_radius = 0.42
	glass.bottom_radius = 0.42
	glass.height = 1.0
	glass.radial_segments = 8
	Decor.mesh(floor_roots[k], glass, center + Vector3(0, floor_y(k) + 1.3, 0), _lamp_glass, Vector3.ZERO, Vector3.ONE, false)
	for i in 8:
		var a := i * TAU / 8.0
		Decor.mesh(floor_roots[k], Decor.box_mesh(Vector3(0.04, 1.05, 0.04)), center + Vector3(sin(a) * 0.43, floor_y(k) + 1.3, cos(a) * 0.43), brass)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.08
	cap.bottom_radius = 0.5
	cap.height = 0.35
	Decor.mesh(floor_roots[k], cap, center + Vector3(0, floor_y(k) + 1.98, 0), brass)
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = Color(0.55, 0.8, 1.0)
	_lamp_light.light_energy = 0.0
	_lamp_light.omni_range = 9.0
	_lamp_light.position = center + Vector3(0, floor_y(k) + 1.3, 0)
	floor_roots[k].add_child(_lamp_light)
	# La lumière qui se voit de loin, depuis la grève et la baie.
	_lamp_far = OmniLight3D.new()
	_lamp_far.light_color = Color(0.6, 0.82, 1.0)
	_lamp_far.light_energy = 0.0
	_lamp_far.omni_range = 30.0
	_lamp_far.omni_attenuation = 1.6
	_lamp_far.shadow_enabled = false
	_lamp_far.position = center + Vector3(0, floor_y(k) + 4.0, 0)
	add_child(_lamp_far)
	_build_beam(center + Vector3(0, floor_y(k) + 1.3, 0))
	lamp_spot = Interactable.new()
	lamp_spot.id = "lampe_phare"
	lamp_spot.prompt = "Donner ta flamme à la lampe"
	lamp_spot.position = center + Vector3(0.6, floor_y(k) + 0.8, 0.6)
	floor_roots[k].add_child(lamp_spot)
	lamp_spot.activated.connect(func(_n): offer_flame())

	# La cloche de brume, sur un support de fer.
	var bell_a := 2.2
	var bp := at(bell_a, r_in - 0.9, k)
	for s in [-1.0, 1.0]:
		var side: Vector3 = Vector3(cos(bell_a), 0, -sin(bell_a)) * 0.55 * s
		Decor.mesh(floor_roots[k], Decor.box_mesh(Vector3(0.08, 1.9, 0.08)), bp + side + Vector3(0, 0.95, 0), iron)
	Decor.mesh(floor_roots[k], Decor.box_mesh(Vector3(1.2, 0.08, 0.08)), bp + Vector3(0, 1.9, 0), iron, Vector3(0, bell_a + PI / 2.0, 0))
	Models.solid(floor_roots[k], bp, 0.5, 2.0)
	bell = Node3D.new()
	bell.position = bp + Vector3(0, 1.85, 0)
	bell.rotation.y = bell_a
	floor_roots[k].add_child(bell)
	var cup := CylinderMesh.new()
	cup.top_radius = 0.2
	cup.bottom_radius = 0.42
	cup.height = 0.6
	cup.radial_segments = 16
	Decor.mesh(bell, cup, Vector3(0, -0.4, 0), Decor.flat(Color(0.42, 0.36, 0.24), 0.4))
	Decor.mesh(bell, Decor.sphere_mesh(0.09, 8, 4), Vector3(0, -0.72, 0), iron)
	Decor.icicles(bell, Vector3(0, -0.7, 0), 0.6, _rng)
	bell_spot = Interactable.new()
	bell_spot.id = "cloche_brume"
	bell_spot.prompt = "Sonner la cloche de brume"
	bell_spot.position = bp + Vector3(0, 0.8, 0) - Vector3(sin(bell_a), 0, cos(bell_a)) * 0.6
	floor_roots[k].add_child(bell_spot)
	bell_spot.activated.connect(func(_n):
		if not ch.busy and not ch.ui.busy:
			bell_started.emit())

	# Le gardien du phare, figé, au nord de la lampe et tourné vers le sud.
	var e: Dictionary = data.get("echo", {})
	if not e.is_empty():
		var d := e.duplicate()
		d["pos"] = [center.x + float(e.get("decalage", [0.0, -1.25])[0]), center.z + float(e.get("decalage", [0.0, -1.25])[1])]
		echo_statue = EchoStatue.new()
		floor_roots[k].add_child(echo_statue)
		echo_statue.setup(ch, d)
		Port.own_meshes(echo_statue)    # le même modèle que d'autres statues (voir port.gd)
		echo_statue.position.y = floor_y(k)
		Models.solid(floor_roots[k], echo_statue.position, 0.4, 2.0)


## Le faisceau de la lampe rallumée : deux longues lueurs qui tournent lentement.
func _build_beam(at_pos: Vector3) -> void:
	_beam = Node3D.new()
	_beam.position = at_pos
	_beam.visible = false
	floor_roots[FLOORS - 1].add_child(_beam)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.35, 0.55, 0.9, 0.16)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for s in [0.0, PI]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.15
		cone.bottom_radius = 2.6
		cone.height = 26.0
		cone.radial_segments = 12
		cone.cap_top = false
		cone.cap_bottom = false
		var mi := Decor.mesh(_beam, cone, Vector3(sin(s) * 13.0, 0, cos(s) * 13.0), m, Vector3(PI / 2.0, s, 0), Vector3.ONE, false)
		mi.rotation = Vector3(PI / 2.0 if s == 0.0 else -PI / 2.0, 0, 0)


# ---------------------------------------------------------------- Lampe

func _light_lamp(instant := false) -> void:
	lamp_on = true
	_beam.visible = true
	if instant:
		_lamp_glass.emission_energy_multiplier = 3.0
		_lamp_light.light_energy = 2.4
		_lamp_far.light_energy = 1.6
		return
	var t := create_tween().set_parallel(true)
	t.tween_property(_lamp_glass, "emission_energy_multiplier", 3.0, 1.2)
	t.tween_property(_lamp_light, "light_energy", 2.4, 1.2)
	t.tween_property(_lamp_far, "light_energy", 1.6, 2.0)


## L'Âme donne sa flamme à la lampe (comme à l'âtre du Gardien) : la lampe
## s'allume, toutes les flammes reviennent, la partie est sauvegardée ici.
func offer_flame() -> void:
	if ch.busy or ch.ui.busy:
		return
	ch.busy = true
	ch.player.can_move = false
	var target := center + Vector3(0, floor_y(FLOORS - 1) + 1.3, 0)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	orb.mesh = sm
	orb.material_override = Decor.glow(Color(0.5, 0.8, 1.0), 4.0)
	add_child(orb)
	var start: Vector3 = ch.player.heart_position()
	orb.global_position = start
	ch.player.set_heart_visible(false)
	flame_orb = orb
	var go := create_tween()
	go.tween_method(func(t: float): orb.global_position = start.lerp(target, t) + Vector3(0, sin(t * PI) * 0.6, 0),
			0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	await go.finished
	orb.visible = false
	ch.sfx.play("phare.lampe")
	var first := not lamp_on
	if first:
		_light_lamp()
		lamp_lit.emit()
	GameState.flags["phare_allume"] = true
	await get_tree().create_timer(0.5).timeout
	while ch.flames < ch.flames_hud.max_flames:
		ch.gain_flame(1)
		await get_tree().create_timer(0.3).timeout
	orb.visible = true
	var home: Vector3 = ch.player.heart_position()
	var back := create_tween()
	back.tween_method(func(t: float): orb.global_position = target.lerp(home, t) + Vector3(0, sin(t * PI) * 0.5, 0),
			0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	await back.finished
	orb.queue_free()
	flame_orb = null
	ch.player.set_heart_visible(true)
	ch.player.heart_pulse()
	# Point de sauvegarde : on reprendra ici, en haut du phare.
	GameState.zone = ZONE
	var spot := top_spot()
	GameState.pos = [snappedf(spot.x, 0.01), snappedf(spot.z, 0.01)]
	GameState.flags["phare_etage"] = FLOORS - 1
	GameState.save()
	if first and not GameState.flags.get("tav_phare_lampe", false):
		GameState.flags["tav_phare_lampe"] = true
		await ch.ui.say("Voix", str(Textes.tav("phare_lampe")), ch.TAV_VOICE)
	ch.busy = false
	ch.player.can_move = true


## Un coup de cloche : elle se balance, givre qui tombe.
func swing_bell() -> void:
	if bell == null:
		return
	var t := create_tween()
	t.tween_property(bell, "rotation:x", 0.45, 0.35).set_trans(Tween.TRANS_SINE)
	t.tween_property(bell, "rotation:x", -0.3, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(bell, "rotation:x", 0.0, 0.8).set_trans(Tween.TRANS_SINE)


func _on_journal(_node) -> void:
	if ch.busy:
		return
	while ch.ui.busy:
		await get_tree().process_frame
	ch.sfx.play("phare.page")
	await ch.read_inscription("journal")


# ---------------------------------------------------------------- Chaque image

func _process(delta: float) -> void:
	if ch == null or ch.player == null:
		return
	_update_floor(false, delta)
	if _beam and _beam.visible:
		_beam.rotation.y += delta * 0.35
	if lamp_on and _lamp_light:
		var t := Time.get_ticks_msec() / 1000.0
		_lamp_light.light_energy = 2.4 + sin(t * 7.0) * 0.2 + sin(t * 17.0) * 0.1


## Quelle salle montrer : au-dessus de l'Âme, rien ; dans sa salle, les murs
## côté caméra sont abaissés ; dehors, la tour entière.
func _update_floor(instant: bool, delta := 0.0) -> void:
	var p: Vector3 = ch.player.global_position
	var f := floor_of(p)
	if f != current_floor:
		current_floor = f
		GameState.flags["phare_etage"] = maxi(f, 0)
		for k in FLOORS:
			(floor_roots[k] as Node3D).visible = f < 0 or k <= f
			(_room_lights[k] as OmniLight3D).light_energy = 1.1 if k == f else 0.0
		for s in stairs:
			(s[0] as Interactable).enabled = s[1] == f
		journal_spot.enabled = f == 1
		lamp_spot.enabled = f == FLOORS - 1
		bell_spot.enabled = f == FLOORS - 1
		if echo_statue:
			echo_statue.interactable.enabled = f == FLOORS - 1
	var want := 1.0 if f >= 0 else 0.0
	_cut_k = want if instant else move_toward(_cut_k, want, delta * 3.0)
	var cam := Vector2(1, 1).normalized()
	for w in _walls:
		var mi: MeshInstance3D = w["mesh"]
		if w.get("roof", false):
			mi.visible = f != FLOORS - 1      # sous le toit, on le retire pour voir la salle
			continue
		var out: Vector2 = w["out"]
		var cut: bool = w["floor"] == f and out.dot(cam) > -0.25
		var k := 1.0 - (0.82 if cut else 0.0) * _cut_k
		if w["floor"] == FLOORS - 1 and float(w["h"]) < 2.0:
			k = 1.0 - (0.5 if cut else 0.0) * _cut_k     # le muret du sommet est déjà bas
		mi.scale.y = maxf(0.05, k)
		mi.position.y = float(w.get("y0", 0.0)) + float(w["h"]) * mi.scale.y * 0.5
	for w in _windows:
		var o: Vector2 = w["out"]
		(w["mesh"] as MeshInstance3D).visible = not (w["floor"] == f and o.dot(cam) > -0.25 and _cut_k > 0.3)
