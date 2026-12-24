extends SceneTree
# 0.1.3.1 (#251) : l'écran de départ et le launcher, comme au vrai lancement (scenes/start.tscn), en sombre puis en clair ; et le
# temps de chaque étape (écran affiché, launcher prêt, jeu prêt). Fenêtre hors écran, sans clavier ni souris, réglages, mondes et
# versions d'essai, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_launcher.gd -- <dossier> [taille du texte] [monde]
# « monde » : seulement Jouer, qui rouvre le dernier monde.
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")

var folder := ""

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
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	var trial_name := "capture-launcher-%d" % OS.get_process_id()
	var trial := Essais.dossier(trial_name)
	Launcher.root = trial.path_join("launcher")
	# Trois versions « installées » : de faux programmes de quelques Mo.
	for version: String in ["0.1.2.5", "0.1.2.3", "0.0.9.8"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.folder(version)))
		var file := FileAccess.open(Launcher.folder(version).path_join("OrbMeka.exe"), FileAccess.WRITE)
		file.store_buffer(PackedByteArray([0]))
		file.seek(3 * 1048576)
		file.store_8(0)
		file.close()
		Launcher.note_played(version)
	var start := Time.get_ticks_msec()
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	screen.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	screen.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	if args.size() > 1:
		screen.settings.values.text_px = float(args[1])
	root.add_child(screen)
	current_scene = screen
	await process_frame
	print("TEMPS écran affiché : %d ms" % (Time.get_ticks_msec() - start))
	while screen.launcher_page == null:
		await process_frame
	print("TEMPS launcher prêt : %d ms" % (Time.get_ticks_msec() - start))
	var slowest := 0
	while screen.app == null:
		var before := Time.get_ticks_msec()
		await process_frame
		slowest = maxi(slowest, Time.get_ticks_msec() - before)
	print("TEMPS jeu prêt : %d ms (plus longue image : %d ms)" % [Time.get_ticks_msec() - start, slowest])
	var page: Control = screen.launcher_page
	var names := Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	names.erase(Launcher.current_version())
	page.launcher.versions = Launcher.build_list(names.keys(), names)
	page.library.add_folder("Pour montrer")
	page.library.add_folder("Vieux souvenirs")
	for version: String in ["0.1.2.4", "0.1.2.1", "0.1.1.3", "0.0.9.61", "0.0.9.8"]:
		page.library.toggle_saved(version)
	page.library.put_in("0.1.2.4", "Pour montrer")
	page.library.put_in("0.1.2.1", "Pour montrer")
	page.library.put_in("0.0.9.8", "Vieux souvenirs")
	for mode: String in [] if args.size() > 2 and args[2] == "monde" else ["dark", "light"]:
		var suffix := "_clair" if mode == "light" else ""
		screen.settings.values.theme_mode = mode
		page.open_versions = {}
		screen.open("start")
		await shot("1_depart" + suffix)
		screen.open("launcher")
		page.show_tab("play")
		await shot("2_jouer" + suffix)
		page.show_tab("played")
		await shot("3_jouees" + suffix)
		page.show_tab("saved")
		page.toggle_version("0.0.9.8")
		await shot("4_enregistrees" + suffix)
		page.show_tab("add")
		await shot("5_ajouter" + suffix)
		page.search.text = "animaux"
		page.fill()
		await shot("6_recherche" + suffix)
		page.search.text = ""
		page.open_notes("0.1.2.5")
		await shot("7_nouveautes" + suffix)
		page.notes.close()
		screen.open("crash")
		await shot("8_plantage" + suffix)
	# Jouer : le dernier monde s'ouvre directement.
	screen.settings.values.theme_mode = "dark"
	screen.open("start")
	await frames(10)
	var app: Control = screen.app
	var world: Dictionary = app.catalog.create_world("Essai", "123")
	app.catalog.WorldMetadata.opened(app.catalog.world_folder(world.id))
	var clicked := Time.get_ticks_msec()
	screen.tiles.play.pressed.emit()
	print("TEMPS clic sur Jouer : %d ms de calcul, page « %s »" % [Time.get_ticks_msec() - clicked, app.page])
	await shot("9_chargement")
	while not is_instance_valid(app.active_world) or app.page == "loading":
		if (app.page == "home" and not screen.layer.visible) or Time.get_ticks_msec() - clicked > 40000:
			print("ERREUR : le dernier monde ne s'est pas ouvert (page « %s »)" % app.page)
			break
		await process_frame
	print("TEMPS dans le monde : %d ms" % (Time.get_ticks_msec() - clicked))
	await frames(60)
	await shot("10_monde")
	if is_instance_valid(app.active_world):
		app.return_to_worlds()
	await frames(5)
	root.remove_child(screen)
	screen.free()
	Essais.effacer(trial_name)
	quit()
