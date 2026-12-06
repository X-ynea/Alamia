class_name MaisonGardien
extends Node3D
## Étape 4 : la maison du Gardien de la Vertu, à l'ouest du village (on y
## entre par la porte, côté est). Tout est pris dans le givre.
## - Le registre de la Vertu, sur un pupitre de pierre : la liste des Alamiens
##   figés pour une faute. Tav le « lit » : « Ilo, pêcheur. Fidèle. » (le vrai
##   texte : « A parlé à l'étranger »). Dans la marge, le texte caché B.
## - Sur le mur du fond, la fresque des rites du port, à moitié sous la glace :
##   trois images (soleil, vague, emblème de Tav) qu'on devine sans leur ordre.
##   Dans la partie gelée, le texte caché D.
## - Après le registre, Tav : « Ce ne sont que des noms. N'y pense plus. »
## Textes : data/inscriptions.json (registre, fresque, textes_caches B et D),
## data/textes.json → tav.maison_gardien.

const ZONE := "gardien"

var ch: Node
var registre: Interactable
var fresque: Interactable
var _hidden_labels: Array = []      # textes cachés : visibles seulement de près
var figurine: Node3D                # l'objet interdit, caché au pied du lit


func setup(chapter: Node) -> void:
	ch = chapter
	var z: Dictionary = {}
	for s in Textes.rivage().get("sous_zones", []):
		if s["id"] == ZONE:
			z = s
	if z.is_empty():
		return
	var r: Array = z["rect"]
	var x0: float = r[0]
	var zc := (float(r[1]) + float(r[3])) * 0.5
	_build_frost(r)
	_build_lectern(Vector3(x0 + 3.4, 0.1, zc + 0.4))
	_build_fresco(Vector3(x0 + 0.22, 0.1, zc), float(r[3]) - float(r[1]))
	_build_walls(r)
	_build_furniture(r)


# ---------------------------------------------------------------- Décor

## Murs en planches avec fenêtres (modèle « mur_fenetre ») à la place des murs
## provisoires ; les collisions restent celles des murs en code. Les murs nord
## et ouest montrent leur face intérieure à la caméra, les murs sud et est leur
## face extérieure (la caméra regarde depuis le sud-est).
func _build_walls(r: Array) -> void:
	if not Models.exists("maison/mur_fenetre.glb"):
		return
	for m in ch.wall_meshes:
		if m and Vector2(m.global_position.x, m.global_position.z).distance_to(
				Vector2((r[0] + r[2]) * 0.5, (r[1] + r[3]) * 0.5)) < 10.0:
			m.visible = false
	var door_z := 20.0
	var door_w := 2.4
	for z in Textes.rivage().get("sous_zones", []):
		if z["id"] == ZONE:
			door_z = float(z.get("porte", {}).get("centre", door_z))
			door_w = float(z.get("porte", {}).get("largeur", door_w))
	# [début, fin, axe (x : mur nord/sud), coordonnée fixe, rotation]
	var sides := [[r[0], r[2], true, r[1], 0.0], [r[0], r[2], true, r[3], 0.0],
			[r[1], r[3], false, r[0], PI / 2.0], [r[1], r[3], false, r[2], PI / 2.0]]
	for sd in sides:
		var segs: Array = [[sd[0], sd[1]]]
		if not sd[2] and sd[3] == r[2]:
			segs = [[sd[0], door_z - door_w * 0.5], [door_z + door_w * 0.5, sd[1]]]
		for seg in segs:
			var length: float = seg[1] - seg[0]
			var n := maxi(1, int(round(length / 2.0)))
			var w := length / n
			for k in n:
				var t: float = seg[0] + w * (k + 0.5)
				var pos := Vector3(t, 0.1, sd[3]) if sd[2] else Vector3(sd[3], 0.1, t)
				var p := Models.spawn(self, "maison/mur_fenetre.glb", pos, sd[4])
				if p:
					p.scale = Vector3(w / 2.0, 2.3, 1.0)
	# Soubassement en pierre tout autour, à l'extérieur des murs.
	var stone := Decor.flat(Color(0.46, 0.47, 0.5), 0.95)
	var x0: float = r[0]
	var x1: float = r[2]
	var z0: float = r[1]
	var z1: float = r[3]
	for b in [[Vector3((x0 + x1) * 0.5, 0.0, z0 - 0.28), Vector3(x1 - x0 + 1.1, 0.5, 0.45)],
			[Vector3((x0 + x1) * 0.5, 0.0, z1 + 0.28), Vector3(x1 - x0 + 1.1, 0.5, 0.45)],
			[Vector3(x0 - 0.28, 0.0, (z0 + z1) * 0.5), Vector3(0.45, 0.5, z1 - z0 + 0.2)],
			[Vector3(x1 + 0.28, 0.0, (z0 + door_z - door_w * 0.5) * 0.5), Vector3(0.45, 0.5, door_z - door_w * 0.5 - z0)],
			[Vector3(x1 + 0.28, 0.0, (z1 + door_z + door_w * 0.5) * 0.5), Vector3(0.45, 0.5, z1 - door_z - door_w * 0.5)]]:
		Decor.mesh(self, Decor.box_mesh(b[1]), b[0] + Vector3(0, b[1].y * 0.5 - 0.05, 0), stone)
	# Linteau au-dessus de la porte, et la porte restée grande ouverte, rabattue
	# contre le mur extérieur : le Gardien est sorti en hâte.
	var lin := Models.spawn(self, "maison/mur_fenetre.glb", Vector3(r[2], 2.5, door_z), PI / 2.0)
	if lin:
		lin.scale = Vector3(door_w / 2.0, 0.4, 1.0)
	Models.spawn(self, "maison/porte.glb", Vector3(r[2] + 0.2, 0.1, door_z + door_w * 0.5 + 0.6), PI / 2.0)


