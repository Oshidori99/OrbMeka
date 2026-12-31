extends Node3D
# Le monde, partie 1 sur 8 (0.0.9.42, #392 : world.gd découpé ; chaque partie s'appuie sur la précédente) :
# base : ce que toutes les parties partagent (constantes, variables, petits outils), lumière, ombres,
# jour et nuit, ciel, brouillard, carte et mini-carte.
# Suite : world_terrain.gd, world_rocks.gd, world_trees.gd, world_items.gd, world_animals.gd, world_survival.gd, world.gd.

const PlayerScript = preload("res://scripts/player/player.gd")
const Mouse = preload("res://scripts/player/mouse.gd")
const TerrainGenerator = preload("res://scripts/terrain/terrain_generator.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const CharacterPreview = preload("res://scripts/player/character_preview.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Zones = preload("res://scripts/terrain/world_zones.gd")
const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
const WorldMetadata = preload("res://scripts/world/world_metadata.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const TestTerrain = preload("res://scripts/terrain/test_terrain.gd")
const FarTerrain = preload("res://scripts/terrain/far_terrain.gd")
const Rocks = preload("res://scripts/nature/rocks.gd")
const Trees = preload("res://scripts/nature/trees.gd")
const Plants = preload("res://scripts/nature/plants.gd")
const Water = preload("res://scripts/terrain/water.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const InventoryUI = preload("res://scripts/items/inventory_ui.gd")
const ReturnOrb = preload("res://scripts/items/return_orb.gd")
const AnimalDetector = preload("res://scripts/animals/animal_detector.gd")
const Fibers = preload("res://scripts/items/fibers.gd")
const ToolModels = preload("res://scripts/items/tool_models.gd")
const StoneHeads = preload("res://scripts/items/stone_heads.gd")
const Rules = preload("res://scripts/world/rules.gd")
const DIRT := 2
const BLOCK_COLORS := [Color("#d8c291"), Color("#888b90"), Color("#855332")]
const BLOCK_NAMES := ["Sable", "Pierre", "Terre"]
const MAX_BLOCKS := 1200
# 0.0.6 : monde de 64 × 64 zones de 8 m (512 m, génération version 15) ; 48 × 48 pour les mondes d'avant (384 m ; 20 × 20 en 0.0.5.18, 16 × 16 avant).
# (Préparation des niveaux de détail, #128 : on ne charge que les zones autour du joueur.)
var base_size := Vector3(384, 1, 384)
const MAX_BUILD_HEIGHT := 25 # (aussi dans world_basics.gd, pour l'accueil)
# Construction permise jusqu'à 3 m du bord de la base (−253 à 253, ou −189 à 189 pour les mondes d'avant).
var build_limit := 189

var generated_hill_count := 0
var generated_max_height := 0
var generation_options: Dictionary = {}
var terrain_seed: int = TerrainGenerator.SEED
var world_name := "OrbMeka"
# Mode du monde, affiché dans Informations du monde (F3).
var world_mode_text := "Par défaut"
var developer_mode := false:
	set(on):
		developer_mode = on
		_wake_rules()
# 0.0.4.10 : mode développeur utilisé au moins une fois (mention définitive des Informations du monde).
var developer_used := false
const DEVELOPER_USED_NOTE := "Mode développeur utilisé au moins une fois."
# 0.1.2.4 (demande de l'utilisateur) : la même mention pour le Créatif ; ses réglages du panneau comptent alors aussi en Survie.
var creative_used := false
const CREATIVE_USED_NOTE := "Passé en Créatif au moins une fois."
# Réglage Vidéo → Taille du texte, pour les textes affichés en jeu.
var text_scale := 1.0
var blocks: Dictionary = {}
var materials: Array[StandardMaterial3D] = []
var player: CharacterBody3D
var selection: MeshInstance3D
var hint: Label
var coordinates_label: Label
# 0.0.8.25 (#140) : ce qu'on regarde, en haut au centre.
var looked_label: Label
var looked_box: HBoxContainer
var looked_icon: TextureRect
# 0.0.9.9 (#335) : sous le nom, les infos d'un bois (longueur, épaisseur, souplesse, âge, état) ; à gauche du nom, la
# marque du détecteur d'objets (coche ou croix), et sous les infos la raison d'une croix.
var looked_info: Label
var looked_reason: Label
var looked_mark: Control
const ObjectDetector = preload("res://scripts/items/object_detector.gd")
const AnimalCard = preload("res://scripts/animals/animal_card.gd")
# Détecteur d'objets (O + D) : allumé ou non, et la fabrication qu'il juge (la dernière choisie dans O + F).
var detector_on := false
var detector_action := ""
var detector_head := "hache"
# 0.0.9.15 (#353) : l'objet cherché seul (un rôle de la fabrication, bouton « Trouver » de O + F) ; vide : tous.
var detector_role := ""
# Écart entre le texte de ce qu'on vise et la mini-carte (ni collé ni loin).
const LOOKED_GAP := 16.0
var _looked_wait := 0.0
var fps_label: Label
var fps_elapsed := 0.0
const FPS_INTERVAL := 0.5
var creation_text := "Création : inconnue"
# 0.0.7.10 : statistiques du monde (WorldMetadata) et temps de jeu de cette partie, ajouté à chaque sauvegarde.
var world_stats: Dictionary = {}
var played_since_save := 0.0
var notice := ""
var notice_time := 0.0
# 0.0.5 : dossier du monde (world_store.gd) ; vide = rien n'est enregistré (monde lancé seul, tests).
var save_folder := ""
# 0.1.3.4 (#441) : l'identifiant du monde ouvert, dans une instance à vrais dossiers ; "" ailleurs (world.gd : _follow_folder).
var save_id := ""
# 0.1.3.6 : le fichier de ce monde qu'un autre programme (antivirus, sauvegarde…) tenait pendant l'ouverture, ou "" : lu comme absent, il serait écrasé au
# premier enregistrement. Le monde ne s'ouvre pas (app.gd : open_world), et rien n'est enregistré.
var held_file := ""
# Image où son dossier a été regardé pour lire ses zones : une fois par image suffit.
var followed_frame := -1
# 0.0.5.1 : blocks = blocs des zones chargées (case → sorte) ; generated = terrain de la graine.
var generated: Dictionary = {}
var generated_by_zone: Dictionary = {}
var loaded_zones: Dictionary = {}
var dirty_zones: Dictionary = {}
var sections: Dictionary = {}
var zone_queue: Array = []
var zone_center := Vector3i(999999, 0, 0)
# Distance d'affichage en zones (Paramètres → Vidéo ; 0.0.5.17 : 8 par défaut, comptée à l'horizontale pour le terrain).
var load_distance := 8
# Densité de l'herbe (Paramètres → Vidéo), appliquée à l'ouverture du monde.
var grass_density := "medium"
var grass_distance := 36.0
var block_material: Material
var block_box: BoxShape3D
# Mesures affichées dans Informations du monde (F3).
var last_zone_load_ms := 0.0
var last_section_ms := 0.0
var autosave_time := 0.0
# 0.0.5.8 : terrain lisse (smooth_terrain.gd) : une pièce par zone (sol plat ou sculpté), herbe par carré de 8 m.
var terrain := SmoothTerrain.new()
# Collines de la graine (false : sol plat, pour les tests qui mesurent sur un sol plat).
var relief := true
var terrain_pieces: Dictionary = {}
var terrain_dirty: Dictionary = {}
var terrain_node: Node3D
var ground_material: ShaderMaterial
var lawn: Node3D
var flat_ground_mesh: ArrayMesh
var flat_ground_shape: BoxShape3D
# 0.1.4 (#197, choix de l'utilisateur) : Paramètres > Généraux : « on », « no_pause » (pas en ouvrant le menu Échap) ou « off » (seulement les boutons) ; et toutes
# les combien de minutes. Sur le Web, un changement s'enregistre toujours aussitôt.
const AUTOSAVE_SECONDS := 60.0
var autosave_mode := "on"
var autosave_minutes := 1.0
# 0.1.4 (#156) : zones de 8 m autour du joueur où ce qui peut tomber tombe ; plus loin, le sable attend en l'air (world_terrain.gd, set_terrain_distance).
var terrain_distance := 20
var save_error := ""

func autosave_seconds() -> float:
	return autosave_minutes * 60.0

func _half_zones() -> int:
	return TestTerrain.half_zones_for(generation_options)

# 0.1.1.3 (#289) : le monde de test (scripts/terrain/test_terrain.gd) : 64 × 64 m, moitié moins haut, entouré d'un mur invisible,
# remis à zéro à chaque entrée (aucun dossier de monde : rien n'est enregistré).
func is_test_world() -> bool:
	return TestTerrain.is_test(generation_options)

func build_height() -> int:
	return TestTerrain.BUILD_HEIGHT if is_test_world() else MAX_BUILD_HEIGHT

# Ramené en dedans du mur invisible (monde de test) ; ailleurs, tel quel.
func inside_walls(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, -terrain.walls, terrain.walls), at.y, clampf(at.z, -terrain.walls, terrain.walls))

var warm_left := 0
# 0.0.8.51 : couche du terrain : il fait des ombres pour les feux et les torches, pas pour le soleil ni la lune.
const TERRAIN_SHADOW_LAYER := 1 << 17
const ALL_LAYERS := (1 << 20) - 1

func _setup_inputs() -> void:
	# Touches choisies dans Paramètres → Contrôles (0.0.3.12), appliquées par le menu ;
	# monde lancé seul (tests) : touches par défaut.
	Controls.ensure_defaults()

# 0.0.4.17 : rendu Compatibility (version Web) : la lumière y paraît bien plus forte qu'avec Forward+ (Windows),
# couleurs délavées (sable et pierre blancs). 0.0.4.19 : réglé en comparant des captures des deux rendus :
# conversion des couleurs simple (tonemap linéaire). 0.0.5.8 : le Web paraissait trop sombre (herbe, soleil) :
# soleil × 0,75 (avant 0,48), lumière ambiante × 0,6 (avant 0,38).
# 0.0.5.30 : PC et Web rapprochés, herbe entre les deux aspects d'avant : même tonemap filmique, lumière propre à chacun,
# saturation 0,8 sur le Web (mesuré sur captures : herbe proche #6d8452 PC, #4a682f Web ; avant #97b06b et #344f21).
# 0.0.9.20 (#327, D1) : la lumière, la carte des ombres et les tailles du monde sont dans world_basics.gd (lu au démarrage
# sans tout le code du monde) ; mêmes noms ici.
const WorldBasics = preload("res://scripts/world/world_basics.gd")
const COMPAT_SUN := WorldBasics.COMPAT_SUN
const PC_SUN := WorldBasics.PC_SUN
const COMPAT_AMBIENT := WorldBasics.COMPAT_AMBIENT
const PC_AMBIENT := WorldBasics.PC_AMBIENT
const COMPAT_NIGHT_BOOST := 3.0

static func apply_compat_light(environment: Environment, sun: DirectionalLight3D) -> void:
	WorldBasics.apply_compat_light(environment, sun)

static func is_compat() -> bool:
	return WorldBasics.is_compat()

var environment: Environment
# 0.0.8.27 (#160) : jour et nuit (day_night.gd) : l'heure (minutes, 0 à 1440 ; 6 h 30 dans un nouveau monde depuis 0.0.9.6.3), sauvegardée
# avec le joueur ; lumière et ciel suivent l'heure.
const DayNight = preload("res://scripts/nature/day_night.gd")
# Le ciel, sa brume et ses reflets ne changent que de temps en temps (refaire les reflets coûte ; le changement est lent).
# 0.0.9.50 : chaque fois que le soleil a avancé de SKY_STEP degrés (1 s au lever, 3 à midi : voir sky_pause), au plus tard
# après SKY_EVERY s.
const SKY_STEP := 0.3
const SKY_EVERY := 3.0
var day_time := DayNight.START
const WorldSky = preload("res://scripts/nature/sky.gd")
var sky_material: WorldSky
var sun_base_energy := 1.0
var ambient_base_energy := 0.7
var _sky_wait := 0.0
# 0.0.8.107 (signalé par l'utilisateur : en passant à « Toujours le jour », tout était éclairé mais le ciel restait noir un
# instant) : la lumière suit l'heure tout de suite, le ciel seulement toutes les SKY_EVERY s. Un saut d'heure (jour figé ou
# qui repart, heure changée) refait le ciel dans la même image que la lumière.
const SKY_JUMP_MINUTES := 20.0
var _sky_time := -1.0
var clock_label: Label

# --- 0.0.8.28 (#154, demandes de l'utilisateur) : la carte ---
# world_map.gd (la carte, dessinée peu à peu), map_ui.gd (mini-carte en haut à droite), big_map_ui.gd (grande carte,
# O + M). Réglages : Paramètres → Vidéo → Carte (map_show, map_size, map_zoom, map_north).
const WorldMap = preload("res://scripts/world/world_map.gd")
const BigMapUI = preload("res://scripts/world/big_map_ui.gd")
# Temps de dessin de la carte par image (µs) : petit en jeu, plus grand la grande carte ouverte (le jeu est derrière).
const MAP_BUDGET := 1500
const MAP_OPEN_BUDGET := 6000
var world_map
var minimap: Control
var big_map_ui: Control
var map_open := false
var map_shown := true
var _map_tile := Vector2i(999999, 0)

func _update_map(delta: float) -> void:
	if world_map == null or not is_instance_valid(player):
		return
	# Les zones chargées autour du joueur deviennent explorées (seulement quand il change de carré).
	var tile: Vector2i = WorldMap.tile_of(player.global_position)
	if tile != _map_tile:
		_map_tile = tile
		world_map.explore(player.global_position, load_distance * 8.0)
		inventory_unsaved = true
	world_map.step(delta, MAP_OPEN_BUDGET if map_open else MAP_BUDGET)

# Réglages de la carte (Paramètres → Vidéo → Carte).
func set_map_options(values: Dictionary) -> void:
	map_shown = str(values.get("map_show", "on")) != "off"
	if is_instance_valid(minimap):
		minimap.set_options(str(values.get("map_size", "medium")), str(values.get("map_zoom", "2")), str(values.get("map_north", "fixed")))
		minimap.visible = map_shown and not map_open
	_place_under_map()

# L'heure et les coordonnées : juste sous la mini-carte (ou en haut, sans elle).
func _place_under_map() -> void:
	var top := 18.0
	if is_instance_valid(minimap) and map_shown:
		top = minimap.offset_bottom + 6.0
	# 0.0.8.85 : deux lignes (l'heure normale en dessous), les coordonnées descendent d'autant ; 0.0.8.88 (#297) : toujours.
	var clock_high := 48.0 * text_scale
	if is_instance_valid(clock_label):
		clock_label.offset_top = top
		clock_label.offset_bottom = top + clock_high
	if is_instance_valid(looked_box):
		var right := -18.0
		if is_instance_valid(minimap) and map_shown:
			right = minimap.offset_left - LOOKED_GAP * text_scale
		var high := roundf(34.0 * text_scale)
		looked_box.offset_right = right
		looked_box.offset_left = right - 420.0 * text_scale
		looked_box.offset_top = 18.0
		looked_box.offset_bottom = 18.0 + high
	if is_instance_valid(coordinates_label):
		coordinates_label.offset_top = top + clock_high
		coordinates_label.offset_bottom = top + clock_high + 24.0 * text_scale

# 0.0.8.35 (#252, demande de l'utilisateur) : M + R en jeu : un point de repère là où l'on est (nommé ensuite sur la
# grande carte).
func add_waypoint_here() -> void:
	if world_map == null or not is_instance_valid(player) or death_open:
		return
	var point: Dictionary = world_map.add_waypoint(player.global_position)
	if point.is_empty():
		_notify("Trop de points de repère (%d au plus)." % world_map.MAX_WAYPOINTS)
		return
	inventory_unsaved = true
	_notify("%s posé ici : à renommer sur la grande carte (O + M)." % point.nom)

func toggle_map() -> void:
	if map_open:
		close_map()
	else:
		open_map()

func open_map() -> void:
	if map_open or death_open or not is_instance_valid(player) or world_map == null:
		return
	if inventory_open:
		close_inventory(false)
	if crafting_open:
		close_crafting(false)
	if notebook_open:
		close_notebook(false)
	if brush_open:
		close_brush_menu()
	if not is_instance_valid(big_map_ui):
		big_map_ui = BigMapUI.new()
		var layer := CanvasLayer.new()
		layer.layer = 5
		layer.name = "GrandeCarte"
		add_child(layer)
		layer.add_child(big_map_ui)
		big_map_ui.setup(world_map, player, text_scale)
		big_map_ui.closed.connect(close_map)
		big_map_ui.waypoints_changed.connect(func(): inventory_unsaved = true)
	map_open = true
	big_map_ui.visible = true
	if is_instance_valid(minimap):
		minimap.visible = false
	_set_hud_visible(false)
	player.release_controls()
	_show_aim(false)

func close_map(recapture: bool = true) -> void:
	if not map_open:
		return
	map_open = false
	big_map_ui.visible = false
	if is_instance_valid(minimap):
		minimap.visible = map_shown
	_set_hud_visible(true)
	_show_aim(true)
	if recapture:
		take_mouse()

var _lit_key := []
var _clock_key := []

func _update_day(delta: float) -> void:
	if sun_light == null or not is_instance_valid(environment):
		return
	# 0.0.8.43 : les jours passent (la lune) ; « Toujours le jour » : midi ; durée d'une journée réglable.
	# 0.0.8.85 (demande de l'utilisateur) : figé, l'heure normale continue de tourner (normal_time, normal_day), montrée
	# sous l'heure ; quand le temps repart, il reprend à l'heure normale.
	# 0.1.2.3 (#199) : heure ou jour réglés par le joueur : l'heure normale garde son écart (time_shift) et tourne aussi.
	var frozen := day_cycle == "day"
	if frozen:
		day_time = 720.0
		var ahead := normal_time + delta * minutes_per_second()
		if ahead >= DayNight.DAY:
			normal_day += 1
		normal_time = DayNight.day_wrap(ahead)
		time_held = false
	elif hour_frozen():
		_leave_frozen()
		_hold_time(delta * minutes_per_second())
	else:
		_leave_frozen()
		_release_time()
		var next := day_time + delta * minutes_per_second()
		if next >= DayNight.DAY:
			day_count += 1
		day_time = DayNight.day_wrap(next)
		normal_time = origin_time()
		normal_day = origin_day()
	if frozen != _was_frozen:
		_was_frozen = frozen
		_place_under_map()
	_update_sky_open(delta)
	_update_cave_sound(delta)
	_update_water_sounds(delta)
	_update_foliage_sounds(delta)
	_update_music(delta)
	_update_moon()
	# 0.0.8.99 (optimisation P1) : la lumière seulement si l'heure, le jour, les ombres ou le préchauffage ont changé (jour
	# figé : plus rien à refaire) ; l'horloge seulement quand sa minute change. Même lumière, même texte.
	# 0.0.8.109 (signalé par l'utilisateur : en « Toujours le jour », pas d'obscurité dans un trou, puis nuit noire en
	# ressortant) : aussi quand l'ouverture au ciel (grotte, trou) ou la lumière de nuit changent ; avant, le jour figé
	# gardait la lumière du dernier calcul.
	var lit_key := [day_time, day_count, shadow_quality, warm_left <= 0, snappedf(sky_open, 0.01), night_light]
	if lit_key != _lit_key:
		_lit_key = lit_key
		apply_day_light()
	_sky_wait -= delta
	var jump := absf(day_time - _sky_time)
	if _sky_wait <= 0.0 or minf(jump, DayNight.DAY - jump) > SKY_JUMP_MINUTES:
		_sky_wait = sky_pause()
		_sky_time = day_time
		apply_day_sky()
	var clock_key := [int(day_time), day_count, int(normal_time), normal_day]
	if is_instance_valid(clock_label) and clock_key != _clock_key:
		_clock_key = clock_key
		clock_label.text = clock_text()

# --- 0.1.2.3 (#199, demande de l'utilisateur) : régler l'heure et le jour (panneau de commandes, command_time.gd) ---
# time_shift : minutes entières entre le temps affiché (day_count, day_time) et le temps d'origine, jamais perdu ; 0 : rien
# n'est changé. Ce qui se voit (lumière, ciel, lune, musique, sommeil) suit le temps affiché ; ce qui se compte en jours
# passés (retours, nids, souvenirs, humeurs, tapes) suit le temps d'origine : un saut de 50 jours ne dérègle rien.
const LAST_DAY := 9999
var time_shift := 0

# Le temps d'origine : le jour (0 : le premier) et l'heure (minutes).
func origin_day() -> int:
	return normal_day if time_held else maxi(day_count + floori((day_time - time_shift) / DayNight.DAY), 0)

func origin_time() -> float:
	return normal_time if time_held else DayNight.day_wrap(day_time - time_shift)

# --- 0.1.2.4 (#199) : figer l'heure (Rules « temps/figee ») ---
# L'heure et le jour affichés ne bougent plus ; le temps d'origine continue (normal_time, normal_day) et l'écart suit, toujours en
# minutes entières. Régler l'heure ou le jour reste possible. « Toujours le jour » passe avant.
# time_held : figée en ce moment (enregistré : « heure_figee »). hour_frozen : ce qui est demandé, lu à chaque image.
var time_held := false

func hour_frozen() -> bool:
	return can_set_time() and Rules.on("temps/figee")

func _hold_time(minutes: float) -> void:
	if not time_held:
		normal_time = origin_time()
		normal_day = origin_day()
		time_held = true
	var ahead := normal_time + minutes
	normal_day += floori(ahead / DayNight.DAY)
	normal_time = DayNight.day_wrap(ahead)
	_measure_shift()

func _measure_shift() -> void:
	time_shift = (day_count - normal_day) * int(DayNight.DAY) + int(day_time) - int(normal_time)

# Le temps repart de la minute affichée ; seules ses secondes redeviennent celles du temps d'origine.
func _release_time() -> void:
	if time_held:
		time_held = false
		_show_minutes(float(normal_day) * DayNight.DAY + normal_time + time_shift)

# « Toujours le jour » : l'heure est figée à midi, rien à régler.
func can_set_time() -> bool:
	return day_cycle != "day"

func time_changed() -> bool:
	return time_shift != 0

# Heure voulue (0 à 23, 0 à 59), le même jour ; les secondes restent, l'écart est donc toujours en minutes entières.
func set_clock(hour: int, minute: int) -> bool:
	if not can_set_time() or hour < 0 or hour > 23 or minute < 0 or minute > 59:
		return false
	_leave_frozen()
	_shift_time(hour * 60 + minute - int(day_time))
	return true

# Jour voulu, comme sur l'horloge : 1 (le premier) à LAST_DAY, à la même heure.
func set_day(day: int) -> bool:
	if not can_set_time() or day < 1 or day > LAST_DAY:
		return false
	_leave_frozen()
	_shift_time((day - 1 - day_count) * int(DayNight.DAY))
	return true

func reset_time() -> bool:
	if not can_set_time():
		return false
	_leave_frozen()
	_shift_time(-time_shift)
	return true

func _shift_time(minutes: int) -> void:
	if minutes == 0:
		return
	time_shift += minutes
	_show_minutes(float(day_count) * DayNight.DAY + day_time + minutes)
	normal_time = origin_time()
	normal_day = origin_day()
	inventory_unsaved = true
	show_time_now()

# Le jour n'est plus figé : le temps repart de l'heure normale (avec son écart). Aussi avant un réglage, l'arbre en pause.
func _leave_frozen() -> void:
	if not _was_frozen or not can_set_time():
		return
	_was_frozen = false
	_show_minutes(float(normal_day) * DayNight.DAY + normal_time + time_shift)
	_place_under_map()

func _show_minutes(total: float) -> void:
	day_count = maxi(floori(total / DayNight.DAY), 0)
	day_time = DayNight.day_wrap(total)

# Lumière, ciel, lune et horloge tout de suite, même l'arbre en pause (_update_day ne tourne pas).
func show_time_now() -> void:
	if sun_light != null and is_instance_valid(environment):
		apply_day_light()
		_update_moon()
		_sky_wait = sky_pause()
		_sky_time = day_time
		apply_day_sky()
	if is_instance_valid(clock_label):
		clock_label.text = clock_text()

# 0.0.8.85 (demande de l'utilisateur) : « 12h10, jour 3 » ; jour figé : en dessous, l'heure et le jour qu'il serait si
# le temps avait toujours tourné (« normalement : 16h45, jour 10 »). Jour 1 : le premier jour du monde.
static func time_day_text(minutes: float, day: int) -> String:
	var t := int(floor(DayNight.day_wrap(minutes)))
	return "%02dh%02d, jour %d" % [t / 60, t % 60, day + 1]

# 0.0.8.88 (#297, demande de l'utilisateur) : la ligne « normalement » est toujours là, même quand le temps tourne
# (elle donne alors la même heure que l'horloge).
func clock_text() -> String:
	return time_day_text(day_time, day_count) + "\nnormalement : " + time_day_text(normal_time, normal_day)

# Lumière directe (soleil ou lune) et lumière ambiante selon l'heure ; la nuit, ombres seulement si la lune éclaire assez
# (0.0.8.51) ; pas pendant la préparation des ombres derrière l'écran de chargement.
const MOON_SHADOW_FROM := 0.75
func apply_day_light() -> void:
	var sun := sun_time()
	sun_light.rotation_degrees = DayNight.light_rotation(sun)
	var shares := light_factors()
	# 0.0.8.80 (#279) : la nuit, le rendu Web paraît bien plus sombre que le PC (pleine lune : sol 5 fois plus sombre, mesuré
	# sur captures) : la lumière de la lune y est renforcée (rien ne change le jour ni par nouvelle lune).
	if is_compat():
		shares *= lerpf(COMPAT_NIGHT_BOOST, 1.0, DayNight.daylight(sun))
	sun_light.light_energy = sun_base_energy * shares.x
	sun_light.light_color = DayNight.light_color(sun)
	environment.ambient_light_energy = ambient_base_energy * shares.y
	environment.ambient_light_color = DayNight.ambient_color(sun)
	# 0.0.8.51 (lot Ombres) : la nuit, la lune fait des ombres dès qu'elle éclaire assez (du premier au dernier quartier).
	var shadows := shadow_quality != "off" and (DayNight.daylight(sun) > 0.05 or moon_lit() >= MOON_SHADOW_FROM)
	if warm_left <= 0 and sun_light.shadow_enabled != shadows:
		sun_light.shadow_enabled = shadows

func apply_day_sky() -> void:
	if sky_material == null:
		return
	# 0.0.9.50 : les reflets du ciel ne sont refaits qu'ici, et seulement si quelque chose a changé (avant : à chaque image tant
	# que le soleil avançait). Leur soleil est mis là où il sera à mi-chemin du prochain passage : jamais plus de la moitié de
	# SKY_STEP d'écart avec le vrai, pas plus qu'avant sur un PC bon marché (reflets toujours en retard d'une demi-seconde).
	var sun := sun_time()
	var ahead := sun
	if day_cycle != "day" and not hour_frozen():
		ahead = sun_time_of(day_time + sky_pause() * 0.5 * minutes_per_second())
		if DayNight.is_day(ahead) != DayNight.is_day(sun):
			ahead = sun
	sky_material.paint(DayNight.sky_top(sun, moon_lit()), DayNight.sky_horizon(sun, moon_lit()), WorldSky.toward_of(sun_toward(ahead), SUN_DISC_ANGLE), sky_sun_light(ahead))
	_update_fog()

# Vers le soleil (ou la lune, la nuit) à cette heure : la direction de sun_light.
static func sun_toward(minutes: float) -> Vector3:
	var turned := DayNight.light_rotation(minutes)
	return Basis.from_euler(Vector3(deg_to_rad(turned.x), deg_to_rad(turned.y), 0.0)).z

# Secondes jusqu'au prochain passage : le temps que le soleil avance de SKY_STEP degrés dans le ciel.
func sky_pause() -> float:
	var step := rad_to_deg(sun_toward(sun_time()).angle_to(sun_toward(sun_time_of(day_time + 1.0))))
	return clampf(SKY_STEP / maxf(step * minutes_per_second(), 0.001), 0.25, SKY_EVERY)

func _setup_environment() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	# 0.0.9.50 : notre ciel (scripts/nature/sky.gd), même image que celui de Godot, reflets refaits seulement s'il le faut.
	# 0.0.5.17 : sous l'horizon, au-delà du terrain affiché : même teinte que la brume (plus de bande noire).
	sky_material = WorldSky.new()
	sky_material.paint(DayNight.DAY_TOP, DayNight.DAY_HORIZON, WorldSky.NONE, WorldSky.NONE)
	sky.sky_material = sky_material
	# 0.0.8.27 : le ciel change avec l'heure (toutes les SKY_EVERY s) : recalculé par petits morceaux, sur plusieurs images.
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dbe7ed")
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -25, 0)
	sun.light_energy = 1.1
	sun.light_color = Color("#fff1d8")
	sun.shadow_enabled = true
	# 0.0.5.25 : ombres jusqu'à 64 m, en 2 niveaux (moitié moins de dessins, presque rien ne change à l'œil).
	sun.directional_shadow_max_distance = 64.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# 0.0.6.19 : Web (rendu Compatibility) allégé : ombres en un seul niveau, jusqu'à 40 m (moitié moins de dessins pour elles).
	if is_compat():
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 40.0
	# 0.0.7.21 : distance des ombres selon Paramètres → Vidéo → Ombres (set_shadows).
	# 0.0.8.51 : le terrain ne fait pas d'ombre au soleil (0.0.8.11, léger) ; seulement aux feux et aux torches.
	sun.shadow_caster_mask = ALL_LAYERS & ~TERRAIN_SHADOW_LAYER
	sun_light = sun
	set_shadows(shadow_quality)
	apply_compat_light(environment, sun)
	# 0.0.8.27 : la lumière du jour (midi) ; l'heure la fait varier (apply_day_light).
	sun_base_energy = sun.light_energy
	_make_moon()
	ambient_base_energy = environment.ambient_light_energy
	add_child(sun)


# 0.0.8.51 (lot Ombres, demande de l'utilisateur) : ombres des feux et des torches selon le même réglage : la torche tenue
# dès « Proches » ; les feux et torches posés les plus proches : 1 (Proches), 2 (Moyennes), 4 (Loin) ; « Aucune » : aucune.
const PLACED_LIGHT_SHADOWS := {"off": 0, "near": 1, "medium": 2, "far": 4, "very_far": 4}
# En plein jour, dehors (ciel bien visible), leurs ombres ne se voient pas sous le soleil : pas calculées (plus léger).
const LIGHT_SHADOW_DAYLIGHT := 0.6
const LIGHT_SHADOW_SKY := 0.6

func light_shadows_now() -> bool:
	return shadow_quality != "off" and (DayNight.daylight(sun_time()) < LIGHT_SHADOW_DAYLIGHT or sky_open < LIGHT_SHADOW_SKY)

# Revu à chaque réglage et chaque seconde (_update_fire).
func _apply_light_shadows() -> void:
	var now := light_shadows_now()
	hand_light_shadow = now
	if is_instance_valid(hand_light):
		Fire.set_shadow(hand_light, hand_light_shadow, true)
		if not hand_light_shadow:
			hand_light.position = HAND_LIGHT_SPOT
	if is_instance_valid(ground):
		ground.set_shadow_lights(int(PLACED_LIGHT_SHADOWS.get(shadow_quality, 0)) if now else 0)

# 0.0.8.52 (lot Ombres) : ombres « Loin » (Beauté) sur PC : en plus, l'occlusion à l'écran (SSAO) : chaque coin, chaque
# objet posé, le pied des arbres et des rochers un peu assombris, aussi à la lumière d'une torche (part SSAO_LIGHT).
# Mesuré sur une petite carte graphique (Radeon 610M, 720p) : 8,5 ms de plus par image même au plus bas : seulement en
# Beauté. Pas sur le Web (le rendu Compatibility ne l'a pas).
# 0.0.9.41 (#393) : les couches de feuilles superposées passaient pour des creux profonds : grosses taches noires et floues
# dans les arbres, qui bougeaient avec le joueur. Rayon et force réduits (avant 1,2 m, 2,2 et 1,5) et, surtout, l'effet
# s'efface de 8 à 25 m (SSAO_FADE ; réglage d'origine de Godot : 50 à 300 m). Vérifié en marchant : tools/capture_feuillages.gd.
const SSAO_RADIUS := 0.6
const SSAO_INTENSITY := 1.6
const SSAO_POWER := 1.2
const SSAO_LIGHT := 0.35
const SSAO_FADE := Vector2(8.0, 25.0)

func _apply_screen_occlusion() -> void:
	if not is_instance_valid(environment):
		return
	var on := shadow_quality in ["far", "very_far"] and not is_compat()
	environment.ssao_enabled = on
	if on:
		environment.ssao_radius = SSAO_RADIUS
		environment.ssao_intensity = SSAO_INTENSITY
		environment.ssao_power = SSAO_POWER
		environment.ssao_light_affect = SSAO_LIGHT
		# Les autres valeurs : celles du projet (l'effacement avec la distance ne se règle qu'ici, avec elles).
		var at := "rendering/environment/ssao/"
		RenderingServer.environment_set_ssao_quality(ProjectSettings.get_setting(at + "quality"), ProjectSettings.get_setting(at + "half_size"), ProjectSettings.get_setting(at + "adaptive_target"), ProjectSettings.get_setting(at + "blur_passes"), SSAO_FADE.x, SSAO_FADE.y)

# 0.0.7.21 : ombres du soleil : Loin (64 m, deux niveaux : comme avant), Moyennes (48 m), Proches (32 m, un seul niveau).
# Rendu Compatibility (Web) : toujours un seul niveau, 40 m au plus (0.0.6.19).
# 0.0.8.111 : « Très loin » (Magnifique) : 96 m.
const SHADOW_DISTANCES := {"near": 32.0, "medium": 48.0, "far": 64.0, "very_far": 96.0}
var shadow_quality := "medium"
# 0.0.7.21 : qualité Performance : arbres simplifiés dès 28 m (sinon Trees.DETAIL_END, 40 m).
const PERFORMANCE_TREE_DETAIL := 28.0
# 0.0.8.98 (#308) : Magnifique : arbres détaillés jusqu'à 64 m (au lieu de 40).
const MAGNIFICENT_TREE_DETAIL := 64.0
# 0.0.7.23 : qualité Performance : sol simplifié.
var simple_ground := false
# 0.0.7.24 : ouvert derrière l'écran de chargement (app.gd) : colonnes autour par la file, grand budget de fond.
var behind_loading := false
# 0.0.7.34 : sur PC, le monde se montre dès que les colonnes à ce nombre de zones au plus sont prêtes (world.gd opening_progress) ;
# 0.0.9.54 : ses écrans se préparent à ce moment-là (world_items.gd _step_ui_prewarm).
# 0.1.4.1 (#373, choix de l'utilisateur) : 5 × 5 zones (avant : 9 × 9) ; le reste arrive derrière une brume (arrival.gd ; null : tout est là).
const NEAR_REVEAL_ZONES := 2
const Arrival = preload("res://scripts/world/arrival.gd")
const LoadingProgress = preload("res://scripts/menus/loading_progress.gd")
var arrival: Arrival
var sun_light: DirectionalLight3D

# 0.0.8.14 (rapport d'optimisation, demandes de l'utilisateur) : taille de la carte des ombres du soleil (points de côté),
# réglage Paramètres → Vidéo « Taille de la carte des ombres » (512 à 8192 ; Performance 1024, Équilibré 2048, Beauté 4096),
# appliquée pour tout le jeu par app_base.apply_appearance. Le Web : 4096 au plus (8192 y est très lourd, et certaines
# cartes le refusent). Mesuré sur une Radeon 610M (PC bon marché) : 2048 au lieu de 4096 = 12 à 23 ms de moins par image.
const SHADOW_ATLAS_SIZES := WorldBasics.SHADOW_ATLAS_SIZES
const SHADOW_ATLAS_WEB_MAX := WorldBasics.SHADOW_ATLAS_WEB_MAX
static var shadow_atlas: int:
	get:
		return WorldBasics.shadow_atlas

static func shadow_atlas_size(size: int) -> int:
	return WorldBasics.shadow_atlas_size(size)

static func apply_shadow_atlas(size: int) -> void:
	WorldBasics.apply_shadow_atlas(size)

const POSITIONAL_ATLAS_MIN := WorldBasics.POSITIONAL_ATLAS_MIN

func set_shadows(quality: String) -> void:
	shadow_quality = quality if SHADOW_DISTANCES.has(quality) or quality == "off" else "medium"
	if sun_light == null:
		return
	# 0.0.7.23 : « Aucune » (Performance sur le Web) : pas d'ombres du soleil (sur une petite carte graphique, elles coûtent
	# beaucoup : chaque objet est dessiné une fois de plus pour elles).
	sun_light.shadow_enabled = shadow_quality != "off"
	_apply_light_shadows()
	_apply_screen_occlusion()
	_apply_underground_shade()
	if shadow_quality == "off":
		return
	var distance: float = SHADOW_DISTANCES[shadow_quality]
	var single := is_compat() or shadow_quality == "near"
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if single else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = minf(distance, 40.0) if is_compat() else distance

# 0.0.8.111 (demande de l'utilisateur) : « Ombre sous terre » (Paramètres → Vidéo), du plus léger au plus beau :
#   simple        13 rayons vers le ciel, la lumière baisse comme la part de ciel vue (comme avant 0.0.8.110) ;
#   soft          21 rayons (l'entrée d'un tunnel est vue), baisse douce (0.0.8.110) ;
#   terrain       soft, et le terrain fait de nouveau de l'ombre au soleil et à la lune (enlevée en 0.0.8.11 ; mesuré sur
#                 une Radeon 610M en 0.0.8.110 : 0,2 à 0,9 ms par image, images par seconde inchangées) ;
#   soft_shadows  terrain, et des bords d'ombre flous (le soleil a une largeur : SOFT_SHADOW_ANGLE degrés).
# Sans ombres (« Aucune ») ou en rendu Web : soft au plus (shade_level).
const SHADE_LEVELS := ["simple", "soft", "terrain", "soft_shadows"]
const SOFT_SHADOW_ANGLE := 0.8
var underground_shade := "terrain"

func shade_level() -> int:
	var level := SHADE_LEVELS.find(underground_shade)
	if level < 0:
		level = 2
	return mini(level, 1) if is_compat() or shadow_quality == "off" else level

func set_underground_shade(level: String) -> void:
	underground_shade = level if level in SHADE_LEVELS else "terrain"
	_apply_underground_shade()

func _apply_underground_shade() -> void:
	if sun_light == null:
		return
	var level := shade_level()
	sun_light.shadow_caster_mask = ALL_LAYERS if level >= 2 else ALL_LAYERS & ~TERRAIN_SHADOW_LAYER
	sun_light.light_angular_distance = SOFT_SHADOW_ANGLE if level >= 3 else 0.0
	# La lumière (courbes de light_factors) et la part de ciel vue changent avec le niveau : refaites à la prochaine image.
	_lit_key = []
	_sky_check = 0.0

# 0.0.6 : sous l'eau (caméra plus basse que la surface d'un lac) : brume bleu-vert épaisse et voile teinté ; on ne
# voit plus qu'à quelques mètres, la surface paraît claire au-dessus. En sortant : la brume normale revient.
var underwater := false

func fog_reach() -> float:
	# 0.1.1.3 (#289) : le monde de test se voit d'un bout à l'autre, sans brume (sauf si la vue est réglée plus courte).
	if is_test_world() and load_distance >= TestTerrain.HALF_ZONES * 2:
		return 400.0
	# 0.0.5.22 : jusqu'au bout du terrain lointain (niveaux de détail) s'il va plus loin.
	return float(maxi(load_distance, far_distance if relief and not is_test_world() else 0) * SmoothTerrain.ZONE_SIZE)

func _update_fog() -> void:
	if not is_instance_valid(environment):
		return
	if underwater:
		return
	var reach := fog_reach()
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	# 0.0.8.27 : la couleur de l'horizon selon l'heure (bleu le jour, orangée au crépuscule, sombre la nuit).
	environment.fog_light_color = DayNight.sky_horizon(sun_time(), moon_lit())
	environment.fog_density = 1.0
	# Brume seulement tout au bout : les montagnes lointaines gardent leurs couleurs.
	environment.fog_depth_begin = reach * 0.82
	environment.fog_depth_end = reach
	environment.fog_sky_affect = 0.0
	if arrival != null:
		arrival.veil(environment, reach, sky_open)
var collision_center := Vector2i.ZERO
var pending_collisions: Dictionary = {}

# Zone (colonne de 8 m) du joueur ; avant son arrivée, celle de l'ouverture.
func _player_column() -> Vector2i:
	if is_instance_valid(player):
		return Vector2i(floori(player.position.x / SmoothTerrain.ZONE_SIZE), floori(player.position.z / SmoothTerrain.ZONE_SIZE))
	return collision_center
const SIZE_CELLS := [1, 2, 4]
# 0.0.5.13 : la pioche. 0.0.7.2 : plus de choix de matière (molette, touches 1 à 5, texte en haut à gauche) :
# l'objet en main est la case choisie de la barre d'objets (inventory.gd) ; player.selected_type en est la valeur
# (matière, PICKAXE, ou -1 : main vide).
const PICKAXE := 3

# 0.0.7.2 : inventaire, barre d'objets et mode de jeu du monde (Paramètres → Monde ; « creative » ou « survival »).
var game_mode := Inventory.CREATIVE:
	set(mode):
		game_mode = mode
		_wake_rules()

# 0.1.2.4 (#199, choix de l'utilisateur) : les réglages du panneau de commandes comptent en mode développeur, en Créatif, et en
# Survie si le monde est déjà passé en Créatif ; sinon ils dorment.
func rules_open() -> bool:
	return developer_mode or creative_used or game_mode == Inventory.CREATIVE

func _wake_rules() -> void:
	Rules.wake(rules_open())

# 0.1.2.4 (#199) : le pouvoir « Invincible » : plus aucun dégât, d'où qu'il vienne.
func invincible() -> bool:
	return Rules.on("pouvoirs/invincible")

var inventory := Inventory.new()
var inventory_open := false

# 0.0.8.72 (demande de l'utilisateur) : les sons de l'inventaire, du carnet, de la fabrication et de la barre d'objets :
# sans position, au volume des menus (game_sounds.gd, play_ui).
func play_ui(sound: String, volume_db: float = 0.0) -> void:
	if is_instance_valid(sounds):
		sounds.play_ui(sound, volume_db)

# --- 0.0.8.62 (demande de l'utilisateur) : où vont les objets récupérés ---
# S + E, puis la molette : automatique, une main, une poche, une case du sac ; au bout de DESTINATION_SECONDS sans
# molette, le choix reste (la case est entourée en turquoise dans la barre et l'inventaire ; la case en main l'est en
# jaune). Dans l'inventaire, S + E choisit la case sous la souris (inventory_ui.gd). Case pleine : ailleurs, et un message.
const DESTINATION_SECONDS := 2.0
var destination_time := 0.0

# --- 0.0.8.16 (#208, demande de l'utilisateur) : Carnet de route (C, ou le menu Échap ; carnet.gd, carnet_ui.gd) ---
# Les cases (commandes) se cochent quand on les fait ; les étapes du chemin (Survie) quand on a l'objet sur soi. La première
# fois qu'on entre dans un monde, un message dit comment l'ouvrir.
const Carnet = preload("res://scripts/items/carnet.gd")
var notebook := Carnet.new()
var notebook_open := false
# 0.0.9.3 : rencontres relues de joueur.json, avant que les animaux soient là (world_animals.gd) ; 0.1.1.1 : lues aussi par le carnet.
var _saved_meetings: Variant = {}

# Coche une case ou une étape (une fois) : un petit message.
func notebook_mark(id: String) -> void:
	if notebook.mark(id):
		_notify("Carnet de route : « %s » ✓" % Carnet.name_of(id))
		inventory_unsaved = true
var crafting_open := false
# 0.1.2.6 (#370) : le panneau du pinceau (Alt + B ; brush_menu.gd), ouvert comme la fabrication : le joueur ne bouge ni ne casse.
var brush_open := false
var brush_menu: Control
var animal_card: Control

# Croix de visée et message du bas : cachés derrière l'inventaire ouvert (le panneau est un peu transparent).
func _show_aim(on: bool) -> void:
	var crosshair: Control = find_child("Crosshair", true, false)
	if is_instance_valid(crosshair):
		crosshair.visible = on
	if is_instance_valid(hint):
		hint.visible = on
var ring: Control
var ring_value := 0.0
var ring_frame := -10

# Montre l'anneau de chargement (0 à 1) pour cette image ; il disparaît dès qu'on ne le montre plus.
# 0.0.8.67 : un travail compté en coups : l'anneau se voit dès le premier élan (presque vide), puis avance par crans.
const RING_START := 0.004

func show_ring(value: float) -> void:
	ring_value = value
	ring_frame = Engine.get_process_frames()

func _update_ring() -> void:
	if is_instance_valid(ring):
		ring.progress = ring_value if Engine.get_process_frames() - ring_frame <= 1 else 0.0
# Sauvegarde (objets.json) : arbres tombés {id: {"direction": [x, z], "position": [x, y, z]}} et arbres coupés {id: true}.
var fallen_trees: Dictionary = {}
var cut_trees: Dictionary = {}
var sliding_trees: Array = []

# --- 0.0.8.67 (demandes de l'utilisateur) : un travail maintenu se fait en coups ---
# Abattre, couper, casser, creuser en Survie : la durée du travail (seconds) ne change pas, mais elle se compte en coups
# (gesture_clock.gd, plan) : un petit arbre tombe d'un seul coup, un gros en demande plusieurs ; chaque coup a son élan,
# sa frappe et son impact. L'anneau avance d'un cran à chaque impact, des éclats volent, et le travail est fait au
# dernier impact. before, now : le temps du travail avant et après cette image ; wood : du bois (sinon le sol, la
# pierre) ; at : le point visé. Rend [fini, part de l'anneau].
const GestureClock = preload("res://scripts/player/gesture_clock.gd")
const CHIP_WOOD := Color("#c9a36b")

# --- 0.0.8.69 (demande de l'utilisateur) : les sons du jeu (game_sounds.gd) ---
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
var sounds: Node

# 0.0.9.10 (#60) : sons attendus (enregistrements CC0 à trouver, liste dans assets/sounds/CREDITS.txt) : en attendant, un
# son proche qui existe déjà (les vrais miaous de Brioche, les cris de l'écureuil).
const SOUND_FALLBACKS := {"brioche_mrrp": "brioche_miaou", "brioche_baille": "brioche_miaou", "brioche_miaou_doux": "brioche_miaou",
	"brioche_joue": "brioche_miaou", "ecureuil_caresse": "ecureuil_content", "ecureuil_rale": "ecureuil_cri"}

func play_sound(sound: String, at: Vector3, volume_db: float = 0.0, delay: float = 0.0) -> void:
	if is_instance_valid(sounds):
		if SOUND_FALLBACKS.has(sound) and not GameSounds.has(sound):
			sound = SOUND_FALLBACKS[sound]
		sounds.play(sound, at, volume_db, delay)

# Le son d'un objet qu'on pose au sol ou qu'on ramasse, selon ce qu'il est : [son, volume].
static func item_sound(value: Dictionary) -> Array:
	var id := str(value.get("objet", ""))
	var form := str(Inventory.ITEMS.get(id, {}).get("forme", ""))
	if form in ["caillou", "eclat", "tete", "outil_pierre"]:
		return ["poser_pierre", -2.0]
	if form in ["bois", "outil_brut", "feu", "boussole"] or id in ["archet", "torche", "torche_forte"]:
		return ["branche_tombe", -6.0]
	if form in ["fibre", "ficelle", "feuilles", "plante", "liane", "gazon", "sac", "pelote", "balle"]:
		return ["feuilles", -10.0]
	return ["poser_terre", -6.0]

# Ramasser (main vue à la première personne : le geste « ramasser ») ; le son quand la main touche l'objet.
func _grab_gesture(value: Dictionary, at: Vector3) -> void:
	if is_instance_valid(player.hand_view):
		player.hand_view.grab()
	var made := item_sound(value)
	play_sound(str(made[0]), at, float(made[1]) - 3.0, GestureClock.LEAD)
var picked_branches: Dictionary = {}
var broken_shoots: Dictionary = {}
# --- 0.0.7.12 (demande de l'utilisateur) : couper SEULEMENT la branche ou la tige visée ---
# À mains nues, on coupe la pièce visée (tronc, tige, branche, brindille) à l'endroit visé ; plus tard, la hache en
# coupera plusieurs d'un coup. Ce qui est détaché (la fin de la pièce et tout ce qu'elle porte, tree_parts.gd) :
# - une branche : un bâton au sol (tronc ou branche, à sa vraie taille), ses feuilles tombent ;
# - le tronc d'un arbre debout : visé à moins de ROOT_CUT_HEIGHT du pied, tout l'arbre tombe depuis la racine ; plus
#   haut, une souche reste debout et le haut tombe depuis la coupe ; noisetier : seule la tige visée tombe ;
# - le tronc d'un arbre couché : coupé en deux, le bout détaché écarté de CUT_GAP et tourné de CUT_TURN.
# Un morceau couché presque sans feuilles devient du bois au sol (la souche reste) : voir _lying_bare (0.0.8.22).
# Sauvegarde : tree_cuts[id] = {"coupes": [[pièce, t], …], "morceaux": {"k": {"etat": "couche" ou "bois", place}}}.
const TreeParts = preload("res://scripts/nature/tree_parts.gd")
var tree_cuts: Dictionary = {}

# --- 0.0.7.3 : objets au sol, ramasser (R), récupérer une poignée (R + I), terre rejetée derrière soi (Survie) ---
const GroundItems = preload("res://scripts/items/ground_items.gd")
var ground: Node3D
# Sous-cellules du dernier geste (poser : autant de poignées utilisées).
var last_gesture_points := 0
# Morceaux de pierre cassée à la pioche : deux de 125 g par sous-cellule (250 g en tout), de la matière frappée.
const STONE_PIECE_WEIGHT := 125.0
const STONE_PIECES := {SmoothTerrain.STONE: "eclat_pierre", SmoothTerrain.DARK_STONE: "eclat_pierre_sombre", SmoothTerrain.LIMESTONE: "eclat_calcaire", SmoothTerrain.FLINT: "eclat_silex", SmoothTerrain.COAL: "charbon"}
# Aspect d'un caillou (0 pierre, 1 calcaire, 2 silex) : objet ramassé, ou éclats quand on le casse.
const PEBBLE_ITEMS := ["caillou", "caillou_calcaire", "caillou_silex"]
# Point au sol à côté du joueur (à sa droite, un peu devant) : là où tombent les morceaux.
func _beside_player() -> Vector3:
	var basis := player.global_transform.basis
	return player.global_position + basis.x * 0.6 - basis.z * 0.35

# --- 0.0.8.4 (#213, demandes de l'utilisateur) : récolter des fibres et des lianes ---
# R maintenu (Ramasser) Fibers.HARVEST_SECONDS en visant une ortie, du lin ou des herbes longues : 2 à 4 fibres (même
# graine : même nombre), la plante reste coupée (tige basse) ; en visant le tronc d'un tilleul à liane : une liane, qui
# disparaît du tronc. Dans la case choisie (comme ramasser) ; ce qui ne tient pas tombe au sol devant soi.
var cut_plants: Dictionary = {}
var cut_vines: Dictionary = {}


# 0.0.8.8 (demande de l'utilisateur) : arracher l'herbe autour du point visé (Fibers.GRASS_RADIUS) ; l'herbe arrachée
# tombe là, au sol (ramassable). Enregistré dans objets.json (« herbe_arrachee » : cases de 50 cm).
var pulled_grass: Dictionary = {}
const TURF_ITEM := "gazon"
var turf_cells: Dictionary = {}

# Bornes des cases (min, max) d'une étendue centrée sur 0, ex. base de 160 : −80 à 79.
static func cell_range(size: int) -> Vector2i:
	return WorldBasics.cell_range(size)

static func base_side(half_zones: int = Generation.half_zones()) -> int:
	return WorldBasics.base_side(half_zones)

static func base_range_text(half_zones: int = Generation.half_zones()) -> String:
	return WorldBasics.base_range_text(half_zones)

static func generation_range_text() -> String:
	return "X et Z de %d à %d" % [TerrainGenerator.MIN_CELL, TerrainGenerator.MAX_CELL]

static func build_range_text(half_zones: int = Generation.half_zones()) -> String:
	return WorldBasics.build_range_text(half_zones)

static func sand_area() -> int:
	return WorldBasics.sand_area()

# --- 0.0.8 (#171, #204) : vie en Survie ---
# Barre en bas à gauche (health_bar.gd), dégâts de chute (player.gd, signal landed), régénération lente (health.gd).
# Un dégât : le bord de l'écran rougit un court instant, la vue tremble un peu, la barre clignote (pas de sang).
# Manger : un fruit en main, clic droit maintenu (anneau ; 0.0.8.3 : Health.eat_seconds, et on continue en restant appuyé) ; un clic court le pose comme avant.
const Health = preload("res://scripts/player/health.gd")
# 0.0.8.3 : durée de chaque fruit : Health.eat_seconds (pomme 1,5 s, noisette 1 s).
const EAT_BRUSH := 3
var health := Health.new()
var fall_ignored := false

func survival() -> bool:
	return game_mode == Inventory.SURVIVAL

# Dégâts en Survie ; rend les points perdus. À 0 : retour au point de départ (0.0.8.1 : écran de mort, #205).
# 0.0.8.89 (#291, #292, demandes de l'utilisateur) : un petit son doux (ortie : une piqûre ; le reste : un choc sourd, sans
# cri) et un petit recul dans « push » (sa longueur en mètres) : ortie 30 cm à l'opposé de la plante, arbre ou branche
# 60 cm dans le sens de la chute ; une chute : aucun. Jamais vers un vide de plus de KNOCK_DROP (ni à travers le terrain).
const NETTLE_KNOCK := 0.3
var death_open := false
# 0.1.1.2 (demande de l'utilisateur) : écran « À bout de forces… » quitté : vers l'accueil. app.gd s'en charge.
signal death_left
# 0.1.1.2 (#415, demande de l'utilisateur) : une page du menu (Échap, Paramètres…) couvre la partie : posé par les menus
# (app.gd). Si la partie continue derrière, tout vit (temps, eau, animaux, feux, dégâts), mais aucune touche, molette ni clic
# n'arrive au jeu et la souris reste libre. Vraie pause : l'arbre est arrêté, comme avant.
var menu_open := false:
	set(value):
		if value and not menu_open:
			menu_open = true
			_on_menu_opened()
		menu_open = value

# La souris revient au jeu (inventaire, carnet, carte, cadeau fermés, réapparition) : jamais sous un menu.
func take_mouse() -> void:
	if not menu_open:
		Mouse.take()

var _plant_cache := {}
var inventory_unsaved := false

# Bloc posé ou cassé par le joueur : zone à enregistrer, sections touchées recalculées tout de suite.
func _changed(cell: Vector3i) -> void:
	dirty_zones[Zones.zone_of(cell)] = true
	for section in Zones.touched_sections(cell):
		rebuild_section(section)

# 0.0.8.5 : calque de l'interface du jeu (caché pendant la fabrication).
var hud_layer: CanvasLayer

# 0.0.5.9 : choix du joueur (matière, pinceau, taille), en bas, seulement quand il change.
func show_choice(message: String) -> void:
	_notify(message)

func _notify(message: String) -> void:
	notice = message
	notice_time = 2.5

# 0.0.7.20 : chronomètre par tâche (tools/mesure_perf.gd) : éteint en jeu ; allumé, il garde pour chaque tâche le temps
# total, le plus long et le nombre de fois où elle a pris plus de 20 ms (une image à 50 images/s).
var perf_on := false
var perf := {}

func _perf(name: String, since: int) -> void:
	var spent := (Time.get_ticks_usec() - since) / 1000.0
	var entry: Dictionary = perf.get(name, {"total": 0.0, "max": 0.0, "lentes": 0})
	entry.total += spent
	entry.max = maxf(entry.max, spent)
	if spent > 20.0:
		entry.lentes += 1
	perf[name] = entry
var animals: Node3D

# 0.0.9.6 : ce qui flotte (le filet de piranha) se pose à la surface de l'eau, sinon au sol.
func _float_height(spot: Vector3) -> float:
	return maxf(_rest_height(spot), water_surface(Vector2(spot.x, spot.z)))
const BALL_ITEM := "balle_fibres"

func _perf_next(name: String, since: int) -> int:
	_perf(name, since)
	return Time.get_ticks_usec()
var objects_dirty := false
var _water_material: ShaderMaterial

# 0.0.7.25 : détails des colonnes construites en se déplaçant (herbe, plantes), une colonne à la fois, après le terrain.
var detail_queue: Array = []
# 0.0.7.21 : arbres intacts dessinés en série, par colonne et par modèle (espèce, taille, forme) : un dessin par modèle
# au lieu d'un par arbre (en forêt : bien moins de dessins par image, surtout sur le Web). Colonne → ses nœuds.
var column_series: Dictionary = {}
var series_dirty: Dictionary = {}
var column_pebbles: Dictionary = {}
var pebble_bodies: Dictionary = {}
# Collisions des cailloux : colonne du joueur et ses voisines (la pioche porte à quelques mètres).
const PEBBLE_REACH := 1

# 0.0.5.22 (#128) : terrain lointain simplifié (far_terrain.gd), au-delà de la distance d'affichage, jusqu'à la
# distance lointaine (Paramètres → Vidéo, en zones ; 0 : rien au-delà). Carrés de 4 × 4 zones refaits peu à peu.
var far_distance := 24

# --- 0.0.8.43 (demandes de l'utilisateur : nuit complète, lune et ses phases, vraiment sombre sous terre loin de
# l'entrée, un réglage de luminosité, et des réglages du monde pour le jour et la nuit) ---
# Jours passés depuis la création (pour la lune), enregistrés avec le joueur (« jour »).
var day_count := 0
# 0.0.8.85 : l'heure et le jour qu'il serait si le temps tournait (jour figé) ; _was_frozen : figé à l'image d'avant.
var normal_time := DayNight.START
var normal_day := 0
var _was_frozen := false
# 0.0.9.6.3 (demande de l'utilisateur) : premier jour d'un nouveau monde plus long (la nuit tombe à minuit) ; lumière, ciel,
# lune, musique et animaux suivent sun_time() (l'heure « du soleil »), l'horloge reste day_time.
var long_first_day := false

func sun_time() -> float:
	return sun_time_of(day_time)

func sun_time_of(minutes: float) -> float:
	# minutes : l'heure du jour en cours ; au-delà de minuit, le jour suivant.
	return DayNight.first_day_sun(minutes, day_count + floori(minutes / DayNight.DAY)) if long_first_day else DayNight.day_wrap(minutes)
# Réglages du monde (Paramètres → Monde) : « cycle » (jour et nuit) ou « day » (toujours le jour) ; durée d'une journée
# (minutes réelles) ; cycle de la lune (jours de jeu).
var day_cycle := "cycle"
var day_minutes := 24
var moon_days := DayNight.MOON_DAYS
# Paramètres → Vidéo : luminosité la nuit et sous terre (0 à 1) : la lumière ne descend jamais sous cette part de celle
# du jour ; 1 : on voit toujours bien.
var night_light := 0.0
# Part du ciel visible autour de la tête (0 : au fond d'une grotte, 1 : dehors), adoucie.
var sky_open := 1.0
var _sky_target := 1.0
var _sky_check := 0.0
const SKY_CHECK_EVERY := 0.25
const SKY_REACH := 48.0
# Lumière du jour qui reste au fond d'une grotte (sans torche) ; la nuit noire en dessous.
const CAVE_LIGHT := 0.02
# 0.0.8.110 : courbes de la lumière selon la part de ciel vue (1 : comme avant 0.0.8.110, tout droit).
# 0.0.8.111 : une par niveau d'« Ombre sous terre » (SHADE_LEVELS).
const CAVE_DIRECT_CURVES := [1.0, 0.6, 0.3, 0.3]
const CAVE_AMBIENT_CURVES := [1.0, 0.35, 0.35, 0.35]
var moon_disc: MeshInstance3D

func set_light_options(values: Dictionary) -> void:
	night_light = clampf(float(str(values.get("night_light", "0"))) / 100.0, 0.0, 1.0)
	if sun_light != null and is_instance_valid(environment):
		apply_day_light()

func set_world_time_options(cycle: String, minutes: int, moon: int) -> void:
	day_cycle = cycle if cycle in ["cycle", "day"] else "cycle"
	day_minutes = clampi(minutes, 6, 120)
	moon_days = clampi(moon, 2, 60)

# Minutes du jeu par seconde réelle : une journée de day_minutes minutes.
func minutes_per_second() -> float:
	return DayNight.DAY / (float(day_minutes) * 60.0)

func moon_lit() -> float:
	return DayNight.moon_light(DayNight.moon_phase(day_count, day_time, moon_days))

# Ciel visible : quelques rayons vers le haut (droit, puis en cône) contre le terrain et les rochers ; ceux qui ne
# touchent rien jusqu'à SKY_REACH m voient le ciel. Toutes les SKY_CHECK_EVERY s (13 rayons : léger).
const SKY_DIRECTIONS := [Vector3(0, 1, 0), Vector3(0.5, 0.87, 0), Vector3(-0.5, 0.87, 0), Vector3(0, 0.87, 0.5), Vector3(0, 0.87, -0.5), Vector3(0.87, 0.5, 0), Vector3(-0.87, 0.5, 0), Vector3(0, 0.5, 0.87), Vector3(0, 0.5, -0.87), Vector3(0.62, 0.5, 0.62), Vector3(-0.62, 0.5, 0.62), Vector3(0.62, 0.5, -0.62), Vector3(-0.62, 0.5, -0.62)]
# 0.0.8.110 (signalé par l'utilisateur : noir dès qu'on entre un peu dans un trou ou un tunnel) : 8 rayons presque à
# l'horizontale (10° vers le haut), qui voient l'entrée d'un tunnel. Dehors, ils ne rendent jamais plus sombre : la part
# gardée est la plus grande des deux (les 13 rayons seuls, ou les 21 ensemble).
const SKY_LOW_DIRECTIONS := [Vector3(1, 0.18, 0), Vector3(-1, 0.18, 0), Vector3(0, 0.18, 1), Vector3(0, 0.18, -1), Vector3(0.71, 0.18, 0.71), Vector3(-0.71, 0.18, 0.71), Vector3(0.71, 0.18, -0.71), Vector3(-0.71, 0.18, -0.71)]

func sky_visible_share(from: Vector3) -> float:
	if not is_inside_tree():
		return 1.0
	var space := get_world_3d().direct_space_state
	var open := 0
	var open_low := 0
	# 0.0.8.111 : « Ombre sous terre » Simple : seulement les 13 rayons vers le haut.
	for direction: Vector3 in (SKY_DIRECTIONS if shade_level() == 0 else SKY_DIRECTIONS + SKY_LOW_DIRECTIONS):
		var query := PhysicsRayQueryParameters3D.create(from, from + direction.normalized() * SKY_REACH, 1)
		var skip := [player.get_rid()] if is_instance_valid(player) else []
		var blocked := false
		for attempt in range(4):
			query.exclude = skip
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			if is_instance_valid(hit.collider) and (hit.collider.is_in_group("ground") or hit.collider.is_in_group("rocks")):
				blocked = true
				break
			skip.append(hit.rid)
		# Rien touché : peut-être une zone sans collision (loin du joueur) ou une fente entre deux zones ; les données du
		# terrain le confirment (un point tous les 3 m).
		if not blocked:
			var along := 1.5
			while along < SKY_REACH and not blocked:
				blocked = terrain.solid(SmoothTerrain.point_of(from + direction.normalized() * along))
				along += 3.0
		if not blocked:
			if direction in SKY_LOW_DIRECTIONS:
				open_low += 1
			else:
				open += 1
	if shade_level() == 0:
		return float(open) / SKY_DIRECTIONS.size()
	return maxf(float(open) / SKY_DIRECTIONS.size(), float(open + open_low) / (SKY_DIRECTIONS.size() + SKY_LOW_DIRECTIONS.size()))
const CAVE_DARKEN_SECONDS := 5.5
const CAVE_BRIGHTEN_SECONDS := 2.0

func _update_sky_open(delta: float) -> void:
	_sky_check -= delta
	if _sky_check <= 0.0 and is_instance_valid(player):
		_sky_check = SKY_CHECK_EVERY
		_sky_target = sky_visible_share(player.camera.global_position)
	# 0.0.8.65 (demande de l'utilisateur) : dans une grotte, l'obscurité vient peu à peu (environ 5,5 s), la lumière revient
	# plus vite en sortant (environ 2 s).
	sky_open = move_toward(sky_open, _sky_target, delta / (CAVE_DARKEN_SECONDS if _sky_target < sky_open else CAVE_BRIGHTEN_SECONDS))

# Lumière finale : celle de l'heure (et de la lune), moins dans une grotte, jamais sous le réglage de luminosité.
func light_factors() -> Vector2:
	var moon := moon_lit()
	# 0.0.8.110 (demande de l'utilisateur : plus réaliste, un peu sombre à l'entrée, plus sombre en profondeur) : la lumière
	# rebondit sur les parois : une baisse plus douce que la part de ciel vue (un quart du ciel : environ 60 % de lumière).
	# 0.0.8.111 : selon « Ombre sous terre » : Simple : tout droit (comme avant 0.0.8.110) ; avec les ombres du terrain, le
	# soleil est déjà caché là où il ne passe pas : sa lumière baisse moins vite (un rayon qui entre reste clair).
	var level := shade_level()
	var direct := DayNight.light_share(sun_time(), moon) * pow(sky_open, CAVE_DIRECT_CURVES[level])
	var ambient := DayNight.ambient_share(sun_time(), moon) * lerpf(CAVE_LIGHT, 1.0, pow(sky_open, CAVE_AMBIENT_CURVES[level]))
	return Vector2(maxf(direct, night_light * 0.6), maxf(ambient, night_light))

# La lune : un disque loin dans le ciel, sa part éclairée selon la phase ; seulement la nuit, au-dessus de l'horizon.
const MOON_DISTANCE := 700.0
const MOON_SIZE := 34.0
const MOON_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform float phase = 0.5;
uniform float shown = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float edge = sqrt(max(1.0 - p.y * p.y, 0.0));
	float k = cos(6.2831853 * phase);
	bool lit = phase < 0.5 ? p.x > k * edge : p.x < -k * edge;
	vec3 day_side = vec3(0.93, 0.95, 1.0) * (0.85 + 0.15 * (1.0 - r));
	vec3 dark_side = vec3(0.07, 0.08, 0.12);
	ALBEDO = lit ? day_side : dark_side;
	ALPHA = shown * (lit ? 1.0 : 0.55) * smoothstep(1.0, 0.94, r);
}"

