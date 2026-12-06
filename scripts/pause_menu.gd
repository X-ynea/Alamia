class_name PauseMenu
extends CanvasLayer
## Menu de pause (touche « pause », Échap par défaut) : reprendre, options,
## retour à l'écran titre. Le jeu est figé tant qu'il est ouvert.

signal quit_to_title

var _panel: VBoxContainer
var _options: OptionsMenu
var _dim: ColorRect
var ch: Node                       # le chapitre (pour sauvegarder)
var _save_btn: Button
var _reason: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.03, 0.06, 0.7)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_panel = VBoxContainer.new()
	_panel.anchor_left = 0.36
	_panel.anchor_right = 0.64
	_panel.anchor_top = 0.3
	_panel.anchor_bottom = 0.7
	_panel.add_theme_constant_override("separation", 16)
	add_child(_panel)
	var title := Label.new()
	title.text = "Pause"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	_panel.add_child(title)
	_button("Reprendre", close)
	_save_btn = _button("Sauvegarder", _save)
	_button("Options", _show_options)
	_button("Retour à l'écran titre", func():
		close()
		quit_to_title.emit())
	_reason = Label.new()
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason.add_theme_font_size_override("font_size", 18)
	_reason.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0, 0.7))
	_panel.add_child(_reason)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(cb)
	_panel.add_child(b)
	return b


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_panel.visible = true
	get_tree().paused = true
	_update_save()
	(_panel.get_child(1) as Button).grab_focus()


func close() -> void:
	if _options:
		_options.queue_free()
		_options = null
	visible = false
	get_tree().paused = false


func _show_options() -> void:
	_panel.visible = false
	_options = OptionsMenu.new()
	add_child(_options)
	_options.closed.connect(func():
		_options.queue_free()
		_options = null
		_panel.visible = true
		(_panel.get_child(3) as Button).grab_focus())


## « Sauvegarder » grisé en plein danger, avec la raison en dessous.
func _update_save() -> void:
	var why: String = ch.save_blocked_reason() if ch else "Impossible ici."
	_save_btn.disabled = why != ""
	_reason.text = why


func _save() -> void:
	if ch and ch.save_here():
		_save_btn.disabled = true
		_reason.text = "Partie sauvegardée."


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _options:
			_options.closed.emit()
		else:
			close()
