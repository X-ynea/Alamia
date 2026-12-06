class_name Sfx
extends Node
## Bruitages du chapitre, réglés dans data/sons.json (fichiers, volume, boucle…).
## Une clé désigne un son : « banquise.rongeur », « epaves.griffes », « tav.fredonne ».

var data: Dictionary = {}
var _cache: Dictionary = {}       # chemin → AudioStream
var _turn: Dictionary = {}        # clé → prochain fichier (sons qu'on alterne)
var _rng := RandomNumberGenerator.new()
var muted := false                # tests : on peut tout couper
var played: Array = []            # dernières clés jouées (tests)


func _ready() -> void:
	_rng.randomize()
	data = Textes.load_json("res://data/sons.json")
	_make_buses()


## Bus d'effets : « Lointain » (son étouffé et réverbéré, comme venu de loin)
## et « Echo » (réverbération des échos de statues). Choisis dans sons.json → « bus ».
static func _make_buses() -> void:
	if AudioServer.get_bus_index("Lointain") < 0:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, "Lointain")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 1500.0
		AudioServer.add_bus_effect(i, lp)
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.5
		rv.damping = 0.7
		rv.wet = 0.22
		rv.dry = 0.8
		AudioServer.add_bus_effect(i, rv)
		AudioServer.set_bus_send(i, "Voix" if AudioServer.get_bus_index("Voix") >= 0 else "Master")
	if AudioServer.get_bus_index("Echo") < 0:
		var j := AudioServer.bus_count
		AudioServer.add_bus(j)
		AudioServer.set_bus_name(j, "Echo")
		var rv2 := AudioEffectReverb.new()
		rv2.room_size = 0.7
		rv2.damping = 0.4
		rv2.wet = 0.4
		rv2.dry = 0.8
		AudioServer.add_bus_effect(j, rv2)
		AudioServer.set_bus_send(j, "Voix" if AudioServer.get_bus_index("Voix") >= 0 else "Master")


func _bus_for(e: Dictionary, key := "") -> StringName:
	var b := str(e.get("bus", ""))
	if b == "lointain":
		return &"Lointain"
	if b == "echo":
		return &"Echo"
	# Voix et murmures (Tav, âmes, l'enfant) : leur propre réglage de volume.
	if key.begins_with("tav.") or key.begins_with("ames.") or key == "village.enfant_appel":
		return &"Voix"
	return &"Effets"


## Coupe net tous les sons en cours d'une clé (ex. les craquements quand la glace cède).
func stop_key(key: String) -> void:
	for c in get_children():
		if c.has_meta("key") and c.get_meta("key") == key:
			c.stop()
			c.queue_free()


## Un son de cette clé est-il en train de jouer ?
func is_playing(key: String) -> bool:
	for c in get_children():
		if c.has_meta("key") and c.get_meta("key") == key and c.playing:
			return true
	return false


## Arrête une boucle en fondu.
func fade_out(p: AudioStreamPlayer, time := 1.0) -> void:
	if p == null or not is_instance_valid(p):
		return
	var t := create_tween()
	t.tween_property(p, "volume_db", -60.0, time)
	t.tween_callback(p.queue_free)


func entry(key: String) -> Dictionary:
	var d = data
	for part in key.split("."):
		if not (d is Dictionary) or not d.has(part):
			return {}
		d = d[part]
	return d if d is Dictionary else {}


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Joue un son une fois. `index` : quel fichier (sons « progressifs ») ;
## sinon un au hasard, ou chacun son tour avec `alternate`.
## `pitch_jitter` : petite variation de hauteur (0.1 = ±10 %).
func play(key: String, index := -1, alternate := false, pitch_jitter := 0.0, volume_offset := 0.0) -> AudioStreamPlayer:
	var e := entry(key)
	var files: Array = e.get("fichiers", [])
	if files.is_empty():
		return null
	var i := index
	if i < 0:
		if alternate:
			i = int(_turn.get(key, 0)) % files.size()
			_turn[key] = i + 1
		else:
			i = _rng.randi() % files.size()
	var s := _stream(str(files[clampi(i, 0, files.size() - 1)]))
	if s == null:
		return null
	played.append(key)
	if played.size() > 50:
		played.pop_front()
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = float(e.get("volume_db", 0.0)) + volume_offset
	if pitch_jitter > 0.0:
		p.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	if muted:
		p.volume_db = -80.0
	p.bus = _bus_for(e, key)
	p.set_meta("key", key)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	# « duree_max » : on ne garde que le début du son, avec un fondu rapide.
	var cap := float(e.get("duree_max", 0.0))
	if cap > 0.0:
		var t := create_tween()
		t.tween_interval(cap)
		t.tween_property(p, "volume_db", -60.0, 0.25)
		t.tween_callback(p.queue_free)
	return p


static func has_key(s: Sfx, key: String) -> bool:
	return s != null and not s.entry(key).get("fichiers", []).is_empty()


## Joue un son placé dans le monde (plus fort quand on est près).
func play_at(key: String, pos: Vector3, max_distance := 14.0) -> AudioStreamPlayer3D:
	var e := entry(key)
	var files: Array = e.get("fichiers", [])
	if files.is_empty():
		return null
	var s := _stream(str(files[_rng.randi() % files.size()]))
	if s == null:
		return null
	played.append(key)
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = -80.0 if muted else float(e.get("volume_db", 0.0)) + 6.0
	p.max_distance = max_distance
	p.bus = _bus_for(e, key)
	p.unit_size = 4.0
	add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
	return p


## Son en boucle (à arrêter soi-même avec stop_loop).
func loop(key: String) -> AudioStreamPlayer:
	var e := entry(key)
	var files: Array = e.get("fichiers", [])
	if files.is_empty():
		return null
	var s := _stream(str(files[0]))
	if s == null:
		return null
	if s is AudioStreamOggVorbis:
		s = s.duplicate()
		s.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = -80.0 if muted else float(e.get("volume_db", 0.0))
	p.bus = _bus_for(e, key)
	p.set_meta("key", key)
	add_child(p)
	p.play()
	return p


func base_db(key: String) -> float:
	return float(entry(key).get("volume_db", 0.0))


## Délai au hasard entre deux lectures (« hasard_s » dans sons.json).
func random_delay(key: String, fallback := Vector2(10, 20)) -> float:
	var h: Array = entry(key).get("hasard_s", [fallback.x, fallback.y])
	return _rng.randf_range(float(h[0]), float(h[1]))


func stop_all() -> void:
	for c in get_children():
		if c is AudioStreamPlayer:
			c.stop()
			c.stream = null
