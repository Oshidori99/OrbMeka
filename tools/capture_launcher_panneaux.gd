extends SceneTree
# 0.1.3.6 (#461) : le launcher de « Mon jeu » avec les panneaux d'attention (« Ajouter », « Versions jouées », « Versions installées »), ce que dit un panneau,
# la question avant de jouer et la barre de « Tout sauvegarder » ; en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris ; données d'essai :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_launcher_panneaux.gd -- <dossier> [taille du texte]
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")

var folder := ""
var screen: Node

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	process_frame.connect(func() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	call_deferred("_run")

func shot(name: String) -> void:
	for index in range(12):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func free_page() -> void:
	while screen.launcher_page == null or screen.launcher_page.busy():
		await process_frame

func install(place: String, version: String, program: String) -> void:
	var path := place.path_join(version).path_join(program)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer("x".repeat(1048576).to_utf8_buffer())
	file.close()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-panneaux-%d" % OS.get_process_id()
	OS.set_environment("APPDATA", ProjectSettings.globalize_path(Essais.dossier(trial_name)).replace("/", "\\"))
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	if args.size() > 1:
		screen.settings.values.text_px = float(args[1])
	screen.open("launcher")
	await free_page()
	var mine: String = Instances.chosen
	print("INSTANCE : ", mine.get_file())
	install(Instances.versions_of(mine), "0.1.3.5", "OrbMeka.exe")
	install(Instances.versions_of(mine), "0.1.3.3", "OrbMeka.jeu")
	var page: Control = screen.launcher_page
	var names := Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	page.launcher.versions = Launcher.build_list(names.keys(), names)
	page.library.note_played("0.1.2.6")
	page.library.note_played(Launcher.current_version())
	for mode: String in ["dark", "light"]:
		var suffix := "_clair" if mode == "light" else "_sombre"
		screen.settings.values.theme_mode = mode
		screen.open("start")
		screen.open("launcher")
		await free_page()
		page.show_tab("add")
		await shot("1_ajouter" + suffix)
		page.show_tab("played")
		await shot("2_versions_jouees" + suffix)
		page.show_tab("installed")
		await shot("3_versions_installees" + suffix)
		page.show_sign("0.1.3.5")
		await free_page()
		await shot("4_panneau" + suffix)
		page.worlds.close()
		page.play_version("0.1.3.5")
		await free_page()
		await shot("5_avant_de_jouer" + suffix)
		page.worlds.show_work("Sauvegarde de tous tes dossiers", "Tes mondes, tes instances et tes réglages sont copiés à part ; les originaux ne bougent pas.", func() -> void: pass)
		page.worlds.work_step("Sauvegarde de tous tes dossiers…", 40, 100)
		await shot("6_sauvegarde" + suffix)
		page.worlds.close()
		# 0.1.3.7 (#462) : une version du jeu qui demande un launcher plus récent.
		page.launcher.entries["0.9.9.9"] = {"title": "Plus tard", "points": ["Bureau (launcher 0.9.0.1 ou plus) : essai."], "more": []}
		page.play_version("0.9.9.9")
		await shot("7_launcher_trop_ancien" + suffix)
		page.worlds.close()
	if ResourceLoader.load_threaded_get_status("res://scenes/world.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get("res://scenes/world.tscn")
	root.remove_child(screen)
	screen.free()
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()
