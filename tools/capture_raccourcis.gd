extends SceneTree
# OrbMeka Bureau 0.3 (#451) : les raccourcis de mondes, dans « Mes mondes » et dans le bureau, en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris, sans son,
# sans Internet ; tout dans un dossier d'essai :
#   & '<Godot>' --path . --audio-driver Dummy --position 20000,20000 --resolution 1280x720 --script res://tools/capture_raccourcis.gd -- <dossier> [taille du texte]
# Les images vont dans <dossier>/sombre et <dossier>/clair.
const Essais = preload("res://tools/essais.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const NAME := "captures-raccourcis"

var folder := ""
var trial := ""
var usual_root := Launcher.root
var mode := "dark"
var text_px := 0.0
# Refait par le jeu quand il change d'instance.
var screen: Node:
	get:
		return root.get_node_or_null("StartScreen")

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	process_frame.connect(func() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	call_deferred("_run")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func shot(name: String) -> void:
	await frames(12)
	var place := folder.path_join("sombre" if mode == "dark" else "clair")
	DirAccess.make_dir_recursive_absolute(place)
	root.get_texture().get_image().save_png(place.path_join(name + ".png"))
	print("CAPTURE ", mode, " ", name)

func wait_for(done: Callable, most := 40000) -> void:
	var start := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - start < most:
		await process_frame

func open(desk: bool) -> void:
	await close()
	Desk.forced = desk
	load("res://scripts/menus/look.gd").pretend(mode)
	var made: Node = load("res://scenes/start.tscn").instantiate()
	made.online = false
	var settings := UserSettings.new(trial.path_join("reglages-%s.json" % mode))
	settings.values.theme_mode = mode
	if text_px > 0.0:
		settings.values.text_px = text_px
	made.settings = settings
	root.add_child(made)
	await frames(3)

func close() -> void:
	var old := screen
	if old != null:
		await frames(2)
		root.remove_child(old)
		old.free()
	Instances._stay_in("")
	Instances.let_go()
	Instances.leave_desk()
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Launcher.root = usual_root
	# Dans une instance, il mène à elle.
	OS.set_environment("APPDATA", trial.replace("/", "\\"))

func make_world(path: String, name: String, graine: String) -> String:
	return load("res://scripts/world/world_tree.gd").new(path.path_join("worlds.json")).create_world(name, graine).get("id", "")

# Par son identifiant : en grand texte, son nom est coupé dans la liste.
func select(app: Control, id: String) -> void:
	for index in range(app.world_list.item_count):
		var entry := str(app.world_list.get_item_metadata(index))
		if entry == id or app.shortcuts.any(func(each: Dictionary) -> bool: return each.shortcut.id == id and entry == app.SHORTCUT_ENTRY + each.shortcut.file):
			app.world_list.select(index)
			app._update_world_actions()
			return
	push_error("pas dans la liste : " + id)

func press(asked: ColorRect, words: String) -> void:
	for button: Button in asked.rows.find_children("*", "Button", true, false):
		if button.text.begins_with(words) and button.is_visible_in_tree():
			button.button_pressed = true
			button.pressed.emit()

func _run() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
	text_px = float(words[1]) if words.size() > 1 else 0.0
	trial = ProjectSettings.globalize_path(Essais.dossier(NAME))
	var real := OS.get_environment("APPDATA")
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	if not (OS.get_user_data_dir().replace("\\", "/") + "/").begins_with(trial + "/"):
		quit(1)
		return
	Desk.forced = false
	Instances.begin()
	var here := Instances.here
	var now := Launcher.current_version()
	var there := Instances.create(Instances.root, "Aventure", now)
	var past := Instances.create(Instances.root, "Souvenirs", "0.1.3.5")
	var family := Instances.create(Instances.root, "Famille", Shortcuts.SHOWN_SINCE)
	var gone := Instances.create(Instances.root, "Essais", now)
	make_world(here, "Maison au bord du lac", "7")
	var home := make_world(here, "Maison dans les arbres", "8")
	var ids := {}
	for each: Array in [[there, "Vallée du lac", "1"], [there, "Les trois collines", "2"], [past, "Première cabane", "3"], [gone, "Grotte perdue", "4"]]:
		ids[each[1]] = make_world(each[0], each[1], each[2])
		Shortcuts.make(here, each[0], ids[each[1]])
	# Des mondes joués dans plusieurs versions du jeu, comme en vrai.
	for each: Array in [[there, "Vallée du lac", "0.1.3.2", now], [past, "Première cabane", "0.0.9.54", "0.1.3.5"], [here, "Maison au bord du lac", "0.1.2.6", now]]:
		load("res://scripts/world/world_metadata.gd").write_stats(each[0].path_join("mondes").path_join(each[1]), {"version_creation": each[2], "version_ouverture": each[3], "ouvertures": 3, "temps_de_jeu": 5400.0})
	Shortcuts.make(there, here, home)
	Shortcuts.make(family, here, home)
	Essais._remove_folder(ProjectSettings.localize_path(gone))
	for each: String in ["dark", "light"]:
		mode = each
		await open(false)
		await wait_for(func() -> bool: return screen != null and screen.app != null and is_instance_valid(screen.app) and not screen.layer.visible)
		var app: Control = screen.app
		app._world_asked = true
		app.settings.values.theme_mode = mode
		if text_px > 0.0:
			app.settings.values.text_px = text_px
		app._apply_appearance_if_changed()
		app.show_page("worlds")
		select(app, ids["Vallée du lac"])
		await shot("1-mes-mondes")
		app.open_selected_world()
		await shot("2-la-premiere-fois")
		app.leave_question()
		select(app, ids["Première cabane"])
		app.open_selected_world()
		await shot("3-autre-version-du-jeu")
		app.leave_question()
		select(app, home)
		await shot("4-un-vrai-monde")
		app.request_delete()
		await shot("5-supprimer-un-monde-qui-a-des-raccourcis")
		app.cancel_world_action()
		select(app, ids["Vallée du lac"])
		app.request_delete()
		await shot("6-enlever-un-raccourci")
		await open(true)
		screen.open("instances")
		await frames(4)
		var page: Control = screen.instances_page
		await frames(30)
		await shot("7-instances")
		var asked: ColorRect = page.questions
		page.copy_worlds(here)
		press(asked, "Aventure")
		asked._shown[0][0].button_pressed = true
		await shot("8-envoyer")
		press(asked, "Apporter")
		await frames(3)
		press(asked, "Aventure")
		asked._shown[0][0].button_pressed = true
		await shot("9-apporter")
		asked.close()
		page.copy_worlds(there)
		press(asked, "Souvenirs")
		asked._shown[0][0].button_pressed = true
		await shot("10-instance-trop-ancienne")
		press(asked, Instances.MAIN)
		await shot("11-anciennes-versions-du-jeu")
		asked.close()
		screen.launcher_page.ask_new_instance(now, "instances", asked)
		press(asked, "Aventure")
		asked._shown[0][0].button_pressed = true
		asked.pair.get_child(1).pressed.emit()
		await shot("12-nouvelle-instance")
		asked.close()
		# Dans « Stockage » (#502) : la grise enlève le raccourci, la rouge l'original et tous ses raccourcis.
		screen.open("storage")
		var storage: Control = screen.storage_page
		await wait_for(func() -> bool: return not storage.found.is_empty() and not storage.busy)
		storage.tiles[storage.Storage.WORLDS].button.pressed.emit()
		await frames(4)
		for key: String in storage.rows.keys():
			if storage.rows[key].has("open") and key.ends_with(here):
				storage.rows[key].open.pressed.emit()
				break
		await shot("13-stockage")
		for key: String in storage.rows.keys():
			if storage.rows[key].has("all"):
				storage.rows[key].all.pressed.emit()
				break
		await frames(4)
		await shot("14-original-et-raccourcis")
		storage.questions.close()
		screen.open("start")
		screen.open_options("start")
		await shot("15-reglages")
	await close()
	OS.set_environment("APPDATA", real)
	Essais.effacer(NAME)
	quit(0)
