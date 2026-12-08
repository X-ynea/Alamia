extends Node3D

## L'Âme est revenue après un échec (kind : le dernier danger, ex. « gardien_furieux »).
signal revived(kind: String)
## Chapitre 1, le Rivage.
## Le Rivage est construit à partir de data/rivage.json : chaque sous-zone est
## une dalle de neige ou de glace. Le contenu arrive étape par étape :
## étape 1, la banquise (banquise.gd) ; étape 2, le cimetière d'épaves (epaves.gd).

const TAV_VOICE := Color(0.7, 0.85, 1.0)
const MUSIC_DB := -6.0
const WIND_DB := -21.0
const SEA_Y := -1.0              # niveau de la mer : le Rivage la domine d'une petite falaise

var env: Environment
var sun: DirectionalLight3D
var camera: Camera3D
var player: Player
var ui: GameUI
var carnet: Carnet
var view: InscriptionView
var pause_menu: PauseMenu
var save_indicator: SaveIndicator
var _manual_save := false
var music: AudioStreamPlayer
var wind: AudioStreamPlayer
var world: Node3D
var banquise: Banquise
var epaves: Epaves
var maison: MaisonGardien
var port: Port                     # 1.3 : le port et ses cloches (avec la porte de glace, 1.3.3)
var jetee: Jetee                   # 1.3.1 : la jetée d'Ilo
var greve: Greve                   # 1.4 : la grève collante et le phare (1.4.1)
var wall_meshes: Array = []       # murs provisoires des intérieurs (cachés si la maison a ses modèles)
var golem: GolemGardien
var echos: Dictionary = {}       # id → EchoStatue (toutes les statues d'écho)
var snow_fx: CPUParticles3D
var sfx: Sfx                       # bruitages (data/sons.json)
var ground_mat: ShaderMaterial      # sol d'un seul tenant (couleurs des sous-zones fondues)
var in_flash := false              # pendant un flash, Tav ne fredonne pas
var flames := 5                    # vie de l'Âme (flammes bleues)
var flames_hud: FlamesHUD
var carnet_button: Button
var _invincible := 0.0
var _hum_timer := 0.0

var cam_offset := Vector3(14, 16, 14)
var cam_focus: Node3D = null      # la caméra suit ce nœud au lieu de l'Âme (petites scènes)
var cam_zoom := 14.0
var zones: Array = []            # sous-zones de data/rivage.json
var zone_id := ""                # sous-zone où se trouve Aël
var busy := false
var failures := 0
var last_hurt := ""                 # le dernier danger qui a touché l'Âme
var respawn_at := Vector3.INF       # où revenir après le prochain échec (sinon : début de la sous-zone)
var _carnet_prev_move := false
var _fail_lines_used := 0


func _ready() -> void:
	_setup_input()
	sfx = Sfx.new()
	add_child(sfx)
	_hum_timer = sfx.random_delay("tav.fredonne", Vector2(180, 420))
	_build_environment()
	world = Node3D.new()
	add_child(world)
	zones = Textes.rivage().get("sous_zones", [])
	_build_greybox()
	_spawn_player()
	_build_camera()
	_build_atmosphere()
	banquise = Banquise.new()
	world.add_child(banquise)
	banquise.setup(self)
	var habillage := Habillage.new()
	habillage.name = "Habillage"
	add_child(habillage)
	habillage.setup(self)
	epaves = Epaves.new()
	world.add_child(epaves)
	epaves.setup(self, banquise.rongeur)
	if epaves.echo_statue:
		echos[epaves.echo_statue.id] = epaves.echo_statue
	for d in Textes.rivage().get("murmures", {}).get("liste", []):
		var m := Murmure.new()
		world.add_child(m)
		m.setup(self, d)
	for d in Textes.rivage().get("echos", {}).get("liste", []):
		var statue := EchoStatue.new()
		world.add_child(statue)
		statue.setup(self, d)
		echos[statue.id] = statue
	_build_audio()
	ui = GameUI.new()
	add_child(ui)
	carnet = Carnet.new()
	add_child(carnet)
	carnet.known_words = GameState.words
	carnet.read = GameState.read
	carnet.heard_tav = GameState.heard_tav
	carnet.heard = GameState.heard
	carnet.flags = GameState.flags
	carnet.items = GameState.items
	carnet.map.zones = zones
	carnet.map.visited = GameState.visited
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	flames_hud = FlamesHUD.new()
	hud_layer.add_child(flames_hud)
	# Bouton du carnet, toujours visible en haut à droite.
	carnet_button = Button.new()
	carnet_button.text = "Carnet  [C]"
	carnet_button.add_theme_font_size_override("font_size", 22)
	carnet_button.anchor_left = 1.0
	carnet_button.anchor_right = 1.0
	carnet_button.offset_left = -190
	carnet_button.offset_right = -20
	carnet_button.offset_top = 18
	carnet_button.offset_bottom = 62
	carnet_button.focus_mode = Control.FOCUS_NONE
	carnet_button.pressed.connect(toggle_carnet)
	hud_layer.add_child(carnet_button)
	flames = int(Textes.rivage().get("vie", {}).get("flammes", 5))
	flames_hud.max_flames = flames
	flames_hud.set_flames(flames)
	view = InscriptionView.new()
	add_child(view)
	maison = MaisonGardien.new()
	world.add_child(maison)
	maison.setup(self)
	var gd: Dictionary = Textes.rivage().get("gardien_corrompu", {})
	if not gd.is_empty():
		golem = GolemGardien.new()
		world.add_child(golem)
		golem.setup(self, gd)
		golem.obstacles = (get_node("Habillage") as Habillage).obstacles
	port = Port.new()
	world.add_child(port)
	port.setup(self)
	jetee = Jetee.new()
	world.add_child(jetee)
	jetee.setup(self)
	greve = Greve.new()
	world.add_child(greve)
	greve.setup(self)
	if greve.phare and greve.phare.echo_statue:
		echos[greve.phare.echo_statue.id] = greve.phare.echo_statue
	save_indicator = SaveIndicator.new()
	add_child(save_indicator)
	GameState.saved.connect(_on_saved)
	pause_menu = PauseMenu.new()
	pause_menu.ch = self
	add_child(pause_menu)
	pause_menu.quit_to_title.connect(func(): get_tree().change_scene_to_file("res://scenes/title.tscn"))
	Options.changed.connect(_apply_options)
	_apply_options()
	player.target_changed.connect(ui.show_prompt)

	# Nouvelle partie ou partie chargée : on part du début de la sous-zone.
	var start: String = GameState.zone if GameState.zone != "" else str(Textes.rivage().get("depart", "banquise"))
	_place_at_zone(start)
	# Sauvegarde manuelle : on reprend à l'endroit exact, s'il est sûr.
	if GameState.pos.size() == 2:
		var here := Vector3(float(GameState.pos[0]), 0.1, float(GameState.pos[1]))
		if is_walkable(here) and zone_at(here) == start:
			player.global_position = here
			_snap_camera()
	_enter_zone(start, false)
	if GameState.flags.get("reveil_vu", false):
		_resume()
	else:
		_intro()


