extends Node
# L'écran de départ (0.1.3.1, #251, demande de l'utilisateur) : trois applications, chacune dans un grand panneau tout en hauteur : Jouer (le dernier monde),
# Launcher, Rapport de plantage (vide pour l'instant, #313). Il ne lit rien du jeu : il s'affiche tout de suite, sur PC comme sur le
# Web. Ensuite, tant que le joueur ne fait rien, il prépare le launcher, puis le jeu (scenes/main.tscn) en dessous, caché.
# Un clic passe toujours avant : ce qui est demandé est préparé d'abord.
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const LauncherPage = preload("res://scripts/launcher/launcher_page.gd")
const GAME := "res://scenes/main.tscn"
const APPS := {
	"play": {"name": "Jouer", "image": "launcher_depart_jouer"},
	"launcher": {"name": "Launcher", "image": "launcher_depart_launcher"},
	"crash": {"name": "Rapport de plantage", "image": "launcher_depart_plantage"},
}
const TILE_TEXT := 34
# Trois panneaux qui prennent presque tout l'écran, séparés de haut en bas ; en haut, juste la place de la croix.
const EDGE := 26
const TOP := 58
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
var tiles := {}
var tile_names := {}
var titles := []
var launcher_page: Control
var quit_button: Button
var crash_back: Button
var waiting: Label
# Demandé avant que le jeu soit prêt : « continue », « settings » ou « worlds ».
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
		UiTheme.use_web_fonts()
		get_window().min_size = Vector2i(800, 450)
		if settings == null:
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
	_build_crash()
	if alone:
		open("start")
	else:
		layer.hide()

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
		tiles[id] = _panel(id)
		row.add_child(tiles[id])
	quit_button = Button.new()
	quit_button.text = "✕"
	quit_button.tooltip_text = "Quitter le jeu"
	quit_button.accessibility_name = "Quitter le jeu"
	quit_button.theme_type_variation = "LauncherIcon"
	quit_button.visible = not OS.has_feature("web")
	quit_button.pressed.connect(quit)
	home.add_child(quit_button)
	quit_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 14)
	quit_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	waiting = Label.new()
	waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	waiting.text = "Ouverture du jeu…"
	waiting.visible = false
	root.add_child(waiting)
	waiting.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_KEEP_SIZE, 36)
	waiting.grow_vertical = Control.GROW_DIRECTION_BEGIN

# Un panneau tout en hauteur : un seul bouton, avec sa grande image et son nom au milieu.
func _panel(id: String) -> Button:
	var tile := Button.new()
	tile.theme_type_variation = "LauncherTile"
	tile.accessibility_name = APPS[id].name
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.pressed.connect(choose.bind(id))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 30)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	var image := TextureRect.new()
	image.texture = MenuImages.texture(APPS[id].image)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(image)
	var label := Label.new()
	label.text = APPS[id].name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	tile_names[id] = label
	tile.resized.connect(func() -> void:
		image.custom_minimum_size.y = minf(IMAGE_MAX, minf(tile.size.x * IMAGE_SHARE.x, tile.size.y * IMAGE_SHARE.y)))
	return tile

func _build_crash() -> void:
	crash = CenterContainer.new()
	root.add_child(crash)
	crash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	crash.add_child(column)
	for words in ["Rapport de plantage", "Vide pour l'instant."]:
		var label := Label.new()
		label.text = words
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		if titles.is_empty():
			titles.append(label)
	crash_back = Button.new()
	crash_back.text = "Retour"
	crash_back.custom_minimum_size = Vector2(220, 44)
	crash_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crash_back.pressed.connect(open.bind("start"))
	column.add_child(crash_back)

func _build_launcher() -> void:
	if launcher_page != null:
		return
	launcher_page = LauncherPage.new()
	launcher_page.online = online
	if app != null:
		launcher_page.attach_sound = app._sounds().attach
	# 0.1.3.2 (#440) : la liste des mondes que le launcher protège, la même que celle du jeu.
	if catalog != null:
		launcher_page.worlds_index = catalog.storage_path
	elif app != null:
		launcher_page.worlds_index = app.worlds_index()
	launcher_page.visible = false
	root.add_child(launcher_page)
	root.move_child(waiting, -1)
	launcher_page.use_theme(root.theme, settings.values.theme_mode)
	launcher_page.back_wanted.connect(open.bind("start"))
	launcher_page.play_here.connect(ask.bind("continue"))
	launcher_page.settings_wanted.connect(ask.bind("settings"))
	launcher_page.worlds_wanted.connect(ask.bind("worlds"))
	launcher_page.worlds_changed.connect(func() -> void:
		if app != null:
			app.reload_worlds())