## L'intérieur, figé à l'instant où le Gardien est sorti affronter la foule.
## Pièce de 8 m sur 8 : porte à l'est, fresque à l'ouest, âtre au sud.
func _build_furniture(r: Array) -> void:
	var x0: float = r[0] + 0.2       # faces intérieures des murs
	var x1: float = r[2] - 0.2
	var z0: float = r[1] + 0.2
	var z1: float = r[3] - 0.2
	_build_floor(r)
	# Mur sud : l'âtre éteint, le tonneau d'eau gelée, l'étagère d'ustensiles.
	_put("maison/atre.glb", Vector3(x0 + 1.4, 0.1, z1 - 0.5), PI, 1.0, Vector3(1.9, 1.5, 1.0))
	var barrel := _put("maison/tonneau_eau.glb", Vector3(x0 + 2.95, 0.1, z1 - 0.4), 0.4, 1.0, Vector3(0.7, 0.8, 0.7))
	if barrel:
		# L'eau du tonneau est gelée : un disque de glace.
		var disc := CylinderMesh.new()
		disc.top_radius = 0.27
		disc.bottom_radius = 0.27
		disc.height = 0.04
		disc.radial_segments = 16
		Decor.mesh(barrel, disc, Vector3(0, 0.66, 0), Decor.flat(Color(0.72, 0.86, 1.0, 0.85), 0.1))
	var shelf := _put("maison/etagere_ustensiles.glb", Vector3(x0 + 4.1, 1.4, z1 - 0.12), PI)
	if shelf:
		Models.snow(shelf, 0.0)
	_put("maison/lampe_suspendue.glb", Vector3(x0 + 3.9, 2.05, z0 + 2.4), 0.3)
	# Mur nord : la bibliothèque, les livres tombés, le lit dans le coin, la porte
	# de placard arrachée posée contre le mur.
	_put("maison/bibliotheque.glb", Vector3(x0 + 1.0, 0.1, z0 + 0.32), 0.0, 1.0, Vector3(1.2, 2.0, 0.6))
	_put("maison/caisse_livres.glb", Vector3(x0 + 2.65, 0.1, z0 + 0.75), 0.0, 1.0, Vector3(1.3, 0.9, 1.0))
	var door := _put("maison/porte_placard.glb", Vector3(x0 + 4.2, 0.1, z0 + 0.2), 0.0)
	if door:
		door.rotation.x = -0.18              # posée contre le mur
	_put("maison/lit.glb", Vector3(x1 - 0.7, 0.1, z0 + 0.97), 0.0, 1.0, Vector3(1.32, 0.9, 1.92))
	figurine = _put("maison/figurine_interdite.glb", Vector3(x1 - 0.2, 0.1, z0 + 2.15), -2.2)
	if figurine:
		figurine.set_meta("objet_interdit", true)    # à inspecter plus tard
	# Coin repas (sud-est) : la table, le repas interrompu, la chaise renversée.
	_put("objets/table.glb", Vector3(x1 - 1.4, 0.1, z1 - 0.75), 0.05, 1.0, Vector3(1.76, 1.0, 1.13))
	_put("maison/plateau_repas.glb", Vector3(x1 - 1.5, 1.09, z1 - 0.75), 0.2)
	_put("maison/banc.glb", Vector3(x1 - 1.3, 0.1, z1 - 1.8), 0.0)
	var chair := _put("maison/chaise.glb", Vector3(x1 - 0.45, 0.45, z1 - 1.95), 1.1)
	if chair:
		chair.rotation.x = -PI / 2.0         # renversée sur le dos, repoussée en hâte
	# Bureau : une pile de registres au pied du pupitre ; une poutre tombée,
	# une chaise brisée.
	_put("maison/pile_livres.glb", Vector3(x0 + 3.9, 0.1, z0 + 4.9), 0.6)
	var beam := _put("maison/poutre_cassee.glb", Vector3(x0 + 5.0, 0.1, z0 + 2.6), 0.9)
	if beam:
		beam.rotation.z = 0.12
	_put("maison/chaise_cassee.glb", Vector3(x0 + 1.9, 0.1, z0 + 2.3), 0.6)


