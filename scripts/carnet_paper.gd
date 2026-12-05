class_name CarnetPaper
extends Control
## Fond du carnet : deux pages de papier crème ouvertes sur une couverture de
## cuir, lignes bleues, marge rouge, ombre de la reliure au milieu.

const PAPER := Color(0.93, 0.89, 0.8)
const PAPER_EDGE := Color(0.86, 0.8, 0.68)
const LINE := Color(0.45, 0.58, 0.78, 0.22)
const MARGIN_LINE := Color(0.78, 0.36, 0.34, 0.35)
const LINE_STEP := 34.0
const TOP := 118.0               # les lignes commencent sous le titre et les onglets


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var mid := w * 0.5
	for side in 2:
		var x0 := 0.0 if side == 0 else mid
		var page := Rect2(x0, 0, mid, h)
		draw_rect(page, PAPER)
		# Bord de page un peu jauni (les pages du dessous).
		var outer := 0.0 if side == 0 else w - 6.0
		draw_rect(Rect2(outer, 0, 6.0, h), PAPER_EDGE)
		# Lignes.
		var y := TOP
		while y < h - 20.0:
			draw_line(Vector2(x0 + 14.0, y), Vector2(x0 + mid - 14.0, y), LINE, 1.0)
			y += LINE_STEP
		# Marge rouge.
		var mx := x0 + 54.0 if side == 0 else x0 + 40.0
		draw_line(Vector2(mx, 0), Vector2(mx, h), MARGIN_LINE, 1.5)
	# Ombre de la reliure : un dégradé qui s'assombrit vers le milieu.
	for k in 24:
		var a := pow(1.0 - k / 24.0, 2.0) * 0.28
		draw_rect(Rect2(mid - 1.0 - k, 0, 1.0, h), Color(0.25, 0.18, 0.1, a))
		draw_rect(Rect2(mid + k, 0, 1.0, h), Color(0.25, 0.18, 0.1, a))
	draw_line(Vector2(mid, 0), Vector2(mid, h), Color(0.3, 0.22, 0.14, 0.6), 2.0)