func _make_moon() -> void:
	moon_disc = MeshInstance3D.new()
	moon_disc.name = "Lune"
	var quad := QuadMesh.new()
	quad.size = Vector2(MOON_SIZE, MOON_SIZE)
	moon_disc.mesh = quad
	var shader := Shader.new()
	shader.code = MOON_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	moon_disc.material_override = material
	moon_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon_disc.visible = false
	add_child(moon_disc)

# 0.0.9.13 (#348, signalé par l'utilisateur : soleil bizarre, pas réaliste) : le disque du soleil dans le ciel, rond et
# net, un peu blanc et éblouissant le jour, plus chaud bas sur l'horizon. Avant, il venait de la lumière du soleil, dont
# la taille suit les ombres douces (0 : aucun disque, seulement un grand halo flou). Le jour seulement, dans la direction du
# soleil. Même chose sur PC et sur le Web.
# 0.0.9.50 : dessiné par notre ciel (scripts/nature/sky.gd, shaders/sky.gdshader ; halo de 8° serré autour du disque) : avant,
# une lumière « du ciel seulement », dont chaque pas faisait refaire toute la carte des reflets.
const SUN_DISC_ANGLE := 1.5
const SUN_DISC_ENERGY := 2.2

func sky_sun_light(minutes: float) -> Vector4:
	if not DayNight.is_day(minutes):
		return WorldSky.NONE
	var day := DayNight.daylight(minutes)
	return WorldSky.light_of(DayNight.light_color(minutes).lerp(Color.WHITE, 0.6 * day), SUN_DISC_ENERGY * lerpf(0.6, 1.0, day), is_compat())