## Le plancher (pièce « Floor_Floor » du kit du village, 4 m × 4 m), avec un
## voile de givre dessus.
func _build_floor(r: Array) -> void:
	var n := Models.kit_part("Floor_Floor")
	if n == null:
		return
	n.free()
	var w: float = r[2] - r[0]
	var d: float = r[3] - r[1]
	var nx := maxi(1, int(ceil(w / 4.0)))
	var nz := maxi(1, int(ceil(d / 4.0)))
	for i in nx:
		for k in nz:
			var p := Models.kit_part("Floor_Floor")
			add_child(p)
			p.scale = Vector3(w / (4.0 * nx), 1.0, d / (4.0 * nz))
			p.position = Vector3(r[0] + (i + 0.5) * w / nx, 0.09, r[1] + (k + 0.5) * d / nz)
			p.rotation.y = PI / 2.0 if (i + k) % 2 == 1 else 0.0
			Models.snow(p, 0.25)


## Pose un meuble avec un peu de givre dessus ; `solid` : taille de l'obstacle.
func _put(path: String, pos: Vector3, rot := 0.0, scale := 1.0, solid := Vector3.ZERO) -> Node3D:
	var n := Models.spawn(self, path, pos, rot, scale)
	if n == null:
		return null
	Models.snow(n, 0.55)
	if solid != Vector3.ZERO:
		Models.solid_box(self, Vector3(pos.x, 0.1, pos.z), solid, rot)
	return n

