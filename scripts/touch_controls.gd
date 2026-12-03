class_name TouchControls
extends CanvasLayer
## Commandes tactiles (téléphone, tablette) : un joystick virtuel à gauche
## pour se déplacer et un bouton à droite pour interagir.
## Elles n'apparaissent que sur un écran tactile, et donnent exactement
## les mêmes ordres que le clavier (actions move_* et interact).

const STICK_RADIUS := 110.0
const BUTTON_RADIUS := 85.0
const BUTTON_MARGIN := 70.0
const DEADZONE := 0.15
const COLOR_BASE := Color(0.08, 0.12, 0.2, 0.28)
const COLOR_KNOB := Color(1, 1, 1, 0.7)
const COLOR_BUTTON := Color(0.15, 0.35, 0.6, 0.45)
const COLOR_BUTTON_DOWN := Color(0.3, 0.6, 0.95, 0.75)

var stick_vector := Vector2.ZERO

var _pad: Control
var _stick_finger := -1
var _stick_center := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _button_finger := -1
var _carnet_finger := -1

const CARNET_RADIUS := 48.0


## Vrai sur un appareil tactile (le test automatique peut le forcer).
static func is_wanted() -> bool:
	return DisplayServer.is_touchscreen_available()


func _ready() -> void:
	layer = 20
	_pad = Control.new()
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_controls)
	add_child(_pad)


func _screen_size() -> Vector2:
	return _pad.get_viewport_rect().size


func _button_center() -> Vector2:
	var s := _screen_size()
	return Vector2(s.x - BUTTON_MARGIN - BUTTON_RADIUS, s.y - BUTTON_MARGIN - BUTTON_RADIUS)


func _carnet_center() -> Vector2:
	var s := _screen_size()
	return Vector2(s.x - BUTTON_MARGIN - CARNET_RADIUS, BUTTON_MARGIN + CARNET_RADIUS)


func _stick_rest() -> Vector2:
	var s := _screen_size()
	return Vector2(BUTTON_MARGIN + STICK_RADIUS, s.y - BUTTON_MARGIN - STICK_RADIUS)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _carnet_finger == -1 and touch.position.distance_to(_carnet_center()) < CARNET_RADIUS * 1.4:
				_carnet_finger = touch.index
				_send_action("carnet", true)
			elif _button_finger == -1 and touch.position.distance_to(_button_center()) < BUTTON_RADIUS * 1.4:
				_button_finger = touch.index
				_send_interact(true)
			elif _stick_finger == -1 and touch.position.x < _screen_size().x * 0.5:
				_stick_finger = touch.index
				_stick_center = touch.position
				_move_stick(touch.position)
			else:
				return
		else:
			if touch.index == _carnet_finger:
				_carnet_finger = -1
				_send_action("carnet", false)
			elif touch.index == _button_finger:
				_button_finger = -1
				_send_interact(false)
			elif touch.index == _stick_finger:
				_stick_finger = -1
				_move_stick(_stick_center)
			else:
				return
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _stick_finger:
			_move_stick(drag.position)
			get_viewport().set_input_as_handled()


func _move_stick(pos: Vector2) -> void:
	var offset := (pos - _stick_center).limit_length(STICK_RADIUS)
	_stick_pos = _stick_center + offset
	stick_vector = offset / STICK_RADIUS
	if stick_vector.length() < DEADZONE:
		stick_vector = Vector2.ZERO
	_set_action("move_left", -stick_vector.x)
	_set_action("move_right", stick_vector.x)
	_set_action("move_up", -stick_vector.y)
	_set_action("move_down", stick_vector.y)
	_pad.queue_redraw()


func _set_action(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _send_interact(pressed: bool) -> void:
	_send_action("interact", pressed)


func _send_action(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)
	_pad.queue_redraw()


func _draw_controls() -> void:
	var center := _stick_center if _stick_finger != -1 else _stick_rest()
	var knob := _stick_pos if _stick_finger != -1 else center
	_pad.draw_circle(center, STICK_RADIUS, COLOR_BASE)
	_pad.draw_arc(center, STICK_RADIUS, 0.0, TAU, 48, COLOR_KNOB, 3.0, true)
	_pad.draw_circle(knob, STICK_RADIUS * 0.42, COLOR_KNOB)

	var b := _button_center()
	_pad.draw_circle(b, BUTTON_RADIUS, COLOR_BUTTON_DOWN if _button_finger != -1 else COLOR_BUTTON)
	_pad.draw_arc(b, BUTTON_RADIUS, 0.0, TAU, 48, COLOR_KNOB, 3.0, true)
	var c := _carnet_center()
	_pad.draw_circle(c, CARNET_RADIUS, COLOR_BUTTON_DOWN if _carnet_finger != -1 else COLOR_BUTTON)
	_pad.draw_arc(c, CARNET_RADIUS, 0.0, TAU, 40, COLOR_KNOB, 3.0, true)
	var font := ThemeDB.fallback_font
	var cw := font.get_string_size("Carnet", HORIZONTAL_ALIGNMENT_CENTER, -1, 20).x
	_pad.draw_string(font, c + Vector2(-cw * 0.5, 7), "Carnet", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	var label := "E"
	var size := 44
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
	_pad.draw_string(font, b + Vector2(-w * 0.5, size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)
