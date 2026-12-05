class_name Murmure
extends Node3D
## Murmure d'une âme figée : quand l'Âme passe tout près, un chuchotement et
## quelques glyphes en langue d'Alamia qui flottent puis s'effacent.
## Jamais traduits (comme les textes cachés). Textes : data/textes.json →
## « murmures » ; placement : data/rivage.json → « murmures ».

var id := ""
var glyphs := ""
var ch: Node
var radius := 4.0
var heard := 0                    # nombre de fois entendu (tests)
var _armed := true


func setup(chapter: Node, d: Dictionary) -> void:
	ch = chapter
	add_to_group("ames")
	id = str(d.get("id", ""))
	var p: Array = d.get("pos", [0, 0])
	position = Vector3(p[0], 0.0, p[1])
	radius = float(d.get("rayon", radius))
	glyphs = str(Textes.data().get("murmures", {}).get(id, {}).get("glyphes", ""))


func _physics_process(_delta: float) -> void:
	if ch == null or glyphs == "" or ch.busy:
		return
	var p: Vector3 = ch.player.global_position
	var d := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	if d < radius and _armed:
		_armed = false
		whisper()
	elif d > radius + 3.0:
		_armed = true


func whisper() -> void:
	heard += 1
	if Sfx.has_key(ch.sfx, "ames.murmure"):
		ch.sfx.play_at("ames.murmure", global_position + Vector3(0, 1.0, 0))
	# Les glyphes, un peu épars, montent doucement et s'effacent.
	var words := glyphs.split(" ", false)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in words.size():
		var l := Label3D.new()
		l.text = words[i]
		l.font = load(Inscriptions.FONT_PATH)
		l.font_size = 64
		l.pixel_size = 0.008
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.modulate = Color(0.75, 0.88, 1.0, 0.0)
		l.outline_modulate = Color(0.1, 0.15, 0.3, 0.0)
		l.outline_size = 8
		var start := Vector3((i - (words.size() - 1) * 0.5) * 0.9 + rng.randf_range(-0.2, 0.2), 1.6 + rng.randf_range(-0.2, 0.3), rng.randf_range(-0.3, 0.3))
		l.position = start
		add_child(l)
		var delay := i * 0.35
		var t := create_tween().set_parallel(true)
		t.tween_property(l, "modulate:a", 0.85, 0.8).set_delay(delay)
		t.tween_property(l, "outline_modulate:a", 0.5, 0.8).set_delay(delay)
		t.tween_property(l, "position", start + Vector3(rng.randf_range(-0.3, 0.3), 0.9, 0), 4.0).set_delay(delay)
		t.chain().tween_property(l, "modulate:a", 0.0, 1.6)
		t.parallel().tween_property(l, "outline_modulate:a", 0.0, 1.6)
		t.chain().tween_callback(l.queue_free)