func _update_sky_sun() -> void:
	if sky_material == null:
		return
	var light := sky_sun_light(sun_time())
	# Il se lève ou se couche : ses reflets tout de suite, sans attendre le prochain passage.
	if (light.w > 0.0) != (sky_material.shown_light.w > 0.0):
		_sky_wait = 0.0
	sky_material.show_sun(WorldSky.toward_of(sun_light.global_basis.z, SUN_DISC_ANGLE), light)

func _update_moon() -> void:
	if not is_instance_valid(moon_disc) or not is_instance_valid(player) or sun_light == null:
		return
	var night := 1.0 - DayNight.daylight(sun_time())
	moon_disc.visible = night > 0.02 and not DayNight.is_day(sun_time())
	# La lumière (lune la nuit) : elle seule ; le disque de la lune la remplace la nuit.
	# 0.0.9.13 (#348) : la lumière ne dessine plus rien dans le ciel ; le disque du soleil vient du ciel (_update_sky_sun).
	sun_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_update_sky_sun()
	if not moon_disc.visible:
		return
	var toward: Vector3 = sun_light.global_basis.z.normalized()
	var eye: Vector3 = player.camera.global_position
	moon_disc.global_position = eye + toward * MOON_DISTANCE
	moon_disc.look_at(eye, Vector3.UP if absf(toward.y) < 0.98 else Vector3.FORWARD)
	var material: ShaderMaterial = moon_disc.material_override
	material.set_shader_parameter("phase", DayNight.moon_phase(day_count, day_time, moon_days))
	material.set_shader_parameter("shown", night)