# ---------------------------------------------------------------- Contrôles

## Les touches sont créées par les options (scripts/options.gd).
func _setup_input() -> void:
	if not InputMap.has_action("pause"):
		Options.setup_input()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("carnet"):
		toggle_carnet()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if carnet.visible:
			toggle_carnet()
		elif not view.is_open:
			pause_menu.open()


## Options graphiques qui dépendent de la scène (environnement, soleil, particules).
func _apply_options() -> void:
	Options.apply_environment(env, sun)
	if snow_fx:
		snow_fx.amount = maxi(1, Options.particles(500))
		snow_fx.emitting = Options.particles(500) > 0
	if player:
		player.set_particles(Options.particles(14))


func _on_saved() -> void:
	if save_indicator:
		save_indicator.flash("Partie sauvegardée" if _manual_save else "Sauvegarde…")
	_manual_save = false


## Pourquoi on ne peut pas sauvegarder ici (texte vide : c'est possible).
func save_blocked_reason() -> String:
	if busy or ui.busy or view.is_open or not player.can_move:
		return "Impossible pendant une scène."
	if golem and zone_id in GolemGardien.ZONES:
		var g := golem.global_position
		var p := player.global_position
		if golem.freeze > 0.0 or Vector2(g.x - p.x, g.z - p.z).length() < 10.0:
			return "Le Gardien est trop près."
	if zone_id == Banquise.ZONE and banquise and (banquise.stress > 0.02 or not banquise.is_safe(Vector3(player.global_position.x, 0, player.global_position.z))):
		return "La glace est trop fragile ici."
	if zone_id == Epaves.ZONE and epaves:
		var p2 := player.global_position
		for b in epaves.boules:
			if b.active() and Vector2(b.global_position.x - p2.x, b.global_position.z - p2.z).length() < 7.0:
				return "Une boule de neige approche."
		var bp := epaves.bloc.global_position
		if epaves.bloc.is_awake() and Vector2(bp.x - p2.x, bp.z - p2.z).length() < 6.0:
			return "Le bloc à griffes est trop près."
	if zone_id in Port.ZONES and jetee:
		var why := jetee.save_blocked()
		if why != "":
			return why
	if greve:
		var why2 := greve.save_blocked()
		if why2 != "":
			return why2
	return ""


## Sauvegarde manuelle (menu pause) : la partie reprendra à cet endroit précis.
func save_here() -> bool:
	if save_blocked_reason() != "":
		return false
	GameState.zone = zone_id
	GameState.pos = [snappedf(player.global_position.x, 0.01), snappedf(player.global_position.z, 0.01)]
	_manual_save = true
	return GameState.save(true)


func toggle_carnet() -> void:
	if carnet.visible:
		carnet.close()
		player.can_move = _carnet_prev_move
	elif not busy and not ui.busy and not view.is_open:
		_carnet_prev_move = player.can_move
		player.can_move = false
		carnet.map.visited = GameState.visited
		carnet.map.set_state(zone_id, player.global_position)
		carnet.open()


# ---------------------------------------------------------------- Ambiance

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.58, 0.7)
	# Ombres froides (ambiance bleutée) contre un soleil bas, doré.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.7, 0.92)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_density = 0.0018
	env.fog_light_color = Color(0.86, 0.84, 0.92)
	# Version ordinateur (Forward+) : ombres de contact et couleurs un peu plus franches.
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.18
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	# Contre les bandes d'ombre sur les grands sols plats (soleil bas).
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 2.5
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_blend_splits = true
	sun.rotation_degrees = Vector3(-34, 38, 0)
	sun.light_color = Color(1.0, 0.86, 0.72)
	sun.light_energy = 1.2
	add_child(sun)
	# Lumière de rebond froide, venue du ciel de l'autre côté.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-60, -140, 0)
	fill.light_color = Color(0.55, 0.68, 1.0)
	fill.light_energy = 0.18
	add_child(fill)


func _build_audio() -> void:
	music = _loop_player("res://assets/audio/theme_principal.ogg", MUSIC_DB)
	music.bus = &"Musique"
	wind = _loop_player("res://assets/audio/vent_glace.ogg", WIND_DB)
	wind.bus = &"Effets"


func _loop_player(path: String, db: float) -> AudioStreamPlayer:
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	p.play()
	return p


func stop_audio() -> void:
	for p in [music, wind]:
		if p:
			p.stop()
			p.stream = null
	if sfx:
		sfx.stop_all()


## Lire une inscription : vue rapprochée des glyphes, puis, selon ce qu'Aël
## sait, la vraie traduction, ou la version de Tav (notée dans le carnet).
## `wear` : usure forcée (< 0 : celle des données) ; `caption` : texte sous les glyphes.
func read_inscription(id: String, wear := -1.0, caption := "") -> void:
	var e := Inscriptions.entry(id)
	if e.is_empty():
		return
	busy = true
	var could_move: bool = player.can_move
	player.can_move = false
	var real := carnet.real_known(id)
	var translation := ("« %s »" % e.get("vraie", "")) if real else caption
	carnet.note_read(id)
	GameState.read = carnet.read
	var glyphs := str(e.get("glyphes", ""))
	# Une ligne ajoutée d'une autre main (ex. le Gardien, dans le registre) ;
	# Tav ne la lit pas.
	var extra: Dictionary = e.get("ligne_gardien", {})
	await view.show_text(str(e.get("nom", "")), glyphs, Inscriptions.gloss(glyphs, carnet.known_words),
			translation, in_flash, wear if wear >= 0.0 else float(e.get("usure", 0.5)), 0.0,
			str(extra.get("glyphes", "")))
	var tav := str(e.get("tav", ""))
	if not real and tav != "" and not e.get("cache", false):
		await ui.say("Voix", "Laisse-moi te la lire… « %s »" % tav, TAV_VOICE)
		if carnet.note_tav(id) and e.get("carnet", false):
			GameState.heard_tav = carnet.heard_tav
			notify_learned("Noté dans le carnet : « %s » (lu par Tav)" % tav)
	GameState.save()
	busy = false
	player.can_move = could_move


