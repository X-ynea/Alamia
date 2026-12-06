class_name FlamesHUD
extends Control
## Les flammes bleues de l'Âme (sa vie), en haut à gauche de l'écran.

var max_flames := 5
var flames := 5
var _flash := 0.0          # clignotement quand une flamme s'éteint
var _lit := {}             # flamme qui vient de se rallumer → éclat (1 → 0)
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_top = 0.0
	offset_left = 24
	offset_top = 22
	custom_minimum_size = Vector2(40 * 5 + 10, 56)
	size = custom_minimum_size


func set_flames(n: int, hurt := false, relit := false) -> void:
	var before := flames
	flames = clampi(n, 0, max_flames)
	if relit:
		for i in range(before, flames):
			_lit[i] = 1.0
	if hurt:
		_flash = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 1.5)
	for i in _lit.keys():
		_lit[i] = float(_lit[i]) - delta * 1.2
		if _lit[i] <= 0.0:
			_lit.erase(i)
	queue_redraw()


func _draw() -> void:
	for i in max_flames:
		var c := Vector2(20 + i * 38, 30)
		var lit := i < flames
		var wob := sin(_t * 6.0 + i * 1.7) * 1.5 if lit else 0.0
		var h := 24.0 + wob
		var pts := PackedVector2Array()
		# Goutte de flamme : pointe en haut, ronde en bas.
		for k in 24:
			var a := TAU * k / 24.0
			var r := 9.0
			var p := Vector2(sin(a) * r, cos(a) * r)
			if p.y < 0.0:
				p.y *= h / r * 0.95
				p.x *= 0.55 + 0.45 * (1.0 + p.y / h)
			pts.append(c + p + Vector2(sin(_t * 3.0 + i) * 0.6 * (-p.y / h), 0))
		if lit:
			var glow := Color(0.35, 0.65, 1.0, 0.25)
			var burst := float(_lit.get(i, 0.0))
			if burst > 0.0:
				# Elle vient de se rallumer : un halo qui s'ouvre et s'efface.
				draw_circle(c + Vector2(0, -4), 15.0 + (1.0 - burst) * 16.0, Color(0.6, 0.85, 1.0, burst * 0.5))
			draw_circle(c + Vector2(0, -4), 15.0, glow)
			draw_colored_polygon(pts, Color(0.45, 0.75, 1.0))
			var inner := PackedVector2Array()
			for p in pts:
				inner.append(c + (p - c) * 0.5 + Vector2(0, 3))
			draw_colored_polygon(inner, Color(0.85, 0.95, 1.0))
		else:
			var col := Color(0.3, 0.35, 0.45, 0.55)
			if _flash > 0.0 and i == flames:
				col = Color(1.0, 0.95, 0.9, _flash)
			draw_polyline(pts + PackedVector2Array([pts[0]]), col, 2.0, true)
