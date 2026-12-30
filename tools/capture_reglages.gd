extends SceneTree
# 0.1.4 : captures des nouveaux réglages (#129, #156, #197) et des qualités vidéo du joueur (#488), en sombre puis en clair.
# Fenêtre hors écran, sans clavier ni souris (jamais capturée), réglages et mondes d'essai :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_reglages.gd -- <dossier> <reglages ou qualites> [taille du texte]
const Essais = preload("res://tools/essais.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")

var trial_name := "capture-reglages-%d" % OS.get_process_id()
var folder := ""
var mode := ""

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	call_deferred("_run")

func shot(name: String) -> void:
	for index in range(8):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join("%s-%s.png" % [name, "clair" if mode == "light" else "sombre"]))
	print("CAPTURE ", name, " ", mode)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var subject: String = args[1] if args.size() > 1 else "reglages"
	for each: String in ["dark", "light"]:
		mode = each
		var trial := Essais.dossier(trial_name)
		var app: Control = load("res://scenes/main.tscn").instantiate()
		if not "settings" in app:
			push_error("Les menus ne se lisent pas : aucune capture.")
			quit(1)
			return
		app.settings = Settings.new(trial.path_join("reglages.json"))
		app.settings.values.theme_mode = mode
		if args.size() > 2:
			app.settings.values.text_px = float(args[2])
		app.catalog = Catalog.new(trial.path_join("mondes.json"))
		app._world_asked = true
		root.add_child(app)
		current_scene = app
		await call("_shoot_" + subject, app)
		app.queue_free()
		await process_frame
	Essais.effacer(trial_name)
	quit()

func _shoot_reglages(app: Control) -> void:
	app.show_page("settings")
	app.show_settings_section("general")
	app.show_settings_page("Sauvegarde")
	await shot("sauvegarde-oui")
	app._choose("autosave", "off")
	await shot("sauvegarde-non")
	app._choose("autosave", "on")
	app.show_settings_section("video")
	app.show_settings_page("Distances")
	await shot("distance-terrain")
	var world: Dictionary = app.catalog.create_world("Distance", "7")
	app.catalog.set_game_mode(world.id, Catalog.GAME_CREATIVE)
	app.open_world(world.id)
	app.active_world.player.set_physics_process(false)
	app.pause_game()
	app.show_page("settings")
	app.show_settings_section("attributes")
	app.show_settings_page("Blocs")
	app.setting_sliders.break_reach.value = 12.0
	await shot("distance-modification-creatif")
	app.set_world_game_mode(Catalog.GAME_SURVIVAL)
	app.settings_message.text = ""
	await shot("distance-modification-survie")
	app.return_to_worlds()
