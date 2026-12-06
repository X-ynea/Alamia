extends Control
## Écran titre : continuer (dernière partie), choisir une partie parmi les
## emplacements de sauvegarde (créer, charger, supprimer), quitter.

const CHAPTER_SCENE := "res://scenes/chapitre1.tscn"

var _continue: Button
var _music: AudioStreamPlayer
var _menu: VBoxContainer
var _slots: VBoxContainer
var _slot_rows: Array = []
var _confirm_delete := -1        # emplacement dont on attend la confirmation
var _credits: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.1, 0.15)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.anchor_left = 0.22
	box.anchor_right = 0.78
	box.anchor_top = 0.12
	box.anchor_bottom = 0.95
	box.add_theme_constant_override("separation", 16)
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
	spacer.custom_minimum_size = Vector2(0, 20)
	box.add_child(spacer)

	# Menu principal.
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 14)
	box.add_child(_menu)
	_continue = _button(_menu, "Continuer", _on_continue)
	_continue.visible = GameState.has_save()
	var parties := _button(_menu, "Parties", _show_slots)
	_button(_menu, "Options", _show_options)
	_button(_menu, "Crédits", _show_credits)
	if OS.get_name() != "Web":
		_button(_menu, "Quitter", func(): get_tree().quit())
	(_continue if _continue.visible else parties).grab_focus()

	# Choix de la partie : un rang par emplacement.
	_slots = VBoxContainer.new()
	_slots.add_theme_constant_override("separation", 12)
	_slots.visible = false
	box.add_child(_slots)
	for n in range(1, GameState.SLOTS + 1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_slots.add_child(row)
		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 24)
		info.add_theme_color_override("font_color", Color(0.85, 0.9, 0.98))
		row.add_child(info)
		var play := _button(row, "", _on_slot_play.bind(n), 26, Vector2(220, 56))
		var del := _button(row, "Supprimer", _on_slot_delete.bind(n), 22, Vector2(170, 56))
		_slot_rows.append({"info": info, "play": play, "del": del})
	_button(_slots, "Retour", _show_menu, 26, Vector2(0, 56))

	# Crédits (data/credits.json).
	_credits = VBoxContainer.new()
	_credits.add_theme_constant_override("separation", 8)
	_credits.visible = false
	box.add_child(_credits)
	# Le bouton Retour d'abord (toujours visible), puis le texte qui défile.
	_button(_credits, "Retour", _show_menu, 26, Vector2(0, 56))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 360)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_credits.add_child(scroll)
	var text := RichTextLabel.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.bbcode_enabled = true
	text.fit_content = true
	text.add_theme_font_size_override("normal_font_size", 20)
	text.add_theme_font_size_override("bold_font_size", 24)
	var bb := ""
	for sec in Textes.load_json("res://data/credits.json").get("sections", []):
		bb += "[b][color=#a9c4ea]%s[/color][/b]\n" % sec.get("titre", "")
		for l in sec.get("lignes", []):
			bb += "%s\n" % l
		bb += "\n"
	text.text = bb
	scroll.add_child(text)
	_refresh_slots()

	var stream := load("res://assets/audio/theme_principal.ogg") as AudioStreamOggVorbis
	stream.loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = -8.0
	_music.bus = &"Musique"
	add_child(_music)
	_music.play()


func _button(parent: Control, text: String, cb: Callable, size := 32, min_size := Vector2(0, 64)) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = min_size
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _refresh_slots() -> void:
	for i in _slot_rows.size():
		var n := i + 1
		var r: Dictionary = _slot_rows[i]
		var info := GameState.slot_info(n)
		if info["existe"]:
			var zone := _zone_name(str(info.get("zone", "")))
			r["info"].text = "Partie %d — %s\n%s" % [n, zone, _date(str(info.get("date", "")))]
			r["play"].text = "Charger"
			r["del"].visible = true
			r["del"].text = "Confirmer ?" if _confirm_delete == n else "Supprimer"
		else:
			r["info"].text = "Partie %d — vide" % n
			r["play"].text = "Nouvelle partie"
			r["del"].visible = false


func _zone_name(id: String) -> String:
	for z in Textes.rivage().get("sous_zones", []):
		if z["id"] == id:
			return str(z["nom"])
	return "Le Rivage"


## « 2026-12-05 14:32:10 » → « 05/12/2026 à 14:32 ».
func _date(s: String) -> String:
	var parts := s.split(" ")
	if parts.size() < 2:
		return s
	var d := parts[0].split("-")
	if d.size() < 3:
		return s
	return "%s/%s/%s à %s" % [d[2], d[1], d[0], parts[1].substr(0, 5)]


func _show_slots() -> void:
	_confirm_delete = -1
	_refresh_slots()
	_menu.visible = false
	_slots.visible = true
	_slot_rows[0]["play"].grab_focus()


var _options: OptionsMenu


func _show_options() -> void:
	_menu.visible = false
	_options = OptionsMenu.new()
	add_child(_options)
	_options.closed.connect(func():
		_options.queue_free()
		_options = null
		_show_menu())


func _show_credits() -> void:
	_menu.visible = false
	_credits.visible = true
	_credits.get_child(0).grab_focus()


func _show_menu() -> void:
	_slots.visible = false
	_credits.visible = false
	_menu.visible = true
	_continue.visible = GameState.has_save()
	(_continue if _continue.visible else _menu.get_child(1)).grab_focus()


## Échap (ou B sur la manette) : retour au menu principal.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _options:
		_options.closed.emit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and not _menu.visible:
		_show_menu()
		get_viewport().set_input_as_handled()


func _on_slot_play(n: int) -> void:
	GameState.use_slot(n)
	if GameState.has_save(n) and GameState.load_save():
		_start()
		return
	GameState.reset()
	_start()


func _on_slot_delete(n: int) -> void:
	if _confirm_delete != n:
		_confirm_delete = n      # premier clic : on demande confirmation
	else:
		GameState.delete_save(n)
		_confirm_delete = -1
	_refresh_slots()


func _on_continue() -> void:
	if not GameState.load_save():
		GameState.reset()
	_start()


func _start() -> void:
	_music.stop()
	_music.stream = null
	get_tree().change_scene_to_file(CHAPTER_SCENE)
