extends SceneTree
# 0.1.4 (#196) : le menu Échap, « Quitter sans sauvegarder » : ce qui est proposé d'office, ne rien perdre, plus loin en arrière, puis une seule sauvegarde. Fenêtre hors
# écran, sans clavier ni souris ; une instance d'essai, rien du joueur :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_quitter.gd -- <dossier> [dark ou light seulement] [800x450]
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Tree_ = preload("res://scripts/world/world_tree.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Saves = preload("res://scripts/world/session_saves.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Look = preload("res://scripts/menus/look.gd")
var folder := ""
var suffix := ""

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	process_frame.connect(func() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var size := Vector2i(1280, 720)
	for each: String in args:
		if each.contains("x") and each.get_slice("x", 0).is_valid_int():
			size = Vector2i(each.get_slice("x", 0).to_int(), each.get_slice("x", 1).to_int())
			suffix = "-" + each
	DisplayServer.window_set_size(size)
	root.size = size
	for mode: String in ["dark", "light"]:
		if ("dark" in args or "light" in args) and not mode in args:
			continue
		await _in(mode)
	Essais.du_test("capture-quitter")
	quit()

func shot(name: String) -> void:
	for index in range(12):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _in(mode: String) -> void:
	var place := ProjectSettings.globalize_path(Essais.du_test("capture-quitter"))
	var look := "-sombre" if mode == "dark" else "-clair"
	Instances.common = place.path_join("Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Instances.here = ""
	Launcher.root = Instances.common.path_join("launcher")
	var data := Instances.root.path_join("Mon jeu")
	DirAccess.make_dir_recursive_absolute(data)
	Folders.write(data.path_join(Folders.INSTANCE), {"nom": "Mon jeu", "version": "0.1.4", "rangement": 1})
	Look.pretend(mode)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(place.path_join("reglages.json"))
	app.settings.values.theme_mode = mode
	app.settings.values.autosave = "on"
	app.catalog = Tree_.new(data.path_join(Folders.LIST))
	var item: Dictionary = app.catalog.create_world("Vallée des érables", "42", Catalog.MODE_DEFAULT, false, Generation.defaults())
	root.add_child(app)
	current_scene = app
	app.open_world(item.id)
	for index in range(120):
		await process_frame
	var world: Node3D = app.active_world
	var saves: RefCounted = world.saves
	for kind: String in [Saves.AUTO, Saves.AUTO, Saves.ASKED, Saves.AUTO]:
		world.day_time += 1.0
		world.save_now(kind)
	world.day_time += 1.0
	app.pause_game()
	saves.settle()
	# Comme après 50 minutes de jeu.
	var now := Time.get_unix_time_from_system()
	var ages := [50, 34, 19, 9, 4, 0]
	for index in range(saves.saves.size()):
		saves.saves[index].instant = now - ages[index] * 60.0
		saves.saves[index].date = Time.get_datetime_string_from_unix_time(int(now) - ages[index] * 60 + int(Time.get_time_zone_from_system().bias) * 60, true)
		saves.saves[index].jeu = (50 - ages[index]) * 60.0
	world.played = 3000.0
	await shot("menu-echap" + look + suffix)
	app.pause_saves.open_page()
	await shot("quitter-propose" + look + suffix)
	app.pause_saves.rows.get_child(0).pressed.emit()
	await shot("quitter-ne-rien-perdre" + look + suffix)
	app.pause_saves.rows.get_child(3).pressed.emit()
	await shot("quitter-plus-ancienne" + look + suffix)
	saves.saves.resize(1)
	app.pause_saves.open_page()
	await shot("quitter-une-seule" + look + suffix)
	app._leave_world(false)
	app.queue_free()
	for index in range(5):
		await process_frame
