extends Node
# L'écran de départ (0.1.3.1, #251, demande de l'utilisateur) : Instances à gauche (0.1.3.3, #442), Launcher au milieu avec un petit Jouer
# dessous (l'accueil du jeu, dans la dernière version jouée), Rapport de plantage (vide pour l'instant, #313) à droite, et la Poubelle dessous (0.1.3.6,
# #444) ; « Réparer » sous Instances (0.1.3.6, #479). Il ne lit rien du jeu : il s'affiche tout de suite, sur PC comme sur le
# Web. Ensuite, tant que le joueur ne fait rien, il prépare le launcher, puis le jeu (scenes/main.tscn) en dessous, caché.
# Un clic passe toujours avant : ce qui est demandé est préparé d'abord.
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const LauncherPage = preload("res://scripts/launcher/launcher_page.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const InstancesPage = preload("res://scripts/launcher/launcher_instances.gd")
const START := "res://scenes/start.tscn"
const GAME := "res://scenes/main.tscn"
const APPS := {
	"play": {"name": "Jouer", "image": "launcher_depart_jouer"},
	"instances": {"name": "Instances", "image": "launcher_depart_instances"},
	"launcher": {"name": "Launcher", "image": "launcher_depart_launcher"},
	"crash": {"name": "Rapport de plantage", "image": "launcher_depart_plantage"},
	"trash": {"name": "Poubelle", "image": "launcher_depart_poubelle"},
	"repair": {"name": "Réparer", "image": "launcher_reparer"},
}
# Par colonne, de haut en bas ; et les petits panneaux, sous un grand.
const COLUMNS := [["instances", "repair"], ["launcher", "play"], ["crash", "trash"]]
const SMALL := ["play", "repair"]
# Leurs paramètres (0.1.3.3) : un engrenage en haut à gauche de chacune. « repair » : l'application elle-même, sur la même page, sans rien à régler.
const OPTIONS := {"start": "Paramètres du bureau", "instances": "Paramètres des instances", "launcher": "Paramètres du launcher", "crash": "Paramètres du rapport de plantage", "trash": "Paramètres de la Poubelle", "repair": "Réparer"}
# Ce que ces pages contiennent, lu seulement en les ouvrant (Windows) ; les autres sont vides pour l'instant.
const OPTION_PAGES := {"repair": "res://scripts/launcher/repair_page.gd", "trash": "res://scripts/launcher/trash_options.gd"}
# Sur le Web (0.1.3.6, demande de l'utilisateur) : leurs vrais menus à regarder, avec des exemples (windows_preview.gd). À compléter avec chaque nouvelle page.
const ONLY_WINDOWS := ["instances", "trash", "repair"]
const ONLY_WINDOWS_NOTE := "Seulement sur Windows"
const PREVIEW := "res://scripts/launcher/windows_preview.gd"
const TRASH_PAGE := "res://scripts/launcher/trash_page.gd"
const TRASH := "res://scripts/launcher/trash_bin.gd"
const UPDATE_PAGE := "res://scripts/launcher/update_page.gd"
const TILE_TEXT := 34
# Un petit panneau : un quart de sa colonne ; et la petite ligne sous un nom.
const SMALL_TEXT := 26
const NOTE_TEXT := 20
const PLAY_SHARE := 0.25
const PLAY_SHARE_WEB := 0.5
# Les panneaux prennent presque tout l'écran ; en haut, juste la place de la croix.
const EDGE := 26
const TOP := 66
const GAP := 22
# L'image d'un panneau : une part de sa largeur et de sa hauteur, jamais plus grande que le fichier (384).
const IMAGE_SHARE := Vector2(0.74, 0.52)
const IMAGE_MAX := 384.0
const QUIET_MS := 700

# Le jeu (app.gd), une fois prêt ; donné d'avance quand ce sont les menus qui créent cet écran (app_launcher.gd).
var app: Control
var settings: RefCounted
# Liste de mondes d'essai (tests, captures) ; sinon le jeu lit celle du joueur.
var catalog: RefCounted
var online := true
var layer: CanvasLayer
var root: Control
var background: ColorRect
var page := ""
var home: Control
var crash: Control
var options: Control
# Le bandeau des menus de Windows, sur le Web.
var preview: PanelContainer
var options_title: Label
var options_words: Label
# Le titre en haut et la page de OPTION_PAGES dessous, à la place du titre au milieu.
var options_top: Label
var option_pages := {}
var trash_page: Control
# « Attention », avant de ranger autrement les dossiers du joueur (0.1.3.7, #464) : seule à l'écran, rien d'autre ne se lit ni ne se prépare.
var update_page: Control
# L'application dont la page de paramètres est ouverte : la flèche y ramène.
var options_of := "start"
var tiles := {}
var tile_names := {}
var tile_notes := {}
var instances_page: Control
# Le launcher d'avant un changement d'instance : sa liste de versions n'est pas redemandée à GitHub.
var known: RefCounted
var titles := []
var launcher_page: Control
var quit_button: Button
var crash_back: Button
var options_back: Button
var gears := {}
var waiting: Label
# Demandé avant que le jeu soit prêt : « home », « settings » ou « worlds ».
var wanted := ""
var alone := false
var _asked := false
var _frames := 0
var _last_action := -QUIET_MS
var _theme_key := []

func _ready() -> void:
	name = "StartScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	alone = app == null
	if alone:
		Instances.begin()
		UiTheme.use_web_fonts()
		get_window().min_size = Vector2i(800, 450)
		if settings == null:
			# Rien ne s'écrit avant la réponse.
			if not Instances.waiting:
				UserSettings.copy_old_files("user://", "user://".path_join(UserSettings.FOLDER))
			settings = UserSettings.new()
	layer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	root = Control.new()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background = ColorRect.new()
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_home()
	if alone and Instances.waiting:
		_ask_update()
		return
	_build_crash()
	_build_options()
	if alone:
		open("start")
		var next := Instances.after
		Instances.after = ""
		# Lancé par un autre launcher (0.1.3.3) : « Jouer » y a déjà été cliqué.
		if Instances.PLAY in OS.get_cmdline_user_args() and not _played_once:
			_play_after = true
		_played_once = true
		if next.is_empty() and _play_after:
			next = "play"
		if not next in [Instances.UPGRADE, Instances.OLD_WORLDS]:
			_play_after = false
		if not next.is_empty():
			choose(next)
	else:
		layer.hide()

# Le bureau se devine derrière, sans rien à y cliquer. Une fois la réponse donnée, tout est refait, avec les bonnes données.
func _ask_update() -> void:
	page = "update"
	_dress()
	home.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	update_page = load(UPDATE_PAGE).new()
	root.add_child(update_page)
	update_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	update_page.answered.connect(func() -> void:
		Instances.go_on()
		_restart.call_deferred())
	update_page.later.connect(quit)
	OS.low_processor_usage_mode = true
	get_window().title = "OrbMeka"
	update_page.open()

static var _played_once := false
# « Jouer » attend la fin d'une question (choose), même si cet écran est refait entre-temps.
static var _play_after := false

func _build_home() -> void:
	home = Control.new()
	root.add_child(home)
	home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	home.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, EDGE)
	row.offset_top = TOP
	for id: String in APPS:
		tiles[id] = _panel(id, id in SMALL)
		tiles[id].size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Sur le Web aussi depuis la 0.1.3.6, avec ce qui n'y est qu'à regarder (ONLY_WINDOWS).
	for ids: Array in COLUMNS:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", GAP)
		row.add_child(column)
		for id: String in ids:
			column.add_child(tiles[id])
		if ids[1] in SMALL:
			# Sur le Web, on vient surtout pour jouer ; « Réparer » garde la même taille.
			var share := PLAY_SHARE if Instances.on() else PLAY_SHARE_WEB
			tiles[ids[0]].size_flags_stretch_ratio = 1.0 - share
			tiles[ids[1]].size_flags_stretch_ratio = share
	quit_button = LauncherTheme.cross("Fermer OrbMeka", quit)
	quit_button.visible = not OS.has_feature("web")
	home.add_child(quit_button)
	LauncherTheme.in_corner(quit_button)
	_add_gear("start", home)
	waiting = Label.new()
	waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	waiting.text = "Ouverture du jeu…"
	waiting.visible = false
	root.add_child(waiting)
	waiting.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_KEEP_SIZE, 36)
	waiting.grow_vertical = Control.GROW_DIRECTION_BEGIN

