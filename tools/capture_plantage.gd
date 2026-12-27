extends SceneTree
# 0.1.3.10 (#313) : « Rapport de plantage » : aucun plantage, « Le jeu s'est arrêté », le rapport, en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris ;
# données d'essai, rien du joueur, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_plantage.gd -- <dossier> [taille du texte] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Reports = preload("res://scripts/launcher/crash_report.gd")

var folder := ""
var trial := ""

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

func put(path: String, words: String) -> void:
	if Essais.dedans(path, trial):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		FileAccess.open(path, FileAccess.WRITE).store_string(words)

# Une partie arrêtée d'un coup il y a tant de secondes.
func crash(instance: String, number: int, ago: int) -> void:
	var now := int(Time.get_unix_time_from_system()) - ago
	var logs := instance.path_join("logs")
	put(logs.path_join("godot%d.log" % number), """Godot Engine v4.7.2.stable.official - https://godotengine.org
D3D12 12_0 - Forward+ - Using Device #0: Carte graphique d'exemple

[OrbMeka] partie %d-1
WARNING: Lu user://mondes/Vallée des pommiers/zones/zone_1_2_3.bin
ERROR: Condition "err" is true. Returning: ERR_CANT_CREATE
   at: _create_buffer (drivers/d3d12/rendering_device_driver_d3d12.cpp:1200)
================================================================
CrashHandlerException: Program crashed with signal 11
""" % number)
	put(instance.path_join("launcher/partie-%d.txt" % number), "\n".join([JSON.stringify({"partie": "%d-1" % number, "programme": number, "debut": now - 2520, "version": "0.1.3.10",
		"carte": "Carte graphique d'exemple", "dessin": "d3d12 12_0", "memoire": 17179869184, "systeme": "Windows 11", "processeur": "Processeur d'exemple", "journal": logs}),
		JSON.stringify({"ouvert": "un monde en mode Survie", "monde": "Vallée des pommiers", "enregistre": now - 40, "vu": now, "libre": 2254857830})]))

func _run() -> void:
	Desk.forced = true
	Reports.ask_windows = func(_journal: String, _query: String) -> String: return ""
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-plantage-%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join(Instances.TAIL)
	Instances.prepare_folders(Instances.common)
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	Launcher.sources = Instances.sources
	var mine := Instances.create("", "Mon jeu", Launcher.current_version())
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	if args.size() > 1:
		screen.settings.values.text_px = float(args[1])
	for mode: String in ([args[2]] if args.size() > 2 else ["dark", "light"]):
		var suffix := "_clair" if mode == "light" else "_sombre"
		screen.settings.values.theme_mode = mode
		screen.open("start")
		screen.open("crash")
		await shot("1_aucun" + suffix)
		for each: Array in [[7001, 20], [7002, 90000], [7003, 400000]]:
			crash(mine, each[0], each[1])
		screen.crash_page.show_crash(Reports.waiting())
		await shot("2_le_jeu_s_est_arrete" + suffix)
		screen.crash_page.focus_first()
		screen.crash_page.report_button.pressed.emit()
		await shot("3_rapport" + suffix)
		for file in DirAccess.get_files_at(Reports.folder()):
			if Essais.dedans(Reports.folder().path_join(file), trial):
				DirAccess.remove_absolute(Reports.folder().path_join(file))
	root.remove_child(screen)
	screen.free()
	Instances.leave_desk()
	Instances.common = ""
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()
