extends SceneTree
# 0.1.3.1 (#251, #313) : l'écran de départ : trois applications tout de suite, sans rien lire du jeu ; le launcher puis le jeu
# préparés en dessous ; Jouer ouvre l'accueil du jeu ; Paramètres et Mondes du launcher y reviennent.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Essais = preload("res://tools/essais.gd")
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

func press_escape() -> void:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame

# Les fichiers que l'écran de départ lit avant son premier affichage (preload et extends, de proche en proche).
func read_first(path: String, found: Dictionary) -> void:
	if found.has(path):
		return
	found[path] = true
	if path.ends_with(".gd"):
		for hit in RegEx.create_from_string("(?:preload\\(|^extends )\"(res://[^\"]+)\"").search_all(FileAccess.get_file_as_string(path)):
			read_first(hit.get_string(1), found)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var trial := Essais.dossier("ecran-depart-test")
	Launcher.root = trial.path_join("launcher")
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/start.tscn", "the game begins with the start screen")
	var first := {}
	read_first("res://scripts/launcher/start_screen.gd", first)
	check(first.keys().all(func(path: String) -> bool: return not path.begins_with("res://scripts/world/") and not path.begins_with("res://scripts/terrain/") and not path.contains("/app") and not path.begins_with("res://scenes/")), "nothing of the game is read before it shows (%d files)" % first.size())
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	screen.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	screen.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	root.add_child(screen)
	current_scene = screen
	# Sans instances (Web, ici) : trois panneaux ; avec elles : tests/instances_test.gd.
	var shown: Array = screen.tiles.values().filter(func(tile: Button) -> bool: return tile.is_visible_in_tree())
	check(screen.tile_names.values().map(func(label: Label) -> String: return label.text) == ["Jouer", "Instances", "Launcher", "Rapport de plantage"] and shown.size() == 3 and not screen.tiles.instances.visible and screen.app == null, "three applications at once, before the game")
	await process_frame
	await process_frame
	var places: Array = shown.map(func(tile: Button) -> Rect2: return tile.get_global_rect())
	check(places.all(func(place: Rect2) -> bool: return place.size.y > place.size.x * 1.4 and place.size.y > 600.0) and places[0].end.x < places[1].position.x and places[1].end.x < places[2].position.x and root.get_visible_rect().encloses(places[0].merge(places[2])), "three tall panels side by side, almost the whole screen")
	check(not places[2].intersects(screen.quit_button.get_global_rect()), "the cross never sits on a panel")
	check(root.gui_get_focus_owner() == screen.tiles.play and OS.low_processor_usage_mode, "the keyboard starts on Jouer; a still screen is not drawn again")
	# Rapport de plantage : vide pour l'instant.
	screen.tiles.crash.pressed.emit()
	check(screen.page == "crash" and screen.crash.is_visible_in_tree() and not screen.home.visible, "Rapport de plantage opens its own page")
	await press_escape()
	check(screen.page == "start" and screen.home.visible, "Escape goes back")
	# 0.1.3.3 : l'engrenage de chaque application, et sa page vide, dont on sort toujours.
	var gear_place: Rect2 = screen.gears.start.get_global_rect()
	check(gear_place.position.x < 60.0 and gear_place.end.y < places[0].position.y and not screen.options.visible, "the gear, top left, above the panels")
	for id: String in ["start", "crash"]:
		screen.open(id)
		screen.gears[id].pressed.emit()
		check(screen.page == "options" and screen.options.is_visible_in_tree() and screen.options_title.text == screen.OPTIONS[id] and root.gui_get_focus_owner() == screen.options_back, "its own page: " + screen.OPTIONS[id])
		await press_escape()
		check(screen.page == id and not screen.options.visible, "Escape: back where one was")
		screen.gears[id].pressed.emit()
		screen.options_back.pressed.emit()
		check(screen.page == id, "the arrow too")
	screen.open("start")
	# 0.1.3.2 (#440) : une autre version a joué, launcher fermé entre-temps : ses mondes sont relus avant que le jeu ne se prépare.
	var Copies: GDScript = load("res://scripts/world/world_copies.gd")
	Copies.before_launch(trial.path_join("mondes.json"), "0.0.2.6", [])
	# Au calme : le launcher d'abord, puis le jeu, cachés.
	screen._last_action = -screen.QUIET_MS
	var order := []
	for index in range(3000):
		if screen.launcher_page != null and order.is_empty():
			order.append("launcher")
		if order == ["launcher"] and not Copies.waiting():
			order.append("worlds")
		if screen.app != null:
			order.append("game")
			break
		await process_frame
	check(order == ["launcher", "worlds", "game"], "quiet: the launcher first, the worlds played elsewhere, then the game (%s)" % str(order))
	var app: Control = screen.app
	app._world_asked = true
	check(app.settings == screen.settings and app.under_start and not app.menu_root.visible and screen.home.is_visible_in_tree() and not app.is_processing_input(), "the game gets ready underneath: hidden, no key reaches it")
	check(root.gui_get_focus_owner() == screen.tiles.play and root.title == "OrbMeka", "the start screen keeps the keyboard")
	await process_frame
	check(root.disable_3d, "no 3D drawn behind it")
	# 0.1.3.2 (#440) : une autre version a joué, launcher fermé entre-temps : « Jouer » fait d'abord relire les mondes.
	var game: Control = screen.launcher_page
	Copies.before_launch(trial.path_join("mondes.json"), "0.0.2.6", [])
	screen.tiles.play.pressed.emit()
	check(screen.page == "launcher" and screen.wanted.is_empty() and app.under_start, "worlds to read again: Jouer waits, on the launcher")
	for index in range(600):
		if not app.under_start:
			break
		await process_frame
	check(app.page == "home" and not screen.layer.visible and not Copies.waiting(), "read again: Jouer goes on by itself")
	screen.open("start")
	# Elle joue encore : rien ne s'ouvre sur les mêmes mondes, sauf les Paramètres.
	game.still_running = func(_pid: int) -> bool: return true
	game.child = 4242
	screen.tiles.play.pressed.emit()
	await process_frame
	check(screen.page == "launcher" and app.under_start and screen.wanted.is_empty(), "another version still playing: the game stays closed")
	game.tools.worlds.pressed.emit()
	check(screen.page == "launcher" and app.under_start, "Mondes too")
	game.child = -1
	game.read_worlds_then(Callable())
	screen.open("start")
	# Launcher, puis Paramètres et Mondes : on y revient.
	screen.tiles.launcher.pressed.emit()
	check(screen.page == "launcher" and screen.launcher_page.is_visible_in_tree() and root.title == "OrbMeka — Launcher", "the Launcher tile")
	screen.launcher_page.gear_button.pressed.emit()
	check(screen.page == "options" and screen.options_title.text == "Paramètres du launcher" and not screen.launcher_page.visible, "the launcher's own settings")
	screen.options_back.pressed.emit()
	check(screen.page == "launcher" and screen.launcher_page.visible, "back to the launcher")
	# 0.1.3.2 (#440) : les mondes d'essai, jamais ceux du joueur ; une partie dans une autre version : le jeu relit ses listes.
	check(screen.launcher_page.worlds_index == trial.path_join("mondes.json"), "the launcher protects the same worlds as the game")
	var elsewhere: RefCounted = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	var made: Dictionary = elsewhere.create_world("Fait ailleurs", "7")
	check(app.catalog.find_world(made.id).is_empty(), "a world made by another version: not seen yet")
	screen.launcher_page.worlds_changed.emit()
	check(app.catalog.find_world(made.id).get("name") == "Fait ailleurs", "back from it: the game reads its worlds again")
	app.catalog.delete_world(made.id)
	screen.launcher_page.tools.settings.pressed.emit()
	check(app.page == "settings" and app.menu_root.is_visible_in_tree() and not screen.layer.visible and not app.under_start and app.is_processing_input() and not root.disable_3d and not OS.low_processor_usage_mode, "Paramètres: the game's own page")
	app.close_settings()
	check(screen.page == "launcher" and screen.layer.visible and app.under_start and not app.menu_root.visible, "closed: back to the launcher")
	screen.launcher_page.tools.worlds.pressed.emit()
	check(app.page == "worlds" and app.menu_root.visible, "Mondes: the game's own page")
	await press_escape()
	check(screen.page == "launcher" and app.under_start, "Escape: back to the launcher")
	await press_escape()
	check(screen.page == "start", "Escape again: the start screen")
	# 0.1.3.3 (demande de l'utilisateur) : Jouer ouvre toujours l'accueil du jeu, plus jamais le dernier monde.
	var one: Dictionary = app.catalog.create_world("Un", "11")
	app.Catalog.WorldMetadata.opened(app.catalog.world_folder(one.id))
	screen.tiles.play.pressed.emit()
	check(app.page == "home" and app.menu_root.visible and app.active_world == null and Launcher.current_version() in Launcher.played(), "Jouer: the game's home, even with a world played before; the version is noted as played")
	app.quit_button.pressed.emit()
	check(screen.page == "start" and screen.layer.visible and app.under_start and not app.menu_root.visible, "« Quitter le jeu »: back to the desk, OrbMeka stays open")
	screen.tiles.play.pressed.emit()
	check(app.page == "home" and app.menu_root.visible, "and one can play again")
	app.launcher_button.pressed.emit()
	check(screen.page == "launcher" and app.under_start, "« Aller au launcher » from the game's home")
	screen.open("start")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	root.remove_child(screen)
	screen.free()
	await process_frame
	check(true, "closed without error")
	Essais.effacer("ecran-depart-test")
	print("RESULT: %d start screen checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