# Un panneau : un seul bouton, avec sa grande image, son nom et une petite ligne au milieu ; small : l'image à gauche, le reste à droite.
func _panel(id: String, small := false) -> Button:
	var tile := Button.new()
	tile.theme_type_variation = "LauncherTile"
	tile.accessibility_name = APPS[id].name
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.pressed.connect(func() -> void:
		_from = "start"
		choose(id))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0 if small else 24)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: BoxContainer = HBoxContainer.new() if small else column
	if small:
		box.add_theme_constant_override("separation", 16)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	# Très grand texte (0.1.3.8) : un peu trop haut, il prend sur les deux marges au lieu de sortir par le bas.
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var image := TextureRect.new()
	image.texture = MenuImages.texture(APPS[id].image)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(image)
	if small:
		box.add_child(column)
	var label := Label.new()
	label.text = APPS[id].name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if small else HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	tile_names[id] = label
	var note := Label.new()
	note.horizontal_alignment = label.horizontal_alignment
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.visible = false
	column.add_child(note)
	tile_notes[id] = note
	if small:
		var fit_small := func() -> void:
			var side := minf(tile.size.y - 28.0, tile.size.x * 0.34)
			while side > 0.0 and _words_height([label, note], tile.size.x - 44.0 - side) > tile.size.y - 6.0:
				side -= 8.0
			image.custom_minimum_size = Vector2.ONE * maxf(0.0, side)
		tile.resized.connect(fit_small)
		column.minimum_size_changed.connect(fit_small, CONNECT_DEFERRED)
		return tile
	# Avec un très grand texte, l'image laisse la place à son nom : rien ne dépasse du panneau.
	var fit := func() -> void:
		var words := column.get_combined_minimum_size().y - image.get_combined_minimum_size().y
		var height := clampf(tile.size.y - 28.0 - words, 0.0, minf(IMAGE_MAX, minf(tile.size.x * IMAGE_SHARE.x, tile.size.y * IMAGE_SHARE.y)))
		if not is_equal_approx(height, image.custom_minimum_size.y):
			image.custom_minimum_size.y = height
	tile.resized.connect(fit, CONNECT_DEFERRED)
	column.minimum_size_changed.connect(fit, CONNECT_DEFERRED)
	return tile

