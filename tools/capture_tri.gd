extends SceneTree
# 0.1.4.1 (#529) : « Mes mondes », trier et filtrer : la page au départ, trois niveaux de tri, chaque panneau ouvert, un filtre panneau fermé, « Tous les dossiers », rien
# trouvé ; en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris, faux APPDATA, tout dans un dossier d'essai :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_tri.gd -- <dossier> [taille du texte] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Sort = preload("res://scripts/menus/world_sort.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const TRIAL := "capture-tri"
# [dossier, nom, mode, version de création, joué il y a tant de jours, minutes de jeu]
const WORLDS := [["", "Cabane du lac", "survival", "0.1.4", 0.1, 340], ["", "Monde 10", "creative", "0.1.3.9", 0.3, 25], ["", "Monde 2", "creative", "0.1.3.10", 0.3, 190],
	["", "Grande forêt", "survival", "0.1.3.9", 4.0, 1210], ["", "Île aux oiseaux", "survival", "0.1.2.4", 4.0, 75], ["", "Vallée", "creative", "", -1.0, 0],
	["Souvenirs", "Premier château", "creative", "0.0.9.61", 80.0, 2400], ["Souvenirs", "Été au bord de l'eau", "survival", "0.1.1.3", 25.0, 610],
	["Souvenirs/Vacances", "Plage", "creative", "0.1.2.4", 12.0, 45], ["Souvenirs/Essais", "Pont", "creative", "0.1.3.10", 2.0, 15], ["Souvenirs/Essais", "Tour penchée", "survival", "0.1.4", 1.0, 130],
	["Vieux mondes", "Tout premier", "creative", "0.0.9.8", 300.0, 90]]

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

func shot(name: String) -> void:
	for index in range(12):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + suffix + ".png"))
	print("CAPTURE ", name + suffix)

func write(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var trial := ProjectSettings.globalize_path(Essais.dossier(TRIAL))
	var data := trial.path_join("Mon jeu")
	write(data.path_join("instance.json"), "{\"version\": \"0.1.4\", \"rangement\": 1}")
	var tree: RefCounted = Shelves.open(data.path_join("worlds.json"))
	for path: String in ["Souvenirs", "Souvenirs/Essais", "Souvenirs/Vacances", "Vieux mondes"]:
		tree.create_folder(Folders.parent_of(path), path.get_file())
	tree.set_old("Vieux mondes", Folders.MAIN)
	var now := Time.get_unix_time_from_datetime_string(Time.get_datetime_string_from_system())
	for each: Array in WORLDS:
		var options := Generation.defaults()
		if each[0] == "Vieux mondes":
			options.version = Generation.VERSION - 1
		tree.create_in = each[0]
		var id: String = tree.create_world(each[1], "123", Catalog.MODE_DEFAULT, false, options).id
		tree.set_game_mode(id, each[2])
		var stats := {"version_creation": each[3], "version_ouverture": Catalog.WorldMetadata.game_version(), "version_monde": Catalog.WorldMetadata.game_version(),
			"derniere_ouverture": Time.get_datetime_string_from_unix_time(int(now - each[4] * 86400.0)), "ouvertures": 3, "temps_de_jeu": each[5] * 60.0}
		if each[3].is_empty():
			DirAccess.remove_absolute(tree.world_folder(id).path_join("statistiques.json"))
		else:
			Catalog.WorldMetadata.write_stats(tree.world_folder(id), stats)
	tree.create_in = ""
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	if args.size() > 1:
		app.settings.values.text_px = float(args[1])
	app.catalog = tree
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	for mode: String in [args[2]] if args.size() > 2 else ["dark", "light"]:
		suffix = "-clair" if mode == "light" else "-sombre"
		app.settings.values.theme_mode = mode
		app.apply_appearance()
		app.world_subfolder = ""
		app.show_page("worlds")
		var bar: RefCounted = app.world_sorter
		bar.opened = ""
		bar.sort.state.tri = []
		bar.set_everywhere(false)
		app.world_list.select(app.world_names.find("Cabane du lac"))
		app._update_world_actions()
		await shot("tri-0-depart")
		bar.toggle("trier")
		await shot("tri-1-panneau-vide")
		bar.sort.state.tri = Sort.levels_from([{"par": "partie", "sens": Sort.DOWN}, {"par": "version", "sens": Sort.DOWN}, {"par": "nom", "sens": Sort.UP}])
		bar._show_levels()
		bar.show("")
		await shot("tri-mondes-trois-niveaux")
		bar.sort.state.tri = bar.sort.state.tri + [{"par": "temps", "sens": Sort.UP}, {"par": "creation", "sens": Sort.UP}]
		bar.show("")
		await shot("tri-2-cinq-niveaux")
		bar.toggle("filtrer")
		bar.sort.state.tri = bar.sort.state.tri.slice(0, 1)
		bar.show("")
		await shot("filtre-1-panneau-vide")
		bar.choose_filter("mode", "survival")
		bar.choose_filter("partie", "semaine")
		await shot("filtre-mondes")
		bar.toggle("filtrer")
		await shot("filtre-2-panneau-ferme")
		bar.clear_filter()
		bar.set_everywhere(true)
		await shot("tous-les-dossiers")
		bar.toggle("filtrer")
		bar.choose_filter("mode", "survival")
		await shot("tous-les-dossiers-filtre")
		bar.choose_filter("nom", "zzz")
		await shot("filtre-3-rien-trouve")
		bar.clear_filter()
	root.remove_child(app)
	app.free()
	Essais.effacer(TRIAL)
	quit()
