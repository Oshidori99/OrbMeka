extends SceneTree
# 0.1.3.2 (#440) : « Mes mondes » avec la version de chaque monde, le monde venu d'une version plus récente, la page « Copies » et ses
# questions, la suppression ; en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris, réglages et mondes d'essai :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_mondes.gd -- <dossier> [taille du texte]
const Essais = preload("res://tools/essais.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Copies = preload("res://scripts/world/world_copies.gd")

var folder := ""

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	call_deferred("_run")

func shot(name: String) -> void:
	for index in range(12):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func set_version(catalog: Catalog, id: String, version: String, date: String) -> void:
	var place := catalog.world_folder(id)
	var stats := Catalog.WorldMetadata.read_stats(place)
	stats.merge({"version_creation": "0.0.9.61", "version_ouverture": version, "version_monde": version, "derniere_ouverture": date, "ouvertures": 3}, true)
	Catalog.WorldMetadata.write_stats(place, stats)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var trial_name := "capture-mondes-%d" % OS.get_process_id()
	var trial := Essais.dossier(trial_name)
	var catalog := Catalog.new(trial.path_join("mondes.json"))
	var ids := {}
	for name: String in ["Cabane du lac", "Montagne", "Un monde au nom vraiment très long pour essayer", "Futur", "Perdu"]:
		ids[name] = catalog.create_world(name, "123").id
	set_version(catalog, ids["Cabane du lac"], Catalog.WorldMetadata.game_version(), "2026-12-25T14:05:00")
	set_version(catalog, ids["Montagne"], "0.0.9.61", "2026-12-23T18:30:00")
	set_version(catalog, ids["Un monde au nom vraiment très long pour essayer"], "0.1.2.4", "2026-12-24T09:12:00")
	set_version(catalog, ids["Futur"], "0.1.4.2", "2026-12-25T10:00:00")
	var lake := catalog.world_folder(ids["Cabane du lac"])
	for index in range(4):
		Copies.make(lake, catalog.find_world(ids["Cabane du lac"]), ["", "avant de jouer dans la 0.0.9.8", "", "joué dans la 0.0.9.8"][index])
		var stats := Catalog.WorldMetadata.read_stats(lake)
		stats.ouvertures = 10 + index
		Catalog.WorldMetadata.write_stats(lake, stats)
	Copies.make(catalog.world_folder(ids["Perdu"]), catalog.find_world(ids["Perdu"]))
	catalog.delete_world(ids["Perdu"], true)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	if args.size() > 1:
		app.settings.values.text_px = float(args[1])
	app.catalog = Catalog.new(trial.path_join("mondes.json"))
	root.add_child(app)
	current_scene = app
	for mode: String in ["dark", "light"]:
		var suffix := "_clair" if mode == "light" else ""
		app.settings.values.theme_mode = mode
		app.show_world_list("default")
		app.show_page("worlds")
		app.refresh_world_list(ids["Cabane du lac"])
		await shot("1_mondes" + suffix)
		var old: Dictionary = app.catalog.find_world(ids["Montagne"])
		old.generation.version = Catalog.Generation.VERSION - 1
		app.open_checked_world(old.id)
		await shot("1b_ancien_monde" + suffix)
		app.show_page("worlds")
		app.refresh_world_list(ids["Cabane du lac"])
		app.open_copies()
		await shot("2_copies" + suffix)
		app.show_page("worlds")
		app.refresh_world_list(ids["Cabane du lac"])
		app.copy_selected_world()
		await shot("3_trop_de_copies" + suffix)
		app.show_page("worlds")
		app.refresh_world_list(ids["Cabane du lac"])
		app.request_delete()
		await shot("4_supprimer" + suffix)
		app.show_page("worlds")
		app.show_world_list("versions")
		await shot("5_versions" + suffix)
		app.open_checked_world(ids["Futur"])
		await shot("6_plus_recent" + suffix)
	root.remove_child(app)
	app.free()
	Essais.effacer(trial_name)
	quit()
