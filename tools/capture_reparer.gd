extends SceneTree
# 0.1.3.6 (#450) : la page « Réparer » : chaque écran, avec de vraies pannes faites exprès puis vraiment réparées, en sombre puis en clair. Fenêtre hors écran,
# sans clavier ni souris ; données d'essai, rien du joueur, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_reparer.gd -- <dossier> [taille du texte] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Elsewhere = preload("res://scripts/launcher/repair_elsewhere.gd")
const ZipFiles = preload("res://scripts/launcher/zip_files.gd")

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

func copy(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for name in DirAccess.get_directories_at(from):
		if name in ["mondes", "parametres"] or from.get_file() != "OrbMeka":
			copy(from.path_join(name), to.path_join(name))
	for name in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(name), to.path_join(name))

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
	# Un ancien dossier OrbMeka mis de côté, abîmé aussi.
	var old_place := trial.path_join("Mes sauvegardes/OrbMeka")
	DirAccess.make_dir_recursive_absolute(trial.path_join("Photos"))
	if inside(old_place):
		copy(Instances.common, old_place)
		write(old_place.path_join("mondes/Cabane du lac/monde.json"), "")
	var packed := trial.path_join("Avant le zip")
	var zip := trial.path_join("Mes sauvegardes.zip")
	if inside(packed) and inside(zip):
		copy(old_place, packed.path_join("OrbMeka"))
		copy(old_place.path_join("mondes/Le vieux moulin"), packed.path_join("Monde de papa"))
		write(packed.path_join("Photos/vacances.txt"), "…")
		var why: String = ZipFiles.pack(packed, zip)
		if not why.is_empty():
			printerr(why)
	# « Réparer » n'est plus que dans OrbMeka Bureau (0.1.3.9).
	Desk.forced = true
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
		page._notes = [{"where": "OrbMeka", "words": "Ses versions du jeu sont directement dans « launcher » : c'est normal ici, les anciennes versions les y cherchent."}]
		page._notes_open = true
		var other: Array = page.shown
		page.shown = [{"id": "Mon jeu|update|copies", "kind": "update", "where": "Mon jeu", "path": mine, "words": "Les copies de ses mondes sont encore à leur ancienne place : « mondes-copies ».", "why": "Elles vont dans « copie-des-mondes ».", "can": true},
			{"id": "Mon jeu|misplaced|T5", "kind": "misplaced", "where": "Mon jeu", "path": mine, "words": "Le monde « T5 » n'est pas à sa place, le jeu ne le voit pas : « T5 ».", "why": "Il va dans « mondes ».", "can": true}]
		page._show(page.FOUND)
		await shot("4a_a_ranger" + suffix)
		page.shown = other
		page._notes = []
		page._notes_open = false
		page._show(page.FOUND)
		var found: Array = page.shown
		page.shown = found.filter(func(each: Dictionary) -> bool: return not each.can)
		page._show(page.FOUND)
		await shot("5_rien_a_reparer" + suffix)
		page.shown = found
		page._show(page.FOUND)
		# 0.1.3.7 : une seule chose, puis tout, et les versions du jeu.
		page.fix_buttons.values()[0].pressed.emit()
		await shot("4b_une_seule_chose" + suffix)
		page.question.close()
		page.place_buttons.values()[0].pressed.emit()
		await shot("4c_toute_une_instance" + suffix)
		page.question.change_buttons[0].pressed.emit()
		await shot("4d_changer" + suffix)
		page.question.close()
		page.fix_button.pressed.emit()
		await shot("4e_tout" + suffix)
		page.question.close()
		page.fix(page.shown.filter(func(each: Dictionary) -> bool: return each.can).slice(0, 1))
		await wait(page)
		await shot("6b_une_seule_reparee" + suffix)
		await slowly(page, page.fix, 5, "6_elle_repare" + suffix)
		await shot("7_repare" + suffix)
		page.shown[0].done = false
		page.shown[0].why = Repair.USED
		page._show(page.DONE)
		await shot("8_pas_tout" + suffix)
		# Comme avant : ce monde-là n'avait pas de copie.
		DirAccess.remove_absolute(Instances.common.path_join("mondes/Le vieux moulin/joueur.json"))
		# Un autre dossier (0.1.3.7, #477).
		page.ask_folder = func(then: Callable) -> void: then.call(old_place)
		page.open()
		page.other_button.pressed.emit()
		# Un dossier, pas un zip (0.1.3.8, #482).
		page.question.folder_button.pressed.emit()
		await wait(page)
		await shot("9_un_autre_dossier" + suffix)
		page.question.yes_button.pressed.emit()
		while page._worker == null and page.working:
			await process_frame
		Elsewhere.stopping = false
		await wait(page)
		await shot("10_repris" + suffix)
		page.ask_folder = func(then: Callable) -> void: then.call(trial.path_join("Photos"))
		page.choose_button.pressed.emit()
		page.question.folder_button.pressed.emit()
		await wait(page)
		await shot("11_refuse" + suffix)
		# Un zip, et sa copie réparée à part (0.1.3.8, #482) ; ce qui n'est pas repris est dit.
		page.choose_button.pressed.emit()
		await shot("12_dossier_ou_zip" + suffix)
		page.ask_zip = func(then: Callable) -> void: then.call(zip)
		page.question.zip_button.pressed.emit()
		await wait(page)
		page.question.apart_button.pressed.emit()
		await shot("13_a_part" + suffix)
		page.question.yes_button.pressed.emit()
		await wait(page)
		await shot("14_repare_a_part" + suffix)
	root.remove_child(screen)
	screen.free()
	# Gardée jusqu'au bout, cette fonction arrêterait le programme brutalement.
	Repair.running = Callable()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()
