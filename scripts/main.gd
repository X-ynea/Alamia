extends Node3D
## Prototype « Le Rivage gelé ».
##
## Tout le décor est construit ici en formes simples (low-poly) en attendant
## de vrais modèles. Deux époques partagent le même terrain :
##   - le présent gelé (present_root) : statues de glace, veines, mur de glace, Nœud ;
##   - le passé, avant la Grande Léthargie (past_root) : habitants, l'étranger, sa barque.
## Les objets communs (sol, maisons, cloches…) changent de couleur selon l'époque.

# Couleurs du présent gelé
const SNOW := Color(0.64, 0.69, 0.79)
const ICE := Color(0.62, 0.78, 0.92)
const FROST := Color(0.74, 0.82, 0.9)
const VEIN := Color(0.35, 0.7, 1.0)

# Couleurs des répliques
const TAV_VOICE := Color(0.7, 0.85, 1.0)
const ILO_VOICE := Color(1.0, 0.85, 0.6)
const STRANGER_VOICE := Color(0.95, 0.55, 0.5)
const STONE_VOICE := Color(0.8, 0.8, 0.8)

# Cloches : 0 = petite, 1 = moyenne, 2 = grande.
# Ordre du soir montré dans le flash d'Ilo : grande, petite, moyenne.
const BELL_ORDER := [2, 0, 1]
const BELL_X := [6.0, 4.0, 8.0]   # petite au centre, moyenne à gauche, grande à droite

var env: Environment
var sun: DirectionalLight3D
var camera: Camera3D
var player: Player
var ui: GameUI
var carnet: Carnet               # mots appris et inscriptions lues
var view: InscriptionView        # vue rapprochée des inscriptions
var glyph_font: Font
var glyph_labels: Array = []     # {"label": Label3D, "gloss": Label3D, "glyphs": String}
var _carnet_prev_move := false
var touch: TouchControls      # commandes tactiles, seulement sur écran tactile
var shared_root: Node3D
var present_root: Node3D
var past_root: Node3D

var cam_offset := Vector3(14, 16, 14)
var palette: Array = []          # [matériau, couleur présent, couleur passé]
var bells: Array = []            # {"pivot": Node3D, "mat": StandardMaterial3D}
var bell_input: Array = []
var veins: Array = []

var ice_wall: StaticBody3D
var ice_wall_mat: ShaderMaterial
var crystal: MeshInstance3D
var crystal_light: OmniLight3D
var snow: CPUParticles3D
var drift: CPUParticles3D         # neige soufflée au ras du sol
var nexus_shaft: MeshInstance3D  # colonne de lumière du Nœud
var mists: Array = []            # matériaux des nappes de brume
var wind: AudioStreamPlayer      # vent glacé, superposé au thème dans le présent
var music: AudioStreamPlayer     # thème principal
var aleph_theme: AudioStreamPlayer  # thème d'Aleph, pendant le premier flash
var current_theme: AudioStreamPlayer
var bell_sounds: Array = []      # un son par cloche (petite, moyenne, grande)
var waves: AudioStreamPlayer     # vagues, par-dessus le thème d'Aleph dans le passé
var sfx := {}                    # bruitages ponctuels, par nom de fichier
var ilo_statue: Node3D
var ilo_spot: Interactable
var barque_spot: Interactable
var nexus_spot: Interactable
var ilo_npc: Node3D
var stranger: Node3D

var in_past := false
var busy := false
var flash_seen := false
var coin_found := false
var puzzle_solved := false
var node_broken := false


func _ready() -> void:
	_setup_input()
	_build_environment()
	glyph_font = load(Inscriptions.FONT_PATH)
	carnet = Carnet.new()
	add_child(carnet)
	view = InscriptionView.new()
	add_child(view)
	shared_root = Node3D.new()
	add_child(shared_root)
	present_root = Node3D.new()
	add_child(present_root)
	past_root = Node3D.new()
	_build_shared()
	_build_present()
	_build_past()
	_build_bounds()
	_spawn_player()
	_build_camera()
	_build_audio()
	ui = GameUI.new()
	add_child(ui)
	if TouchControls.is_wanted():
		touch = TouchControls.new()
		add_child(touch)
	player.target_changed.connect(ui.show_prompt)
	_apply_era(false)
	_intro()


## L'époque masquée est retirée de l'arbre : il faut la libérer nous-mêmes.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		stop_audio()
		Visuals.release()
		for r in [present_root, past_root]:
			if is_instance_valid(r) and r.get_parent() == null:
				r.free()


# ---------------------------------------------------------------- Contrôles

func _setup_input() -> void:
	# Touches physiques : ZQSD sur clavier AZERTY = WASD sur QWERTY.
	var keys := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
		"carnet": [KEY_C, KEY_TAB],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.3)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)

	# Manette : stick gauche + bouton A.
	var axes := {
		"move_left": [JOY_AXIS_LEFT_X, -1.0],
		"move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0],
		"move_down": [JOY_AXIS_LEFT_Y, 1.0],
	}
	for action in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axes[action][0]
		jm.axis_value = axes[action][1]
		InputMap.action_add_event(action, jm)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	InputMap.action_add_event("interact", jb)
	var jy := InputEventJoypadButton.new()
	jy.button_index = JOY_BUTTON_Y
	InputMap.action_add_event("carnet", jy)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("carnet"):
		toggle_carnet()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		if carnet.visible:
			toggle_carnet()
			get_viewport().set_input_as_handled()
			return
		get_tree().quit()


