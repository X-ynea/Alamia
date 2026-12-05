class_name CarnetMap
extends Control
## Carte du carnet : les lieux déjà découverts, vus du dessus (nord en haut),
## le lieu actuel souligné et la position de l'Âme.

var zones: Array = []        # sous-zones de data/rivage.json
var visited: Array = []      # ids des lieux découverts
var current := ""
var player_pos := Vector3.ZERO

const MARGIN := 24.0


func _ready() -> void:
	resized.connect(queue_redraw)


func set_state(new_current: String, pos: Vector3) -> void:
	current = new_current
	player_pos = pos
	queue_redraw()


func _bounds() -> Rect2:
	var r := Rect2()
	var first := true
	for z in zones:
		var q: Array = z["rect"]
		var rr := Rect2(q[0], q[1], q[2] - q[0], q[3] - q[1])
		r = rr if first else r.merge(rr)
		first = false
	return r


func _draw() -> void:
	if zones.is_empty():
		return
	var b := _bounds()
	var avail := size - Vector2(MARGIN, MARGIN) * 2.0
	if avail.x <= 0.0 or avail.y <= 0.0:
		return
	var k := minf(avail.x / b.size.x, avail.y / b.size.y)
	var off := Vector2(MARGIN, MARGIN) + (avail - b.size * k) * 0.5
	var to_px := func(x: float, z: float) -> Vector2:
		return off + (Vector2(x, z) - b.position) * k
	var font := ThemeDB.fallback_font
	var shown := 0
	# Les grands lieux d'abord, pour que les petits restent visibles par-dessus.
	var ordered := zones.duplicate()
	ordered.sort_custom(func(a, c):
		var ra: Array = a["rect"]
		var rc: Array = c["rect"]
		return (ra[2] - ra[0]) * (ra[3] - ra[1]) > (rc[2] - rc[0]) * (rc[3] - rc[1]))
	for z in ordered:
		if not (z["id"] in visited):
			continue
		shown += 1
		var c: Array = z["sol"]
		var col := Color(c[0], c[1], c[2]) * 0.8
		col.a = 0.9
		var border := Color(0.75, 0.3, 0.2) if z["id"] == current else Color(0.3, 0.24, 0.18)
		var rects: Array = [z["rect"]]
		rects.append_array(z.get("chemin", []))
		for q in rects:
			var p0: Vector2 = to_px.call(q[0], q[1])
			var p1: Vector2 = to_px.call(q[2], q[3])
			draw_rect(Rect2(p0, p1 - p0), col)
			draw_rect(Rect2(p0, p1 - p0), border, false, 3.0 if z["id"] == current else 1.5)
	for z in ordered:
		if not (z["id"] in visited):
			continue
		var q: Array = z["rect"]
		var mid: Vector2 = to_px.call((q[0] + q[2]) * 0.5, (q[1] + q[3]) * 0.5)
		var label: String = z["nom"]
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string_outline(font, mid + Vector2(-w * 0.5, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0.93, 0.89, 0.8))
		draw_string(font, mid + Vector2(-w * 0.5, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.16, 0.17, 0.26))
	if shown == 0:
		draw_string(font, Vector2(MARGIN, size.y * 0.5), "Les lieux apparaissent ici quand l'Âme les découvre.",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.4, 0.38, 0.34))
		return
	var dot: Vector2 = to_px.call(player_pos.x, player_pos.z)
	draw_circle(dot, 9.0, Color(0.35, 0.7, 1.0, 0.45))
	draw_circle(dot, 5.0, Color(0.85, 0.95, 1.0))
