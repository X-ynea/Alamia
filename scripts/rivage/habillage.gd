class_name Habillage
extends Node3D
## Habillage du Rivage avec les modèles 3D de l'autrice : maisons du village,
## foule figée sur la route du nord, objets du village et du port, le Nœud et
## sa glace, les arbres, et le crabe de glace de la baie.
## Tout est placé depuis data/habillage.json.

var ch: Node
var crab: Node3D
var gardien_murmur: AudioStreamPlayer3D
var obstacles: Array = []            # [centre (Vector2), rayon] : ce que le golem contourne
var ruins: Array = []
var lueurs: Array = []               # petites flammes bleues cachées
var _crab_home := Vector3.ZERO
var _crab_side := Vector3.RIGHT
var _crab_sway := 1.2
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(chapter: Node) -> void:
	ch = chapter
	_rng.seed = 8080
	var d := Textes.load_json("res://data/habillage.json")
	for h in d.get("maisons", []):
		var p: Array = h["pos"]
		var pos := Vector3(p[0], 0.1, p[1])
		var rot := deg_to_rad(float(h.get("rot", 0)))
		var cells := int(h.get("modules", 2))
		Models.house(self, pos, rot, cells)
	for s in d.get("statues", []):
		var p: Array = s["pos"]
		var pos := Vector3(p[0], 0.1, p[1])
		# Les modèles de statue regardent vers +Z (le sud) : on les retourne pour
		# que « rot » = 0 les fasse regarder vers le nord.
		var rot := deg_to_rad(float(s.get("rot", 0))) + PI
		var st: Node3D
		if s.has("echo"):
			# Statue d'écho : on la touche pour entendre sa phrase.
			var echo := EchoStatue.new()
			add_child(echo)
			echo.setup(ch, {"id": s["echo"], "pos": [p[0], p[1]], "rot": rot, "modele": s["modele"]})
			echo.position.y = 0.1
			ch.echos[echo.id] = echo
			Models.solid(self, pos, 0.45, 2.0)
			if s["echo"] == "gardien":
				_gardien_traces(pos, d.get("_golem_home", null))
			st = echo._figure
		else:
			st = Models.clean_statue(Models.spawn(self, str(s["modele"]), pos, rot, float(s.get("echelle", 1.0)), 0.45, 2.0))
		obstacles.append([Vector2(p[0], p[1]), 0.5])
		if st and s.has("objet"):
			# L'objet tenu (rame, harpon) : posé contre la statue.
			var o := Models.spawn(st, str(s["objet"]), Vector3(0.35, 0.9, -0.1), 0.0)
			if o:
				o.rotation = Vector3(-1.2, 0.3, 0.0)
	for o in d.get("objets", []):
		var p: Array = o["pos"]
		var pos := Vector3(p[0], 0.1 + float(o.get("y", 0.0)), p[1])
		var n := Models.spawn(self, str(o["modele"]), pos, deg_to_rad(float(o.get("rot", 0))),
				float(o.get("echelle", 1.0)), float(o.get("rayon", 0.0)), 2.5)
		var path := str(o["modele"])
		if n and not (path.begins_with("glace/") or path.begins_with("personnages/")):
			Models.snow(n, float(o.get("neige", 1.0)))
		if n and o.has("lumiere"):
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.6, 0.3)
			l.light_energy = float(o["lumiere"])
			l.omni_range = 4.0
			l.position = Vector3(0, 0.6, 0)
			n.add_child(l)
	for r in d.get("ruines", []):
		_ruin(r)
	for l in d.get("limites", []):
		_limit(l)
	for g in d.get("passages", []):
		_passage(g)
	for l in d.get("lueurs", []):
		var lu := Lueur.new()
		add_child(lu)
		lu.setup(ch, l)
		lueurs.append(lu)
	for a in d.get("arbres", []):
		var pos := Vector3(a[0], 0.1, a[1])
		Models.spawn(self, "vegetation/arbre_%d.glb" % _rng.randi_range(1, 3), pos, _rng.randf() * TAU,
				_rng.randf_range(0.8, 1.0), 0.45, 3.0)
	var c: Dictionary = d.get("crabe", {})
	if not c.is_empty():
		var p: Array = c["pos"]
		_crab_home = Vector3(p[0], 0.1, p[1])
		var look: Array = c.get("regard", [0, 1])
		var dir := Vector3(look[0], 0, look[1]).normalized()
		_crab_side = Vector3(dir.z, 0, -dir.x)
		_crab_sway = float(c.get("balancement", 1.2))
		crab = Models.spawn(self, str(c["modele"]), _crab_home, Models.facing(dir), 1.0)
		Models.solid(self, _crab_home, 1.4, 1.2)


