extends SceneTree
# 0.1.3.4 (#441) : « Mes mondes » dans une instance (dossiers de chaque genre, un dossier ouvert, propriétés, ranger, monde bloqué, monde protégé d'une autre
# version du jeu, réglages, dossier supprimé, monde déplacé dans l'explorateur), puis la même page dans le jeu principal ; en sombre puis en clair. Fenêtre
# hors écran, sans clavier ni souris, faux APPDATA. 0.1.3.6 (#449) : un sous-dossier « Non » dans un dossier protégé (18 à 23) :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_dossiers.gd -- <dossier> [taille du texte] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")

var folder := ""
var suffix := ""
var here := Copies.WorldMetadata.game_version()

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	process_frame.connect(func() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	call_deferred("_run")

func shot(name: String) -> void:
	for index in range(12):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + suffix + ".png"))
	print("CAPTURE ", name + suffix)

func set_version(place: String, version: String) -> void:
	var stats := Copies.WorldMetadata.read_stats(place)
	stats.merge({"version_creation": version, "version_ouverture": version, "version_monde": version, "derniere_ouverture": "2026-12-24T18:30:00", "ouvertures": 3}, true)
	Copies.WorldMetadata.write_stats(place, stats)

func write(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func make(tree: RefCounted, place: String, name: String, version := here, old := false) -> String:
	var options := Generation.defaults()
	if old:
		options.version = Generation.VERSION - 1
	tree.create_in = place
	var id: String = tree.create_world(name, "123", Catalog.MODE_DEFAULT, false, options).id
	tree.create_in = ""
	set_version(tree.world_folder(id), version)
	return id

func start(index: String, settings: String, args: PackedStringArray) -> Control:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(settings)
	if args.size() > 1:
		app.settings.values.text_px = float(args[1])
	app.catalog = Shelves.open(index)
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	return app

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-dossiers-%d" % OS.get_process_id()
	var trial := ProjectSettings.globalize_path(Essais.dossier(trial_name))
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	if not ProjectSettings.globalize_path("user://parametres/video.json").get_base_dir().get_base_dir().replace("\\", "/").begins_with(trial):
		push_error("Faux APPDATA pas pris en compte : rien n'est écrit.")
		quit(1)
		return
	var modes: Array = [args[2]] if args.size() > 2 else ["dark", "light"]
	await _instance(trial, args, modes)
	await _main_game(trial, args, modes)
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()

func _instance(trial: String, args: PackedStringArray, modes: Array) -> void:
	var data := trial.path_join("Mes débuts - 0.1.3.4")
	write(data.path_join("instance.json"), "{\"version\": \"0.1.3.4\", \"rangement\": 1}")
	var index := data.path_join("worlds.json")
	var tree: RefCounted = Shelves.open(index)
	for path: String in ["Brouillons", "Protégés", "Souvenirs", "Souvenirs/Été", "Souvenirs/Été/Plage", "Vieux mondes"]:
		tree.create_folder(Folders.parent_of(path), path.get_file())
	tree.set_guard("Protégés", true)
	tree.set_old("Vieux mondes", Folders.YES)
	tree.set_guard("Vieux mondes", true)
	var lake := make(tree, "", "Cabane du lac")
	make(tree, "", "Montagne", "0.1.3.2")
	make(tree, "", "Ancienne vallée", "0.0.9.61", true)
	make(tree, "Brouillons", "Essai de pont")
	make(tree, "Souvenirs", "Premier château", "0.1.2.4")
	make(tree, "Souvenirs", "Un monde au nom vraiment très long pour essayer", "0.0.9.61")
	make(tree, "Souvenirs/Été", "Île aux palmiers")
	var kept := make(tree, "Protégés", "Grande forêt", "0.1.2.4")
	make(tree, "Vieux mondes", "Tout premier", "0.0.9.8", true)
	# Un supprimé dont les copies restent ; un venu d'une version plus récente ; un abîmé.
	var gone := make(tree, "", "Perdu")
	Copies.make(tree.world_folder(gone), tree.find_world(gone))
	tree.delete_world(gone, true)
	var future: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(tree.world_folder(lake).path_join("monde.json")))
	future.merge({"id": "777", "nom": "Demain"}, true)
	future.generation.version = Generation.VERSION + 1
	write(data.path_join("mondes/Demain/monde.json"), JSON.stringify(future))
	write(data.path_join("mondes/Demain/statistiques.json"), JSON.stringify({"version_creation": "0.1.2.4", "version_ouverture": "0.1.9.2"}))
	write(data.path_join("mondes/Cassé/monde.json"), "{ abîmé")
	write(data.path_join("mondes/Cassé/joueur.json"), "{}")
	var app := start(index, trial.path_join("reglages.json"), args)
	for mode: String in modes:
		suffix = "_clair" if mode == "light" else "_sombre"
		app.settings.values.theme_mode = mode
		app.world_subfolder = ""
		app.show_page("worlds")
		app.refresh_world_list("dossier:Souvenirs")
		await shot("1_racine")
		app.refresh_world_list("bloque:" + data.path_join("mondes/Demain"))
		await shot("2_monde_bloque")
		app.enter_folder("Souvenirs")
		await shot("3_dossier_ouvert")
		app.show_folder_properties("Vieux mondes")
		await shot("4_proprietes")
		tree = app.catalog
		tree.set_guard("Souvenirs", true)
		app.show_folder_properties("Souvenirs/Été")
		await shot("5_proprietes_du_dessus")
		tree.set_guard("Souvenirs", false)
		await _exceptions(app, tree)
		app.arrange_world(lake, "Cabane du lac")
		await shot("6_ranger_un_monde")
		app.arrange_folder("Souvenirs/Été")
		await shot("7_renommer_un_dossier")
		app.enter_folder("Protégés")
		app.show_page("worlds")
		await shot("8_dossier_protege")
		app.open_checked_world(kept)
		await shot("9_protege_autre_version")
		app.world_subfolder = "Souvenirs/Été"
		app.show_page("create")
		await shot("10_nouveau_monde")
		app.create_more_button.pressed.emit()
		await process_frame
		await process_frame
		await shot("15_nouveau_monde_deplie")
		app.set_create_mode(Catalog.MODE_DEVELOPER)
		app.create_attribute_bars.walk_forward.value = 14.0
		app.create_attribute_bars.crouch_forward.value = 4.0
		await shot("16_nouveau_monde_developpeur")
		app.set_create_mode(Catalog.MODE_DEFAULT)
		await shot("17_nouveau_monde_retour_par_defaut")
		app.show_page("settings")
		app.show_settings_section("general")
		app.show_settings_page("Mondes")
		await shot("11_reglages_mondes")
		# Un dossier vide supprimé avec ceux qu'il contient ; puis un monde déplacé dans l'explorateur, dupliqué avant que le jeu l'ait relu.
		tree.create_folder("", "Vide")
		tree.create_folder("Vide", "Dedans")
		app.world_subfolder = ""
		app.show_page("worlds")
		app.refresh_world_list("dossier:Vide")
		app.request_delete()
		await shot("12_dossier_vide_supprime")
		app.refresh_world_list(lake)
		var worlds := data.path_join("mondes")
		DirAccess.rename_absolute(worlds.path_join("Cabane du lac"), worlds.path_join("Brouillons/Cabane du lac"))
		app.duplicate_selected_world()
		await shot("13_monde_deplace_dans_l_explorateur")
		tree.put(lake, "")
	root.remove_child(app)
	app.free()

