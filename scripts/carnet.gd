class_name Carnet
extends CanvasLayer
## Carnet d'Aël : les mots appris (glyphe + français) et les inscriptions lues
## (glyphes, version de Tav — barrée si elle est démentie —, vraie traduction).

const GLYPH_TAG := "[font name=%s size=%d]%s[/font]"

var known_words: Array = []      # mots appris, dans l'ordre
var read: Array = []             # inscriptions notées, dans l'ordre
var heard_tav: Array = []        # inscriptions dont Tav a donné sa version
var heard: Array = []            # paroles entendues à l'oral : {"texte", "qui"}
var flags: Dictionary = {}       # événements du jeu (ex. « flash_ilo »)
var items: Array = []            # objets trouvés, dans l'ordre (data/textes.json → « objets »)

var _words_text: RichTextLabel
var tabs: TabContainer
var map: CarnetMap
var _ins_text: RichTextLabel
var _items_text: RichTextLabel


func _ready() -> void:
	layer = 15
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	# Couverture de cuir, et le papier des deux pages par-dessus.
	var cover := PanelContainer.new()
	var leather := StyleBoxFlat.new()
	leather.bg_color = Color(0.3, 0.18, 0.11)
	leather.border_color = Color(0.18, 0.1, 0.06)
	leather.set_border_width_all(3)
	leather.set_corner_radius_all(16)
	leather.set_content_margin_all(14)
	leather.shadow_color = Color(0, 0, 0, 0.5)
	leather.shadow_size = 18
	cover.add_theme_stylebox_override("panel", leather)
	cover.anchor_left = 0.06
	cover.anchor_right = 0.94
	cover.anchor_top = 0.06
	cover.anchor_bottom = 0.94
	add_child(cover)
	var sheet := Control.new()
	cover.add_child(sheet)
	sheet.add_child(_full(CarnetPaper.new()))
	var panel := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		panel.add_theme_constant_override("margin_" + side, 26)
	panel.add_theme_constant_override("margin_left", 70)
	sheet.add_child(_full(panel))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Carnet"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", INK)
	vbox.add_child(title)

	# Trois onglets : les mots et inscriptions, la carte, les objets.
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", 22)
	_style_tabs(tabs)
	vbox.add_child(tabs)
	var cols := HBoxContainer.new()
	cols.name = "Mots et inscriptions"
	cols.add_theme_constant_override("separation", 110)     # la reliure passe entre les deux pages
	tabs.add_child(cols)
	map = CarnetMap.new()
	map.name = "Carte"
	tabs.add_child(map)
	_words_text = _column(cols, "Mots", 1.0)
	_ins_text = _column(cols, "Inscriptions", 1.0)
	# Troisième onglet (après la carte) : les objets trouvés.
	var objs := HBoxContainer.new()
	objs.name = "Objets"
	objs.add_theme_constant_override("separation", 110)     # la reliure passe entre les deux pages
	tabs.add_child(objs)
	_items_text = _column(objs, "Objets", 1.0)
	_column(objs, "", 1.0)                                   # page de droite (vide pour l'instant)

	var hint := Label.new()
	hint.text = "C / Tab : fermer     ← → : changer d'onglet"
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(INK, 0.5))
	vbox.add_child(hint)
	refresh()


const INK := Color(0.16, 0.17, 0.26)      # encre
const HEAD := Color(0.46, 0.22, 0.15)     # titres, à l'encre brune


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c


## Onglets en forme de marque-pages de papier.
func _style_tabs(t: TabContainer) -> void:
	var on := StyleBoxFlat.new()
	on.bg_color = Color(0.85, 0.78, 0.64)
	on.set_corner_radius_all(6)
	on.set_content_margin_all(8)
	on.content_margin_left = 16
	on.content_margin_right = 16
	var off := on.duplicate() as StyleBoxFlat
	off.bg_color = Color(0.85, 0.78, 0.64, 0.35)
	t.add_theme_stylebox_override("tab_selected", on)
	t.add_theme_stylebox_override("tab_unselected", off)
	t.add_theme_stylebox_override("tab_hovered", on)
	t.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	t.add_theme_color_override("font_selected_color", INK)
	t.add_theme_color_override("font_unselected_color", Color(INK, 0.6))
	t.add_theme_color_override("font_hovered_color", INK)


func _column(parent: Control, heading: String, ratio: float) -> RichTextLabel:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = ratio
	parent.add_child(col)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", HEAD)
	col.add_child(h)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.scroll_active = true
	rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_size_override("normal_font_size", 22)
	rt.add_theme_color_override("default_color", INK)
	col.add_child(rt)
	return rt


