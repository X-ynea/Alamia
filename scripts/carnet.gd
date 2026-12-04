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

var _words_text: RichTextLabel
var tabs: TabContainer
var map: CarnetMap
var _ins_text: RichTextLabel


func _ready() -> void:
	layer = 15
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.92)
	style.border_color = Color(0.55, 0.7, 0.9, 0.5)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	panel.anchor_left = 0.08
	panel.anchor_right = 0.92
	panel.anchor_top = 0.08
	panel.anchor_bottom = 0.92
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Carnet"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	vbox.add_child(title)

	# Deux onglets : les mots et inscriptions, puis la carte.
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", 22)
	vbox.add_child(tabs)
	var cols := HBoxContainer.new()
	cols.name = "Mots et inscriptions"
	cols.add_theme_constant_override("separation", 40)
	tabs.add_child(cols)
	map = CarnetMap.new()
	map.name = "Carte"
	tabs.add_child(map)
	_words_text = _column(cols, "Mots", 0.8)
	_ins_text = _column(cols, "Inscriptions", 1.6)

	var hint := Label.new()
	hint.text = "C / Tab : fermer     ← → : changer d'onglet"
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	vbox.add_child(hint)
	refresh()


func _column(parent: Control, heading: String, ratio: float) -> RichTextLabel:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = ratio
	parent.add_child(col)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", Color(0.65, 0.78, 0.95))
	col.add_child(h)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.scroll_active = true
	rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_size_override("normal_font_size", 22)
	rt.add_theme_color_override("default_color", Color(0.9, 0.93, 0.98))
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
		w += "\n[color=#a9bcd6]Entendu[/color]\n"
		for h in heard:
			w += "« %s »\n[color=#8896a8][i]%s[/i][/color]\n" % [h.get("texte", ""), h.get("qui", "")]
	_words_text.text = w if w != "" else "[i][color=#8896a8]Aucun mot pour l'instant.[/color][/i]"

	var t := ""
	for id in read:
		var e := Inscriptions.entry(id)
		t += "[color=#a9bcd6]%s[/color]\n" % e.get("nom", id)
		t += _glyph(str(e.get("glyphes", "")), 56) + "\n"
		var g := Inscriptions.gloss(str(e.get("glyphes", "")), known_words)
		if g != "":
			t += "[color=#9fb0c6]%s[/color]\n" % g
		if id in heard_tav:
			var tav := "Tav : « %s »" % e.get("tav", "")
			if tav_contradicted(id):
				t += "[s][color=#7d8796]%s[/color][/s]\n" % tav
			else:
				t += "[color=#b9d4f5]%s[/color]\n" % tav
		if real_known(id):
			t += "« %s »\n" % e.get("vraie", "")
		if not (id in heard_tav) and not real_known(id):
			t += "[i][color=#8896a8]Pas encore traduite.[/color][/i]\n"
		t += "\n"
	_ins_text.text = t if t != "" else "[i][color=#8896a8]Aucune inscription notée.[/color][/i]"


## Texte brut du carnet (pour les tests).
func plain_text() -> String:
	return _words_text.get_parsed_text() + "\n" + _ins_text.get_parsed_text()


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
