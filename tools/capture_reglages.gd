extends SceneTree
# 0.1.4 : captures des nouveaux réglages (#129, #156, #197) et des qualités vidéo du joueur (#488), en sombre puis en clair.
# Fenêtre hors écran, sans clavier ni souris (jamais capturée), réglages et mondes d'essai :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_reglages.gd -- <dossier> <reglages, qualites ou entites> [taille du texte]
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

# 0.1.4.1 (#528) : Attributs, Entités et Blocs, dans un monde en Créatif puis en Survie, et hors partie.
func _shoot_entites(app: Control) -> void:
	app.show_page("settings")
	app.show_settings_section("attributes")
	app.show_settings_page("Entités")
	await shot("entites-hors-partie")
	var world: Dictionary = app.catalog.create_world("Animaux", "7")
	app.catalog.set_game_mode(world.id, Catalog.GAME_CREATIVE)
	app.open_world(world.id)
	app.active_world.player.set_physics_process(false)
	app.pause_game()
	app.show_page("settings")
	app.show_settings_section("attributes")
	app.show_settings_page("Entités")
	await shot("entites")
	app.show_settings_page("Blocs")
	await shot("distances-creatif")
	app.set_world_game_mode(Catalog.GAME_SURVIVAL)
	app.settings_message.text = ""
	await shot("distances-survie")
	app.return_to_worlds()

func _shoot_qualites(app: Control) -> void:
	var made: RefCounted = app.qualities
	for name: String in ["Portable", "Vacances"]:
		made.make_folder("", name)
	made.make_folder("Vacances", "Train")
	made.create("", "Nuit claire", Settings.preset_values("beauty").merged({"view_distance": 20.0}, true))
	made.create("", "Rapide mais jolie", Settings.preset_values("balanced").merged({"shadows": "near"}, true))
	made.create("Portable", "Sur batterie", Settings.preset_values("performance").merged({"far_extra": 6.0}, true))
	made.create("Portable", "Branché", Settings.preset_values("beauty").merged({"grass_zones": 3.0}, true))
	made.create("Vacances", "Chez Mamie", Settings.preset_values("ultra").merged({"shadows": "near"}, true))
	made.create("Vacances/Train", "Tunnel", Settings.preset_values("ultra").merged({"view_distance": 4.0}, true))
	app.show_page("settings")
	app.show_settings_section("video")
	app.show_settings_page("Qualité")
	await shot("liste")
	app.take_quality("Nuit claire")
	app.settings_message.text = ""
	await shot("choisie")
	app._choose("antialiasing", "strong")
	await shot("modifiee")
	app.save_quality()
	app._ask_quality("nouvelle")
	await shot("creer")
	app._ask_quality("renommer")
	await shot("renommer")
	app._ask_quality("ranger")
	await shot("ranger")
	app._ask_quality("supprimer")
	await shot("supprimer")
	# Dans une instance : la vraie phrase de la Poubelle.
	var bin: GDScript = load("res://scripts/launcher/trash_bin.gd")
	app.quality_question.get_child(0).text = "Supprimer « Nuit claire » ?\n" + bin.question(bin.QUALITY, 1)
	app._bring_quality(app.quality_question)
	await shot("supprimer-poubelle")
	app._enter_quality_folder("Vacances")
	await shot("dossier-ouvert")
	app._ask_quality("supprimer")
	await shot("supprimer-dossier")
	app._stop_quality()