## Ouvre ou ferme le carnet (pas pendant une réplique ou une lecture).
func toggle_carnet() -> void:
	if carnet.visible:
		carnet.close()
		player.can_move = _carnet_prev_move
	elif not busy and not ui.busy and not view.is_open:
		_carnet_prev_move = player.can_move
		player.can_move = false
		carnet.open()


# ---------------------------------------------------------------- Ambiance

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_hdr_threshold = 1.2  # seules les choses lumineuses (Nœud, veines) brillent
	env.fog_enabled = true
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, 35, 0)
	add_child(sun)


func _apply_era(past: bool) -> void:
	in_past = past
	# Le vent glacé souffle dans le présent ; dans le passé, ce sont les vagues.
	if wind:
		var tw := create_tween()
		tw.tween_property(wind, "volume_db", -40.0 if past else WIND_DB, 1.0)
	if waves and past:
		waves.volume_db = -40.0
		waves.play()
		create_tween().tween_property(waves, "volume_db", WAVES_DB, 1.0)
	elif waves and waves.playing:
		var tv := create_tween()
		tv.tween_property(waves, "volume_db", -40.0, 1.0)
		tv.tween_callback(waves.stop)
	if past:
		env.background_color = Color(0.85, 0.66, 0.5)
		env.ambient_light_color = Color(1.0, 0.88, 0.75)
		env.ambient_light_energy = 0.4
		env.fog_light_color = Color(1.0, 0.85, 0.7)
		sun.light_color = Color(1.0, 0.82, 0.6)
		sun.light_energy = 0.755
	else:
		var warm := 0.06 if node_broken else 0.0
		env.background_color = Color(0.55 + warm, 0.62, 0.72 - warm)
		env.ambient_light_color = Color(0.7 + warm, 0.78, 0.92)
		env.ambient_light_energy = 0.35
		env.fog_light_color = Color(0.8 + warm, 0.87, 0.95)
		sun.light_color = Color(0.85 + warm, 0.9, 1.0)
		sun.light_energy = 0.75
	Visuals.grade(env, past)
	for mm in mists:
		mm.set_shader_parameter("color", Color(1.0, 0.86, 0.7) if past else Color(0.95, 0.97, 1.0))
	for entry in palette:
		var m: StandardMaterial3D = entry[0]
		m.albedo_color = entry[2] if past else entry[1]

	# Les deux époques ont chacune leurs objets et leurs collisions.
	if past:
		if present_root.get_parent():
			remove_child(present_root)
		if not past_root.get_parent():
			add_child(past_root)
	else:
		if past_root.get_parent():
			remove_child(past_root)
		if not present_root.get_parent():
			add_child(present_root)
	_refresh_glyphs()


## Fond sonore, en boucle :
##   - thème principal (nojisuma), pendant tout le jeu ;
##   - « Freezing Winter Wind » (Dragon Studio, libre de droits) par-dessus, dans le présent.
const MUSIC_DB := -6.0
const WIND_DB := -12.0
const BELL_DB := -8.0
const WAVES_DB := -10.0
const SFX_DB := -10.0