# La hauteur de ces textes, passés à la ligne dans cette largeur.
static func _words_height(labels: Array, width: float) -> float:
	var height := 0.0
	for label: Label in labels:
		if label.visible:
			height += label.get_theme_font("font").get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, label.get_theme_font_size("font_size")).y
	return height

func _add_gear(id: String, parent: Control) -> void:
	gears[id] = LauncherTheme.gear(OPTIONS[id], open_options.bind(id))
	parent.add_child(gears[id])
	LauncherTheme.in_left_corner(gears[id])

func _build_crash() -> void:
	crash = _empty_page("Rapport de plantage", "Vide pour l'instant.")
	_add_gear("crash", crash)
	crash_back = Button.new()
	crash_back.text = "Retour"
	crash_back.custom_minimum_size = Vector2(220, 44)
	crash_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crash_back.pressed.connect(open.bind("start"))
	titles[0].get_parent().add_child(crash_back)

func _only_windows(id: String) -> bool:
	return not Instances.on() and ONLY_WINDOWS.has(id)

# Sur le Web : un menu de Windows s'ouvre à regarder, sous son bandeau (windows_preview.gd).
var _previewed: Control

func _show_preview(next: String) -> void:
	if _previewed != null:
		_previewed.offset_top = 0.0
	_previewed = {"trash": trash_page, "instances": instances_page, "options": options if option_pages.has(options_of) else null}.get(next)
	if preview != null:
		preview.visible = _previewed != null
	if _previewed == null:
		return
	if next == "options":
		_hold(option_pages[options_of], [])
	else:
		_hold(_previewed, [_previewed.back_button, _previewed.gear_button, _previewed.desk_button])
	preview.show_for(options_of if next == "options" else next)
	_place_preview()

func _hold(made: Control, free: Array) -> void:
	made.filled = func() -> void: preview.hold(made, free)

func _place_preview() -> void:
	if _previewed != null:
		_previewed.offset_top = preview.size.y

# Avant de créer une de ces pages : ses exemples ; {} sur Windows.
func _examples() -> Dictionary:
	if Instances.on():
		return {}
	if preview == null:
		preview = load(PREVIEW).new()
		root.add_child(preview)
		preview.hide()
		preview.use_theme(root.theme, settings.values.theme_mode, UiTheme.scaled(NOTE_TEXT, settings.values.text_px / UserSettings.BASE_TEXT_PX))
		preview.resized.connect(_place_preview)
	return load(PREVIEW).examples()

func _build_options() -> void:
	options = _empty_page("", NOTHING)
	options_title = titles[1]
	options_words = options_title.get_parent().get_child(1)
	options_top = Label.new()
	options_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	options.add_child(options_top)
	options_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 14)
	titles.append(options_top)
	options_back = Button.new()
	options_back.text = "←"
	options_back.tooltip_text = "Retour"
	options_back.accessibility_name = "Retour"
	options_back.custom_minimum_size = Vector2(46, 42)
	options_back.pressed.connect(_go_back)
	options.add_child(options_back)
	LauncherTheme.in_left_corner(options_back)