# --- 0.0.8.44 (#214, #209, demandes de l'utilisateur) : feu de camp, archet à feu, torches (fire.gd) ---
# Clic droit maintenu en visant un feu posé au sol : avec l'archet à feu, l'allumer (FIRE_LIGHT_SECONDS) ; avec une torche
# éteinte, l'allumer au feu ; avec du bois ou du charbon, le nourrir. Clic court : l'objet est posé, comme avant.
const Fire = preload("res://scripts/items/fire.gd")
var hand_light: OmniLight3D

# 0.0.8.51 (lot Ombres) : la torche tenue fait des ombres (réglage Ombres de Vidéo : toutes sauf « Aucune ») ; sa lumière,
# devant la main, est ramenée devant un mur tout proche (sinon, dans la terre, elle n'éclairait plus rien).
const HAND_LIGHT_SPOT := Vector3(0.3, 0.35, -0.9)
var hand_light_shadow := false

# --- Relais : fonctions écrites dans une partie suivante, mais appelées par une partie d'avant ---
# C'est toujours celle de la partie suivante qui sert (même nom) ; ici, seulement pour que le code d'avant la connaisse.
# De world_terrain.gd :
func water_surface(_at: Vector2) -> float:
	return 0.0

# De world_rocks.gd :
func _rest_height(_spot: Vector3) -> float:
	return 0.0