func _exit_tree() -> void:
	Models.release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		stop_audio()


# ---------------------------------------------------------------- Maquette

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


func _box(size: Vector3, pos: Vector3, m: Material, collide := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		col.shape = bs
		body.add_child(col)
		body.add_child(mi)
		world.add_child(body)
	else:
		mi.position = pos
		world.add_child(mi)
	return mi


func _rect_center(r: Array) -> Vector3:
	return Vector3((r[0] + r[2]) * 0.5, 0, (r[1] + r[3]) * 0.5)


func _build_greybox() -> void:
	# Mer libre autour du Rivage (on ne peut pas y aller : voir is_walkable).
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 260)
	sea.mesh = plane
	sea.material_override = Decor.water()
	sea.position = Vector3(10, SEA_Y, 10)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(sea)
	_box(Vector3(260, 1, 260), Vector3(10, SEA_Y - 1.8, 10), _mat(Color(0.05, 0.1, 0.18)), true)
	# Chaque sous-zone : un plateau de neige ou de glace qui domine la mer,
	# bordé de falaises (roche en couches, ou glace) et parcouru de veines de givre.
	var height := 0.0
	var bottom := SEA_Y - 1.2
	ground_mat = _make_ground()
	for z in zones:
		var mat: Material = ground_mat
		if z.get("interieur", false):
			var c: Array = z["sol"]
			mat = _mat(Color(c[0], c[1], c[2]))
		var clear_ice: Array = z.get("glace_claire", [])
		for r in zone_rects(z):
			height += 0.002  # évite le scintillement entre dalles qui se chevauchent
			var top := 0.1 + height
			var size := Vector3(r[2] - r[0], top - bottom, r[3] - r[1])
			var floor_box := _box(size, _rect_center(r) + Vector3(0, (top + bottom) * 0.5, 0), mat, true)
			# Glace claire (bassin du port) : on y marche, mais c'est le port
			# qui la dessine (eau sombre, barques prises dessous).
			if r in clear_ice:
				floor_box.visible = false
	_build_shorelines()
	_scatter_props()
	# Murs des intérieurs (maison du Gardien), avec une ouverture pour la porte.
	for z in zones:
		if z.get("interieur", false):
			_build_walls(z)
		if z.get("galets", false):
			_build_pebbles(z)
		for c in z.get("clotures", []):
			_build_net(Vector2(c[0], c[1]), Vector2(c[2], c[3]))
	# Dangers provisoires (glace fine) en bleu sombre.
	for d in Textes.rivage().get("dangers", []):
		var r: Array = d["rect"]
		_box(Vector3(r[2] - r[0], 0.05, r[3] - r[1]), _rect_center(r) + Vector3(0, 0.03, 0), _mat(Color(0.2, 0.32, 0.5)))
	# Bords du monde.
	for b in [[Vector3(220, 6, 1), Vector3(10, 3, 110)], [Vector3(220, 6, 1), Vector3(10, 3, -90)],
			[Vector3(1, 6, 220), Vector3(-90, 3, 10)], [Vector3(1, 6, 220), Vector3(110, 3, 10)]]:
		_box(b[0], b[1], _mat(Color(0.6, 0.66, 0.75)), true)


## Le sol de tout le Rivage : une seule matière, qui connaît les rectangles et
## les couleurs des sous-zones et passe de l'une à l'autre en douceur.
func _make_ground() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	var rects: Array = []
	var cols: Array = []
	for z in zones:
		if z.get("interieur", false):
			continue
		var c: Array = z["sol"]
		var ice := 1.0 if z["id"] in ["banquise", "baie", "porte"] else 0.0
		var col := Color(c[0], c[1], c[2]) * (0.72 if ice > 0.0 else 0.8)
		for r in zone_rects(z):
			rects.append(Vector4(r[0], r[1], r[2], r[3]))
			cols.append(Vector4(col.r, col.g, col.b, ice))
	m.set_shader_parameter("zone_rects", rects)
	m.set_shader_parameter("zone_cols", cols)
	m.set_shader_parameter("zone_count", rects.size())
	m.set_shader_parameter("sea_y", SEA_Y)
	return m


## Bords irréguliers : des blocs de neige et de glace le long des rives,
## là où une sous-zone donne sur l'eau (pas entre deux sous-zones).
func _build_shorelines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var snow := Decor.snow(Color(0.64, 0.71, 0.82), 0.0, 0.12)
	var ice := Decor.snow(Color(0.58, 0.74, 0.9), 1.0, 0.08)
	var foam := ShaderMaterial.new()
	foam.shader = load("res://shaders/foam.gdshader")
	for z in zones:
		if z.get("interieur", false) or z.get("rive_droite", false):
			continue
		# Sentier tordu et cachette : bords à peine ondulés (sinon raccourcis).
		var amp := 0.12 if (z.has("chemin") and not z.has("glace_claire")) or z["id"] == "filets" else 1.0
		for r in zone_rects(z):
			if r in z.get("glace_claire", []):
				continue       # bords du bassin : dessinés par le port
			_shore_rect(r, rng, snow, ice, foam, amp)


## Côte d'une sous-zone : on fait le tour du rectangle (coins arrondis) et, là
## où il donne sur l'eau, la rive avance d'une distance qui ondule (bruit). On
## construit une seule surface : un rebord de neige, puis une falaise bosselée
## qui descend sous la mer. Plus de blocs rectangulaires.
const SHORE_STEP := 0.45

