extends SceneTree
# 0.1.3.6 (#448) : « Mon jeu », comme à la première ouverture : la question sur les anciens mondes, la liste, la copie, ce qui ne va pas, le passage à une
# version plus récente et la page Instances, puis Mes mondes avec « Reprendre mes anciens mondes », la fiche de « Mon jeu » tenue par un autre programme et une
# fiche abîmée ; en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris ; données d'essai, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_launcher_mon_jeu.gd -- <dossier> [taille du texte] [dark, light ou tous] [800x450]
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Copies = preload("res://scripts/world/world_copies.gd")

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
	# Sans bord, la fenêtre a gagné la place de son cadre.
	var args := OS.get_cmdline_user_args()
	var size := args[3].split_floats("x") if args.size() > 3 else PackedFloat64Array([1280.0, 720.0])
	DisplayServer.window_set_size(Vector2i(int(size[0]), int(size[1])))
	call_deferred("_run")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func shot(name: String) -> void:
	await frames(12)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func free_page() -> void:
	while screen.launcher_page == null or screen.launcher_page.busy():
		await process_frame

# L'écran de départ, comme au lancement du programme (il lit Instances.after).
func start_screen(args: PackedStringArray, desk := true) -> void:
	# Depuis la 0.1.3.9 (#237), l'écran de départ est celui d'OrbMeka Bureau, un programme à part.
	Desk.forced = desk
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	if args.size() > 1:
		screen.settings.values.text_px = float(args[1])