const NOTHING := "Rien à régler pour l'instant."

func open_options(id: String) -> void:
	options_of = id
	options_title.text = OPTIONS[id]
	options_top.text = OPTIONS[id]
	var made := _option_page(id)
	options_title.visible = made == null
	options_words.visible = made == null
	options_top.visible = made != null
	for each: Control in option_pages.values():
		each.visible = each == made
	open("options")
	if made != null:
		made.open()
		made.focus_first()

# La page des paramètres de cette application ; null : rien à régler.
func _option_page(id: String) -> Control:
	if not OPTION_PAGES.has(id):
		return null
	if not option_pages.has(id):
		var made: Control = load(OPTION_PAGES[id]).new()
		if _examples().has(id + "_options"):
			made.examples = _examples()[id + "_options"]
		options.add_child(made)
		made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		made.offset_top = TOP
		made.use_theme(root.theme, settings.values.theme_mode)
		if made.has_signal("worlds_changed"):
			made.worlds_changed.connect(_reload_worlds)
		if id == "repair":
			made.restart_wanted.connect(func() -> void: _repaired = true)
			made.instances_wanted.connect(func() -> void: open("instances"))
			made.busy_elsewhere = func() -> bool: return launcher_page != null and (launcher_page.busy() or launcher_page.moving)
		option_pages[id] = made
	return option_pages[id]

# « Réparer » a remis des réglages, la bibliothèque ou la fiche de l'instance ouverte ici : ceux gardés en mémoire sont vieux. Cet écran est refait en entier,
# mais seulement en quittant la page : elle dit d'abord ce qu'elle a fait.
var _repaired := false

# Pendant qu'elle travaille, rien d'autre ne lit ni ne range les mondes ici.
func _repairing() -> bool:
	return option_pages.has("repair") and option_pages.repair.working

func _reload_worlds() -> void:
	if app != null:
		app.reload_worlds()

# Un titre et une ligne au milieu, la croix en haut à droite.
func _empty_page(title: String, words: String) -> Control:
	var made := Control.new()
	root.add_child(made)
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	made.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	center.add_child(column)
	var cross := LauncherTheme.cross(LauncherTheme.TO_DESK, open.bind("start"))
	made.add_child(cross)
	LauncherTheme.in_corner(cross)
	for text: String in [title, words]:
		var label := Label.new()
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		if label.get_index() == 0:
			titles.append(label)
	return made

# Les petites lignes sous chaque nom. 0.1.3.8 (#237, accord de l'utilisateur) : la version du jeu est celle de l'instance, « Launcher » celle de ce programme ; avant,
# on pouvait croire qu'une instance d'une vieille version du jeu était dans celle du launcher.
func _show_notes() -> void:
	var chosen := Instances.chosen
	var version := Instances.version_of(chosen) if Instances.on() else LauncherPage.Launcher.current_version()
	var words := {"launcher": "Version du jeu : " + version}
	if Instances.on():
		words.play = ("Dernière version du jeu : " if chosen.is_empty() else "Version du jeu : ") + version
		words.instances = Instances.name_of(chosen)
		# Une seule fois : chaque chose de la Poubelle a sa note à lire.
		var bin: String = load(TRASH).summary()
		if bin != "Vide":
			words.trash = bin
		words.launcher = "Instance : %s\n%s\nLauncher : %s" % [words.instances, words.launcher, LauncherPage.Launcher.current_version()]
	for id: String in ONLY_WINDOWS:
		if _only_windows(id):
			words[id] = ONLY_WINDOWS_NOTE
	for id: String in tile_notes:
		tile_notes[id].text = words.get(id, "")
		tile_notes[id].visible = words.has(id)