func _set_grass(_at: Vector3, _grow: bool) -> void:
	pass
func _debris(_at: Vector3, _color: Color, _amount: int = 14) -> void:
	pass
func _read_objects() -> void:
	pass
func _rocks_parent() -> Node3D:
	return null
func _show_column_objects(_column: Vector2i, _progressive := false) -> void:
	pass
func _process_detail_queue(_budget_usec: int) -> void:
	pass
func _column_object(_column: Vector2i, _node: Node) -> void:
	pass
func _build_pebble_bodies(_column: Vector2i) -> void:
	pass
func _pebble_near(_column: Vector2i) -> bool:
	return false
func _update_pebble_blocks() -> void:
	pass
func strike_pebble(_body: StaticBody3D, _whole := false, _pieces_drop := true) -> bool:
	return false
func _hide_column_objects(_column: Vector2i) -> void:
	pass
func mine_rock(_body: StaticBody3D, _hit: Dictionary = {}, _pieces_drop := true) -> bool:
	return false
func _impact_sound(_at: Vector3) -> void:
	pass
func _objects_follow(_points: Array) -> void:
	pass
func _settle_objects() -> void:
	pass

# Colonnes (8 m) dont les objets posés attendent d'être reposés sur le sol dessiné : numéro de l'image de physique où
# c'est demandé (les collisions refaites ne se voient qu'une image plus tard).
var object_settle: Dictionary = {}

