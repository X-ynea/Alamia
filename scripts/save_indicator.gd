class_name SaveIndicator
extends CanvasLayer
## Indicateur de sauvegarde : le diamant du logo (icon.svg), en bas à droite,
## qui apparaît en fondu, tourne doucement environ 1,5 s puis disparaît.
## Avec un petit texte (« Sauvegarde… », ou « Partie sauvegardée »).

var _gem: Control
var _label: Label
var _root: Control
var _tween: Tween
var shown := 0                    # nombre d'affichages (tests)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.modulate.a = 0.0
	add_child(_root)
	_gem = _Gem.new()
	_gem.custom_minimum_size = Vector2(44, 44)
	_gem.size = Vector2(44, 44)
	_gem.pivot_offset = Vector2(22, 22)
	_gem.anchor_left = 1.0
	_gem.anchor_right = 1.0
	_gem.anchor_top = 1.0
	_gem.anchor_bottom = 1.0
	_gem.offset_left = -70
	_gem.offset_right = -26
	_gem.offset_top = -70
	_gem.offset_bottom = -26
	_root.add_child(_gem)
	_label = Label.new()
	_label.anchor_left = 1.0
	_label.anchor_right = 1.0
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = -420
	_label.offset_right = -82
	_label.offset_top = -62
	_label.offset_bottom = -34
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(0.86, 0.93, 1.0, 0.85))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14, 0.8))
	_label.add_theme_constant_override("outline_size", 5)
	_root.add_child(_label)


func flash(text := "Sauvegarde…") -> void:
	shown += 1
	_label.text = text
	if _tween:
		_tween.kill()
	_gem.rotation = 0.0
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_root, "modulate:a", 1.0, 0.25)
	_tween.tween_property(_gem, "rotation", TAU, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.chain().tween_property(_root, "modulate:a", 0.0, 0.5).set_delay(0.6 if text == "Sauvegarde…" else 1.4)


func is_showing() -> bool:
	return _root.modulate.a > 0.01


## Le diamant du logo : losange bleu clair, facette claire en haut à droite,
## petit cercle bleu au centre (comme icon.svg).
class _Gem:
	extends Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := Vector2(w, h) * 0.5
		var top := Vector2(c.x, h * 0.05)
		var right := Vector2(w * 0.78, c.y)
		var bottom := Vector2(c.x, h * 0.95)
		var left := Vector2(w * 0.22, c.y)
		draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), Color("#9cc8f0"))
		draw_colored_polygon(PackedVector2Array([top, right, c]), Color("#d6ecff"))
		draw_circle(c, w * 0.07, Color("#5ab4ff"))
		draw_polyline(PackedVector2Array([top, right, bottom, left, top]), Color(0.05, 0.1, 0.18, 0.5), 1.5, true)
