class_name OptionsMenu
extends PanelContainer
## Écran des options (depuis l'écran titre et la pause) : Graphismes, Son,
## Commandes. Chaque changement est appliqué et sauvegardé tout de suite.

signal closed

var _widgets := {}                # clé d'option → contrôle
var _key_labels := {}             # action → Label des touches
var _waiting := ""                # action en attente d'une nouvelle touche
var _waiting_button: Button
var _refreshing := false


func _ready() -> void:
	# Grand panneau au centre de l'écran (ancres + marges à zéro).
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_anchor_and_offset(SIDE_LEFT, 0.08, 0.0)
	set_anchor_and_offset(SIDE_RIGHT, 0.92, 0.0)
	set_anchor_and_offset(SIDE_TOP, 0.06, 0.0)
	set_anchor_and_offset(SIDE_BOTTOM, 0.94, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.14, 1.0)
	style.border_color = Color(0.5, 0.65, 0.85, 0.5)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(24)
	add_theme_stylebox_override("panel", style)
	process_mode = Node.PROCESS_MODE_ALWAYS

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	var title := Label.new()
	title.text = "Options"
	title.add_theme_font_size_override("font_size", 38)
	box.add_child(title)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", 22)
	box.add_child(tabs)
	tabs.add_child(_graphics_tab())
	tabs.add_child(_sound_tab())
	tabs.add_child(_keys_tab())
	var back := Button.new()
	back.text = "Retour"
	back.custom_minimum_size = Vector2(0, 52)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(func(): closed.emit())
	box.add_child(back)
	_refresh()
	Options.changed.connect(_refresh)


# ---------------------------------------------------------------- Onglets

func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	return v


func _row(parent: Control, label: String, control: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(380, 0)
	l.add_theme_font_size_override("font_size", 20)
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	parent.add_child(h)


func _choice(key: String, items: Array) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it[1]))
		o.set_item_metadata(o.item_count - 1, it[0])
	o.item_selected.connect(func(i):
		if not _refreshing:
			Options.set_value(key, o.get_item_metadata(i)))
	_widgets[key] = o
	return o


func _check(key: String) -> CheckButton:
	var c := CheckButton.new()
	c.text = "Activé"
	c.toggled.connect(func(on):
		if not _refreshing:
			Options.set_value(key, on))
	_widgets[key] = c
	return c


func _slider(key: String, lo: float, hi: float, step: float, fmt: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(240, 0)
	var v := Label.new()
	v.custom_minimum_size = Vector2(110, 0)
	h.add_child(s)
	h.add_child(v)
	s.value_changed.connect(func(x):
		v.text = fmt.call(x)
		if not _refreshing:
			Options.set_value(key, x))
	_widgets[key] = s
	_widgets[key + "_txt"] = v
	return h


func _graphics_tab() -> Control:
	var v := _page("Graphismes")
	var p := OptionButton.new()
	for it in [["basse", "Basse"], ["normale", "Normale"], ["haute", "Haute"], ["perso", "Personnalisée"]]:
		p.add_item(it[1])
		p.set_item_metadata(p.item_count - 1, it[0])
	p.item_selected.connect(func(i):
		if not _refreshing and p.get_item_metadata(i) != "perso":
			Options.set_preset(p.get_item_metadata(i)))
	_widgets["preset"] = p
	_row(v, "Qualité (préréglage)", p)
	_row(v, "Occlusion ambiante (SSAO)", _check("ssao"))
	_row(v, "Douceur des ombres", _choice("ombres", [[1, "Basse"], [2, "Moyenne"], [3, "Haute"]]))
	_row(v, "Distance des ombres", _slider("ombres_distance", 20, 60, 1, func(x): return "%d m" % x))
	_row(v, "Anticrénelage", _choice("aa", [["fxaa", "FXAA"], ["msaa2", "MSAA 2×"], ["msaa4", "MSAA 4×"]]))
	_row(v, "Halo lumineux (glow)", _check("glow"))
	_row(v, "Brouillard", _check("brouillard"))
	_row(v, "Particules (neige, lueurs, éclats)", _slider("particules", 0, 1, 0.05,
			func(x): return "aucune" if x <= 0.001 else "%d %%" % round(x * 100)))
	_row(v, "Résolution de rendu", _slider("echelle_3d", 0.5, 1.0, 0.05, func(x): return "%d %%" % round(x * 100)))
	_row(v, "Plein écran", _check("plein_ecran"))
	_row(v, "Synchronisation verticale (VSync)", _check("vsync"))
	_row(v, "Images par seconde (maximum)", _choice("fps_max", [[0, "Illimité"], [30, "30"], [60, "60"], [120, "120"], [144, "144"]]))
	return v.get_parent()


func _sound_tab() -> Control:
	var v := _page("Son")
	var pct := func(x): return "%d %%" % round(x * 100)
	_row(v, "Volume général", _slider("volume_general", 0, 1, 0.05, pct))
	_row(v, "Musique", _slider("volume_musique", 0, 1, 0.05, pct))
	_row(v, "Effets", _slider("volume_effets", 0, 1, 0.05, pct))
	_row(v, "Voix et murmures", _slider("volume_voix", 0, 1, 0.05, pct))
	return v.get_parent()


func _keys_tab() -> Control:
	var v := _page("Commandes")
	for a in Options.ACTIONS:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		var lbl := Label.new()
		lbl.text = a[1]
		lbl.custom_minimum_size = Vector2(220, 0)
		lbl.add_theme_font_size_override("font_size", 20)
		h.add_child(lbl)
		var keys := Label.new()
		keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		keys.add_theme_font_size_override("font_size", 20)
		h.add_child(keys)
		_key_labels[a[0]] = keys
		var b := Button.new()
		b.text = "Changer"
		b.custom_minimum_size = Vector2(160, 0)
		b.pressed.connect(_start_rebind.bind(a[0], b))
		h.add_child(b)
		v.add_child(h)
	var hint := Label.new()
	hint.text = "« Changer », puis appuyer sur une touche ou un bouton de la souris (Échap : annuler)."
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	v.add_child(hint)
	var reset := Button.new()
	reset.text = "Touches par défaut"
	reset.pressed.connect(Options.reset_keys)
	v.add_child(reset)
	return v.get_parent()


# ---------------------------------------------------------------- État

func _refresh() -> void:
	_refreshing = true
	var d: Dictionary = Options.data
	for key in _widgets:
		var w = _widgets[key]
		if key.ends_with("_txt") or not d.has(key):
			continue
		if w is CheckButton:
			w.button_pressed = bool(d[key])
		elif w is HSlider:
			w.value = float(d[key])
			w.value_changed.emit(w.value)
		elif w is OptionButton:
			for i in w.item_count:
				if str(w.get_item_metadata(i)) == str(d[key]):
					w.select(i)
	for action in _key_labels:
		_key_labels[action].text = Options.describe(action)
	_refreshing = false


func _start_rebind(action: String, b: Button) -> void:
	_waiting = action
	_waiting_button = b
	b.text = "Appuie…"


func _input(event: InputEvent) -> void:
	if _waiting == "" or not is_visible_in_tree():
		return
	var ok: bool = (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventMouseButton and event.pressed)
	if not ok:
		return
	get_viewport().set_input_as_handled()
	var action := _waiting
	_waiting = ""
	_waiting_button.text = "Changer"
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE and action != "pause":
		return
	var ev: InputEvent
	if event is InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = event.physical_keycode
		ev = k
	else:
		var m := InputEventMouseButton.new()
		m.button_index = event.button_index
		ev = m
	Options.rebind(action, ev)