func _build_launcher() -> void:
	if launcher_page != null:
		return
	launcher_page = LauncherPage.new()
	if known != null:
		launcher_page.launcher = known
		launcher_page.refreshed = true
	launcher_page.online = online
	if app != null:
		launcher_page.attach_sound = app._sounds().attach
	# 0.1.3.2 (#440) : la liste des mondes que le launcher protège, la même que celle du jeu.
	if catalog != null:
		launcher_page.worlds_index = catalog.storage_path
	elif app != null:
		launcher_page.worlds_index = app.worlds_index()
	if Instances.on():
		launcher_page.worlds_index = Instances.index_of(Instances.chosen)
	launcher_page.visible = false
	root.add_child(launcher_page)
	root.move_child(waiting, -1)
	launcher_page.use_theme(root.theme, settings.values.theme_mode)
	launcher_page.back_wanted.connect(_go_back)
	launcher_page.desk_wanted.connect(open.bind("start"))
	launcher_page.options_wanted.connect(open_options.bind("launcher"))
	launcher_page.play_here.connect(ask.bind("home"))
	launcher_page.instance_chosen.connect(_instance_chosen)
	launcher_page.said.connect(func(words: String) -> void:
		if instances_page != null:
			instances_page.say(words))
	launcher_page.settings_wanted.connect(ask.bind("settings"))
	launcher_page.worlds_wanted.connect(ask.bind("worlds"))
	launcher_page.worlds_changed.connect(_reload_worlds)

func _build_instances() -> void:
	_build_launcher()
	if instances_page != null:
		return
	instances_page = InstancesPage.new()
	instances_page.launcher_page = launcher_page
	instances_page.examples = _examples().get("instances", [])
	instances_page.visible = false
	root.add_child(instances_page)
	root.move_child(waiting, -1)
	instances_page.back_wanted.connect(open.bind("start"))
	instances_page.desk_wanted.connect(open.bind("start"))
	instances_page.options_wanted.connect(open_options.bind("instances"))
	instances_page.opened.connect(open.bind("instances"))
	instances_page.pick_wanted.connect(func(words: String, image: String, done: Callable) -> void:
		launcher_page.pick(words, image, done)
		open("launcher"))

func _build_trash() -> void:
	if trash_page != null:
		return
	trash_page = load(TRASH_PAGE).new()
	trash_page.examples = _examples().get("trash", [])
	if app != null:
		trash_page.attach_sound = app._sounds().attach
	trash_page.visible = false
	root.add_child(trash_page)
	root.move_child(waiting, -1)
	trash_page.use_theme(root.theme, settings.values.theme_mode)
	trash_page.back_wanted.connect(open.bind("start"))
	trash_page.desk_wanted.connect(open.bind("start"))
	trash_page.options_wanted.connect(open_options.bind("trash"))
	trash_page.worlds_changed.connect(func(path: String) -> void:
		if path == Instances.here:
			_reload_worlds())

# D'où l'on a ouvert le launcher : le bureau, ou la fusée d'une instance (0.1.3.5, #445). Gardé quand l'écran est refait.
static var _from := "start"

# Retour, ou Échap : on choisissait une version pour une instance, on revient aux instances.
func _go_back() -> void:
	if page == "options" and options_of == "repair":
		if not option_pages.repair.back():
			open("start")
	elif page == "options":
		open(options_of)
	elif page != "launcher":
		open("start")
	elif not launcher_page.stop_pick():
		open("instances" if not launcher_page.picking.is_empty() else _from)

# Une autre instance est choisie, ou elle a changé d'adresse. moved : le jeu préparé en dessous lisait d'autres données ; cet écran est
# refait en entier, avec lui.
func _instance_chosen(moved: bool, then: String) -> void:
	_from = "instances" if then == "launcher" else "start"
	if moved:
		Instances.after = then
		_restart.call_deferred()
		return
	launcher_page.worlds_index = Instances.index_of(Instances.chosen)
	launcher_page.change_place()
	choose(then)

func _restart() -> void:
	_finish_reading()
	var fresh: Node = load(START).instantiate()
	fresh.online = online
	if launcher_page != null and launcher_page.refreshed:
		fresh.known = launcher_page.launcher
	var tree := get_tree()
	var parent := get_parent()
	var current := tree.current_scene == self
	parent.remove_child(self)
	parent.add_child(fresh)
	if current:
		tree.current_scene = fresh
	queue_free()

