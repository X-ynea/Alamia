class_name Epaves
extends Node3D
## Étape 2 : le cimetière d'épaves. Une barrière de barques prises dans la
## glace barre la côte ; un seul passage, gardé par le bloc à griffes.
## Des boules de neige roulent entre les épaves. La statue d'une pêcheuse
## garde un écho de la dernière nuit.

const ZONE := "epaves"

var ch: Node                    # le chapitre (chapitre1.gd)
var data: Dictionary            # data/rivage.json → « epaves »
var bloc: BlocGriffes
var boules: Array = []
var echo: Interactable
var echo_statue: EchoStatue
var rongeur: Rongeur            # le rongeur de la banquise, devenu compagnon

var _trail: Array = []          # derniers pas de l'Âme (le rongeur la suit)
var _rng := RandomNumberGenerator.new()


func setup(chapter: Node, companion: Rongeur) -> void:
	ch = chapter
	rongeur = companion
	data = Textes.rivage().get("epaves", {})
	_rng.seed = 2202
	_build_barrier()
	_build_decor()

	var b: Dictionary = data.get("bloc", {})
	bloc = BlocGriffes.new()
	bloc.detection = float(b.get("detection", 3.4))
	bloc.reach = float(b.get("portee", 2.7))
	bloc.windup_time = float(b.get("preparation", 0.7))
	bloc.recover_time = float(b.get("recuperation", 2.4))
	bloc.position = _v(b.get("pos", [-5, 46]))
	bloc.targets = _bloc_targets
	bloc.player = ch.player
	add_child(bloc)
	bloc.struck.connect(_on_struck)
	bloc.winding.connect(_on_winding)

	for d in data.get("boules", []):
		var boule := BouleNeige.new()
		boule.from = _v(d["de"])
		boule.to = _v(d["a"])
		boule.speed = float(d.get("vitesse", 3.0))
		boule.pause = float(d.get("pause", 1.0))
		boule.curve = float(d.get("courbe", 1.0))
		boule.target = _boule_target
		add_child(boule)
		boules.append(boule)

	_build_echo()


func _v(p: Array) -> Vector3:
	return Vector3(p[0], 0.0, p[1])


## Ce que le bloc peut sentir : l'Âme (si elle est là) et les boules qui roulent.
func _bloc_targets() -> Array:
	var list: Array = []
	if _player_here():
		list.append(ch.player.global_position)
	for b in boules:
		if b.active():
			list.append(b.global_position)
	return list


## Ce que les boules poursuivent : l'Âme, quand elle est dans le cimetière.
func _boule_target() -> Variant:
	return ch.player.global_position if _player_here() else null


func _player_here() -> bool:
	return ch.zone_id == ZONE and not ch.busy and ch.player.can_move


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Les pieux jaillissent : l'Âme et les boules à portée sont touchées.
func _on_winding() -> void:
	if _player_near():
		ch.sfx.play("epaves.griffes_prepare")


## L'Âme est dans le cimetière (ou tout près) : on entend ses bruits.
func _player_near() -> bool:
	return ch.zone_id == ZONE


func _on_struck(center: Vector3, reach: float) -> void:
	if _player_near():
		ch.sfx.play("epaves.griffes", -1, true)
	for b in boules:
		if b.active() and _flat(b.global_position, center) < reach + b.radius:
			b.burst()
			if _player_near():
				ch.sfx.play("epaves.boule_eclate")
	if _player_here() and _flat(ch.player.global_position, center) < reach:
		_hit("griffes", center)


func _physics_process(delta: float) -> void:
	if ch == null:
		return
	_follow(delta)
	_sounds(delta)
	if not _player_here():
		return
	var p: Vector3 = ch.player.global_position
	for b in boules:
		if b.active() and _flat(b.global_position, p) < b.radius + 0.3:
			var from: Vector3 = b.global_position
			if ch.hurt("boule", from):
				b.burst()           # la boule s'écrase sur l'Âme
				if _player_near():
					ch.sfx.play("epaves.boule_eclate")
				_after_hit()
			return


var _rolls: Dictionary = {}       # boule → son de roulement en boucle
var _creak := 10.0


