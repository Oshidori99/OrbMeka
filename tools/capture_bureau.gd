extends SceneTree
# 0.1.3.9 (#237) : OrbMeka Bureau (ses panneaux, ses réglages, le nom et la version de chaque application en haut, la croix pendant un travail, ce qu'il dit quand il ne
# s'ouvre pas) et la porte du jeu, en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris, sans son, sans Internet ; tout dans un dossier d'essai :
#   & '<Godot>' --path . --audio-driver Dummy --position 20000,20000 --resolution 1280x720 --script res://tools/capture_bureau.gd -- <dossier> [taille du texte]
# Les images vont dans <dossier>/sombre et <dossier>/clair.
const Essais = preload("res://tools/essais.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Finish = preload("res://scripts/launcher/finish_first.gd")
const Start = preload("res://scripts/launcher/start_screen.gd")
const Page = preload("res://scripts/launcher/launcher_page.gd")
const ShortcutFile = preload("res://scripts/launcher/shortcut.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")

var folder := ""
var trial := ""
var usual_root := Launcher.root
var mode := "dark"
var text_px := 0.0
var screen: Node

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
	var place := folder.path_join("sombre" if mode == "dark" else "clair")
	DirAccess.make_dir_recursive_absolute(place)
	root.get_texture().get_image().save_png(place.path_join(name + ".png"))
	print("CAPTURE ", mode, " ", name)

func wait_for(done: Callable, most := 20000) -> void:
	var start := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - start < most:
		await process_frame

func close() -> void:
	if is_instance_valid(screen):
		# Le monde se lit peut-être déjà sur un autre fil.
		if ResourceLoader.load_threaded_get_status("res://scenes/world.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get("res://scenes/world.tscn")
		await frames(2)
		root.remove_child(screen)
		screen.free()
	screen = null
	current_scene = null
	Instances._stay_in("")
	Instances.let_go()
	Instances.leave_desk()
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Instances.refused = ""
	Launcher.root = usual_root
	Launcher.notes = ""

# still : rien n'avance, sinon le jeu, déjà lu une fois, s'ouvre avant l'image.
func open(home: String, desk := true, still := false) -> void:
	await close()
	Desk.forced = desk
	Desk.words = PackedStringArray()
	Start._played_once = false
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
	screen.set_process(not still)
	await frames(3)

func gate(home: String, words := []) -> Node:
	await close()
	Desk.forced = true
	Desk.words = PackedStringArray(words)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	var made: Node = load("res://scenes/desk.tscn").instantiate()
	made.end = func() -> void: pass
	root.add_child(made)
	return made

func pc(name: String, worlds := false) -> String:
	var home := trial.path_join(name)
	DirAccess.make_dir_recursive_absolute(home.path_join(Instances.TAIL))
	if worlds:
		OS.set_environment("APPDATA", home.replace("/", "\\"))
		var old: RefCounted = load("res://scripts/world/world_catalog.gd").new()
		for each: String in ["Vallée", "Lac"]:
			old.create_world(each, "12")
	return home

func _run() -> void:
	# Sans bord, Windows a agrandi la fenêtre d'autant.
	await frames(3)
	root.size = Vector2i(1280, 720)
	await frames(3)
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	text_px = float(args[1]) if args.size() > 1 else 0.0
	var trial_name := "capture-bureau-%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	var real := OS.get_environment("APPDATA")
	var usual := Start.settle
	Start.settle = func() -> String: return ""
	for each: String in ["dark", "light"]:
		mode = each
		# « Automatique » : comme Windows, ici dans ce mode (#485).
		load("res://scripts/menus/look.gd").pretend(mode)
		await _desk(pc("bureau-" + mode))
		await _refused(pc("refus-" + mode))
		await _door(mode)
	await close()
	Start.settle = usual
	Desk.forced = null
	Desk.words = PackedStringArray()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()

func _desk(home: String) -> void:
	await open(home)
	for name: String in ["Souvenirs", "Essais"]:
		Instances.create("", name, "0.1.3.6", Instances.FRESH)
	Instances.trash(Instances.create("", "Vieille", "0.1.3.5", Instances.FRESH))
	# Quelques mondes, dans de vrais dossiers.
	var worlds := {Instances.chosen: ["Vallée des pins", "Lac bleu", "Grande falaise"], Instances.root.path_join("Souvenirs"): ["Premier monde", "Île ronde"]}
	for path: String in worlds:
		var inside: RefCounted = load("res://scripts/world/world_tree.gd").new(Instances.index_of(path))
		for each: String in worlds[path]:
			inside.create_world(each, "12")
	screen.open("start")
	await shot("1_bureau")
	screen.open_options("start")
	await shot("2_reglages")
	screen.option_pages.start.choose("revenir_apres_le_jeu", false)
	await shot("3_reglages_non")
	screen.option_pages.start.choose("revenir_apres_le_jeu", true)
	# Le raccourci : dans deux faux dossiers de Windows, jamais les vrais.
	ShortcutFile.places = {"desktop": home.path_join("Bureau de Windows"), "start": home.path_join("Menu Démarrer")}
	for place: String in ShortcutFile.places.values() + [ShortcutFile.target().get_base_dir()]:
		assert(Essais.dedans(place, trial))
		DirAccess.make_dir_recursive_absolute(place)
	if not FileAccess.file_exists(ShortcutFile.target()):
		FileAccess.open(ShortcutFile.target(), FileAccess.WRITE).store_string("programme")
	screen.option_pages.start.choose("raccourci_du_bureau", true)
	await shot("3_reglages_raccourci")
	ShortcutFile.places = {}
	screen.option_pages.start.open_versions()
	await shot("4_versions_du_bureau")
	screen.option_pages.start.back()
	for id: String in ["instances", "launcher", "trash", "repair", "crash"]:
		screen.choose(id)
		await frames(20)
		await shot("5_" + id)
	screen.open("launcher")
	await frames(3)
	screen.header.open_notes()
	await shot("6_notes_de_mise_a_jour")
	screen.header.notes.close()
	# La croix, pendant une copie ; puis bloquée ; puis ratée.
	screen.open("start")
	var go := [false]
	screen.launcher_page._wait("Copie…", func() -> bool:
		while not go[0]:
			OS.delay_msec(5)
		return true
	, func(_ok: bool) -> void: screen.launcher_page.wrong = "Un monde n'a pas été copié : il manque 2 Go sur le disque. L'original n'a pas bougé.", Page.TO_COPY)
	screen.quit()
	# Jamais réduite ici : l'image serait vide.
	screen.finish.read_ms = 3600000
	await wait_for(func() -> bool: return screen.finish.questions.visible)
	await shot("7_croix_je_finis")
	screen.finish.stuck_ms = 1
	await wait_for(func() -> bool: return screen.finish.stuck)
	await shot("8_croix_bloque")
	screen.finish.stuck_ms = Finish.STUCK_MS
	screen.finish._wait_again()
	go[0] = true
	await wait_for(func() -> bool: return not screen.finish.on)
	await shot("9_croix_rate")
	AudioServer.set_bus_mute(0, false)

func _refused(home: String) -> void:
	var made := await gate(home, [Desk.SANDBOX, trial.path_join("absent")])
	await wait_for(func() -> bool: return made.questions != null)
	await shot("10_bureau_refuse")
	made.free()
	var place := home.path_join("Godot/app_userdata").path_join(Desk.PLACE)
	DirAccess.make_dir_recursive_absolute(place)
	FileAccess.open(place.path_join(Finish.FINISHES + "-1.txt"), FileAccess.WRITE).close()
	var other := FileAccess.open(place.path_join(Finish.FINISHES + "-1.txt"), FileAccess.READ)
	made = await gate(home)
	await wait_for(func() -> bool: return made.questions != null)
	await shot("11_bureau_finit_avant")
	made.free()
	other = null

func _door(name: String) -> void:
	await open(pc("jeu-" + name), false, true)
	await shot("12_jeu_ouverture")
	# Le jeu ne s'ouvre jamais ici : avec un dossier tout neuf, Godot s'arrête parfois d'un coup en préparant ses effets (docs/ORGANISATION.txt, c0000374).
	await open(pc("jeu-mondes-" + name, true), false)
	await wait_for(func() -> bool: return screen.launcher_page != null and screen.launcher_page.worlds.visible and not screen.launcher_page.busy())
	await shot("13_jeu_question")
	screen.launcher_page.worlds.close()
	screen._no_game("« Souvenirs » est dans la version du jeu 0.1.3.6 : OrbMeka Bureau l'ouvre avec elle.")
	await shot("14_jeu_pourquoi")
