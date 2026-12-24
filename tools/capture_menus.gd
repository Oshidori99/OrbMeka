extends SceneTree
# 0.1.1.2 (#419, #285, #415) : le launcher (liste et « i »), Paramètres → Aide et info, puis le menu Échap sur un petit monde
# d'essai : vraie pause, jeu qui continue, à bout de forces derrière le menu ; et le temps par image des deux pauses.
# Fenêtre hors écran, sans clavier ni souris (jamais capturée), réglages d'essai, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_menus.gd -- <dossier> [taille du texte] [menus ou pause]
# « menus » : seulement les menus, sans ouvrir de monde ; « pause » : seulement le menu Échap. Rendu du Web : ajouter --rendering-method gl_compatibility.
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")

var folder := ""
# Un dossier par lancement : le PC et le Web peuvent se photographier en même temps.
var trial_name := "capture-menus-%d" % OS.get_process_id()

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
	await frames(20)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func frame_ms() -> float:
	var start := Time.get_ticks_usec()
	await frames(120)
	return snappedf((Time.get_ticks_usec() - start) / 120000.0, 0.01)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	var trial := Essais.dossier(trial_name)
	Launcher.root = trial.path_join("launcher")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	if args.size() > 1:
		app.settings.values.text_px = float(args[1])
	app.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	app.catalog.worlds.append({"id": "essai", "name": "Essai", "seed": 123, "game_mode": "survival"})
	root.add_child(app)
	current_scene = app
	await frames(5)
	if args.size() > 2 and args[2] == "pause":
		await _pause(app)
		return
	# Le launcher, avec les versions de l'historique du jeu (la version ouverte n'est pas publiée : pas dans la liste).
	var names := Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	names.erase(Launcher.current_version())
	app.launcher.versions = Launcher.build_list(names.keys(), names)
	app.open_launcher(false)
	await shot("launcher")
	app.show_all_versions(true)
	await shot("launcher_liste")
	for version: String in ["0.1.1.2", "0.1.1.1", "0.0.9.58"]:
		app.open_version_notes(version)
		await shot("launcher_i_" + version)
		app.close_version_notes()
	app.show_page("home")
	app.open_history()
	await shot("historique")
	app.show_page("settings")
	app.show_settings_section("help")
	await shot("aide_info")
	app.open_help_topic("licences")
	await shot("aide_licences")
	if args.size() > 2 and args[2] == "menus":
		await _end(app)
		return
	await _pause(app)

func _pause(app: Control) -> void:
	app.show_page("worlds")
	app.open_world("essai")
	var world: Node3D = app.active_world
	await frames(240)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("MESURE en jeu ", await frame_ms(), " ms par image")
	app.pause_game()
	print("MESURE vraie pause ", await frame_ms(), " ms par image")
	await shot("pause_arretee")
	app.set_pause_continues(true)
	await shot("pause_changee_en_direct")
	app.resume_game()
	await frames(10)
	app.pause_game()
	var before: float = world.day_time
	print("MESURE jeu qui continue ", await frame_ms(), " ms par image ; heure avancée de ", world.day_time - before)
	await shot("pause_continue")
	world.hurt(1000, "feu", Vector3.ZERO, true)
	await shot("pause_mort")
	print("PAGE après la mort : ", app.page, ", arbre arrêté : ", paused)
	await _end(app)

func _end(app: Control) -> void:
	app.queue_free()
	await frames(3)
	Essais.effacer(trial_name)
	quit()