# Thème et taille du texte de Paramètres → Vidéo ; refaits seulement s'ils ont changé.
func _dress() -> void:
	var key := [settings.values.theme_mode, settings.values.text_px, settings.values.element_scale]
	if key == _theme_key:
		return
	_theme_key = key
	var scale: float = settings.values.text_px / UserSettings.BASE_TEXT_PX
	root.theme = LauncherTheme.build(scale, key[0], key[2] / 100.0)
	background.color = LauncherTheme.palette(key[0]).screen
	for id: String in tile_names:
		tile_names[id].add_theme_font_size_override("font_size", UiTheme.scaled(SMALL_TEXT if id in SMALL and (Instances.on() or id != "play") else TILE_TEXT, scale))
		if _only_windows(id):
			tile_names[id].add_theme_color_override("font_color", LauncherTheme.palette(key[0]).dim)
		tile_notes[id].add_theme_font_size_override("font_size", UiTheme.scaled(NOTE_TEXT, scale))
		tile_notes[id].add_theme_color_override("font_color", LauncherTheme.palette(key[0]).dim)
	for title: Label in titles:
		title.add_theme_font_size_override("font_size", UiTheme.scaled(38, scale))
	for made: Control in [launcher_page, trash_page] + option_pages.values():
		if made != null:
			made.use_theme(root.theme, key[0])
	if preview != null:
		preview.use_theme(root.theme, key[0], UiTheme.scaled(NOTE_TEXT, scale))

# L'instance choisie n'est plus à sa place (déplacée ou supprimée dans l'explorateur) : « Mon jeu » à la place, et c'est dit.
func _lost() -> bool:
	if not Instances.on() or not Instances.gone(Instances.chosen):
		return false
	var why := Instances.last_error
	var lost := Instances.chosen
	var moved := Instances.choose_default()
	if Instances.chosen == lost:
		# Elle est ouverte dans une autre fenêtre, ou Windows la refuse : aucune instance, sinon on tournerait en rond.
		why += "\n" + Instances.last_error
		moved = Instances.choose("")
	Instances.news = why
	_build_launcher()
	_instance_chosen(moved, "instances")
	return true

# « start », « launcher », « instances », « trash », « crash » ou « options » (open_options). play : le launcher lance cette version.
func open(next: String, play := "") -> void:
	if _repaired and next != "options":
		_repaired = false
		# « Réparer » a pu la mettre dans une autre version du jeu (0.1.3.7) : ce programme n'y reste alors pas.
		if Instances.on():
			Instances.choose(Instances.chosen)
		_instance_chosen(true, next)
		return
	if _lost():
		return
	var arriving := not layer.visible or page.is_empty()
	page = next
	wanted = ""
	_show_waiting(false)
	_dress()
	if next == "launcher":
		_build_launcher()
	elif next == "instances":
		_build_instances()
	elif next == "trash":
		_build_trash()
	elif next == "start":
		_show_notes()
	layer.show()
	if arriving:
		if app != null:
			app.go_under_start()
		# Rien ne bouge ici : l'image n'est redessinée que si elle change (moins de batterie).
		OS.low_processor_usage_mode = true
	home.visible = next == "start"
	crash.visible = next == "crash"
	options.visible = next == "options"
	if not Instances.on():
		_show_preview(next)
	if launcher_page != null:
		launcher_page.visible = next == "launcher"
		if next != "launcher":
			launcher_page.read_worlds_then(Callable())
			launcher_page.picking = {}
	if instances_page != null:
		instances_page.visible = next == "instances"
		if next == "instances":
			instances_page.open()
	if trash_page != null:
		trash_page.visible = next == "trash"
		if next == "trash":
			trash_page.open()
	get_window().title = {"launcher": "OrbMeka — Launcher", "instances": "OrbMeka — Instances", "trash": "OrbMeka — Poubelle", "options": "OrbMeka — Réparer" if options_of == "repair" else "OrbMeka"}.get(next, "OrbMeka")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if next == "launcher":
		# arriving : on revient des Mondes ou des Paramètres.
		launcher_page.open(arriving, play)
	_focus()

func _focus() -> void:
	if page == "launcher":
		launcher_page.focus_first()
	elif page == "instances":
		instances_page.focus_first()
	elif page == "trash":
		trash_page.focus_first()
	elif page == "crash":
		crash_back.grab_focus()
	elif page == "options":
		options_back.grab_focus()
	else:
		tiles.play.grab_focus()

func choose(id: String) -> void:
	if id == "play":
		_play_after = false
		# 0.1.3.3 : la dernière version jouée, ou celle de l'instance choisie.
		var version := Instances.version_of(Instances.chosen) if Instances.on() else LauncherPage.Launcher.current_version()
		if version == LauncherPage.Launcher.current_version():
			ask("home")
		else:
			open("launcher", version)
	elif id in ["worlds", "settings"]:
		ask(id)
	elif id == Instances.OWN:
		open("launcher")
		launcher_page.ask_own_version()
	elif id == Instances.UPGRADE:
		open("launcher")
		launcher_page.upgrade_mine("play" if _play_after else "start")
	elif id == Instances.OLD_WORLDS:
		open("launcher")
		launcher_page.ask_old_worlds(func() -> void:
			choose("play" if _play_after else "start"))
	elif id == "repair":
		open_options(id)
	else:
		open(id)

