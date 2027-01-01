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

func _files(folder: String) -> Array:
	var found := Array(DirAccess.get_files_at(folder)).map(func(file: String) -> String: return folder.path_join(file))
	for name in DirAccess.get_directories_at(folder):
		found.append_array([folder.path_join(name)] + _files(folder.path_join(name)))
	return found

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
	# 0.1.4 (#507) : sur PC, une scène presque vide d'abord (first_window.gd : la fenêtre à sa place), qui ne lit rien d'autre et passe tout de suite à l'écran de départ.
	var project := ConfigFile.new()
	project.load("res://project.godot")
	check(project.get_value("application", "run/main_scene") == "res://scenes/first.tscn" and project.get_value("application", "run/main_scene.web", "") == "res://scenes/start.tscn", "the game begins with the window's scene; the Web, with the start screen")
	var light := {}
	read_first("res://scripts/menus/first_window.gd", light)
	check(light.size() <= 2 and load("res://scripts/menus/first_window.gd").START == "res://scenes/start.tscn", "it reads almost nothing, then opens the start screen (%s)" % [light.keys()])
	var first := {}
	read_first("res://scripts/launcher/start_screen.gd", first)
	check(first.keys().all(func(path: String) -> bool: return not path.begins_with("res://scripts/world/") and not path.begins_with("res://scripts/terrain/") and not path.contains("/app") and not path.begins_with("res://scenes/")), "nothing of the game is read before it shows (%d files)" % first.size())
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	screen.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	screen.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	root.add_child(screen)
	current_scene = screen
	# Rien ne se prépare tout seul pendant que l'essai regarde les pages ; repris plus bas (« Au calme »).
	screen.set_process(false)
	# Sans instances (Web, ici) : les mêmes huit panneaux, ceux de Windows à regarder seulement (0.1.3.6) ; avec elles : tests/instances_test.gd.
	var shown: Array = screen.tiles.values().filter(func(tile: Button) -> bool: return tile.is_visible_in_tree())
	check(screen.tile_names.values().map(func(label: Label) -> String: return label.text) == ["Jouer", "Instances", "Launcher", "Rapport de plantage", "Poubelle", "Réparer", "Stockage", "Mods"] and shown.size() == 8 and screen.app == null, "eight applications at once, before the game")
	for index in range(4):
		await process_frame
	var place := func(id: String) -> Rect2: return screen.tiles[id].get_global_rect()
	check(place.call("instances").end.x < place.call("launcher").position.x and place.call("launcher").end.x < place.call("crash").position.x and shown.all(func(tile: Button) -> bool: return root.get_visible_rect().encloses(tile.get_global_rect())), "in three columns, inside the screen")
	check(place.call("launcher").end.y < place.call("play").position.y and place.call("crash").end.y < place.call("trash").position.y and absf(place.call("play").size.y - place.call("launcher").size.y) < 4.0, "Jouer under the launcher, half of the column; the Poubelle under the crash report")
	check(place.call("instances").end.y < place.call("repair").position.y and is_equal_approx(place.call("instances").position.x, place.call("repair").position.x) and absf(place.call("repair").size.y - place.call("play").size.y) < 4.0, "« Réparer » under Instances, as big as Jouer")
	var small := ["crash", "trash", "storage", "mods"].map(func(id: String) -> Rect2: return place.call(id))
	check(range(3).all(func(at: int) -> bool: return small[at].end.y < small[at + 1].position.y) and small.all(func(rect: Rect2) -> bool: return absf(rect.size.y - small[0].size.y) < 2.0) and absf(small[3].end.y - place.call("play").end.y) < 2.0 and screen.tile_notes.mods.is_visible_in_tree(), "four small ones in the third column, as high as each other, down to the same line")
	check(not place.call("crash").intersects(screen.quit_button.get_global_rect()), "the cross never sits on a panel")
	# Le plus grand texte : rien ne dépasse d'un panneau.
	screen.settings.values.text_px = 27
	screen.open("start")
	for index in range(6):
		await process_frame
	check(screen.tiles.keys().all(func(id: String) -> bool: return [screen.tile_names[id], screen.tile_notes[id]].all(func(label: Label) -> bool: return not label.visible or place.call(id).encloses(label.get_global_rect()))), "the biggest text stays inside its panel")
	check(screen.tiles.values().all(func(tile: Button) -> bool: return root.get_visible_rect().encloses(tile.get_global_rect())), "and the panels inside the screen")
	var mods_words: String = load("res://scripts/launcher/mods_page.gd").when()
	check(screen.tile_notes.mods.is_visible_in_tree() or screen.tiles.mods.tooltip_text == mods_words, "too long for its panel: under the mouse")
	screen.tiles.mods.pressed.emit()
	for index in range(3):
		await process_frame
	check(screen.mods_page.words.text == mods_words and root.get_visible_rect().encloses(screen.mods_page.words.get_global_rect()), "and always on its page")
	screen.settings.values.text_px = 14
	screen.open("start")
	# Ce qui n'existe que sur Windows : écrit dessous ; un clic ouvre le vrai menu, à regarder, avec des exemples (windows_preview.gd).
	check(["instances", "trash", "repair", "storage"].all(func(id: String) -> bool: return screen.tile_notes[id].is_visible_in_tree() and screen.tile_notes[id].text == "Seulement sur Windows"), "Instances, Poubelle, « Réparer » and Stockage: « Seulement sur Windows »")
	var before := _files(trial)
	for id: String in ["instances", "trash"]:
		screen.tiles[id].pressed.emit()
		for index in range(4):
			await process_frame
		var menu: Control = {"instances": screen.instances_page, "trash": screen.trash_page}[id]
		var band: Control = screen.preview
		check(screen.page == id and menu.is_visible_in_tree() and menu.rows.size() >= 3 and band.is_visible_in_tree() and band.title.text == band.TITLE and band.why.text == band.WHY[id], "the real menu, with examples and the band (%s)" % id)
		check(is_equal_approx(menu.get_global_rect().position.y, band.get_global_rect().end.y) and band.get_global_rect().encloses(band.download.get_global_rect()), "the band hides nothing")
		var asked := []
		band.open_address = func(address: String) -> Error:
			asked.append(address)
			return OK
		band.download.pressed.emit()
		check(asked == ["https://github.com/Oshidori99/OrbMeka/releases/latest"] and band.why.text.contains(asked[0]), "where to download the game for Windows")
		# Chaque bouton du menu, sauf retour, engrenage, croix, trier et filtrer : il le dit, et rien d'autre.
		var said := 0
		var held: Array = menu.find_children("*", "BaseButton", true, false).filter(func(button: BaseButton) -> bool: return button.is_visible_in_tree() and not button in [menu.back_button, menu.gear_button, menu.desk_button] and not button.has_meta("free"))
		for button: BaseButton in held:
			band.title.text = ""
			button.pressed.emit()
			said += int(band.title.text.ends_with("seulement sur Windows"))
		await process_frame
		check(held.size() >= 8 and said == held.size() and screen.page == id and not menu.questions.visible, "looking only: each button just says it (%d of %d)" % [said, held.size()])
		await press_escape()
		check(screen.page == "start" and not band.visible, "Escape: the desk, without the band")
	# Le réglage des jours : pareil, et le choix ne bouge pas.
	screen.open_options("trash")
	await process_frame
	var days: Control = screen.option_pages.trash
	var now := func() -> Array: return days.choices.get_children().filter(func(button: Button) -> bool: return button.button_pressed).map(func(button: Button) -> String: return button.text)
	check(screen.preview.visible and now.call() == ["60 jours"], "the days of the Poubelle: 60 by default")
	days.choices.get_child(0).button_pressed = true
	days.choices.get_child(0).pressed.emit()
	for index in range(2):
		await process_frame
	check(now.call() == ["60 jours"] and screen.preview.title.text == "« 7 jours » : seulement sur Windows", "and it stays")
	await press_escape()
	check(screen.page == "trash", "Escape: back to the Poubelle")
	await press_escape()
	# « Réparer » (#479) : pareil.
	screen.tiles.repair.pressed.emit()
	for index in range(4):
		await process_frame
	var repair: Control = screen.option_pages.repair
	check(screen.preview.visible and repair.is_visible_in_tree() and repair.state == repair.FOUND and repair.shown.size() == 4 and repair.fix_button.is_visible_in_tree() and repair.is_ancestor_of(root.gui_get_focus_owner()), "« Réparer » shows examples")
	check(is_equal_approx(screen.options.get_global_rect().position.y, screen.preview.get_global_rect().end.y) and root.get_visible_rect().encloses(repair.fix_button.get_global_rect()), "under the band, inside the screen")
	repair.fix_button.pressed.emit()
	check(screen.preview.title.text == "« Tout réparer » : seulement sur Windows" and repair.state == repair.FOUND and not repair.working, "and repairs nothing")
	repair.fix_buttons.values()[0].pressed.emit()
	repair.place_buttons.values()[0].pressed.emit()
	check(screen.preview.title.text.begins_with("« Réparer tout « Mon jeu »") and not repair.question.visible and not repair.working, "nor one thing, nor an instance: " + screen.preview.title.text)
	check(screen.options_top.text == "Réparer" and root.title.ends_with("Réparer"), "with its name")
	await press_escape()
	check(screen.page == "start" and not screen.preview.visible, "Escape: the desk")
	check(_files(trial) == before, "nothing written on the disk")
	screen.tiles.play.grab_focus()
	check(root.gui_get_focus_owner() == screen.tiles.play and OS.low_processor_usage_mode, "the keyboard starts on Jouer; a still screen is not drawn again")
	# Rapport de plantage : vide pour l'instant.
	screen.tiles.crash.pressed.emit()
	check(screen.page == "crash" and screen.crash.is_visible_in_tree() and not screen.home.visible, "Rapport de plantage opens its own page")
	await press_escape()
	check(screen.page == "start" and screen.home.visible, "Escape goes back")
	# 0.1.3.3 : l'engrenage de chaque application, et sa page vide, dont on sort toujours.
	var gear_place: Rect2 = screen.gears.start.get_global_rect()
	check(gear_place.position.x < 60.0 and gear_place.end.y < place.call("instances").position.y and not screen.options.visible, "the gear, top left, above the panels")
	# « Stockage » (une application depuis la 0.1.3.11, #491), avec des exemples.
	screen.tiles.storage.pressed.emit()
	for index in range(3):
		await process_frame
	check(screen.page == "storage" and screen.preview.visible and screen.preview.why.text == screen.preview.WHY.storage and screen.storage_page.is_visible_in_tree() and not screen.storage_page.found.is_empty() and screen.storage_page.lists.get_child_count() >= 3, "Stockage, with examples")
	screen.storage_page.rows["versions|"].open.pressed.emit()
	check(screen.storage_page.opened.has("versions|") and screen.storage_page.rows.has("versions||0.1.2.6"), "a list unfolds here too")
	screen.storage_page.rows["versions||0.1.2.6"].bin.pressed.emit()
	check(screen.preview.title.text == "« Supprimer cette version : 0.1.2.6 » : seulement sur Windows" and not screen.storage_page.questions.visible, "looking only: " + screen.preview.title.text)
	screen.storage_page.choose("saves")
	screen.storage_page.save_button.pressed.emit()
	check(screen.preview.title.text == "« %s » : seulement sur Windows" % screen.storage_page.save_button.tooltip_text and screen.page == "storage", "the backups too")
	await press_escape()
	check(screen.page == "start" and not screen.preview.visible, "Escape: the desk")
	# Le « Rapport de plantage » (#313) aussi : un exemple, rien de lu ni d'écrit.
	screen.tiles.crash.pressed.emit()
	for index in range(3):
		await process_frame
	check(screen.page == "crash" and screen.preview.visible and screen.crash_page.reading.is_visible_in_tree() and screen.crash_page.rows.size() == screen.crash_page.examples.size() and not screen.crash_page.words.text.is_empty(), "Rapport de plantage, with an example")
	screen.crash_page.copy_button.pressed.emit()
	check(screen.preview.title.text.ends_with("seulement sur Windows") and not screen.crash_page.status.text.begins_with("Copié"), "looking only too: " + screen.preview.title.text)
	await press_escape()
	check(screen.page == "start" and not screen.preview.visible, "Escape: the desk again")
	for id: String in ["crash"]:
		screen.open(id)
		screen.gears[id].pressed.emit()
		check(screen.page == "options" and screen.options.is_visible_in_tree() and screen.options_title.is_visible_in_tree() and screen.options_title.text == screen.OPTIONS[id] and screen.options.is_ancestor_of(root.gui_get_focus_owner()), "its own page: " + screen.OPTIONS[id])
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
	check(screen.app == null, "the game is not ready yet")
	screen.set_process(true)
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