## Givre : stalactites en haut des murs.
func _build_frost(r: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4141
	for k in 10:
		var side := k % 4
		var t := rng.randf_range(0.1, 0.9)
		var p: Vector3
		var rot := 0.0
		match side:
			0: p = Vector3(lerpf(r[0], r[2], t), 2.9, r[1] + 0.25)
			1: p = Vector3(lerpf(r[0], r[2], t), 2.9, r[3] - 0.25)
			2: p = Vector3(r[0] + 0.25, 2.9, lerpf(r[1], r[3], t)); rot = PI / 2.0
			_: p = Vector3(r[2] - 0.25, 2.9, lerpf(r[1], r[3], t)); rot = PI / 2.0
		if side == 3 and absf(p.z - 20.0) < 1.6:
			continue      # pas devant la porte
		Decor.icicles(self, p, rng.randf_range(0.8, 1.6), rng, rot)


## Pupitre de pierre gelé et registre ouvert.
func _build_lectern(pos: Vector3) -> void:
	var stone := Decor.flat(Color(0.42, 0.42, 0.46), 0.95)
	var ice := Decor.flat(Color(0.7, 0.84, 0.97, 0.75), 0.15)
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = PI / 2.0          # le lecteur se tient côté porte (est)
	add_child(root)
	Decor.mesh(root, Decor.box_mesh(Vector3(0.7, 1.0, 0.5)), Vector3(0, 0.5, 0), stone)
	var top := Decor.mesh(root, Decor.box_mesh(Vector3(0.9, 0.08, 0.7)), Vector3(0, 1.05, 0), stone, Vector3(-0.35, 0, 0))
	# Le livre ouvert : deux pages crème, un peu de givre.
	var page := Decor.flat(Color(0.86, 0.82, 0.72), 0.9)
	Decor.mesh(top, Decor.box_mesh(Vector3(0.36, 0.03, 0.5)), Vector3(-0.19, 0.06, 0), page, Vector3(0, 0, 0.06))
	Decor.mesh(top, Decor.box_mesh(Vector3(0.36, 0.03, 0.5)), Vector3(0.19, 0.06, 0), page, Vector3(0, 0, -0.06))
	Decor.mesh(top, Decor.box_mesh(Vector3(0.8, 0.02, 0.56)), Vector3(0, 0.08, 0), ice)
	Models.snow(root, 0.6)
	# Lignes d'écriture sur les pages (le registre, lu dans la vue rapprochée).
	var ins := Inscriptions.entry("registre")
	var line := _glyph_label(str(ins.get("glyphes", "")), 0.0016, Color(0.2, 0.18, 0.22, 0.9))
	line.position = Vector3(0.19, 0.09, 0.0)
	line.rotation = Vector3(-PI / 2.0, 0, 0)
	top.add_child(line)
	# Texte caché B, griffonné dans la marge (jamais traduit).
	var b := str(Inscriptions.data().get("textes_caches", {}).get("B", {}).get("glyphes", ""))
	var margin := _glyph_label(b, 0.0011, Color(0.32, 0.2, 0.2, 0.0))
	margin.position = Vector3(-0.2, 0.09, 0.0)
	margin.rotation = Vector3(-PI / 2.0, PI / 2.0, 0)
	top.add_child(margin)
	_hidden_labels.append(margin)
	registre = Interactable.new()
	registre.id = "registre"
	registre.prompt = "Lire le registre"
	registre.position = Vector3(0, 0.9, 0)
	root.add_child(registre)
	registre.activated.connect(_on_registre)
	# Une lueur froide sur le livre.
	var l := OmniLight3D.new()
	l.light_color = Color(0.7, 0.85, 1.0)
	l.light_energy = 0.5
	l.omni_range = 2.5
	l.position = Vector3(0, 1.8, 0)
	root.add_child(l)


## Fresque des rites, peinte sur le mur ouest, à moitié prise dans la glace.
func _build_fresco(pos: Vector3, room_depth: float) -> void:
	var w := minf(6.0, room_depth - 2.0)
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = PI / 2.0          # face à l'est (vers la porte)
	add_child(root)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = _fresco_texture()
	paint.roughness = 0.95
	var q := QuadMesh.new()
	q.size = Vector2(w, w * 0.4)
	Decor.mesh(root, q, Vector3(0, 1.55, 0.01), paint)
	# Les trois mots, peints sous les images (on ne sait pas encore les lire).
	var words := str(Inscriptions.entry("fresque").get("glyphes", "tal aR mau")).split(" ")
	for i in words.size():
		var lab := _glyph_label(words[i], 0.006, Color(0.35, 0.22, 0.14, 0.85))
		lab.position = Vector3((i - 1) * w / 3.0, 0.62, 0.02)
		root.add_child(lab)
	# La glace : une couche bleutée et opaque par endroits qui couvre la moitié
	# droite et brouille l'ordre des images.
	var ice := ShaderMaterial.new()
	ice.shader = load("res://shaders/fresque_glace.gdshader")
	var iq := QuadMesh.new()
	iq.size = Vector2(w + 0.4, 2.6)
	Decor.mesh(root, iq, Vector3(0, 1.4, 0.06), ice)
	for k in 5:
		Models.spawn(root, "glace/glace_3_pics.glb" if k % 2 == 0 else "glace/glace_2.glb",
				Vector3(w * 0.1 + k * w * 0.1, 0.0, 0.25), k * 1.3, 0.35 + 0.05 * k)
	# Texte caché D, sous la glace (visible de près seulement, jamais traduit).
	var d := str(Inscriptions.data().get("textes_caches", {}).get("D", {}).get("glyphes", ""))
	var hidden := _glyph_label(d, 0.0035, Color(0.25, 0.4, 0.6, 0.0))
	hidden.position = Vector3(w * 0.28, 2.35, 0.03)
	root.add_child(hidden)
	_hidden_labels.append(hidden)
	fresque = Interactable.new()
	fresque.id = "fresque"
	fresque.prompt = "Regarder la fresque"
	fresque.position = Vector3(0, 1.0, 1.2)
	root.add_child(fresque)
	fresque.activated.connect(_on_fresque)


## Peinture de la fresque : trois panneaux (soleil, vague, emblème de Tav).
func _fresco_texture() -> ImageTexture:
	var W := 600
	var H := 240
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.76, 0.7, 0.6))
	var ochre := Color(0.72, 0.48, 0.2)
	var blue := Color(0.22, 0.38, 0.6)
	var dark := Color(0.3, 0.25, 0.3)
	# Cadres.
	for i in 3:
		var x := i * W / 3
		_rect_outline(img, Rect2i(x + 10, 10, W / 3 - 20, H - 20), Color(0.45, 0.32, 0.22), 3)
	# Soleil (couchant : à moitié sous l'horizon).
	_disc(img, Vector2(W / 6.0, 120), 34, ochre)
	for k in 9:
		var a := PI + PI * k / 8.0
		_line(img, Vector2(W / 6.0, 120) + Vector2(cos(a), sin(a)) * 44, Vector2(W / 6.0, 120) + Vector2(cos(a), sin(a)) * 66, ochre, 4)
	img.fill_rect(Rect2i(14, 122, W / 3 - 28, 104), Color(0.76, 0.7, 0.6))
	_line(img, Vector2(20, 122), Vector2(W / 3 - 20, 122), dark, 2)
	# Vague.
	for row in 3:
		var y := 90 + row * 30
		var prev := Vector2(W / 3.0 + 25, y)
		for s in range(1, 41):
			var x := W / 3.0 + 25 + s * (W / 3.0 - 50) / 40.0
			var p := Vector2(x, y + sin(s * 0.5 + row) * 10)
			_line(img, prev, p, blue, 4)
			prev = p
	# Emblème de Tav : un cercle et une étoile de glace à six branches.
	var c := Vector2(W * 5.0 / 6.0, 115)
	_ring(img, c, 58, dark, 4)
	for k in 6:
		var a := TAU * k / 6.0
		_line(img, c, c + Vector2(cos(a), sin(a)) * 50, blue, 5)
		var m := c + Vector2(cos(a), sin(a)) * 30
		_line(img, m, m + Vector2(cos(a + 0.6), sin(a + 0.6)) * 12, blue, 3)
		_line(img, m, m + Vector2(cos(a - 0.6), sin(a - 0.6)) * 12, blue, 3)
	_disc(img, c, 9, dark)
	# Usure : taches et écaillures.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 260:
		var p := Vector2i(rng.randi_range(0, W - 1), rng.randi_range(0, H - 1))
		var cur := img.get_pixelv(p)
		img.set_pixelv(p, cur.lerp(Color(0.82, 0.78, 0.7), 0.7))
	return ImageTexture.create_from_image(img)


