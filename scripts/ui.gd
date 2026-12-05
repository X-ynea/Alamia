class_name GameUI
extends CanvasLayer
## Interface : répliques (voix de Tav, personnages des flashs), indication
## d'interaction, messages courts, titres et fondus.

const TEXT_COLOR := Color(0.92, 0.95, 1.0)

var busy := false
## Tests automatiques : les répliques passent toutes seules.
static var auto_advance := false
var _more: Label                  # petit signe « passer » quand une réplique attend

var _dialog: ColorRect
var _speaker: Label
var _text: Label
var _prompt: Label
var _toast: Label
var _title: Label
var _fade: ColorRect
var _skip := false


func _ready() -> void:
	layer = 10

	_dialog = ColorRect.new()
	_dialog.color = Color(0.04, 0.06, 0.1, 0.6)
	_dialog.anchor_left = 0.18
	_dialog.anchor_right = 0.82
	_dialog.anchor_top = 0.76
	_dialog.anchor_bottom = 0.94
	_dialog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialog.visible = false
	add_child(_dialog)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	_dialog.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 22)
	vbox.add_child(_speaker)

	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 26)
	_text.add_theme_color_override("font_color", TEXT_COLOR)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_text)

	_more = Label.new()
	_more.text = "▼"
	_more.add_theme_font_size_override("font_size", 20)
	_more.add_theme_color_override("font_color", Color(0.8, 0.88, 1.0, 0.85))
	_more.anchor_left = 0.97
	_more.anchor_right = 0.99
	_more.anchor_top = 0.78
	_more.anchor_bottom = 0.95
	_more.visible = false
	_dialog.add_child(_more)

	_prompt = _make_label(22, Color(1, 1, 1, 0.9))
	_prompt.anchor_left = 0.0
	_prompt.anchor_right = 1.0
	_prompt.anchor_top = 0.68
	_prompt.anchor_bottom = 0.74
	add_child(_prompt)

	_toast = _make_label(24, Color(0.9, 0.95, 1.0))
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 0.06
	_toast.anchor_bottom = 0.14
	_toast.modulate.a = 0.0
	add_child(_toast)

	_title = _make_label(54, Color(0.95, 0.97, 1.0))
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	add_child(_title)

	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(1, 1, 1, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func _make_label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Affiche une réplique et attend que le joueur la passe (clic, toucher ou
## touche d'interaction). `auto` : elle disparaît seule après un temps de
## lecture (murmures, bribes qu'on entend en passant).
func say(speaker: String, text: String, color := Color(0.75, 0.85, 1.0), auto := false) -> void:
	busy = true
	_skip = false
	_speaker.text = speaker
	_speaker.add_theme_color_override("font_color", color)
	_text.text = text
	_dialog.visible = true
	_dialog.modulate.a = 0.0
	var t_in := create_tween()
	t_in.tween_property(_dialog, "modulate:a", 1.0, 0.3)

	var remaining := 1.8 + text.length() * 0.05
	var shown := 0.0
	while not _skip:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		shown += dt
		remaining -= dt
		if (auto or auto_advance) and remaining <= 0.0:
			break
		# Le petit signe clignote : « clique pour continuer ».
		_more.visible = not auto and shown > 0.4
		_more.modulate.a = 0.45 + 0.45 * sin(shown * 5.0)
	_more.visible = false

	var t_out := create_tween()
	t_out.tween_property(_dialog, "modulate:a", 0.0, 0.3)
	await t_out.finished
	_dialog.visible = false
	busy = false


func _unhandled_input(event: InputEvent) -> void:
	# Passer une réplique : touche d'interaction, clic ou toucher de l'écran.
	var click: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed)
	if _dialog.visible and (click or event.is_action_pressed("interact")):
		_skip = true
		get_viewport().set_input_as_handled()


func show_prompt(text: String) -> void:
	_prompt.text = ("[E]  " + text) if text != "" else ""


func toast(text: String) -> void:
	_toast.text = text
	var t := create_tween()
	t.tween_property(_toast, "modulate:a", 1.0, 0.3)
	t.tween_interval(2.2)
	t.tween_property(_toast, "modulate:a", 0.0, 0.6)


func title(text: String, duration := 2.5) -> void:
	_title.text = text
	var t := create_tween()
	t.tween_property(_title, "modulate:a", 1.0, 0.8)
	t.tween_interval(duration)
	t.tween_property(_title, "modulate:a", 0.0, 0.8)
	await t.finished


## Fondu vers une couleur (alpha 1 = écran couvert, 0 = écran visible).
func fade(to_alpha: float, duration: float, color := Color.WHITE) -> void:
	_fade.color = Color(color.r, color.g, color.b, _fade.color.a)
	var t := create_tween()
	t.tween_property(_fade, "color:a", to_alpha, duration)
	await t.finished


func set_fade_instant(alpha: float, color := Color.WHITE) -> void:
	_fade.color = Color(color.r, color.g, color.b, alpha)