func _shore_rect(r: Array, rng: RandomNumberGenerator, snow: Material, ice: Material, foam: Material, amp := 1.0) -> void:
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	# Tour du rectangle : [point du bord, normale vers l'extérieur].
	var corners := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	var normals := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	var pts: Array = []
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var n: Vector2 = normals[i]
		var count := maxi(1, int(a.distance_to(b) / SHORE_STEP))
		for k in count:
			pts.append([a.lerp(b, float(k) / count), n])
		# Coin : la normale tourne d'un quart de tour autour du coin.
		var n2: Vector2 = normals[(i + 1) % 4]
		for k in range(0, 5):
			var t := float(k) / 4.0
			pts.append([b, n.slerp(n2, t).normalized()])
	var count_all := pts.size()
	# Côté eau (1) ou côté d'une autre sous-zone (0), adouci le long du tour.
	var water: Array = []
	for e in pts:
		var probe: Vector2 = e[0] + e[1] * 1.0
		water.append(0.0 if _in_rects(Vector3(probe.x, 0, probe.y)) else 1.0)
	var smooth: Array = []
	for i in count_all:
		var acc := 0.0
		for k in range(-3, 4):
			acc += water[(i + k + count_all) % count_all]
		smooth.append(acc / 7.0)
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.2
	var detail := FastNoiseLite.new()
	detail.seed = 91
	detail.frequency = 0.8
	var top := 0.1
	var low := SEA_Y - 1.4
	# Anneaux de la falaise : (avancée en plus, hauteur).
	var rings: Array = []   # pour chaque point : [intérieur, rebord, lèvre, milieu, pied]
	for i in count_all:
		var p: Vector2 = pts[i][0]
		var n: Vector2 = pts[i][1]
		var w: float = smooth[i]
		# Grandes anses et caps (jusqu'à 3,5 m), plus de petites dentelures.
		var big := clampf(0.5 + 0.8 * noise.get_noise_2d(p.x, p.y), 0.0, 1.0)
		var d := maxf(0.0, w * amp * (0.3 + 3.2 * big + 0.45 * detail.get_noise_2d(p.x, p.y)))
		# Jamais trop près d'un autre lieu : il reste de l'eau entre les deux
		# (sinon on croirait pouvoir passer, ex. le port et la cachette).
		while d > 0.0 and _in_rects(Vector3(p.x + n.x * (d + 1.4), 0, p.y + n.y * (d + 1.4)), r):
			d = maxf(0.0, d - 0.2)
		var bump := noise.get_noise_2d(p.x * 3.1 + 40.0, p.y * 3.1) * 0.35 * w
		var o := p + n * d
		rings.append([
			Vector3(p.x, top, p.y),
			Vector3(o.x, top - 0.02, o.y),
			Vector3(o.x + n.x * 0.08, top - 0.22, o.y + n.y * 0.08),
			Vector3(o.x + n.x * (0.12 + bump), (top + SEA_Y) * 0.5, o.y + n.y * (0.12 + bump)),
			Vector3(o.x + n.x * (0.35 + bump * 0.5), low, o.y + n.y * (0.35 + bump * 0.5)),
		])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count_all:
		var j := (i + 1) % count_all
		if smooth[i] < 0.01 and smooth[j] < 0.01:
			continue      # bord partagé avec une autre sous-zone : rien à construire
		var ra: Array = rings[i]
		var rb: Array = rings[j]
		var out := Vector3(pts[i][1].x, 0, pts[i][1].y)
		for k in 4:
			var want := Vector3.UP if k == 0 else out
			_shore_tri(st, ra[k], rb[k], rb[k + 1], want)
			_shore_tri(st, ra[k], rb[k + 1], ra[k + 1], want)
	st.generate_normals()
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = ground_mat
		world.add_child(mi)
		# On marche jusqu'au vrai bord : le rebord a un sol, et compte dans la zone praticable.
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		col.shape = mesh.create_trimesh_shape()
		body.add_child(col)
		world.add_child(body)
		var outline := PackedVector2Array()
		for i in count_all:
			var o: Vector3 = rings[i][1]
			var n: Vector2 = pts[i][1]
			# Un peu en retrait du bord, pour que l'Âme ne dépasse pas dans le vide.
			var back := minf(0.3, Vector2(o.x, o.z).distance_to(pts[i][0]))
			outline.append(Vector2(o.x, o.z) - n * back)
		_shores.append({"rect": Rect2(outline[0], Vector2.ZERO).expand(Vector2(r[0], r[1])).expand(Vector2(r[2], r[3])), "poly": outline})
		for q in outline:
			_shores[-1]["rect"] = (_shores[-1]["rect"] as Rect2).expand(q)
	# Écume, blocs de glace et rochers au pied de la falaise.
	var since := 99.0
	for i in count_all:
		since += SHORE_STEP
		if smooth[i] < 0.6 or since < 2.2:
			continue
		since = 0.0
		var n: Vector2 = pts[i][1]
		var q := Vector2(rings[i][3].x, rings[i][3].z)
		var fm := PlaneMesh.new()
		fm.size = Vector2(2.4, 1.3)
		var f := MeshInstance3D.new()
		f.mesh = fm
		f.material_override = foam
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.position = Vector3(q.x + n.x * 0.55, SEA_Y + 0.03, q.y + n.y * 0.55)
		f.rotation.y = atan2(n.x, n.y)
		world.add_child(f)
		if rng.randf() < 0.45:
			var c2 := q + n * rng.randf_range(0.3, 1.0)
			var c := Decor.chunk(world, Vector3(c2.x, SEA_Y - 0.3, c2.y), rng.randf_range(0.7, 1.5), ice if rng.randf() < 0.5 else snow, rng)
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif rng.randf() < 0.4:
			Decor.rock(world, Vector3(q.x + n.x * 0.4, SEA_Y - 0.1, q.y + n.y * 0.4), rng.randf_range(0.5, 0.9), rng)


