extends SceneTree
# #485 : l'apparence « Automatique » (scripts/menus/look.gd) : la réponse de Windows, plusieurs écrans prévenus, le fichier relu par une version d'avant,
# et les menus ouverts qui suivent.
const Settings = preload("res://scripts/menus/user_settings.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const Look = preload("res://scripts/menus/look.gd")
const Essais = preload("res://tools/essais.gd")
const NAME := "apparence-auto-test"

class Screen extends Node:
	var told := 0
	func follow() -> void:
		told += 1

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func text(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func put(path: String, data: Dictionary) -> void:
	if Essais.dedans(path, "res://.godot/essais/" + NAME):
		FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(data))

func panel_color(app: Control) -> Color:
	return app.menu_root.theme.get_stylebox("panel", "PanelContainer").bg_color

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var folder := Essais.dossier(NAME)
	_answers()
	_file(folder)
	await _menus(folder)
	Look.pretend("")
	Essais.effacer(NAME)
	print("RESULT: %d automatic look checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _answers() -> void:
	check(["dark", "default", "light", "violet"].all(func(mode: String) -> bool: return Look.resolve(mode) == mode), "any other value comes back as it is")
	check(DisplayServer.is_dark_mode_supported() or Look.resolve("auto") == "default", "without an answer from the engine: today's look")
	Look.pretend("dark")
	check(Look.resolve("auto") == "dark" and Look.resolve("light") == "light", "Windows dark: only « auto » follows")
	var one := Screen.new()
	var two := Screen.new()
	Look.watch(one.follow)
	Look.watch(two.follow)
	Look.watch(two.follow)
	Look.pretend("light")
	check(one.told == 1 and two.told == 1, "both screens are told, once each")
	Look.pretend("light")
	check(one.told == 1, "Windows repeats itself: nothing happens")
	one.free()
	Look.pretend("dark")
	check(two.told == 2, "a screen that is gone does not stop the others")
	two.free()

func _file(folder: String) -> void:
	var path := folder.path_join("reglages.json")
	var settings := Settings.new(path)
	check(settings.values.theme_mode == "default" and settings.theme() == "default" and Settings.CHOICES.theme_mode.default == "default", "a new player starts with today's look")
	var video: String = settings.file_path("video")
	settings.save_values()
	check(text(video).theme_mode == "default" and not text(video).has(Look.KEY), "nothing more in the file without « Automatique »")
	Look.pretend("light")
	settings.values.theme_mode = "auto"
	settings.save_values()
	check(text(video).theme_mode == "light" and text(video)[Look.KEY] == "light", "the file keeps a theme that older versions know")
	Look.pretend("dark")
	var again := Settings.new(path)
	check(again.values.theme_mode == "auto" and again.theme() == "dark" and again.load_notice.is_empty(), "read again: automatic, with what Windows says now")
	# Une version d'avant (0.1.3.6 et plus gardent ce qu'elles ne connaissent pas) : le joueur y choisit Sombre.
	put(video, text(video).merged({"theme_mode": "dark"}, true))
	check(Settings.new(path).values.theme_mode == "dark", "a theme chosen in an older version wins")
	again.values.theme_mode = "light"
	again.save_values()
	check(not text(video).has(Look.KEY) and Settings.new(path).values.theme_mode == "light", "another choice removes « Automatique » from the file")
	check(Look.read({}, "dark") == "dark" and Look.read({"theme_mode": "light", Look.KEY: 3.0}, "dark") == "light" and Look.read({"theme_mode": "dark", Look.KEY: "dark"}, "") == "auto", "a file read without the settings")

func _menus(folder: String) -> void:
	Look.pretend("dark")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(folder.path_join("menus.json"))
	app.catalog = load("res://scripts/world/world_catalog.gd").new(folder.path_join("mondes.json"))
	var world: Dictionary = app.catalog.create_world("Apparence", "5")
	root.add_child(app)
	current_scene = app
	await process_frame
	var usual := panel_color(app)
	Look.pretend("light")
	check(panel_color(app) == usual, "« Par défaut » does not follow Windows")
	app.show_page("settings")
	app.choice_buttons.theme_mode.auto.pressed.emit()
	check(app.settings.values.theme_mode == "auto" and panel_color(app) == UiTheme.palette("light").panel, "Automatique chosen: light, as Windows")
	for page: String in ["settings", "home", "worlds"]:
		app.show_page(page)
		Look.pretend("dark")
		var dark: bool = panel_color(app) == UiTheme.palette("dark").panel and app.version_color("unknown") == app.VERSION_COLORS.unknown[0]
		Look.pretend("light")
		check(dark and panel_color(app) == UiTheme.palette("light").panel and app.page == page, "the open page follows: " + page)
	app.show_page("settings")
	app.show_settings_section("help")
	app.open_help_topic("versions")
	Look.pretend("dark")
	check(app.help_topic == "versions" and app.help_pages.versions.get_child_count() > 0, "the text of Aide et info is still there")
	app.open_world(world.id)
	for index in range(5):
		await process_frame
	var before := panel_color(app)
	Look.pretend("light")
	check(app.page == "playing" and panel_color(app) == before, "in game: nothing is done")
	app.pause_game()
	check(panel_color(app) == UiTheme.palette("light").panel, "the pause opens with the new look")
	app.resume_game()
	app.open_commands()
	app.commands_panel.open_folder("monde")
	Look.pretend("dark")
	check(app.page == "commands" and app.commands_panel.folder == "monde" and app.commands_panel._colors() == UiTheme.palette("dark") and app.commands_panel.is_visible_in_tree(), "the command panel follows, in the same folder")
	app.leave_commands()
	check(app.page == "playing" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless", "back to the game")
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
