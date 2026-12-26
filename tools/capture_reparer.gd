extends SceneTree
# 0.1.3.6 (#450) : la page « Réparer » : chaque écran, avec de vraies pannes faites exprès puis vraiment réparées, en sombre puis en clair. Fenêtre hors écran,
# sans clavier ni souris ; données d'essai, rien du joueur, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_reparer.gd -- <dossier> [taille du texte] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Repair = preload("res://scripts/launcher/repair.gd")

var folder := ""
var trial := ""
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

# Une adresse vide serait la racine du projet : hors du dossier d'essai, rien n'est touché et tout s'arrête.
func inside(path: String) -> bool:
	if Essais.dedans(path, trial):
		return true
	printerr("Hors du dossier d'essai : « %s »" % path)
	OS.kill(OS.get_process_id())
	return false

func write(path: String, text: String) -> void:
	if not inside(path):
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func world(catalog: RefCounted, name: String) -> String:
	return catalog.world_folder(catalog.create_world(name, "12").id)

# Une liste qui n'a plus que son .tmp, une fiche de monde vide, un joueur sans copie, des réglages coupés, et une instance qui a perdu sa fiche.
func damage(common: String, mine: String, debuts: String) -> void:
	if not [common, mine, debuts].all(inside):
		return
	DirAccess.rename_absolute(common.path_join("worlds.json"), common.path_join("worlds.json.tmp"))
	write(common.path_join("mondes/Le vieux moulin/joueur.json"), "{\"position\": [1")
	write(mine.path_join("mondes/Vallée des pommiers/monde.json"), "")
	write(mine.path_join("parametres").path_join(Instances.SettingsFiles.PLACES["video.json"]), "{\"luminosite\": 1.2, \"qual")
	DirAccess.remove_absolute(debuts.path_join("instance.json"))

func wait(page: Control) -> void:
	while page.working:
		await process_frame

# En direct : une image après tant de lignes, puis la fin.
func slowly(page: Control, action: Callable, lines: int, name: String) -> void:
	page.pace = 0.0
	action.call()
	while page.working and lines > 0:
		await process_frame
		if not page._events.is_empty():
			page.pace = 0.3
			if page._next == page.pace:
				lines -= 1
	page._next = 100.0
	await shot(name)
	page.pace = 0.0
	page._next = 0.0
	await wait(page)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-reparer-%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join(Instances.TAIL)
	Instances.prepare_folders(Instances.common)
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	Launcher.sources = Instances.sources
	Repair.young = -1.0
	Repair.running = func() -> Dictionary: return {}
	var shelves: GDScript = load("res://scripts/world/world_shelves.gd")
	var now := Launcher.current_version()
	var first: RefCounted = shelves.open(Instances.common.path_join("worlds.json"))
	for name: String in ["Cabane du lac", "Le vieux moulin", "Test 3"]:
		world(first, name)
	var mine := Instances.create("", "Mon jeu", now)
	if not inside(mine):
		return
	var here: RefCounted = shelves.open(Instances.data_of(mine, true).path_join("worlds.json"))
	for name: String in ["Vallée des pommiers", "Une île au très long nom, tout au bout"]:
		world(here, name)
	var debuts := Instances.create(Instances.create_folder("", "Souvenirs"), "Mes débuts", "0.1.2.6")
	if not inside(debuts):
		return
	world(shelves.open(Instances.index_of(debuts)), "Premier monde")
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	if args.size() > 1:
		screen.settings.values.text_px = float(args[1])
	for mode: String in ([args[2]] if args.size() > 2 else ["dark", "light"]):
		var suffix := "_clair" if mode == "light" else "_sombre"
		screen.settings.values.theme_mode = mode
		screen.open("start")
		await shot("0_bureau" + suffix)
		screen.choose("repair")
		var page: Control = screen.option_pages.repair
		await shot("1_regarder" + suffix)
		await slowly(page, page.look, 2, "2_elle_regarde" + suffix)
		await shot("3_tout_va_bien" + suffix)
		damage(Instances.common, mine, debuts)
		await slowly(page, page.look, 5, "2b_elle_trouve" + suffix)
		await shot("4_trouve" + suffix)
		var found: Array = page.shown
		page.shown = found.filter(func(each: Dictionary) -> bool: return not each.can)
		page._show(page.FOUND)
		await shot("5_rien_a_reparer" + suffix)
		page.shown = found
		page._show(page.FOUND)
		await slowly(page, page.fix, 5, "6_elle_repare" + suffix)
		await shot("7_repare" + suffix)
		page.shown[0].done = false
		page.shown[0].why = Repair.USED
		page._show(page.DONE)
		await shot("8_pas_tout" + suffix)
		# Comme avant : ce monde-là n'avait pas de copie.
		DirAccess.remove_absolute(Instances.common.path_join("mondes/Le vieux moulin/joueur.json"))
	root.remove_child(screen)
	screen.free()
	# Gardée jusqu'au bout, cette fonction arrêterait le programme brutalement.
	Repair.running = Callable()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()