# De world_trees.gd :
func _in_stick_ring(_column: Vector2i) -> bool:
	return false
func _refresh_sticks() -> void:
	pass
func _queue_sticks(_column: Vector2i) -> void:
	pass
func _process_one_stick_column() -> bool:
	return false
func _hide_column_sticks(_column: Vector2i) -> void:
	pass
func _tree_is_lying(_tree: Node3D) -> bool:
	return false
func aimed_wood(_hit: Dictionary) -> Dictionary:
	return {}
func _ground_wood(_hit: Dictionary) -> int:
	return 0
func _ground_at(_point: Vector3, _tree: Node3D = null, _ray_up := 6.0, _ray_down := 10.0) -> float:
	return 0.0
func _make_column_tree(_column: Vector2i, _tree: Dictionary) -> void:
	pass
func _rebuild_dirty_series() -> void:
	pass
func _rest_trees_again(_column: Vector2i) -> void:
	pass
func _step_pine_bark(_delta: float, _aimed: Dictionary) -> bool:
	return false

# De world_items.gd :
func close_inventory(_recapture: bool = true) -> void:
	pass
func close_notebook(_recapture: bool = true) -> void:
	pass
func close_crafting(_recapture: bool = true) -> void:
	pass
func drop_pieces(_id: String, _pieces: int, _weight: float, _from: Vector3) -> void:
	pass