static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if Vector2(x, y).distance_to(c) <= r and x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, col)


static func _ring(img: Image, c: Vector2, r: float, col: Color, width: int) -> void:
	for k in 240:
		var a := TAU * k / 240.0
		_disc(img, c + Vector2(cos(a), sin(a)) * r, width * 0.5, col)


static func _line(img: Image, a: Vector2, b: Vector2, col: Color, width: int) -> void:
	var n := int(a.distance_to(b)) + 1
	for k in n + 1:
		_disc(img, a.lerp(b, float(k) / n), width * 0.5, col)


static func _rect_outline(img: Image, r: Rect2i, col: Color, width: int) -> void:
	img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, width), col)
	img.fill_rect(Rect2i(r.position.x, r.end.y - width, r.size.x, width), col)
	img.fill_rect(Rect2i(r.position.x, r.position.y, width, r.size.y), col)
	img.fill_rect(Rect2i(r.end.x - width, r.position.y, width, r.size.y), col)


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


# ---------------------------------------------------------------- Jeu

## Les textes cachés n'apparaissent que tout près (on doit chercher).
func _process(delta: float) -> void:
	if ch == null or ch.zone_id != ZONE:
		return
	var p: Vector3 = ch.player.global_position
	for l in _hidden_labels:
		var lab: Label3D = l
		var d := Vector2(p.x - lab.global_position.x, p.z - lab.global_position.z).length()
		lab.modulate.a = move_toward(lab.modulate.a, 0.75 if d < 2.2 else 0.0, delta * 1.5)


func _on_registre(_node) -> void:
	if ch.busy or ch.ui.busy:
		return
	await ch.read_inscription("registre")
	if not GameState.flags.get("tav_registre", false):
		GameState.flags["tav_registre"] = true
		var line := str(Textes.data().get("tav", {}).get("maison_gardien", ""))
		if line != "":
			ch.busy = true
			ch.player.can_move = false
			await ch.ui.say("Voix", line, ch.TAV_VOICE)
			ch.busy = false
			ch.player.can_move = true
		GameState.save()


func _on_fresque(_node) -> void:
	if ch.busy or ch.ui.busy:
		return
	await ch.read_inscription("fresque", 0.85,
			"Trois images sous la glace : un soleil, une vague, un emblème. Dans quel ordre ?")
