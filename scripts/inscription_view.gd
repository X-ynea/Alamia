class_name InscriptionView
extends CanvasLayer
## Vue rapprochée d'une inscription : les glyphes gravés dans la pierre
## (vieillis et givrés dans le présent, nets dans le passé), puis, selon ce
## qu'Aël sait, la traduction mot à mot et la traduction complète.

signal closed

const VP_SIZE := Vector2i(1400, 260)

var is_open := false

var _vp: SubViewport
var _glyphs: Label
var _stone: TextureRect
var _mat: ShaderMaterial
var _title: Label
var _gloss: Label
var _translation: Label
var _hint: Label
var _extra: Label
var _opened_at := 0


func _ready() -> void:
	layer = 12
	visible = false

	# Le texte en glyphes est rendu hors écran, puis sert de masque au shader.
	_vp = SubViewport.new()
	_vp.size = VP_SIZE
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_glyphs = Label.new()
	_glyphs.add_theme_font_override("font", load(Inscriptions.FONT_PATH))
	_glyphs.add_theme_font_size_override("font_size", 170)
	_glyphs.add_theme_color_override("font_color", Color.WHITE)
	_glyphs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_glyphs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_glyphs.size = Vector2(VP_SIZE)
	_vp.add_child(_glyphs)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_title = _label(28, Color(0.85, 0.9, 1.0))
	_place(_title, 0.16, 0.23)

	_stone = TextureRect.new()
	_stone.texture = _vp.get_texture()
	_stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stone.stretch_mode = TextureRect.STRETCH_SCALE
	_stone.anchor_left = 0.08
	_stone.anchor_right = 0.92
	_stone.anchor_top = 0.25
	_stone.anchor_bottom = 0.58
	_stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/inscription.gdshader")
	_stone.material = _mat
	add_child(_stone)

	# Une ligne ajoutée d'une autre main, sous l'inscription : plus petite,
	# tremblante et à moitié givrée (ex. le Gardien, dans le registre).
	_extra = Label.new()
	_extra.add_theme_font_override("font", load(Inscriptions.FONT_PATH))
	_extra.add_theme_font_size_override("font_size", 58)
	_extra.add_theme_color_override("font_color", Color(0.82, 0.9, 1.0, 0.7))
	_extra.add_theme_color_override("font_outline_color", Color(0.95, 0.98, 1.0, 0.35))
	_extra.add_theme_constant_override("outline_size", 10)
	_extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_extra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_extra)
	_place(_extra, 0.585, 0.655)
	_gloss = _label(26, Color(0.75, 0.82, 0.92))
	_place(_gloss, 0.66, 0.71)
	_translation = _label(32, Color(0.95, 0.97, 1.0))
	_place(_translation, 0.71, 0.8)
	_hint = _label(20, Color(1, 1, 1, 0.6))
	_hint.text = "[E]  Fermer"
	_place(_hint, 0.86, 0.92)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _place(c: Control, top: float, bottom: float) -> void:
	c.anchor_left = 0.1
	c.anchor_right = 0.9
	c.anchor_top = top
	c.anchor_bottom = bottom


## Taille des glyphes : 170 au plus, réduite pour qu'une longue ligne tienne
## en entier sur la plaque (avec une petite marge).
func _fit_glyphs(glyphs: String) -> void:
	var font: Font = _glyphs.get_theme_font("font")
	var size := 170
	if font:
		var room := float(VP_SIZE.x) * 0.92
		while size > 60 and font.get_string_size(glyphs, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
			size -= 6
	_glyphs.add_theme_font_size_override("font_size", size)
	glyph_size = size


var glyph_size := 170               # taille utilisée pour la dernière inscription


## Affiche l'inscription et attend qu'on la ferme (touche d'interaction,
## ou automatiquement après `auto_close` secondes si > 0).
func show_text(title: String, glyphs: String, gloss: String, translation: String,
		past: bool, wear: float, auto_close := 0.0, extra := "") -> void:
	_title.text = title
	_extra.text = extra
	_extra.visible = extra != ""
	_glyphs.text = glyphs
	_fit_glyphs(glyphs)
	_gloss.text = gloss
	_translation.text = translation
	_hint.visible = auto_close <= 0.0
	_mat.set_shader_parameter("past", 1.0 if past else 0.0)
	_mat.set_shader_parameter("wear", wear)
	_mat.set_shader_parameter("seed", float(hash(glyphs) % 1000) * 0.37)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visible = true
	is_open = true
	_opened_at = Time.get_ticks_msec()
	if auto_close > 0.0:
		get_tree().create_timer(auto_close).timeout.connect(close)
	await closed


## La ligne ajoutée tremble un peu (écriture d'une main qui hésite).
func _process(_delta: float) -> void:
	if not is_open or not _extra.visible:
		return
	var t := Time.get_ticks_msec() / 1000.0
	_extra.rotation = sin(t * 17.0) * 0.004 + sin(t * 5.3) * 0.006
	_extra.position.x = _extra.get_parent_area_size().x * 0.1 + sin(t * 23.0) * 1.2


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	# Petit délai : la touche qui a ouvert la vue ne doit pas la refermer.
	if Time.get_ticks_msec() - _opened_at < 250:
		return
	var click: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed)
	if click or event.is_action_pressed("interact"):
		close()
		get_viewport().set_input_as_handled()