# ---------------------------------------------------------------- État

func knows(word: String) -> bool:
	return word in known_words


## Apprend des mots ; renvoie ceux qui étaient nouveaux.
func learn_words(words: Array) -> Array:
	var fresh: Array = []
	for w in words:
		if not (w in known_words):
			known_words.append(w)
			fresh.append(w)
	refresh()
	return fresh


func set_flag(flag: String) -> void:
	flags[flag] = true
	refresh()


## La vraie traduction est-elle connue ?
func real_known(id: String) -> bool:
	var e := Inscriptions.entry(id)
	if e.get("cache", false):
		return false
	var unlock := str(e.get("vraie_debloquee_par", ""))
	return unlock != "" and flags.get(unlock, false)


## La version de Tav est-elle démentie par la vraie traduction ?
func tav_contradicted(id: String) -> bool:
	var e := Inscriptions.entry(id)
	return id in heard_tav and real_known(id) and str(e.get("tav", "")) != str(e.get("vraie", ""))


func note_read(id: String) -> void:
	if Inscriptions.entry(id).get("carnet", false) and not (id in read):
		read.append(id)
	refresh()


## Renvoie vrai si c'est la première fois que Tav lit cette inscription.
func note_tav(id: String) -> bool:
	if id in heard_tav:
		return false
	heard_tav.append(id)
	refresh()
	return true


# ---------------------------------------------------------------- Affichage

func _glyph(text: String, size: int) -> String:
	return GLYPH_TAG % [Inscriptions.FONT_PATH, size, text]


func refresh() -> void:
	if _words_text == null:
		return
	var w := ""
	for word in known_words:
		w += "%s    %s\n" % [_glyph(word, 64), Inscriptions.word_fr(word)]
	if not heard.is_empty():
		w += "\n[color=#7a3a26]Entendu[/color]\n"
		for h in heard:
			w += "« %s »\n[color=#7a7368][i]%s[/i][/color]\n" % [h.get("texte", ""), h.get("qui", "")]
	_words_text.text = w if w != "" else "[i][color=#7a7368]Aucun mot pour l'instant.[/color][/i]"

	var t := ""
	for id in read:
		var e := Inscriptions.entry(id)
		t += "[color=#7a3a26]%s[/color]\n" % e.get("nom", id)
		t += _glyph(str(e.get("glyphes", "")), 56) + "\n"
		var g := Inscriptions.gloss(str(e.get("glyphes", "")), known_words)
		if g != "":
			t += "[color=#4a5a72]%s[/color]\n" % g
		if id in heard_tav:
			var tav := "Tav : « %s »" % e.get("tav", "")
			if tav_contradicted(id):
				t += "[s][color=#8a8478]%s[/color][/s]\n" % tav
			else:
				t += "[color=#2f4f86]%s[/color]\n" % tav
		if real_known(id):
			t += "« %s »\n" % e.get("vraie", "")
		if not (id in heard_tav) and not real_known(id):
			t += "[i][color=#7a7368]Pas encore traduite.[/color][/i]\n"
		t += "\n"
	_ins_text.text = t if t != "" else "[i][color=#7a7368]Aucune inscription notée.[/color][/i]"

	var o := ""
	var all: Dictionary = Textes.data().get("objets", {})
	for id in items:
		var d: Dictionary = all.get(id, {})
		var img := str(d.get("image", ""))
		if img != "" and ResourceLoader.exists(img):
			o += "[img=96]%s[/img]\n" % img
		else:
			# Dessin provisoire : un disque de la couleur de l'objet.
			var c: Array = d.get("couleur", [0.6, 0.55, 0.45])
			o += "[font_size=64][color=#%s]●[/color][/font_size]\n" % Color(c[0], c[1], c[2]).to_html(false)
		o += "[color=#7a3a26]%s[/color]\n" % d.get("nom", id)
		o += "%s\n\n" % d.get("description", "")
	_items_text.text = o if o != "" else "[i][color=#7a7368]Aucun objet pour l'instant.[/color][/i]"


## Texte brut du carnet (pour les tests).
func plain_text() -> String:
	return _words_text.get_parsed_text() + "\n" + _ins_text.get_parsed_text() + "\n" + _items_text.get_parsed_text()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or tabs == null:
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		tabs.current_tab = max(0, tabs.current_tab - 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		tabs.current_tab = min(tabs.get_tab_count() - 1, tabs.current_tab + 1)
		get_viewport().set_input_as_handled()


func open() -> void:
	refresh()
	visible = true


func close() -> void:
	visible = false