## Un triangle tourné du bon côté (Godot : face avant dans le sens horaire).
func _shore_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, want: Vector3) -> void:
	var cr := (b - a).cross(c - a)
	if cr.length_squared() < 1e-10:
		return
	if cr.dot(want) > 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _build_atmosphere() -> void:
	# Neige qui souffle vers le nord, vers le Nœud (l'appel de Tav).
	snow_fx = CPUParticles3D.new()
	snow_fx.amount = 500
	snow_fx.lifetime = 6.0
	snow_fx.preprocess = 6.0
	snow_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow_fx.emission_box_extents = Vector3(20, 4, 20)
	snow_fx.direction = Vector3(0.1, -0.35, -1.0)
	snow_fx.spread = 12.0
	snow_fx.initial_velocity_min = 1.5
	snow_fx.initial_velocity_max = 3.0
	snow_fx.gravity = Vector3(0, -0.4, 0)
	var flake := SphereMesh.new()
	flake.radius = 0.035
	flake.height = 0.07
	flake.radial_segments = 4
	flake.rings = 2
	flake.material = Decor.glow(Color(0.95, 0.97, 1.0), 0.4)
	snow_fx.mesh = flake
	add_child(snow_fx)
	# Bords de l'écran légèrement assombris.
	var layer := CanvasLayer.new()
	layer.layer = 1
	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/vignette.gdshader")
	vignette.material = vm
	# Effet « maquette » : haut et bas de l'écran légèrement flous.
	var tilt := ColorRect.new()
	tilt.set_anchors_preset(Control.PRESET_FULL_RECT)
	tilt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/tiltshift.gdshader")
	tilt.material = tm
	layer.add_child(tilt)
	layer.add_child(vignette)
	add_child(layer)


## Petits objets sur les sous-zones encore « vides » (rochers enneigés, herbes
## sèches prises dans le givre). Les étapes construites ont leur propre décor.
func _scatter_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5151
	var drift_mat := Decor.snow(Color(0.7, 0.76, 0.87), 0.0, 0.14, 1.0)
	for z in zones:
		if z["id"] in ["banquise", "epaves", "gardien", "filets", "sentier", "port", "jetee", "porte", "greve", "phare"] or z.get("interieur", false):
			continue
		var r: Array = z["rect"]
		var area: float = (r[2] - r[0]) * (r[3] - r[1])
		var d: Array = z["depart"]
		for k in int(area / 14.0):
			var p := Vector3(rng.randf_range(r[0] + 1.0, r[2] - 1.0), 0.1, rng.randf_range(r[1] + 1.0, r[3] - 1.0))
			if Vector2(p.x - d[0], p.z - d[1]).length() < 3.0 or zone_at(p) != z["id"]:
				continue
			if _near_door(p, 4.5):
				continue      # le seuil d'une maison reste dégagé (la porte arrachée s'y voit)
			var roll := rng.randf()
			var icy: bool = z["id"] in ["greve", "baie", "porte", "phare", "recif"]
			if roll < 0.3:
				# Rochers (modèles de l'autrice), parfois une herbe à leur pied.
				# Rochers nus (pas de mousse dans le monde gelé), avec de la neige dessus.
				var rock := "rochers/rochers_%d.glb" % rng.randi_range(1, 4)
				if Models.snow(Models.spawn(world, rock, p, rng.randf() * TAU, rng.randf_range(0.5, 1.0))) == null:
					Decor.rock(world, p, rng.randf_range(0.4, 1.0), rng)
			elif icy and roll < 0.42:
				# Glace : blocs, pics, stalagmites, sur la grève et la côte gelée.
				Models.spawn(world, ["glace/glace_1.glb", "glace/glace_2.glb", "glace/glace_2_eclats.glb",
						"glace/glace_3_pics.glb", "glace/stalagmite.glb", "glace/glace_4_cubes.glb",
						"glace/bloc_glace_1.glb", "glace/glace_5.glb"][rng.randi() % 8], p, rng.randf() * TAU,
						rng.randf_range(0.25, 0.45))
			elif roll < 0.5:
				Decor.drift(world, p, rng.randf_range(0.6, 1.3), drift_mat, rng)
			elif roll < 0.62:
				# (plus d'herbes sèches : pas de végétation dans le monde gelé)
				Decor.drift(world, p, rng.randf_range(0.4, 0.8), drift_mat, rng)


## Près de la porte d'un intérieur (côté extérieur) ?
func _near_door(p: Vector3, radius: float) -> bool:
	for z in zones:
		var door: Dictionary = z.get("porte", {})
		if door.is_empty():
			continue
		var r: Array = z["rect"]
		var c := float(door.get("centre", 0.0))
		var at: Vector2
		match str(door.get("cote", "")):
			"est": at = Vector2(r[2] + 1.5, c)
			"ouest": at = Vector2(r[0] - 1.5, c)
			"nord": at = Vector2(c, r[1] - 1.5)
			_: at = Vector2(c, r[3] + 1.5)
		if Vector2(p.x, p.z).distance_to(at) < radius:
			return true
	# Les passages du village (habillage.json) restent dégagés, et rien sous les ruines.
	if _keep_clear.is_empty():
		var hd := Textes.load_json("res://data/habillage.json")
		for g in hd.get("passages", []):
			var a := Vector2(g["gauche"][0], g["gauche"][1])
			var b := Vector2(g["droite"][0], g["droite"][1])
			_keep_clear.append([(a + b) * 0.5, a.distance_to(b) * 0.5 + 2.5])
		for r in hd.get("ruines", []):
			_keep_clear.append([Vector2(r["pos"][0], r["pos"][1]), 3.6 * float(r.get("echelle", 1.0))])
		_keep_clear.append([Vector2.INF, 0.0])
	for k in _keep_clear:
		if Vector2(p.x, p.z).distance_to(k[0]) < float(k[1]):
			return true
	return false


var _keep_clear: Array = []


## Murs d'un intérieur ; le côté qui a la porte est coupé en deux.
func _build_walls(z: Dictionary) -> void:
	var r: Array = z["rect"]
	var wall := _mat(Color(0.45, 0.4, 0.36))
	var door: Dictionary = z.get("porte", {})
	var sides := {
		"nord": [Vector2(r[0], r[1]), Vector2(r[2], r[1])],
		"sud": [Vector2(r[0], r[3]), Vector2(r[2], r[3])],
		"ouest": [Vector2(r[0], r[1]), Vector2(r[0], r[3])],
		"est": [Vector2(r[2], r[1]), Vector2(r[2], r[3])],
	}
	for side in sides:
		var a: Vector2 = sides[side][0]
		var b: Vector2 = sides[side][1]
		if door.get("cote", "") == side:
			var dir := (b - a).normalized()
			var along := float(door["centre"]) - (a.x if side in ["nord", "sud"] else a.y)
			var half := float(door.get("largeur", 2.4)) * 0.5
			_wall_segment(a, a + dir * (along - half), wall)
			_wall_segment(a + dir * (along + half), b, wall)
			# Linteau au-dessus de la porte.
			var m := a + dir * along
			var lintel := Vector3(0.4, 0.8, 0.4)
			if side in ["nord", "sud"]:
				lintel.x = half * 2.0
			else:
				lintel.z = half * 2.0
			wall_meshes.append(_box(lintel, Vector3(m.x, 2.6, m.y), wall))
		else:
			_wall_segment(a, b, wall)