func _build_audio() -> void:
	music = _loop_player("res://assets/audio/theme_principal.ogg", MUSIC_DB)
	current_theme = music
	aleph_theme = _loop_player("res://assets/audio/theme_aleph.ogg", MUSIC_DB)
	aleph_theme.stop()
	wind = _loop_player("res://assets/audio/vent_glace.ogg", WIND_DB)
	# Cloches : la grave et la moyenne sont deux enregistrements,
	# l'aiguë est la moyenne rendue plus aiguë.
	for f in ["cloche_aigue", "cloche_moyenne", "cloche_grave"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/audio/%s.ogg" % f)
		p.volume_db = BELL_DB
		add_child(p)
		bell_sounds.append(p)
	waves = _loop_player("res://assets/audio/vagues.ogg", WAVES_DB)
	waves.stop()
	# Bruitages (Dragon Studio et autres) : transition aller/retour du flash,
	# mur de glace, objet trouvé, sceau brisé, puissance absorbée.
	for f in ["transition_entree", "transition_sortie", "glace_brisee", "objet_trouve", "sceau_brise", "absorption"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/audio/%s.ogg" % f)
		p.volume_db = SFX_DB
		add_child(p)
		sfx[f] = p


func _sfx(name: String) -> void:
	if sfx.has(name):
		sfx[name].play()


## Coupe et relâche tous les sons (fermeture du jeu, tests).
func stop_audio() -> void:
	for p in [wind, music, aleph_theme, waves] + bell_sounds + sfx.values():
		if p:
			p.stop()
			p.stream = null


## Fondu enchaîné entre deux thèmes ; celui qu'on quitte est mis en pause
## et reprendra là où il s'était arrêté.
func _switch_theme(to: AudioStreamPlayer, duration := 1.5) -> void:
	if to == current_theme:
		return
	var from := current_theme
	current_theme = to
	if from:
		var out := create_tween()
		out.tween_property(from, "volume_db", -40.0, duration)
		out.tween_callback(func(): from.stream_paused = true)
	to.stream_paused = false
	if not to.playing:
		to.play()
	to.volume_db = -40.0
	var fade_in := create_tween()
	fade_in.tween_property(to, "volume_db", MUSIC_DB, duration)


func _loop_player(path: String, db: float) -> AudioStreamPlayer:
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	p.play()
	return p


# ---------------------------------------------------------------- Outils de construction

func _mat(color: Color, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


## Matériau qui change de couleur selon l'époque.
func _pmat(present: Color, past: Color) -> StandardMaterial3D:
	var m := _mat(present)
	if present.a < 1.0 or past.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	palette.append([m, present, past])
	return m


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


func _solid(parent: Node3D, shape: Shape3D, pos: Vector3, rot_y := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, collide := false, rot_y := 0.0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	if collide:
		var bs := BoxShape3D.new()
		bs.size = size
		var body := _solid(parent, bs, pos, rot_y)
		return _mesh(body, bm, Vector3.ZERO, m)
	return _mesh(parent, bm, pos, m, rot_y)


func _cyl(parent: Node3D, top: float, bottom: float, h: float, pos: Vector3, m: Material, collide := false, segments := 8) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = segments
	cm.rings = 1
	if collide:
		var cs := CylinderShape3D.new()
		cs.radius = max(top, bottom)
		cs.height = h
		var body := _solid(parent, cs, pos)
		return _mesh(body, cm, Vector3.ZERO, m)
	return _mesh(parent, cm, pos, m)


func _sphere(parent: Node3D, r: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	return _mesh(parent, sm, pos, m)


func _interactable(parent: Node3D, pos: Vector3, id: String, prompt: String) -> Interactable:
	var it := Interactable.new()
	it.id = id
	it.prompt = prompt
	it.position = pos
	parent.add_child(it)
	it.activated.connect(_on_activated)
	return it


## Une silhouette humaine simple : figée dans la glace (présent) ou vivante (passé).
func _figure(parent: Node3D, pos: Vector3, rot_y: float, body: Material, arm_out := false) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var cs := CylinderShape3D.new()
	cs.radius = 0.35
	cs.height = 1.8
	var solid := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = cs
	col.position = Vector3(0, 0.9, 0)
	solid.add_child(col)
	root.add_child(solid)
	Visuals.blob_shadow(root, 0.65)
	_cyl(root, 0.2, 0.36, 1.3, Vector3(0, 0.65, 0), body)
	_sphere(root, 0.22, Vector3(0, 1.5, 0), body)
	if arm_out:
		var arm := _box(root, Vector3(0.13, 0.13, 0.75), Vector3(0.22, 1.15, 0.38), body)
		arm.rotation.x = -0.35
	return root


## Glyphes gravés dans le décor (police Originel). Sous les glyphes,
## la traduction des mots déjà appris. `fixed` : pas de traduction (fresque).
func _glyph_label(parent: Node3D, glyphs: String, pos: Vector3, rot_y: float,
		pixel: float, size: int, fixed := false) -> void:
	var l := Label3D.new()
	l.font = glyph_font
	l.text = glyphs
	l.font_size = size
	l.pixel_size = pixel
	l.outline_size = 6
	l.position = pos
	l.rotation.y = rot_y
	parent.add_child(l)
	var g := Label3D.new()
	g.font_size = int(size * 0.45)
	g.pixel_size = pixel
	g.outline_size = 6
	g.position = Vector3(0, -size * pixel * 0.85, 0)
	l.add_child(g)
	glyph_labels.append({"label": l, "gloss": g, "glyphs": glyphs, "fixed": fixed})


## Couleur des glyphes selon l'époque, et traduction des mots appris.
func _refresh_glyphs() -> void:
	for e in glyph_labels:
		var l: Label3D = e["label"]
		var g: Label3D = e["gloss"]
		if in_past:
			l.modulate = Color(0.2, 0.14, 0.1)
			l.outline_modulate = Color(0.95, 0.88, 0.75, 0.6)
		else:
			l.modulate = Color(0.88, 0.93, 0.98)
			l.outline_modulate = Color(0.15, 0.2, 0.3, 0.8)
		g.modulate = l.modulate
		g.outline_modulate = l.outline_modulate
		g.text = "" if e["fixed"] or carnet == null else Inscriptions.gloss(e["glyphs"], carnet.known_words)


# ---------------------------------------------------------------- Le monde

func _build_shared() -> void:
	var r := shared_root
	# Sol
	var ground := _pmat(SNOW, Color(0.62, 0.72, 0.45))
	Visuals.add_grain(ground)
	_box(r, Vector3(44, 1, 30), Vector3(0, -0.5, -4), ground, true)

	# Falaises au nord, avec un passage au centre
	var cliff := _pmat(Color(0.52, 0.57, 0.68), Color(0.6, 0.55, 0.5))
	Visuals.add_grain(cliff, 0.25)
	_box(r, Vector3(19.5, 4, 2), Vector3(-12.25, 2, -8), cliff, true)
	_box(r, Vector3(19.5, 4, 2), Vector3(12.25, 2, -8), cliff, true)
	_box(r, Vector3(44, 6, 2), Vector3(0, 3, -19.5), cliff, true)

	# Maisons du village de pêcheurs
	var wall := _pmat(Color(0.55, 0.6, 0.7), Color(0.93, 0.86, 0.72))
	var roof := _pmat(Color(0.95, 0.97, 1.0), Color(0.72, 0.38, 0.28))
	for h in [[Vector3(-9, 0, -2), 0.2], [Vector3(-13, 0, 3), -0.3], [Vector3(-7, 0, 6), 0.1], [Vector3(-15, 0, -3), 0.4]]:
		var pos: Vector3 = h[0]
		var rot: float = h[1]
		_box(r, Vector3(3, 2.2, 3), pos + Vector3(0, 1.1, 0), wall, true, rot)
		var pm := PrismMesh.new()
		pm.size = Vector3(3.5, 1.4, 3.4)
		_mesh(r, pm, pos + Vector3(0, 2.9, 0), roof, rot)

	# Les trois cloches du port
	var post := _pmat(Color(0.55, 0.6, 0.68), Color(0.45, 0.32, 0.22))
	var bell_colors := [Color(0.78, 0.8, 0.85), Color(0.75, 0.45, 0.3), Color(0.9, 0.72, 0.3)]
	var bell_sizes := [0.6, 0.85, 1.15]
	for i in 3:
		var x: float = BELL_X[i]
		var s: float = bell_sizes[i]
		_box(r, Vector3(0.2, 2.8, 0.2), Vector3(x - 0.7, 1.4, 0), post, true)
		_box(r, Vector3(0.2, 2.8, 0.2), Vector3(x + 0.7, 1.4, 0), post, true)
		_box(r, Vector3(1.6, 0.2, 0.25), Vector3(x, 2.85, 0), post)
		var pivot := Node3D.new()
		pivot.position = Vector3(x, 2.75, 0)
		r.add_child(pivot)
		var bm := _pmat(FROST, bell_colors[i])
		_cyl(pivot, 0.15 * s, 0.45 * s, 0.75 * s, Vector3(0, -0.375 * s, 0), bm, false, 10)
		bells.append({"pivot": pivot, "mat": bm})
		# Glyphe gravé sur le cadre de la cloche.
		_glyph_label(r, Inscriptions.bell_word(i), Vector3(x, 3.22, 0.16), 0.0, 0.006, 72)

	# Mer : gelée (on marche dessus) dans le présent, de l'eau dans le passé
	_box(r, Vector3(44, 1, 14), Vector3(0, -0.52, 17), _pmat(Color(0.5, 0.66, 0.84), Color(0.25, 0.5, 0.7)), true)
	# Brume basse sur la mer et au pied des falaises
	mists.append(Visuals.mist(r, Vector2(46, 12), Vector3(0, 0.35, 16.5), 0.4))
	mists.append(Visuals.mist(r, Vector2(46, 4), Vector3(0, 0.25, -6.0), 0.25))

	# Rochers
	var rock := _pmat(Color(0.46, 0.51, 0.62), Color(0.5, 0.48, 0.45))
	for p in [Vector3(-3, 0, -5), Vector3(11, 0, 4), Vector3(14, 0, -3), Vector3(-18, 0, 8), Vector3(16, 0, 7)]:
		_cyl(r, 0.3, 0.9, 1.0, p + Vector3(0, 0.5, 0), rock, true, 5)


func _build_present() -> void:
	var r := present_root
	var ice_body := Visuals.ice_material(Color(0.5, 0.72, 0.95), 0.9)

	# Paillettes de neige au sol et sur la mer gelée
	Visuals.snow_sparkle(r, Vector2(44, 44), Vector3(0, 0.012, 2))

	# Alamiens figés à l'instant de la Léthargie
	_figure(r, Vector3(-5, 0, 1), 0.8, ice_body)
	_figure(r, Vector3(-10.5, 0, 6), 2.2, ice_body, true)
	_figure(r, Vector3(1, 0, -3), -0.6, ice_body)
	_figure(r, Vector3(9.5, 0, 2), 3.5, ice_body, true)
	_figure(r, Vector3(-12, 0, -0.5), 1.4, ice_body)

	# Ilo, figé face à la mer, la main tendue vers sa barque
	ilo_statue = _figure(r, Vector3(-1.5, 0, 6.5), 0.4, ice_body, true)
	ilo_spot = _interactable(ilo_statue, Vector3(0, 0, 0.6), "ilo", "Toucher la statue")

	# Les cloches peuvent être sonnées dans le présent
	for i in 3:
		_interactable(r, Vector3(BELL_X[i], 0, 1.0), "bell%d" % i, "Sonner la cloche")

	# La barque d'Ilo, prise dans la mer gelée
	var wood_frost := _mat(Color(0.6, 0.65, 0.74))
	var boat := _box(r, Vector3(1.4, 0.6, 3.2), Vector3(1.5, 0.15, 11.5), wood_frost, true, 0.3)
	boat.rotation.z = 0.15
	barque_spot = _interactable(r, Vector3(1.0, 0, 10.0), "barque", "Fouiller la barque")
	barque_spot.enabled = false

	# Stèle gravée du port
	var stone := _mat(Color(0.5, 0.55, 0.62))
	_box(r, Vector3(1.4, 1.8, 0.35), Vector3(3, 0.9, -5.5), stone, true)
	_box(r, Vector3(1.3, 0.7, 0.05), Vector3(3, 1.1, -5.3), _mat(Color(0.42, 0.47, 0.55)))
	_glyph_label(r, Inscriptions.entry("stele").get("glyphes", ""), Vector3(3, 1.12, -5.26), 0.0, 0.003, 72)
	_interactable(r, Vector3(3, 0, -4.6), "lire:stele", "Lire l'inscription")

	# Registre de la Vertu, devant la maison du Gardien (emplacement provisoire)
	_box(r, Vector3(0.8, 1.0, 0.5), Vector3(-6.9, 0.5, 0.5), stone, true, 0.2)
	_box(r, Vector3(0.9, 0.5, 0.06), Vector3(-6.9, 1.2, 0.5), _mat(Color(0.55, 0.5, 0.45)), false, 0.2)
	_glyph_label(r, Inscriptions.entry("registre").get("glyphes", ""), Vector3(-6.88, 1.22, 0.56), 0.2, 0.0022, 72)
	_interactable(r, Vector3(-6.6, 0, 1.4), "lire:registre", "Lire le registre")

	# Inscription sur le flanc de la barque d'Ilo
	_glyph_label(r, Inscriptions.entry("barque").get("glyphes", ""), Vector3(2.2, 0.32, 11.3), 0.3 + PI / 2.0, 0.002, 72)
	_interactable(r, Vector3(2.9, 0, 11.7), "lire:barque", "Lire l'inscription")

	# Mur de glace qui ferme le passage vers le nord
	ice_wall_mat = Visuals.ice_material(Color(0.55, 0.8, 1.0), 0.75, 0.3)
	var ws := BoxShape3D.new()
	ws.size = Vector3(5, 3.5, 1.2)
	ice_wall = _solid(r, ws, Vector3(0, 1.75, -8))
	var wm := BoxMesh.new()
	wm.size = ws.size
	_mesh(ice_wall, wm, Vector3.ZERO, ice_wall_mat)

	# Le premier Nœud et ses veines de givre
	_cyl(r, 1.0, 1.4, 0.6, Vector3(0, 0.3, -13), _mat(Color(0.45, 0.5, 0.6)), true, 6)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.6
	cm.height = 2.8
	cm.radial_segments = 6
	crystal = _mesh(r, cm, Vector3(0, 2.0, -13), _mat(Color(0.6, 0.85, 1.0), VEIN, 2.5))
	crystal_light = OmniLight3D.new()
	crystal_light.light_color = VEIN
	crystal_light.light_energy = 2.0
	crystal_light.omni_range = 7.0
	crystal_light.position = Vector3(0, 2.2, -13)
	r.add_child(crystal_light)
	nexus_spot = _interactable(r, Vector3(0, 0, -11.3), "nexus", "Briser le Nœud")
	nexus_shaft = Visuals.light_shaft(r, Vector3(0, 0.3, -13), VEIN)

	# Inscription du socle du Nœud
	_box(r, Vector3(1.0, 0.5, 0.08), Vector3(1.35, 0.3, -12.0), stone, false, PI / 4.0)
	_glyph_label(r, Inscriptions.entry("socle").get("glyphes", ""), Vector3(1.38, 0.32, -11.96), PI / 4.0, 0.0018, 72)
	_interactable(r, Vector3(2.2, 0, -11.2), "lire:socle", "Lire le socle")

	var vein_mat := _mat(VEIN, VEIN, 1.5)
	for v in [[Vector3(-3, 0.03, -12), 1.2], [Vector3(3, 0.03, -12.5), -1.3], [Vector3(-2, 0.03, -15.5), 0.5], [Vector3(2.5, 0.03, -15), -0.6], [Vector3(0, 0.03, -5), 0.0]]:
		veins.append(_box(r, Vector3(0.12, 0.04, 5), v[0], vein_mat, false, v[1]))

	# Neige qui tombe autour d'Aël
	snow = CPUParticles3D.new()
	snow.amount = 220 if Visuals.is_light() else 400
	snow.lifetime = 7.0
	snow.preprocess = 7.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(18, 0.5, 18)
	snow.direction = Vector3(0.2, -1, 0.1)
	snow.spread = 10.0
	snow.initial_velocity_min = 0.6
	snow.initial_velocity_max = 1.2
	snow.gravity = Vector3(0, -0.3, 0)
	var flake := SphereMesh.new()
	flake.radius = 0.04
	flake.height = 0.08
	flake.radial_segments = 4
	flake.rings = 2
	flake.material = _mat(Color.WHITE, Color.WHITE, 0.3)
	snow.mesh = flake
	r.add_child(snow)
	drift = Visuals.drift_snow()
	r.add_child(drift)


func _build_past() -> void:
	var r := past_root
	var cloth := [_mat(Color(0.75, 0.45, 0.35)), _mat(Color(0.45, 0.55, 0.7)), _mat(Color(0.8, 0.7, 0.45)), _mat(Color(0.5, 0.65, 0.45))]

	# Les mêmes Alamiens, vivants, aux mêmes places
	_figure(r, Vector3(-5, 0, 1), 0.8, cloth[0])
	_figure(r, Vector3(-10.5, 0, 6), 2.2, cloth[1], true)
	_figure(r, Vector3(1, 0, -3), -0.6, cloth[2])
	_figure(r, Vector3(9.5, 0, 2), 3.5, cloth[3], true)
	_figure(r, Vector3(-12, 0, -0.5), 1.4, cloth[1])

	# Ilo, près des cloches, et l'étranger arrivé du sud
	ilo_npc = _figure(r, Vector3(5.5, 0, 2.2), PI, _mat(Color(0.35, 0.5, 0.65)))
	stranger = _figure(r, Vector3(2.0, 0, 7.5), PI * 0.8, _mat(Color(0.55, 0.12, 0.15)))
	_box(r, Vector3(1.4, 0.6, 3.2), Vector3(1.5, 0.15, 11.5), _mat(Color(0.5, 0.33, 0.2)), false, 0.3)

	# Fresque des rites, intacte : soleil, vague, emblème de Tav, chacun avec son glyphe
	var fx := Vector3(11.0, 0, -1.0)
	_box(r, Vector3(4.2, 2.2, 0.2), fx + Vector3(0, 1.4, 0), _mat(Color(0.85, 0.76, 0.6)), true, PI / 4.0)
	var fresco_words := ["tal", "aR", "mau"]
	var fresco_cols := [Color(0.95, 0.75, 0.2), Color(0.2, 0.45, 0.75), Color(0.92, 0.95, 1.0)]
	var side := Vector3(cos(PI / 4.0), 0, -sin(PI / 4.0))
	var front := Vector3(sin(PI / 4.0), 0, cos(PI / 4.0)) * 0.12
	for k in 3:
		var c: Vector3 = fx + side * (k - 1) * 1.3 + front
		_box(r, Vector3(0.7, 0.7, 0.05), c + Vector3(0, 1.85, 0), _mat(fresco_cols[k]), false, PI / 4.0 + (PI / 4.0 if k == 2 else 0.0))
		_glyph_label(r, fresco_words[k], c + Vector3(0, 1.05, 0), PI / 4.0, 0.004, 72, true)

	# Porte en bois qui ferme le passage nord (pas de mur de glace dans le passé)
	_box(r, Vector3(5, 2.5, 0.4), Vector3(0, 1.25, -8), _mat(Color(0.45, 0.3, 0.2)), true)

	# Dans le passé, la mer n'est pas gelée : on ne peut pas y marcher
	var sea_block := BoxShape3D.new()
	sea_block.size = Vector3(44, 4, 1)
	_solid(r, sea_block, Vector3(0, 2, 10.3))


func _build_bounds() -> void:
	for b in [[Vector3(44, 6, 1), Vector3(0, 3, 24)], [Vector3(1, 6, 50), Vector3(-22.5, 3, 0)], [Vector3(1, 6, 50), Vector3(22.5, 3, 0)]]:
		var s := BoxShape3D.new()
		s.size = b[0]
		_solid(shared_root, s, b[1])


func _spawn_player() -> void:
	player = Player.new()
	player.position = Vector3(0, 0.1, 8)
	add_child(player)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14.0
	camera.near = 0.1
	camera.far = 200.0
	add_child(camera)
	camera.global_position = player.global_position + cam_offset
	camera.look_at(player.global_position, Vector3.UP)
	camera.current = true
	player.camera = camera


func _process(delta: float) -> void:
	if camera and player:
		var target := player.global_position + cam_offset
		camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-delta * 5.0))
	if snow and player and snow.is_inside_tree():
		snow.global_position = player.global_position + Vector3(0, 9, 0)
	if drift and player and drift.is_inside_tree():
		drift.global_position = player.global_position + Vector3(-4, 0.25, -1)
	if crystal and not node_broken:
		crystal.rotate_y(delta * 0.4)


func _snap_camera() -> void:
	camera.global_position = player.global_position + cam_offset


# ---------------------------------------------------------------- Déroulé

func _intro() -> void:
	busy = true
	ui.set_fade_instant(1.0)
	await get_tree().create_timer(0.5).timeout
	await ui.fade(0.0, 2.5)
	await ui.title("ALAMIA", 2.0)
	await ui.say("Voix", "… Tu m'entends ?", TAV_VOICE)
	await ui.say("Voix", "N'aie pas peur. Le froid ne peut plus te faire de mal.", TAV_VOICE)
	await ui.say("Voix", "Alamia dort depuis si longtemps… Il n'y a que toi pour la réveiller.", TAV_VOICE)
	await ui.say("Voix", "Va vers le nord. Brise ce qui me retient… ce qui la retient.", TAV_VOICE)
	if touch:
		ui.toast("Joystick à gauche pour se déplacer — bouton E pour interagir")
	else:
		ui.toast("ZQSD / flèches pour se déplacer — E pour interagir")
	busy = false
	player.can_move = true


func _on_activated(node: Interactable) -> void:
	if busy or ui.busy:
		return
	if node.id.begins_with("bell"):
		_ring(node.id.substr(4).to_int())
		return
	if node.id.begins_with("lire:"):
		_read_inscription(node.id.substr(5))
		return
	match node.id:
		"ilo":
			_flash_ilo()
		"barque":
			_find_coin()
		"nexus":
			_break_nexus()


func _flash_ilo() -> void:
	busy = true
	player.can_move = false
	var back_pos := player.global_position
	_switch_theme(aleph_theme, 1.2)
	_sfx("transition_entree")
	await ui.fade(1.0, 0.8)
	_apply_era(true)
	player.global_position = Vector3(4.5, 0.1, 4.5)
	_snap_camera()
	await ui.fade(0.0, 1.0)
	await ui.title("Avant la Grande Léthargie", 1.5)

	await _say_as(ilo_npc, "Ilo", "Les cloches du soir. La grande, la petite, puis la moyenne. Comme chaque soir.", ILO_VOICE)
	for id in BELL_ORDER:
		await _ring(id, true)
		await get_tree().create_timer(0.35).timeout
	await _show_fresco()
	await _say_as(stranger, "L'étranger", "Chez moi, personne ne sonne les cloches à ta place.", STRANGER_VOICE)
	await _say_as(ilo_npc, "Ilo", "Chez toi ?", ILO_VOICE)
	await _say_as(stranger, "L'étranger", "Au sud. D'autres îles, d'autres gens. Ils choisissent eux-mêmes ce qu'ils font de leurs journées.", STRANGER_VOICE)
	await _say_as(stranger, "L'étranger", "Tiens. Une pièce de chez moi. Garde-la, et cache-la bien.", STRANGER_VOICE)
	await _say_as(ilo_npc, "Ilo", "Je la mettrai dans ma barque. Personne n'y regarde jamais.", ILO_VOICE)

	_switch_theme(music, 1.8)
	_sfx("transition_sortie")
	await ui.fade(1.0, 1.2)
	_apply_era(false)
	player.global_position = back_pos
	_snap_camera()
	await ui.fade(0.0, 1.2)
	await ui.say("Voix", "Ce n'était qu'un souvenir. Ne t'attarde pas sur eux… Avance.", TAV_VOICE)

	flash_seen = true
	carnet.set_flag("flash_ilo")
	_refresh_glyphs()
	if carnet.tav_contradicted("registre"):
		ui.toast("Carnet : le registre ne dit pas ce que Tav a lu.")
	ilo_spot.enabled = false
	barque_spot.enabled = true
	busy = false
	player.can_move = true


## Réplique d'un personnage visible : il sautille et un losange
## de la couleur de sa voix flotte au-dessus de sa tête pendant qu'il parle.
func _say_as(who: Node3D, speaker: String, text: String, color: Color) -> void:
	var base_y := who.position.y
	var hop := create_tween().set_loops()
	hop.tween_property(who, "position:y", base_y + 0.15, 0.2).set_trans(Tween.TRANS_SINE)
	hop.tween_property(who, "position:y", base_y, 0.2).set_trans(Tween.TRANS_SINE)
	var marker := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.35, 0.4, 0.35)
	marker.mesh = pm
	marker.material_override = _mat(color, color, 1.5)
	marker.rotation_degrees = Vector3(180, 0, 0)
	marker.position = Vector3(0, 2.3, 0)
	who.add_child(marker)
	var spin := create_tween().set_loops()
	spin.tween_property(marker, "rotation:y", TAU, 1.5).from(0.0)
	await ui.say(speaker, text, color)
	hop.kill()
	spin.kill()
	who.position.y = base_y
	marker.queue_free()


func _ring(id: int, cinematic := false) -> void:
	var bell: Dictionary = bells[id]
	var pivot: Node3D = bell["pivot"]
	var m: StandardMaterial3D = bell["mat"]
	m.emission_enabled = true
	m.emission = Color(1.0, 0.9, 0.6)
	m.emission_energy_multiplier = 1.5
	var glow := create_tween()
	glow.tween_property(m, "emission_energy_multiplier", 0.0, 1.0)
	var swing := create_tween()
	swing.tween_property(pivot, "rotation:x", 0.35, 0.15)
	swing.tween_property(pivot, "rotation:x", -0.28, 0.25)
	swing.tween_property(pivot, "rotation:x", 0.12, 0.2)
	swing.tween_property(pivot, "rotation:x", 0.0, 0.2)
	if id < bell_sounds.size():
		bell_sounds[id].play()
	ui.toast(["Ding.", "Dong.", "Doum."][id])
	await swing.finished
	if not cinematic:
		_check_bells(id)


func _check_bells(id: int) -> void:
	if puzzle_solved:
		return
	bell_input.append(id)
	var n := bell_input.size()
	if bell_input[n - 1] != BELL_ORDER[n - 1]:
		bell_input.clear()
		ui.toast("Les cloches se taisent.")
		return
	if n == BELL_ORDER.size():
		puzzle_solved = true
		_open_wall()


func _open_wall() -> void:
	busy = true
	await get_tree().create_timer(0.6).timeout
	_sfx("glace_brisee")
	ui.toast("Quelque chose se brise au nord…")
	var t := create_tween()
	t.tween_property(ice_wall_mat, "shader_parameter/alpha", 0.0, 1.5)
	await t.finished
	ice_wall.queue_free()
	await ui.say("Voix", "Oui… Continue. Le chemin s'ouvre pour toi.", TAV_VOICE)
	busy = false


func _find_coin() -> void:
	busy = true
	barque_spot.enabled = false
	coin_found = true
	_sfx("objet_trouve")
	ui.toast("Trouvé : une pièce d'Alkka, frappée d'un symbole inconnu.")
	await get_tree().create_timer(1.5).timeout
	await ui.say("Voix", "Laisse ça. Ça ne t'apportera rien.", TAV_VOICE)
	busy = false


## Lire une inscription : vue rapprochée des glyphes, puis, selon ce qu'Aël
## sait, la vraie traduction, ou la version de Tav (notée dans le carnet).
func _read_inscription(id: String) -> void:
	var e := Inscriptions.entry(id)
	if e.is_empty():
		return
	busy = true
	var could_move := player.can_move
	player.can_move = false
	var real := carnet.real_known(id)
	var translation := ("« %s »" % e.get("vraie", "")) if real else ""
	carnet.note_read(id)
	var glyphs := str(e.get("glyphes", ""))
	await view.show_text(str(e.get("nom", "")), glyphs, Inscriptions.gloss(glyphs, carnet.known_words),
			translation, in_past, float(e.get("usure", 0.5)))
	var tav := str(e.get("tav", ""))
	if not real and tav != "" and not e.get("cache", false):
		# Réplique provisoire, à valider par la session scénario.
		await ui.say("Voix", "Laisse-moi te la lire… « %s »" % tav, TAV_VOICE)
		if carnet.note_tav(id) and e.get("carnet", false):
			ui.toast("Noté dans le carnet.")
	busy = false
	player.can_move = could_move


## Pendant le flash : la fresque intacte relie chaque glyphe à son image.
func _show_fresco() -> void:
	var e := Inscriptions.entry("fresque")
	var fresh := carnet.learn_words(e.get("mots_appris", []))
	_refresh_glyphs()
	var glyphs := str(e.get("glyphes", ""))
	await view.show_text(str(e.get("nom", "")), glyphs, Inscriptions.gloss(glyphs, carnet.known_words),
			"", true, 0.0, 4.0)
	if not fresh.is_empty():
		var fr := PackedStringArray()
		for w in fresh:
			fr.append(Inscriptions.word_fr(w))
		ui.toast("Nouveaux mots dans le carnet : " + ", ".join(fr))


func _break_nexus() -> void:
	busy = true
	player.can_move = false
	nexus_spot.enabled = false
	await ui.say("Voix", "Le voilà. Le premier Nœud. Brise-le.", TAV_VOICE)

	node_broken = true
	await ui.fade(0.8, 0.15, Color(0.8, 0.92, 1.0))
	crystal.visible = false
	crystal_light.visible = false
	nexus_shaft.visible = false
	for v in veins:
		v.visible = false
	_sfx("sceau_brise")
	_spawn_shards(Vector3(0, 2.0, -13))
	player.add_power()
	get_tree().create_timer(1.0).timeout.connect(_sfx.bind("absorption"))
	_apply_era(false)
	await ui.fade(0.0, 1.2, Color(0.8, 0.92, 1.0))

	await ui.say("Voix", "Tu sens cette chaleur ? Elle est à toi, maintenant… Garde-la bien.", TAV_VOICE)
	await ui.say("Voix", "Il en reste quatre.", TAV_VOICE)
	player.can_move = true
	await ui.title("Fin du prototype — Le Rivage", 3.0)
	busy = false


func _spawn_shards(origin: Vector3) -> void:
	var shard_mat := _mat(Color(0.7, 0.9, 1.0), VEIN, 2.0)
	for i in 14:
		var shard := _box(present_root, Vector3(0.18, 0.4, 0.18), origin, shard_mat)
		var angle := TAU * i / 14.0
		var dest := origin + Vector3(cos(angle) * randf_range(2.0, 4.0), randf_range(-1.5, 1.0), sin(angle) * randf_range(2.0, 4.0))
		var t := create_tween()
		t.set_parallel(true)
		t.tween_property(shard, "position", dest, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(shard, "rotation", Vector3(randf() * 6.0, randf() * 6.0, 0), 0.9)
		t.tween_property(shard, "scale", Vector3.ZERO, 1.6).set_delay(0.6)
		t.chain().tween_callback(shard.queue_free)
