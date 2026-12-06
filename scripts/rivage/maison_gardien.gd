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
	var x1: float = r[2]
	var zc := (float(r[1]) + float(r[3])) * 0.5
	_build_frost(r)
	_build_lectern(Vector3(x0 + 5.2, 0.1, zc + 0.4))
	_build_fresco(Vector3(x0 + 0.22, 0.1, zc), float(r[3]) - float(r[1]))
	# Un peu de glace dans les coins.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040
	for c in [Vector3(x0 + 0.9, 0.1, r[1] + 0.9), Vector3(x0 + 0.9, 0.1, r[3] - 0.9),
			Vector3(x1 - 1.0, 0.1, r[1] + 0.9), Vector3(x1 - 1.0, 0.1, r[3] - 0.9)]:
		Models.spawn(self, ["glace/glace_1.glb", "glace/glace_5.glb", "glace/glace_4_cubes.glb"][rng.randi() % 3],
				c, rng.randf() * TAU, rng.randf_range(0.3, 0.45))


# ---------------------------------------------------------------- Décor

## Givre : stalactites en haut des murs.
func _build_frost(r: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4141
	for k in 14:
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