## Le corps du Gardien, poitrine ouverte : de grandes empreintes de givre
## partent de son socle vers l'endroit où erre le golem (les plus proches
## nettes, les plus lointaines effacées sous la neige), et un murmure très bas.
func _gardien_traces(from: Vector3, _unused) -> void:
	var g: Array = Textes.rivage().get("gardien_corrompu", {}).get("pos", [-22, 21])
	var to := Vector3(g[0], 0.1, g[1])
	var dir := (to - from)
	dir.y = 0.0
	var length := dir.length()
	dir = dir.normalized()
	var side := Vector3(dir.z, 0, -dir.x)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/givre_pas.gdshader")
	var n := 11
	for k in n:
		var t := 1.6 + k * minf(1.5, (length - 3.0) / n)
		var p := from + dir * t + side * (0.75 if k % 2 == 0 else -0.75)
		var q := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.1, 1.4)
		q.mesh = quad
		q.material_override = mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		q.position = Vector3(p.x, 0.118, p.z)
		q.rotation = Vector3(-PI / 2.0, atan2(dir.x, dir.z) + _rng.randf_range(-0.15, 0.15), 0)
		q.set_instance_shader_parameter("amount", lerpf(0.95, 0.12, float(k) / (n - 1)))
	# Murmure à peine audible tout près de la statue.
	if ResourceLoader.exists("res://assets/audio/rivage/murmure_ames.ogg"):
		var stream := (load("res://assets/audio/rivage/murmure_ames.ogg") as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		stream.loop = true
		var a := AudioStreamPlayer3D.new()
		a.stream = stream
		a.volume_db = -14.0
		a.max_distance = 3.5
		a.unit_size = 1.5
		a.bus = &"Voix"
		add_child(a)
		a.position = from + Vector3(0, 1.2, 0)
		a.play()
		gardien_murmur = a


## Une maison en ruine, givrée : collision en boîte, ombre, neige sur le dessus.
const RUIN_SIZES := {"ruines/ruine_cabane.glb": Vector2(4.35, 5.0), "ruines/ruine_maison.glb": Vector2(6.0, 5.57)}


func _ruin(r: Dictionary) -> void:
	var p: Array = r["pos"]
	var pos := Vector3(p[0], 0.1, p[1])
	var rot := deg_to_rad(float(r.get("rot", 0)))
	var sc := float(r.get("echelle", 1.0))
	var path := str(r["modele"])
	var n := Models.snow(Models.spawn(self, path, pos, rot, sc), float(r.get("neige", 1.0)))
	if n == null:
		return
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var size: Vector2 = RUIN_SIZES.get(path, Vector2(4, 4)) * sc
	Models.solid_box(self, pos, Vector3(size.x * 0.9, 2.6, size.y * 0.9), rot)
	obstacles.append([Vector2(p[0], p[1]), maxf(size.x, size.y) * 0.45])
	ruins.append(n)


## Un bord du village, de « de » à « a » [x, z] :
## - « barques » : barques couchées en travers, congères entre elles ;
## - « filets » : filets gelés tendus entre des bittes d'amarrage ;
## - « congeres » : hautes congères et blocs de glace.
## Une boîte invisible empêche de passer.
func _limit(l: Dictionary) -> void:
	var a2: Array = l["de"]
	var b2: Array = l["a"]
	var a := Vector2(a2[0], a2[1])
	var b := Vector2(b2[0], b2[1])
	var kind := str(l.get("type", "congeres"))
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var rot := -atan2(dir.y, dir.x)          # rotation y qui couche l'axe x le long du bord
	var snow := Decor.snow(Color(0.8, 0.85, 0.93), 0.0, 0.12, 1.0)
	if kind == "filets":
		ch._build_net(a, b)
		var n := maxi(1, int(length / 3.2))
		for k in n + 1:
			var q := a.lerp(b, float(k) / n)
			Models.snow(Models.spawn(self, "objets/bitte_amarrage.glb", Vector3(q.x, 0.1, q.y) + Vector3(dir.y, 0, -dir.x) * 0.35,
					_rng.randf() * TAU, _rng.randf_range(1.2, 1.5)), 1.4)
		return
	var mid := (a + b) * 0.5
	Models.solid_box(self, Vector3(mid.x, 0.1, mid.y), Vector3(length + 0.4, 2.2, 1.6), rot)
	var x := 1.6
	var k := 0
	while x < length - 1.0:
		var q := a + dir * x
		var at := Vector3(q.x, 0.1, q.y)
		if kind == "barques" and k % 2 == 0:
			var model: String = ["objets/barque_a.glb", "objets/barque_retournee.glb", "objets/barque_b.glb"][_rng.randi() % 3]
			var boat := Models.snow(Models.spawn(self, model, at, rot + PI / 2.0 + _rng.randf_range(-0.15, 0.15),
					0.72 if model.ends_with("barque_b.glb") else 1.0))
			if boat:
				boat.rotation.z = (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.2, 0.5)
			x += 3.9
		elif _rng.randf() < 0.45:
			var ice := Models.spawn(self, "glace/bloc_glace_1.glb", at, _rng.randf() * TAU, _rng.randf_range(0.8, 1.15))
			Decor.drift(self, at + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.4, 0.4)), 1.0, snow, _rng)
			if ice == null:
				Decor.drift(self, at, 1.8, snow, _rng)
			x += 1.9
		else:
			Decor.drift(self, at, _rng.randf_range(1.6, 2.3), snow, _rng)
			x += 1.7
		k += 1


