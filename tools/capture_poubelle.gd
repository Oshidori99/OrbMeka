extends SceneTree
# 0.1.3.6 (#444) : la Poubelle : pleine, vide, ses questions et ses jours, en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris ; données
# d'essai, rien du joueur, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_poubelle.gd -- <dossier> [taille du texte] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Bin = preload("res://scripts/launcher/trash_bin.gd")
const DAY := 86400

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

# Jeté il y a tant de jours, et d'une taille d'un vrai.
func thrown(name: String, days: int, megabytes: int, announced := false) -> void:
	for item: Dictionary in Bin.items():
		if item.name == name and item.days_left == Bin.DAYS:
			var file: String = Bin.place_of(item.id).path_join(Bin.NOTE)
			var note := Folders.read(file)
			note.date = Bin._now() - days * DAY
			note.taille = megabytes * 1048576
			if announced:
				note.annonce = Bin._now()
			Folders.write(file, note)

func world(instance: String, inside: String, name: String) -> void:
	var tree: RefCounted = load("res://scripts/world/world_tree.gd").new(Instances.data_of(instance, true).path_join("worlds.json"))
	if not inside.is_empty() and tree.folder_named(inside).is_empty():
		tree.create_folder("", inside)
	tree.create_in = inside
	tree.trash_world(tree.create_world(name, "12").id)

func _run() -> void:
	# Depuis la 0.1.3.9 (#237), cet écran est celui d'OrbMeka Bureau, un programme à part.
	Desk.forced = true
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-poubelle-%d" % OS.get_process_id()
	var trial := ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join(Instances.TAIL)
	Instances.prepare_folders(Instances.common)
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	Launcher.sources = Instances.sources
	# Des choses jetées il y a deux mois : aucune date d'avant la naissance de la Poubelle (trash_bin.gd : BORN).
	Bin.clock = 100 * DAY
	var now := Launcher.current_version()
	var mine := Instances.create("", "Mon jeu", now)
	Instances.create("", "Mondes de la famille", now)
	var souvenirs := Instances.create_folder("", "Souvenirs")
	world(mine, "En famille", "Vallée des pommiers")
	thrown("Vallée des pommiers", 0, 48)
	world(mine, "", "Une île au très long nom, tout au bout")
	thrown("Une île au très long nom, tout au bout", 17, 212)
	Bin.put_instance(Instances.create(souvenirs, "Mes débuts", "0.0.9.8"))
	thrown("Mes débuts", 34, 1300)
	world(mine, "", "Cabane du lac")
	thrown("Cabane du lac", 59, 9)
	world(mine, "", "Test 3")
	thrown("Test 3", 61, 1, true)
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	if args.size() > 1:
		screen.settings.values.text_px = float(args[1])
	var kept := ProjectSettings.globalize_path("res://.godot/essais").path_join(trial_name).path_join("gardee")
	for mode: String in ([args[2]] if args.size() > 2 else ["dark", "light"]):
		var suffix := "_clair" if mode == "light" else "_sombre"
		screen.settings.values.theme_mode = mode
		load("res://scripts/menus/look.gd").pretend(mode)
		screen.open("start")
		await shot("1_bureau" + suffix)
		screen.open("trash")
		var page: Control = screen.trash_page
		await shot("2_pleine" + suffix)
		page.ask_erase(page.rows.keys()[0])
		await shot("3_effacer" + suffix)
		page.questions.close()
		page.ask_empty()
		await shot("4_tout_vider" + suffix)
		page.questions.close()
		page.ask_place(page.rows.values()[0].item)
		await shot("5_ou_le_remettre" + suffix)
		page.questions.close()
		page.busy = true
		page._message = "« Mes débuts » s'efface…"
		page.fill()
		await shot("6_en_cours" + suffix)
		page.busy = false
		screen.open_options("trash")
		await shot("7_jours" + suffix)
		# Vide, puis comme avant.
		DirAccess.rename_absolute(Bin.folder(), kept)
		screen.open("trash")
		await shot("8_vide" + suffix)
		DirAccess.rename_absolute(kept, Bin.folder())
	root.remove_child(screen)
	screen.free()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()