# Mes mondes, « Reprendre mes anciens mondes » (0.1.3.6, #448) ; on y revient ensuite.
func take_old_worlds() -> void:
	open("launcher")
	launcher_page.ask_old_worlds(ask.bind("worlds"))

# L'instance choisie est passée à la version de ce programme dans une autre fenêtre, ou n'y est plus ouverte, et lui n'y est pas encore : il y entre d'abord.
func _come_in(what: String) -> bool:
	if not Instances.on() or Instances.here == Instances.chosen or not Instances.opens_here():
		return false
	var moved := Instances.choose(Instances.chosen)
	if not Instances.last_error.is_empty():
		var why := Instances.last_error
		open("instances")
		instances_page.say(why)
	else:
		_build_launcher()
		_instance_chosen(moved, "play" if what == "home" else what)
	return true

# Ce programme n'ouvre jamais les mondes du dossier OrbMeka, gardés pour les anciennes versions du jeu (0.1.3.6, #448) : le jeu ne se prépare que dans une
# instance, sinon il lirait, et rangerait, leurs listes.
func _game_here() -> bool:
	return Instances.opens_here(Instances.here)

# Quelque chose du jeu : tout de suite s'il est prêt, sinon dès qu'il l'est.
# worlds_read : les mondes viennent d'être relus.
func ask(what: String, worlds_read := false) -> void:
	if _lost() or _come_in(what):
		return
	if not _game_here() and Instances.unsure(Instances.chosen):
		# Sa fiche est abîmée : ses mondes sont copiés avant d'y jouer, quelle que soit la version du jeu.
		_play_after = what == "home"
		choose(Instances.UPGRADE if Instances.chosen == Instances.default_instance() else Instances.OWN)
		return
	if not _game_here():
		open("instances")
		instances_page.say("Ici, seulement les anciennes versions du jeu : choisis une instance pour jouer." if Instances.chosen.is_empty()
			else "« %s » est dans la version du jeu %s : « Jouer » l'ouvre avec elle." % [Instances.name_of(Instances.chosen), Instances.version_of(Instances.chosen)])
		return
	if launcher_page != null and launcher_page.moving:
		open("instances")
		instances_page.say("Un instant : tes mondes se copient.")
		return
	# 0.1.3.2 (#440) : une autre version joue encore, ou vient de jouer : le launcher relit les mondes d'abord.
	if what in ["home", "worlds"] and not worlds_read and (launcher_page != null or not LauncherPage.notes_in(LauncherPage.Launcher.notes_folder()).is_empty()):
		_build_launcher()
		if launcher_page.worlds_taken():
			launcher_page.read_worlds_then(ask.bind(what, true))
			open("launcher")
			return
	# 0.1.3.4 (#441) : les mondes de cette instance d'abord dans leurs dossiers, sans figer l'écran.
	if _to_arrange():
		_build_launcher()
		launcher_page.arrange_here(func() -> void:
			_arranged = true
			ask(what, true))
		open("launcher")
		return
	wanted = what
	if app != null:
		_leave()
		return
	_show_waiting(true)
	_ask_game()

# Des mondes à ranger avant que le jeu ne se prépare (il le ferait lui-même, l'écran figé) ? Une fois rangés, plus regardé.
var _arranged := false

func _to_arrange() -> bool:
	if app == null and not _arranged and Instances.on():
		_arranged = Instances.worlds_settled(Instances.here, LauncherPage.Launcher.current_version())
		return not _arranged
	return false

# Le jeu demandé n'est pas encore prêt : dit sur le panneau Jouer, ou en bas du launcher.
func _show_waiting(on: bool) -> void:
	waiting.visible = on and page != "start"
	tile_names.play.text = waiting.text if on and page == "start" else APPS.play.name

func _leave() -> void:
	var what := wanted
	wanted = ""
	_show_waiting(false)
	# On va jouer : le zip d'avant ne vaut plus pour la prochaine version du jeu risquée (0.1.3.8, #482).
	LauncherPage.zipped = {}
	if what == "home":
		var library: RefCounted = launcher_page.library if launcher_page != null else LauncherPage.Library.new()
		library.note_played(LauncherPage.Launcher.current_version())
		Instances.note_played(LauncherPage.Launcher.current_version())
	layer.hide()
	OS.low_processor_usage_mode = false
	get_viewport().disable_3d = false
	get_window().title = str(ProjectSettings.get_setting("application/config/name", "OrbMeka"))
	app.leave_start(what)