## Boules qui roulent (plus fort quand elles sont grosses et proches) et bois
## gelé qui craque de temps en temps.
func _sounds(delta: float) -> void:
	var here: bool = _player_near() and not ch.busy
	for b in boules:
		var p: AudioStreamPlayer = _rolls.get(b)
		if here and b.active():
			if p == null:
				p = ch.sfx.loop("epaves.boule_roule")
				_rolls[b] = p
			if p:
				var d := _flat(b.global_position, ch.player.global_position)
				p.volume_db = ch.sfx.base_db("epaves.boule_roule") + linear_to_db(clampf(b.radius, 0.3, 1.0)) - clampf(d - 3.0, 0.0, 30.0) * 0.8
		elif p:
			p.queue_free()
			_rolls.erase(b)
	if here:
		_creak -= delta
		if _creak <= 0.0:
			ch.sfx.play("epaves.bois_craque")
			_creak = ch.sfx.random_delay("epaves.bois_craque", Vector2(8, 20))


func _hit(kind: String, from: Vector3) -> void:
	if ch.hurt(kind, from):
		_after_hit()


## Si l'Âme n'a plus de flammes, on attend la fin de l'échec puis on remet
## le cimetière dans son état de départ.
func _after_hit() -> void:
	if not ch.busy:
		return
	while ch.busy:
		await get_tree().process_frame
	bloc.calm()
	for b in boules:
		b.reset()
	_trail.clear()


## Une fois la banquise traversée, le rongeur suit l'Âme à quelques pas,
## en marchant dans ses traces (il passe donc par où elle est passée).
func _follow(delta: float) -> void:
	if rongeur == null or not GameState.flags.get("banquise_finie", false):
		return
	if not rongeur.at_end() and rongeur.active:
		return
	rongeur.active = false
	var p: Vector3 = ch.player.global_position
	p.y = 0.0
	if ch.busy:
		_trail.clear()
		return
	if _trail.is_empty() or _trail.back().distance_to(p) > 0.3:
		_trail.append(p)
		if _trail.size() > 60:
			_trail.pop_front()
	# Après un échec ou un chargement, il rejoint l'Âme d'un bond.
	if _flat(rongeur.position, p) > 12.0:
		rongeur.position = p + Vector3(0.8, 0, 0.8)
	if _trail.size() > 6 and _flat(rongeur.position, p) > 1.6:
		rongeur.trot_to(_trail[_trail.size() - 6], delta)


# ---------------------------------------------------------------- Écho

func _build_echo() -> void:
	var e: Dictionary = data.get("echo", {})
	if e.is_empty():
		return
	var statue := EchoStatue.new()
	add_child(statue)
	statue.setup(ch, e)
	echo = statue.interactable
	echo_statue = statue


# ---------------------------------------------------------------- Décor