## Un passage : deux poteaux de part et d'autre (le nom du lieu s'affiche en entrant).
func _passage(g: Dictionary) -> void:
	for side in ["gauche", "droite"]:
		var p: Array = g[side]
		Models.snow(Models.spawn(self, "deco/poteau_fer.glb", Vector3(p[0], 0.1, p[1]), _rng.randf_range(-0.2, 0.2), 1.15, 0.35, 2.5), 1.2)


## Quelques herbes et buissons au pied (avec parcimonie : le Rivage est gelé).
func _plants_around(center: Vector3, radius: float) -> void:
	for k in _rng.randi_range(1, 3):
		var a := _rng.randf() * TAU
		var p := center + Vector3(cos(a), 0, sin(a)) * radius * _rng.randf_range(0.9, 1.2)
		if not ch.is_walkable(p):
			continue
		var m := "vegetation/buisson_%d.glb" % _rng.randi_range(1, 2) if _rng.randf() < 0.3 \
				else "vegetation/herbe_%d.glb" % _rng.randi_range(1, 5)
		Models.spawn(self, m, p, _rng.randf() * TAU, _rng.randf_range(0.7, 1.0))


## Le crabe respire, se balance un peu et glisse de côté, lentement.
func _process(delta: float) -> void:
	if crab == null:
		return
	_t += delta
	var breathe := 1.0 + sin(_t * 1.3) * 0.025
	crab.scale = Vector3(1.0, breathe, 1.0)
	crab.position = _crab_home + _crab_side * sin(_t * 0.35) * _crab_sway
	crab.rotation.z = sin(_t * 0.7) * 0.03