func close_screen() -> void:
	# Le monde se lit peut-être encore sur un autre fil : fermer au milieu donne des erreurs.
	if ResourceLoader.load_threaded_get_status("res://scenes/world.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get("res://scenes/world.tscn")
	root.remove_child(screen)
	screen.free()

func _run() -> void:
	Desk.forced = true
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-mon-jeu-%d" % OS.get_process_id()
	var trial := ProjectSettings.globalize_path(Essais.dossier(trial_name))
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	# Les mondes d'une 0.1.3.5 et d'avant.
	var catalog: RefCounted = load("res://scripts/world/world_catalog.gd").new()
	var ids := []
	for name: String in ["Vallée des pommiers", "Cabane du lac", "Montagne", "Une île au très long nom, tout au bout", "Château", "Grande forêt"]:
		ids.append(catalog.create_world(name, "12").id)
	var played := ["0.0.9.8", "0.0.9.8", "0.0.7.12", "0.1.3.2", "0.1.3.5", "0.1.2.6"]
	for index in range(ids.size()):
		var world: String = catalog.world_folder(ids[index])
		var stats: Dictionary = Copies.WorldMetadata.read_stats(world)
		stats.version_creation = played[index]
		stats.version_ouverture = played[index]
		Copies.WorldMetadata.write_stats(world, stats)
	var shelves: RefCounted = load("res://scripts/world/world_shelves.gd").new(catalog)
	shelves.create_folder("default", "En famille")
	shelves.put_in_folder(ids[4], "En famille")
	shelves.move_world(ids[2], "versions")
	# Comme au vrai départ : start_screen.gd appelle Instances.begin.
	start_screen(args)
	print("DÉPART : ", Instances.here.get_file(), " · seul : ", Instances.alone)
	await free_page()
	var page: Control = screen.launcher_page
	var names := Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	page.launcher.versions = Launcher.build_list(names.keys(), names)
	var modes: Array = [args[2]] if args.size() > 2 and args[2] in ["dark", "light"] else ["dark", "light"]
	for mode: String in modes:
		var suffix := "_clair" if mode == "light" else "_sombre"
		screen.settings.values.theme_mode = mode
		screen.open("start")
		await shot("1_bureau" + suffix)
		screen.open("launcher")
		page.ask_old_worlds(screen.open.bind("start"))
		await free_page()
		await shot("2_question" + suffix)
		# Plus assez de place sur le disque.
		var space: Callable = page.space_left
		page.space_left = func(_path: String) -> int: return 30 * 1048576
		page.worlds.rows.find_children("*", "Button", true, false)[0].pressed.emit()
		await shot("3_pas_la_place" + suffix)
		page.space_left = space
		page.worlds.rows.find_children("*", "Button", true, false)[1].pressed.emit()
		await shot("4_choisir" + suffix)
		page.worlds.show_work("Copie dans « Mon jeu »", "Les originaux ne bougent pas.", func() -> void: pass)
		page.worlds.work_step("Copie des mondes… 3 sur 6", 2, 6)
		await shot("5_copie" + suffix)
		page.worlds.show_work("« Mon jeu » passe à la version du jeu %s" % Launcher.current_version(), "Ses mondes sont copiés avant.")
		page.worlds.work_step("Copie des mondes…", 0, 0)
		await shot("6_nouvelle_version" + suffix)
		page.worlds.close()
		screen.open("instances")
		await frames(20)
		await shot("7_instances" + suffix)
		screen.instances_page.remove(Instances.create("", "Essais %s" % mode, "0.1.3.5"))
		await shot("8_poubelle" + suffix)
		screen.instances_page.questions.close()
	close_screen()
	await _worlds_page(args, modes, ids)
	await _held_note(args, modes)
	await _damaged_note(args, modes, ids[1], trial)
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()

# Mes mondes, une partie des anciens mondes déjà copiée : le bouton reste pour les autres.
func _worlds_page(args: PackedStringArray, modes: Array, ids: Array) -> void:
	for id: String in [ids[0], ids[4]]:
		Copies.send(Instances.index_of(""), id, Instances.index_of(Instances.default_instance()), Launcher.current_version())
	Instances.answer_old_worlds("choisis")
	# Mes mondes est dans le jeu, qui s'ouvre directement.
	start_screen(args, false)
	# Entrer dans « Mon jeu » refait l'écran de départ.
	while not is_instance_valid(screen) or screen.app == null or screen.layer.visible:
		await process_frame
		if not is_instance_valid(screen):
			screen = current_scene
	for mode: String in modes:
		screen.settings.values.theme_mode = mode
		screen.app.apply_appearance()
		screen.app.show_page("home")
		screen.app.show_page("worlds")
		await shot("9_mes_mondes" + ("_clair" if mode == "light" else "_sombre"))
	close_screen()

# Au lancement, un autre programme tient la fiche de « Mon jeu » : rien ne s'ouvre à sa place, et c'est dit (Instances.begin).
func _held_note(args: PackedStringArray, modes: Array) -> void:
	Instances.choose("")
	start_screen(args)
	for mode: String in modes:
		screen.settings.values.theme_mode = mode
		Instances.news = "Un autre programme tient la fiche de « %s » : ferme-le, puis réessaie." % Instances.MINE
		screen.open("instances")
		await frames(20)
		await shot("10_fiche_tenue" + ("_clair" if mode == "light" else "_sombre"))
	close_screen()

# Une instance avec un monde, sa fiche pleine de zéros (panne de courant) : la question avant de l'ouvrir (launcher_page.gd : ask_own_version).
func _damaged_note(args: PackedStringArray, modes: Array, id: String, trial: String) -> void:
	var path := Instances.create("", "Mondes de la famille", "0.1.3.5")
	Copies.send(Instances.index_of(""), id, Instances.index_of(path), "0.1.3.5")
	var note := path.path_join(Instances.NOTE)
	if path.is_empty() or not Essais.dedans(note, trial):
		push_error("Hors du dossier d'essai : rien n'est abîmé.")
		return
	var zeros := PackedByteArray()
	zeros.resize(FileAccess.get_file_as_bytes(note).size())
	var file := FileAccess.open(note, FileAccess.WRITE)
	file.store_buffer(zeros)
	file.close()
	Instances.choose(path)
	print("ABÎMÉE : ", Instances.unsure(Instances.chosen), " ", Instances.last_error)
	Instances.after = Instances.OWN
	start_screen(args)
	while not screen.launcher_page.worlds.visible or screen.launcher_page.busy():
		await process_frame
	for mode: String in modes:
		screen.settings.values.theme_mode = mode
		screen._dress()
		await shot("11_fiche_abimee" + ("_clair" if mode == "light" else "_sombre"))
	close_screen()