## La barrière : des barques couchées sur le flanc, bout à bout, des
## planches et des mâts brisés. Une boîte invisible empêche de passer ;
## seul le passage reste ouvert.
func _build_barrier() -> void:
	var z := float(data.get("barriere_z", 46))
	var gap: Array = data.get("passage", [-7.4, -2.6])
	var r: Array = ch.zone_data(ZONE)["rect"]
	for seg in [[float(r[0]) - 1.0, float(gap[0])], [float(gap[1]), float(r[2]) + 1.0]]:
		var a: float = seg[0]
		var b: float = seg[1]
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(b - a, 2.0, 1.6)
		col.shape = shape
		body.position = Vector3((a + b) * 0.5, 1.0, z)
		body.add_child(col)
		add_child(body)
		# Les barques, en partant du passage (pour que ses bords soient nets).
		var x := b - 2.1 if a < float(gap[0]) else a + 2.1
		var step := -3.9 if a < float(gap[0]) else 3.9
		while x > a and x < b:
			# Barques de l'autrice, couchées en travers (la collision est la boîte ci-dessus).
			var model: String = ["objets/barque_a.glb", "objets/barque_retournee.glb", "objets/barque_b.glb"][_rng.randi() % 3]
			var roll := (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.2, 0.5)
			var boat := Models.spawn(self, model, Vector3(x, 0.1, z + _rng.randf_range(-0.25, 0.25)),
					PI / 2.0 + _rng.randf_range(-0.12, 0.12), 0.72 if model.ends_with("barque_b.glb") else 1.0)
			if boat:
				boat.rotation.z = roll
			else:
				Decor.boat(self, Vector3(x, 0.0, z + _rng.randf_range(-0.25, 0.25)),
						PI / 2.0 + _rng.randf_range(-0.12, 0.12), _rng.randf() < 0.5, false, roll)
			x += step
	# Poteaux d'amarrage de part et d'autre du passage.
	var post := Decor.flat(Color(0.33, 0.33, 0.38), 0.95)
	for x in gap:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.16
		cyl.bottom_radius = 0.2
		cyl.height = 2.4
		cyl.radial_segments = 7
		Decor.mesh(self, cyl, Vector3(x, 1.2, z), post, Vector3(0, 0, 0.08 * signf(x + 5.0)))
	# Mâts brisés qui dépassent de la barrière.
	for m in [[-19.0, 0.5], [-12.5, -0.4], [4.0, 0.45], [10.5, -0.3]]:
		var mast := CylinderMesh.new()
		mast.top_radius = 0.07
		mast.bottom_radius = 0.11
		mast.height = 3.4
		mast.radial_segments = 6
		Decor.mesh(self, mast, Vector3(m[0], 1.5, z - 0.2), post, Vector3(0.15, 0, m[1]))


