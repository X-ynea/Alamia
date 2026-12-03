extends Control
## Écran titre : nouvelle partie, continuer (si une sauvegarde existe), quitter.

const CHAPTER_SCENE := "res://scenes/chapitre1.tscn"

var _continue: Button
var _music: AudioStreamPlayer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.1, 0.15)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.anchor_left = 0.3
	box.anchor_right = 0.7
	box.anchor_top = 0.2
	box.anchor_bottom = 0.85
	box.add_theme_constant_override("separation", 18)
	add_child(box)

	var title := Label.new()
	title.text = "ALAMIA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	box.add_child(title)

	var glyphs := Label.new()
	glyphs.text = "alaMa"
	glyphs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyphs.add_theme_font_override("font", load(Inscriptions.FONT_PATH))
	glyphs.add_theme_font_size_override("font_size", 72)
	glyphs.add_theme_color_override("font_color", Color(0.6, 0.78, 1.0))
	box.add_child(glyphs)

	var sub := Label.new()
	sub.text = Textes.rivage().get("titre", "")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	box.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	box.add_child(spacer)

	_continue = _button(box, "Continuer", _on_continue)
	_continue.visible = GameState.has_save()
	var new_game := _button(box, "Nouvelle partie", _on_new_game)
	if OS.get_name() != "Web":
		_button(box, "Quitter", func(): get_tree().quit())
	(_continue if _continue.visible else new_game).grab_focus()

	var stream := load("res://assets/audio/theme_principal.ogg") as AudioStreamOggVorbis
	stream.loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = -8.0
	add_child(_music)
	_music.play()


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 32)
	b.custom_minimum_size = Vector2(0, 64)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _on_new_game() -> void:
	GameState.reset()
	GameState.delete_save()
	_start()


func _on_continue() -> void:
	if not GameState.load_save():
		GameState.reset()
	_start()


func _start() -> void:
	_music.stop()
	_music.stream = null
	get_tree().change_scene_to_file(CHAPTER_SCENE)