## Galets : un sol de petits cailloux sombres, et des blocs de glace sur le
## bord côté mer, pour que le sentier ressemble à un bout de rivage.
func _build_pebbles(z: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var stone := _mat(Color(0.36, 0.37, 0.42))
	var stone2 := _mat(Color(0.46, 0.46, 0.5))
	for r in zone_rects(z):
		_pebbles_in(r, rng, stone, stone2)


func _pebbles_in(r: Array, rng: RandomNumberGenerator, stone: Material, stone2: Material) -> void:
	var area: float = (r[2] - r[0]) * (r[3] - r[1])
	for k in int(area * 2.5):
		var m := MeshInstance3D.new()
		m.mesh = Decor.sphere_mesh(1.0, 6, 3)
		m.material_override = stone if rng.randf() < 0.6 else stone2
		var s := rng.randf_range(0.06, 0.16)
		m.scale = Vector3(s * rng.randf_range(1.0, 1.6), s * 0.45, s)
		m.rotation.y = rng.randf() * TAU
		m.position = Vector3(rng.randf_range(r[0], r[2]), 0.12, rng.randf_range(r[1], r[3]))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(m)


## Filets de pêche gelés tendus entre des piquets : on ne les traverse pas.
func _build_net(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var mid := (a + b) * 0.5
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var post := _mat(Color(0.33, 0.27, 0.22))
	var net := ShaderMaterial.new()
	net.shader = load("res://shaders/net.gdshader")
	var rope := _mat(Color(0.55, 0.5, 0.42))
	# Collision invisible.
	var body := StaticBody3D.new()
	body.position = Vector3(mid.x, 0.8, mid.y)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length + 0.2, 1.6, 0.3) if along_x else Vector3(0.3, 1.6, length + 0.2)
	col.shape = bs
	body.add_child(col)
	world.add_child(body)
	# Piquets.
	var n := maxi(1, int(length / 1.5))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_box(Vector3(0.12, 1.7, 0.12), Vector3(p.x, 0.85, p.y), post)
	# Deux épaisseurs de filet (un mur de filets qu'on ne voit pas à travers
	# d'un coup d'œil), des flotteurs de liège, deux cordes, du givre en haut.
	for off in [-0.06, 0.06]:
		var sz := Vector3(length, 1.5, 0.02) if along_x else Vector3(0.02, 1.5, length)
		var o := Vector3(0, 0, off) if along_x else Vector3(off, 0, 0)
		_box(sz, Vector3(mid.x, 0.8, mid.y) + o, net)
	var cork := _mat(Color(0.62, 0.45, 0.28))
	var floats := maxi(2, int(length / 0.7))
	for k in floats:
		var p := a.lerp(b, (k + 0.5) / floats)
		var m := MeshInstance3D.new()
		m.mesh = Decor.sphere_mesh(0.09, 6, 4)
		m.material_override = cork
		m.position = Vector3(p.x, 1.38 - 0.06 * (k % 2), p.y)
		world.add_child(m)
	for h in [1.4, 0.2]:
		var rs := Vector3(length, 0.04, 0.04) if along_x else Vector3(0.04, 0.04, length)
		_box(rs, Vector3(mid.x, h, mid.y), rope)
	var frost := Vector3(length, 0.08, 0.12) if along_x else Vector3(0.12, 0.08, length)
	_box(frost, Vector3(mid.x, 1.45, mid.y), Decor.snow(Color(0.8, 0.85, 0.93), 0.0, 0.1))


func _wall_segment(a: Vector2, b: Vector2, m: Material) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var mid := (a + b) * 0.5
	var size := Vector3(length + 0.4, 3, 0.4) if absf(b.x - a.x) > absf(b.y - a.y) else Vector3(0.4, 3, length + 0.4)
	wall_meshes.append(_box(size, Vector3(mid.x, 1.5, mid.y), m, true))


func _spawn_player() -> void:
	player = Player.new()
	player.walkable = is_walkable
	add_child(player)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14.0
	camera.near = 0.1
	camera.far = 300.0
	add_child(camera)
	camera.current = true
	player.camera = camera
	_snap_camera()


func _snap_camera() -> void:
	camera.global_position = player.global_position + cam_offset
	camera.look_at(player.global_position, Vector3.UP)


func _process(delta: float) -> void:
	_hum(delta)
	_invincible = maxf(0.0, _invincible - delta)
	if camera and player:
		var focus: Vector3 = cam_focus.global_position if cam_focus else player.global_position
		camera.global_position = camera.global_position.lerp(focus + cam_offset, 1.0 - exp(-delta * 3.0 if cam_focus else -delta * 5.0))
		camera.size = lerpf(camera.size, cam_zoom, 1.0 - exp(-delta * 3.0))
	if snow_fx and player:
		snow_fx.global_position = player.global_position + Vector3(0, 5, 6)
	if busy or player == null:
		return
	var here := zone_at(player.global_position)
	if here != "" and here != zone_id:
		_enter_zone(here, true)
	if player.can_move and in_danger(player.global_position):
		fail()


# ---------------------------------------------------------------- Sous-zones

func zone_data(id: String) -> Dictionary:
	for z in zones:
		if z["id"] == id:
			return z
	return {}


## Sous-zone sous une position : la plus petite qui la contient
## (le récif est dans la baie, la maison est à part…).
func zone_at(pos: Vector3) -> String:
	var best := ""
	var best_area := INF
	for z in zones:
		for r in zone_rects(z):
			if pos.x >= r[0] and pos.x <= r[2] and pos.z >= r[1] and pos.z <= r[3]:
				var area: float = (r[2] - r[0]) * (r[3] - r[1])
				if area < best_area:
					best = z["id"]
					best_area = area
	return best


## Tous les rectangles d'une sous-zone : le principal, plus son « chemin ».
static func zone_rects(z: Dictionary) -> Array:
	var list: Array = [z["rect"]]
	list.append_array(z.get("chemin", []))
	return list


## On ne marche que sur les sous-zones (pas sur l'eau autour).
var _shores: Array = []        # contours réels des rives : {rect (boîte), poly}


## Dans un rectangle de sous-zone (`skip` : sauf celui-ci).
func _in_rects(pos: Vector3, skip: Array = []) -> bool:
	for z in zones:
		for r in zone_rects(z):
			if r == skip:
				continue
			if pos.x >= r[0] and pos.x <= r[2] and pos.z >= r[1] and pos.z <= r[3]:
				return true
	return false


func is_walkable(pos: Vector3) -> bool:
	# Pendant le flash d'Ilo, le souvenir ne couvre que le port et le village.
	if in_flash and port and port.flash and port.flash.active and not port.flash.walkable(pos):
		return false
	var q := Vector2(pos.x, pos.z)
	for s in _shores:
		if (s["rect"] as Rect2).has_point(q) and Geometry2D.is_point_in_polygon(q, s["poly"]):
			return true
	for z in zones:
		for r in zone_rects(z):
			if pos.x >= r[0] and pos.x <= r[2] and pos.z >= r[1] and pos.z <= r[3]:
				return true
	return false


func in_danger(pos: Vector3) -> bool:
	for d in Textes.rivage().get("dangers", []):
		var r: Array = d["rect"]
		if pos.x >= r[0] and pos.x <= r[2] and pos.z >= r[1] and pos.z <= r[3]:
			return true
	return false


func _place_at_zone(id: String) -> void:
	var z := zone_data(id)
	var p: Array = z.get("depart", [0, 0])
	player.global_position = Vector3(p[0], 0.1, p[1])
	player.velocity = Vector3.ZERO
	if camera:
		_snap_camera()


## Entrée dans une sous-zone : on l'annonce et on enregistre la partie.
func _enter_zone(id: String, announce: bool) -> void:
	zone_id = id
	if in_flash:
		return          # un souvenir : ni annonce, ni sauvegarde, ni changement de musique
	GameState.zone = id
	if not (id in GameState.visited):
		GameState.visited.append(id)
	GameState.save()
	_apply_light(id, announce)
	if announce:
		ui.toast(zone_data(id).get("nom", id))
		_first_help(id, 3.2)
	if id == "village" and golem and not GameState.flags.get("village_vu", false) and not busy:
		_village_intro()
	else:
		_zone_music(id)


const THEME := "res://assets/audio/theme_principal.ogg"
const VILLAGE_MUSIC := "res://assets/audio/village_a_change_in_the_wind.ogg"
var music_path := THEME


## La musique du lieu : « A change in the wind » au village et chez le Gardien
## (une fois le plan d'arrivée vu), le thème ailleurs. Fondu entre les deux.
func _zone_music(id: String) -> void:
	var want := VILLAGE_MUSIC if id in ["village", "gardien"] and GameState.flags.get("village_vu", false) else THEME
	if music == null or want == music_path or not ResourceLoader.exists(want):
		return
	music_path = want
	var stream := load(want) as AudioStreamOggVorbis
	stream.loop = true
	var t := create_tween()
	t.tween_property(music, "volume_db", -60.0, 1.2)
	t.tween_callback(func():
		music.stream = stream
		music.play())
	t.tween_property(music, "volume_db", MUSIC_DB, 2.5)


## Première entrée dans le village : la musique se tait, un silence, puis le
## rugissement ; la caméra montre le Gardien qui crie (l'Âme ne bouge plus),
## revient, et la musique du village commence.
func _village_intro() -> void:
	GameState.flags["village_vu"] = true
	busy = true
	player.can_move = false
	player.velocity = Vector3.ZERO
	create_tween().tween_property(music, "volume_db", -60.0, 1.0)
	await get_tree().create_timer(2.0).timeout       # fondu court, puis ~1 s de silence
	cam_focus = golem.focus
	cam_zoom = 8.5
	await get_tree().create_timer(0.6).timeout
	golem.roar(player.global_position, false, false)
	sfx.play("golem.rugissement")
	var guard := 0
	while golem.is_screaming() and guard < 900:
		guard += 1
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	cam_focus = null
	cam_zoom = 14.0
	_zone_music(zone_id)
	await get_tree().create_timer(0.8).timeout
	busy = false
	player.can_move = true


## Chaque lieu a sa lumière (data/rivage.json → « lumiere ») ; sans réglage,
## on garde la lumière dorée par défaut. Transition douce en changeant de lieu.
func _apply_light(id: String, smooth: bool) -> void:
	var l: Dictionary = zone_data(id).get("lumiere", {})
	var c: Array = l.get("soleil", [1.0, 0.86, 0.72])
	var col := Color(c[0], c[1], c[2])
	var energy := float(l.get("energie", 1.08))
	var fog := float(l.get("brume", 0.0018))
	if not smooth:
		sun.light_color = col
		sun.light_energy = energy
		env.fog_density = fog
		return
	var t := create_tween().set_parallel(true)
	t.tween_property(sun, "light_color", col, 2.5)
	t.tween_property(sun, "light_energy", energy, 2.5)
	t.tween_property(env, "fog_density", fog, 2.5)


## Quelque chose vient d'entrer dans le carnet : on le dit, le bouton du
## carnet s'illumine, et la première fois on explique comment l'ouvrir.
func notify_learned(message: String) -> void:
	ui.toast(message)
	var t := create_tween()
	for k in 3:
		t.tween_property(carnet_button, "modulate", Color(1.6, 1.5, 0.9), 0.25)
		t.tween_property(carnet_button, "modulate", Color.WHITE, 0.25)
	_first_help("carnet", 3.0)


## Petite aide (tutoriel) affichée une seule fois par partie.
func _first_help(key: String, delay := 0.0) -> void:
	var text := str(Textes.data().get("aide", {}).get(key, ""))
	if text == "" or GameState.flags.get("aide_vue_" + key, false):
		return
	GameState.flags["aide_vue_" + key] = true
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	ui.toast(text)


# ---------------------------------------------------------------- Échec

## Un danger touche l'Âme : l'Âme perd des flammes (« boule », « griffes »…).
## Renvoie vrai si le coup a porté. À 0 flamme, c'est l'échec.
func hurt(kind: String, from := Vector3.INF) -> bool:
	if busy or _invincible > 0.0 or not player.can_move:
		return false
	var vie: Dictionary = Textes.rivage().get("vie", {})
	var dmg := int(vie.get("degats", {}).get(kind, 1))
	last_hurt = kind
	flames = maxi(0, flames - dmg)
	flames_hud.set_flames(flames, true)
	_invincible = float(vie.get("invincible_s", 1.4))
	if flames <= 0:
		player._last_hit_from = from
		fail("mort")
		return true
	player.play_hurt(from)
	return true


## Une flamme se rallume (écho entendu, petite flamme bleue…) : le cœur
## pulse et la flamme réapparaît dans le HUD. Renvoie vrai si une flamme manquait.
func gain_flame(n := 1) -> bool:
	if flames >= flames_hud.max_flames:
		player.heart_pulse()
		return false
	flames = mini(flames_hud.max_flames, flames + n)
	flames_hud.set_flames(flames, false, true)
	player.heart_pulse()
	return true


## Aël échoue : Tav hurle sa déception, fondu au blanc, retour au début
## de la sous-zone.
## `kind` : « mort » (l'Âme s'effondre) ou « chute » (dans l'eau).
func fail(kind := "mort") -> void:
	if busy:
		return
	busy = true
	failures += 1
	player.can_move = false
	if kind == "chute":
		await player.play_fall()
	else:
		await player.play_death(last_hurt)
	# Un seul reproche à chaque fois, en faisant tourner la liste.
	var lines: Array = Textes.tav("echec")
	if not lines.is_empty():
		var line: String = lines[_fail_lines_used % lines.size()]
		_fail_lines_used += 1
		sfx.play("tav.cri_echec")          # le cri en même temps que le texte
		await ui.say("Voix", line, Color(1.0, 0.6, 0.6))
	await ui.fade(1.0, 0.8)
	if respawn_at != Vector3.INF:
		player.global_position = respawn_at
		player.velocity = Vector3.ZERO
		respawn_at = Vector3.INF
		if camera:
			_snap_camera()
	else:
		_place_at_zone(zone_id)
	player.revive()
	flames = flames_hud.max_flames
	flames_hud.set_flames(flames)
	await get_tree().create_timer(0.4).timeout
	await ui.fade(0.0, 1.0)
	busy = false
	player.can_move = true
	revived.emit(last_hurt)


# ---------------------------------------------------------------- Déroulé

func _intro() -> void:
	busy = true
	music.volume_db = -80.0          # le thème attend la fin des premiers mots de Tav
	banquise.rongeur.active = false     # il attend la fin de la rencontre
	banquise.rongeur.visible = false    # on ne le voit pas pendant que Tav parle
	ui.set_fade_instant(1.0)
	await get_tree().create_timer(0.5).timeout
	await ui.fade(0.0, 2.5)
	await ui.title(str(Textes.rivage().get("titre", "")), 2.0)
	# Le chant de sirène de Tav commence juste avant ses premiers mots ; la
	# musique et le vent se taisent pendant qu'elle parle.
	var bed := sfx.loop("tav.voix_fond")
	create_tween().tween_property(wind, "volume_db", -60.0, 1.0)
	await get_tree().create_timer(0.8).timeout
	for line in Textes.tav("reveil"):
		await ui.say("Voix", line, TAV_VOICE)
	await ui.say("Voix", Textes.tav("premier_ordre"), TAV_VOICE)
	sfx.fade_out(bed, 2.5)
	# Puis le thème revient en fondu, et le vent un peu après.
	var back := create_tween()
	back.tween_property(music, "volume_db", MUSIC_DB, 3.0).from(-50.0)
	back.tween_interval(1.5)
	back.tween_property(wind, "volume_db", WIND_DB, 3.0).from(-50.0)
	await _meet_rongeur()
	ui.toast(str(Textes.data().get("aide", {}).get("banquise", "")))
	GameState.flags["reveil_vu"] = true
	GameState.save()
	busy = false
	player.can_move = true


## Tav fredonne de temps en temps, sortie de nulle part (toutes les 3 à
## 7 minutes, réglable dans sons.json), jamais pendant un dialogue ni un flash.
func _hum(delta: float) -> void:
	if sfx == null:
		return
	_hum_timer -= delta
	if _hum_timer > 0.0:
		return
	if busy or (ui and ui.busy) or in_flash or (view and view.is_open):
		_hum_timer = 15.0      # on réessaie un peu plus tard
		return
	sfx.play("tav.fredonne")
	_hum_timer = sfx.random_delay("tav.fredonne", Vector2(180, 420))


## Première rencontre avec le rongeur : la caméra s'approche, il pousse un
## petit cri, sautille, regarde vers le nord puis vers l'Âme : « suis-moi ».
func _meet_rongeur() -> void:
	var r: Rongeur = banquise.rongeur
	# Il arrive de plus loin, en trottinant vers l'Âme, comme s'il la reconnaissait.
	var home: Vector3 = r.path[0]
	var ahead: Vector3 = (r.path[1] - home).normalized() if r.path.size() > 1 else Vector3(0, 0, -1)
	r.position = home + ahead * 9.0 + Vector3(ahead.z, 0, -ahead.x) * 2.0
	r.visible = true
	cam_focus = r
	cam_zoom = 6.5
	await get_tree().create_timer(0.6).timeout
	while Vector2(r.position.x - home.x, r.position.z - home.z).length() > 0.15:
		r.trot_to(home, get_process_delta_time())
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	await r.greet()
	cam_focus = null
	cam_zoom = 14.0
	await get_tree().create_timer(0.8).timeout
	r.active = true


func _resume() -> void:
	busy = true
	ui.set_fade_instant(1.0)
	await ui.fade(0.0, 1.2)
	ui.toast(zone_data(zone_id).get("nom", zone_id))
	busy = false
	player.can_move = true


func _on_activated(_node: Interactable) -> void:
	if busy or ui.busy:
		return
