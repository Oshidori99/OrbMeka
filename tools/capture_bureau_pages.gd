extends "res://tools/capture_bureau.gd"
# 0.1.3.10 (#443, #447, #458, #313) : « Mods » sur le bureau (Windows et Web), les réglages du bureau avec l'apparence (#485) et le volume,
# les pages « Stockage » et « Rapport de plantage ». Mêmes précautions que capture_bureau.gd :
#   & '<Godot>' --path . --audio-driver Dummy --position 20000,20000 --resolution 1280x720 --script res://tools/capture_bureau_pages.gd -- <dossier> [taille du texte] [mods]
# « mods » : seulement les images de « Mods ».
const Reports = preload("res://scripts/launcher/crash_report.gd")

func _run() -> void:
	await frames(3)
	root.size = Vector2i(1280, 720)
	await frames(3)
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	text_px = float(args[1]) if args.size() > 1 else 0.0
	var trial_name := "capture-pages-%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	var real := OS.get_environment("APPDATA")
	var usual := Start.settle
	Start.settle = func() -> String: return ""
	for each: String in ["dark", "light"]:
		mode = each
		# « Automatique » : comme Windows, ici dans ce mode (#485).
		load("res://scripts/menus/look.gd").pretend(mode)
		await _mods(pc("mods-" + mode))
		if not "mods" in args:
			await _pages(pc("pages-" + mode))
	await close()
	Start.settle = usual
	Desk.forced = null
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()

func _mods(home: String) -> void:
	await open(home)
	await shot("1_bureau")
	screen.choose("mods")
	await shot("2_page_mods")

func _pages(home: String) -> void:
	await open(home)
	screen.open_options("start")
	await shot("4_reglages")
	screen.option_pages.start.volume_bar.value = 0.0
	await shot("5_reglages_muet")
	screen.open("storage")
	await wait_for(func() -> bool: return not screen.storage_page.found.is_empty())
	await shot("6_stockage")
	await _crash(home)
	await _web(home)

# Une partie arrêtée d'un coup : le bureau le dit en s'ouvrant.
func _crash(home: String) -> void:
	Reports.ask_windows = func(_journal: String, _query: String) -> String: return ""
	var now := int(Time.get_unix_time_from_system())
	var place := Instances.data_of(Instances.chosen, true).path_join("launcher")
	DirAccess.make_dir_recursive_absolute(place)
	var file := FileAccess.open(place.path_join("partie-501.txt"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"partie": "501-%d" % (now - 1501), "programme": 501, "debut": now - 1000, "version": "0.1.3.10", "carte": "Carte graphique", "journal": ""})
		+ "\n" + JSON.stringify({"ouvert": "un monde en mode Survie", "monde": "Vallée des pins", "enregistre": now - 90, "vu": now - 30}))
	file.close()
	await open(home)
	await wait_for(func() -> bool: return screen.page == "crash", 5000)
	await shot("7_plantage")
	screen.crash_page.report_button.pressed.emit()
	await shot("8_rapport")
	Reports.ask_windows = Callable()

# Sans instances, comme sur le Web : ces pages-là se regardent seulement.
func _web(home: String) -> void:
	await close()
	Launcher.root = trial.path_join("web-launcher")
	Desk.forced = false
	Desk.words = PackedStringArray()
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	screen.close_program = func() -> void: pass
	var settings := UserSettings.new(trial.path_join("reglages-%s.json" % mode))
	settings.values.theme_mode = mode
	if text_px > 0.0:
		settings.values.text_px = text_px
	screen.settings = settings
	root.add_child(screen)
	current_scene = screen
	screen.set_process(false)
	await shot("9_web_bureau")
	screen.open("storage")
	await shot("10_web_stockage")
	screen.open("start")
	screen.choose("crash")
	await shot("11_web_plantage")
	screen.open("start")
	screen.choose("mods")
	await shot("12_web_mods")