# Demandé, confirmé, puis ce qu'on en voit dans la liste, dans le dossier du dessus et dans une « Versions sécurisées ».
func _exceptions(app: Control, tree: RefCounted) -> void:
	for path: String in ["Souvenirs/Essais", "Vieux mondes/Essais", "Vieux mondes/Très vieux"]:
		tree.create_folder(Folders.parent_of(path), path.get_file())
	for name: String in ["Pont raté", "Tour penchée"]:
		if tree.worlds_in("Souvenirs/Essais").size() < 2:
			make(tree, "Souvenirs/Essais", name)
	tree.set_guard("Souvenirs", true)
	app.show_folder_properties("Souvenirs/Essais")
	app.folder_choices.guard.buttons[false].pressed.emit()
	await shot("18_exception_question")
	app.question_choices.get_child(0).pressed.emit()
	await shot("19_exception_proprietes")
	app.show_folder_properties("Souvenirs")
	await shot("20_proprietes_du_dossier_au_dessus")
	app.leave_folder_page()
	app.enter_folder("Souvenirs", "dossier:Souvenirs/Essais")
	await shot("21_exception_dans_la_liste")
	tree.set_guard("Vieux mondes/Essais", false)
	app.enter_folder("Vieux mondes", "dossier:Vieux mondes/Essais")
	await shot("22_exception_versions_securisees")
	tree.set_old("Vieux mondes/Essais", "")
	app.show_folder_properties("Vieux mondes/Essais")
	await shot("23_deux_exceptions")
	tree.set_old("Vieux mondes/Essais", Folders.YES)
	tree.set_guard("Vieux mondes/Essais", true)
	tree.set_guard("Souvenirs/Essais", true)
	tree.set_guard("Souvenirs", false)

func _main_game(trial: String, args: PackedStringArray, modes: Array) -> void:
	var index := trial.path_join("Godot/app_userdata/OrbMeka/worlds.json")
	DirAccess.make_dir_recursive_absolute(index.get_base_dir())
	var catalog: RefCounted = Shelves.open(index)
	var ids := []
	for name: String in ["Cabane du lac", "Montagne", "Premier château", "Coffre"]:
		ids.append(catalog.create_world(name, "123").id)
		set_version(catalog.world_folder(ids.back()), here)
	var shelves: RefCounted = Shelves.of(catalog)
	shelves.create_folder("default", "Souvenirs")
	shelves.put_in_folder(ids[2], "Souvenirs")
	shelves.move_world(ids[3], "secure")
	var app := start(index, trial.path_join("reglages-principal.json"), args)
	for mode: String in modes:
		suffix = "_clair" if mode == "light" else "_sombre"
		app.settings.values.theme_mode = mode
		app.show_page("worlds")
		app.refresh_world_list(ids[0])
		await shot("14_jeu_principal")
	root.remove_child(app)
	app.free()
