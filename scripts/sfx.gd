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
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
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