func _build_decor() -> void:
	var ice := Decor.snow(Color(0.55, 0.72, 0.88), 1.0, 0.08)
	var snow := Decor.snow(Color(0.66, 0.73, 0.84), 0.0, 0.14, 1.0)
	var post := Decor.flat(Color(0.33, 0.33, 0.38), 0.95)
	# Barques échouées, loin des couloirs des boules et du chemin vers le passage.
	# Modèles de l'autrice : épaves, barques et débris (data : modèle, échelle, rayon d'obstacle).
	var wrecks := [["objets/barque_retournee.glb", 1.0, 1.2], ["objets/barque_b.glb", 1.0, 1.4],
			["epaves/debris.glb", 0.9, 1.1], ["objets/barque_a.glb", 1.0, 1.2],
			["epaves/epave_2.glb", 0.75, 2.4], ["objets/barque_retournee.glb", 1.0, 1.2],
			["epaves/epave_1.glb", 0.8, 1.8], ["epaves/debris.glb", 0.8, 1.0]]
	var spots := [[-20.0, 51.5, 0.3, true, 0.0], [12.8, 56.0, -0.2, false, 0.15],
			[-15.0, 57.6, 1.4, false, -0.2], [8.5, 57.6, 1.7, true, 0.0],
			[-18.5, 41.0, 0.8, false, 0.2], [-12.0, 42.0, -0.3, true, 0.0],
			[6.0, 41.0, 1.2, false, -0.15], [11.5, 43.0, 0.2, true, 0.0]]
	for i in spots.size():
		var b: Array = spots[i]
		var w: Array = wrecks[i]
		var at := Vector3(b[0], 0.1, b[1])
		if Models.spawn(self, w[0], at, b[2], w[1], w[2], 1.6) == null:
			Decor.boat(self, Vector3(b[0], 0.0, b[1]), b[2], b[3], true, b[4])
		# Glace prise autour de la coque.
		for k in 3:
			Decor.chunk(self, Vector3(b[0] + _rng.randf_range(-1.4, 1.4), 0.0, b[1] + _rng.randf_range(-2.0, 2.0)),
					_rng.randf_range(0.3, 0.6), ice, _rng)
	# Planches et caisses éparses.
	for k in 14:
		var p := _free_spot()
		if p == Vector3.INF:
			continue
		if _rng.randf() < 0.6:
			Decor.mesh(self, Decor.box_mesh(Vector3(0.25, 0.06, _rng.randf_range(1.2, 2.4))), p + Vector3(0, 0.15, 0), post,
					Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15)))
		elif Models.spawn(self, "objets/caisse.glb" if _rng.randf() < 0.6 else "objets/caisse_ouverte.glb",
				p + Vector3(0, 0.1, 0), _rng.randf() * TAU, _rng.randf_range(0.9, 1.2)) == null:
			var s := _rng.randf_range(0.5, 0.8)
			Decor.mesh(self, Decor.box_mesh(Vector3(s, s * 0.8, s)), p + Vector3(0, s * 0.35, 0), post,
					Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2)))
			Decor.mesh(self, Decor.sphere_mesh(1.0, 10, 5), p + Vector3(0, s * 0.78, 0), snow, Vector3.ZERO,
					Vector3(s * 0.55, 0.08, s * 0.55))
	# Débris du naufrage : rames, tonneaux, cordages, planches plantées.
	for k in 26:
		var p := _free_spot()
		if p == Vector3.INF:
			continue
		var roll := _rng.randf()
		var rot := _rng.randf() * TAU
		var at := p + Vector3(0, 0.1, 0)
		if roll < 0.2:
			Models.spawn(self, "objets/rame.glb", at + Vector3(0, 0.03, 0), rot)
		elif roll < 0.4:
			Models.spawn(self, "objets/tonneau.glb", at, rot, _rng.randf_range(0.85, 1.1))
		elif roll < 0.55:
			Models.spawn(self, "objets/cordage_enroule.glb", at + Vector3(0, 0.08, 0), rot, 1.5)
		elif roll < 0.75:
			Models.spawn(self, "deco/planche.glb", at, rot)
		elif roll < 0.88:
			Models.spawn(self, "deco/buche.glb", at, rot, _rng.randf_range(0.7, 1.0))
		else:
			Models.spawn(self, "deco/branche_epineuse.glb", at, rot, _rng.randf_range(0.7, 1.0))
	# Rochers enneigés et herbes sèches prises dans le givre.
	for k in 22:
		var p := _free_spot()
		if p == Vector3.INF:
			continue
		if _rng.randf() < 0.4:
			Models.spawn(self, "rochers/rochers_%d.glb" % _rng.randi_range(1, 4), p + Vector3(0, 0.1, 0),
					_rng.randf() * TAU, _rng.randf_range(0.5, 0.9))
			if _rng.randf() < 0.4:
				Models.spawn(self, "vegetation/herbe_%d.glb" % _rng.randi_range(1, 5),
						p + Vector3(_rng.randf_range(-0.8, 0.8), 0.1, _rng.randf_range(-0.8, 0.8)), _rng.randf() * TAU, 0.8)
		else:
			for t in _rng.randi_range(1, 3):
				Decor.tuft(self, p + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)), _rng, _rng.randf_range(1.0, 1.6))
	# Congères et éclats de glace.
	for k in 18:
		var p := _free_spot()
		if p == Vector3.INF:
			continue
		if _rng.randf() < 0.55:
			Decor.drift(self, p, _rng.randf_range(0.7, 1.5), snow, _rng)
		else:
			Decor.chunk(self, p, _rng.randf_range(0.25, 0.5), ice, _rng)


## Un endroit libre pour le décor : pas dans les couloirs des boules, ni sur
## la barrière, ni sur le chemin entre l'arrivée, le passage et le village.
func _free_spot() -> Vector3:
	var r: Array = ch.zone_data(ZONE)["rect"]
	var z0 := float(data.get("barriere_z", 46))
	for attempt in 12:
		var p := Vector3(_rng.randf_range(r[0] + 1.0, r[2] - 1.0), 0.05, _rng.randf_range(r[1] + 1.0, r[3] - 1.0))
		if absf(p.z - z0) < 1.6:
			continue
		var blocked := false
		for d in data.get("boules", []):
			if absf(p.z - float(d["de"][1])) < 1.8:
				blocked = true
		if p.x > -10.0 and p.x < 1.0:
			blocked = true
		var e: Array = data.get("echo", {}).get("pos", [4, 51])
		if Vector2(p.x - e[0], p.z - e[1]).length() < 2.5:
			blocked = true
		if not blocked:
			return p
	return Vector3.INF