func stone_harvest(_kind: int, _cells: int, _at: Vector3) -> void:
	pass
func held_tool() -> Dictionary:
	return {}
func tool_speed(_work: String) -> float:
	return 0.0
func use_tool(_work: String, _seconds: float) -> bool:
	return false
func aimed_grass(_hit: Dictionary) -> Dictionary:
	return {}
func aim_target(_hit: Dictionary) -> String:
	return ""
func _rest_items_again(_column: Vector2i) -> void:
	pass

# De world_animals.gd :
# 0.0.9.58 : œufs jetés là où l'animal ne peut pas vivre, gardés dans l'inventaire (compté par release_animal).
var animals_kept := 0

func release_animal(_unit: Dictionary, _near: Vector3) -> bool:
	return false
func balls_to_array() -> Array:
	return []
func aimed_cache(_hit: Dictionary) -> Dictionary:
	return {}
func _take_cache(_cache: Dictionary) -> bool:
	return false

# De world_survival.gd :
func _strike_progress(_before: float, _now: float, _seconds: float, _wood: bool, _at: Vector3, _chips: Color = CHIP_WOOD, _stone: bool = false) -> Array:
	return []
func _update_foliage_sounds(_delta: float) -> void:
	pass
func _update_water_sounds(_delta: float) -> void:
	pass
func _on_craft_impact(_action: String) -> void:
	pass
func _update_music(_delta: float) -> void:
	pass
func _terrain_sound(_add: bool, _kind: int, _at: Vector3) -> void:
	pass
func hurt(_points: int, _cause: String = "", _push: Vector3 = Vector3.ZERO, _exact := false) -> int:
	return 0
func plants_near(_column: Vector2i) -> Array:
	return []
func _away_from_plant(_plant: Dictionary) -> Vector3:
	return Vector3.ZERO
func _update_cave_sound(_delta: float) -> void:
	pass

# De world.gd :
func _on_menu_opened() -> void:
	pass
func open_action_menu(_right: Variant = null) -> void:
	pass
func close_brush_menu() -> void:
	pass
func _refused_message(_reason: String, _value: Dictionary) -> String:
	return ""
func aimed_copy(_hit: Dictionary) -> Dictionary:
	return {}
func spawn_position() -> Vector3:
	return Vector3.ZERO
func _go_to_start() -> void:
	pass
func _build_around_now() -> void:
	pass
func rebuild_section(_section: Vector3i) -> void:
	pass
func place_target(_hit: Dictionary, _kind: int) -> bool:
	return false
func _set_hud_visible(_on: bool) -> void:
	pass