# Thème et taille du texte de Paramètres → Vidéo ; refaits seulement s'ils ont changé.
func _dress() -> void:
	var key := [settings.values.theme_mode, settings.values.text_px, settings.values.element_scale]
	if key == _theme_key:
		return
	_theme_key = key
	var scale: float = settings.values.text_px / UserSettings.BASE_TEXT_PX
	root.theme = LauncherTheme.build(scale, key[0], key[2] / 100.0)
	background.color = LauncherTheme.palette(key[0]).screen
	for label: Label in tile_names.values():
		label.add_theme_font_size_override("font_size", UiTheme.scaled(TILE_TEXT, scale))
	titles[0].add_theme_font_size_override("font_size", UiTheme.scaled(38, scale))
	quit_button.add_theme_font_size_override("font_size", UiTheme.scaled(26, scale))
	if launcher_page != null:
		launcher_page.use_theme(root.theme, key[0])

# « start », « launcher » ou « crash ».
func open(next: String) -> void:
	var arriving := not layer.visible or page.is_empty()
	page = next
	wanted = ""
	_show_waiting(false)
	_dress()
	if next == "launcher":
		_build_launcher()
	layer.show()
	if arriving:
		if app != null:
			app.go_under_start()
		# Rien ne bouge ici : l'image n'est redessinée que si elle change (moins de batterie).
		OS.low_processor_usage_mode = true
	home.visible = next == "start"
	crash.visible = next == "crash"
	if launcher_page != null:
		launcher_page.visible = next == "launcher"
		if next != "launcher":
			launcher_page.read_worlds_then(Callable())
	get_window().title = "OrbMeka — Launcher" if next == "launcher" else "OrbMeka"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if next == "launcher":
		# arriving : on revient des Mondes ou des Paramètres.
		launcher_page.open(arriving)
	_focus()

func _focus() -> void:
	if page == "launcher":
		launcher_page.focus_first()
	elif page == "crash":
		crash_back.grab_focus()
	else:
		tiles.play.grab_focus()

func choose(id: String) -> void:
	if id == "play":
		ask("continue")
	else:
		open(id)

# Quelque chose du jeu : tout de suite s'il est prêt, sinon dès qu'il l'est.
# worlds_read : les mondes viennent d'être relus.
func ask(what: String, worlds_read := false) -> void:
	# 0.1.3.2 (#440) : une autre version joue encore, ou vient de jouer : le launcher relit les mondes d'abord.
	if what in ["continue", "worlds"] and not worlds_read and (launcher_page != null or FileAccess.file_exists(LauncherPage.Launcher.root.path_join(LauncherPage.RETURN_FILE))):
		_build_launcher()
		if launcher_page.worlds_taken():
			launcher_page.read_worlds_then(ask.bind(what, true))
			open("launcher")
			return
	wanted = what
	if app != null and (what != "continue" or app.can_continue()):
		_leave()
		return
	_show_waiting(true)
	_ask_game()

# Le jeu demandé n'est pas encore prêt : dit sur le panneau Jouer, ou en bas du launcher.
func _show_waiting(on: bool) -> void:
	waiting.visible = on and page != "start"
	tile_names.play.text = waiting.text if on and page == "start" else APPS.play.name

func _leave() -> void:
	var what := wanted
	wanted = ""
	_show_waiting(false)
	if what == "continue" and launcher_page != null:
		launcher_page.library.note_played(LauncherPage.Launcher.current_version())
	elif what == "continue":
		LauncherPage.Library.new().note_played(LauncherPage.Launcher.current_version())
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
	if not layer.visible:
		return
	if event is InputEventMouseButton or event is InputEventKey:
		_last_action = Time.get_ticks_msec()
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and page != "start":
		get_viewport().set_input_as_handled()
		open("start")

func _process(_delta: float) -> void:
	if not layer.visible:
		return
	if app != null:
		get_viewport().disable_3d = true
		# Jouer, demandé avant que le code du monde soit lu : dès qu'il l'est (avant : image figée jusqu'à 4 s).
		if not wanted.is_empty() and app.world_read():
			_leave()
		return
	_frames += 1
	# Les premières images d'abord ; puis le launcher ; puis le jeu, lu sur un autre fil.
	if _frames <= 2 or not (quiet() or not wanted.is_empty()):
		return
	if launcher_page == null and wanted.is_empty():
		_build_launcher()
		return
	# 0.1.3.2 (#440) : une autre version a joué, launcher fermé entre-temps : ses mondes d'abord. Encore ouverte : on regarde de temps en temps.
	if wanted.is_empty():
		if Time.get_ticks_msec() < _look_again:
			return
		if launcher_page.worlds_taken():
			_look_again = Time.get_ticks_msec() + LOOK_MS
			launcher_page.read_worlds_quietly()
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
	if launcher_page != null:
		launcher_page.attach_sound = app._sounds().attach
	get_window().title = "OrbMeka — Launcher" if page == "launcher" else "OrbMeka"
	if not wanted.is_empty():
		ask(wanted, true)
	elif is_instance_valid(focus) and focus.is_visible_in_tree():
		focus.grab_focus()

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