func _ask_game() -> void:
	if not _asked:
		_asked = true
		ResourceLoader.load_threaded_request(GAME)

const LOOK_MS := 1500
var _look_again := 0

func quiet() -> bool:
	return Time.get_ticks_msec() - _last_action >= QUIET_MS

func _input(event: InputEvent) -> void:
	if not layer.visible or update_page != null:
		return
	if event is InputEventMouseButton or event is InputEventKey:
		_last_action = Time.get_ticks_msec()
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and page != "start":
		get_viewport().set_input_as_handled()
		_go_back()

func _process(_delta: float) -> void:
	if not layer.visible or update_page != null:
		return
	if app != null:
		get_viewport().disable_3d = true
		if quiet() and not _repairing():
			_tidy_trash()
		return
	if _repairing():
		return
	_frames += 1
	# Les premières images d'abord ; puis le launcher ; puis le jeu, lu sur un autre fil.
	if _frames <= 2 or not (quiet() or not wanted.is_empty()):
		return
	if launcher_page == null and wanted.is_empty():
		_build_launcher()
		launcher_page.bring_quietly()
		return
	# 0.1.3.2 (#440) : une autre version a joué, launcher fermé entre-temps : ses mondes d'abord. Encore ouverte : on regarde de temps en temps.
	if wanted.is_empty():
		_tidy_trash()
		if Time.get_ticks_msec() < _look_again:
			return
		if launcher_page.worlds_taken():
			_look_again = Time.get_ticks_msec() + LOOK_MS
			launcher_page.read_worlds_quietly()
			return
		# Un rangement en cours, ou raté : le jeu ne se prépare pas par-dessus.
		if launcher_page.moving or launcher_page.not_arranged:
			return
		if _to_arrange():
			launcher_page.arrange_here()
			return
		if not _game_here():
			# Une autre version du jeu est choisie : rien à préparer ici, donc regardé de temps en temps, pas à chaque image.
			_look_again = Time.get_ticks_msec() + LOOK_MS
			return
	_ask_game()
	if ResourceLoader.load_threaded_get_status(GAME) in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_FAILED]:
		_start_game(ResourceLoader.load_threaded_get(GAME))

# Le jeu est lu : ses menus sont construits ici, cachés, une seule fois.
func _start_game(scene: PackedScene) -> void:
	if scene == null:
		waiting.text = "Le jeu ne s'ouvre pas : fichier abîmé ?"
		_show_waiting(true)
		set_process(false)
		return
	var focus := get_viewport().gui_get_focus_owner()
	var made: Control = scene.instantiate()
	made.settings = settings
	if catalog != null:
		made.catalog = catalog
	made.start_screen = self
	made.under_start = true
	add_child(made)
	app = made
	app.go_under_start()
	for made_before: Control in [launcher_page, trash_page]:
		if made_before != null:
			made_before.attach_sound = app._sounds().attach
	get_window().title = "OrbMeka — Launcher" if page == "launcher" else "OrbMeka"
	if not wanted.is_empty():
		ask(wanted, true)
	elif is_instance_valid(focus) and focus.is_visible_in_tree():
		focus.grab_focus()

# Au calme, une fois par ouverture d'OrbMeka, sur un autre fil : la Poubelle finit ce qui a été coupé, annonce ce qui va s'effacer, et efface ce qui était
# annoncé depuis un jour (trash_bin.gd : tidy).
static var _tidied := false
var _tidying: Thread

func _tidy_trash() -> void:
	if _tidied or not Instances.on():
		return
	if _tidying == null:
		_tidying = Thread.new()
		_tidying.start(load(TRASH).tidy)
	elif not _tidying.is_alive():
		_tidying.wait_to_finish()
		_tidying = null
		_tidied = true
		if page == "start":
			_show_notes()

# Cet écran s'en va (une partie, une autre instance, ou OrbMeka se ferme) : un long effacement s'arrête, il reprendra au prochain calme.
func _exit_tree() -> void:
	if _tidying != null:
		var bin: GDScript = load(TRASH)
		bin.stopping = true
		_tidying.wait_to_finish()
		bin.stopping = false
		_tidying = null

func quit() -> void:
	_finish_reading()
	get_tree().quit()

# Fermer pendant que le jeu se lit sur un autre fil : on attend la fin (le moteur se fermait sinon avec une erreur).
func _finish_reading() -> void:
	if _asked and app == null and ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(GAME)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_finish_reading()
