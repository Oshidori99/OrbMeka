extends SceneTree
# 0.1.3.6 (#444) : la Poubelle : pleine, vide, ses questions et ses jours, en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris ; données
# d'essai, rien du joueur, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_poubelle.gd -- <dossier> [taille du texte] [dark ou light seulement] [pinceau : la question avant de supprimer un pinceau, dans une partie (0.1.4, #521)]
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

# Ce que le monde demande aux menus autour de lui.
class Around extends Node:
	var settings: RefCounted

# Dans une partie d'une instance : une forme choisie, deux pinceaux gardés, un clic sur « supprimer ».
func _brush_question(mine: String, mode: String, text: float, suffix: String) -> void:
	var around := Around.new()
	around.settings = load("res://scripts/menus/user_settings.gd").new()
	around.settings.values.theme_mode = mode
	load("res://scripts/menus/look.gd").pretend(mode)
	root.add_child(around)
	var world_node: Node3D = load("res://scenes/world.tscn").instantiate()
	around.add_child(world_node)
	for index in range(90):
		await process_frame
	world_node.player.set_physics_process(false)
	world_node.set_game_mode("creative")
	var gestures: RefCounted = world_node.player.gestures
	gestures.open(Instances.data_of(mine, true).path_join("parametres/pinceaux/pinceau-en-cours.json"))
	for name: String in ["Couloir", "Escalier de la mine"] if gestures.saved.is_empty() else []:
		gestures.set_shape("escalier_descend" if name.begins_with("E") else "pave")
		gestures.keep_as(name)
	world_node.text_scale = text / 18.0
	world_node.open_action_menu()
	gestures.choose(gestures.saved.size() - 1)
	var menu: Control = world_node.brush_menu
	for index in range(20):
		await process_frame
	menu._remove()
	menu.refresh()
	await shot("9_question_pinceau" + suffix)
	DisplayServer.window_set_size(Vector2i(800, 450))
	await shot("9_question_pinceau_petit" + suffix)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	world_node.close_brush_menu()
	root.remove_child(around)
	around.free()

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
	# Ce que le jeu y met lui-même (0.1.4).
	var data := Instances.data_of(mine, true)
	Bin.put_brush(data, {"forme": "pave", "tailles": {"pave": {"largeur": 4, "hauteur": 5, "profondeur": 8}}, "nom": "Couloir"}, "Mines")
	thrown("Couloir", 3, 0)
	Bin.put_brush(data, {"forme": "escalier_descend", "tailles": {"escalier_descend": {"largeur": 2, "hauteur": 5, "marches": 9}}, "nom": "Escalier de la mine"}, "Mines")
	thrown("Escalier de la mine", 1, 0)
	var save := data.path_join(Bin.SAVES).path_join("12/3")
	Folders.write(save.path_join(Folders.BASE), {"id": "12", "nom": "Vallée des pommiers", "graine": 12})
	Bin.put_save(data, save, {"monde": "Vallée des pommiers", "id": "12", "version": now, "date": Time.get_datetime_string_from_system()})
	for item: Dictionary in Bin.items():
		if item.kind == Bin.SAVE:
			var note := Folders.read(Bin.place_of(item.id).path_join(Bin.NOTE))
			note.taille = 46 * 1048576
			Folders.write(Bin.place_of(item.id).path_join(Bin.NOTE), note)
	var quality := data.path_join("parametres/video/qualites/Portable/Nuit.json")
	Folders.write(quality, {"version": 1, "nom": "Nuit", "reglages": {}})
	Bin.put_quality(data, quality, {"nom": "Nuit", "dossier": "Portable"})
	if "pinceau" in args:
		Desk.forced = null
		for mode: String in [args[2]] if args[2] in ["dark", "light"] else ["dark", "light"]:
			await _brush_question(mine, mode, float(args[1]), "_clair" if mode == "light" else "_sombre")
		OS.set_environment("APPDATA", real)
		Essais.effacer(trial_name)
		quit()
		return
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
		for id: String in page.rows:
			if page.rows[id].item.kind == Bin.SAVE:
				page.ask_erase(id)
		await shot("3b_effacer_sauvegarde" + suffix)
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
		DirAccess.rename_absolute(Bin.game_folder(), kept + "-jeu")
		screen.open("trash")
		await shot("8_vide" + suffix)
		DirAccess.rename_absolute(kept, Bin.folder())
		DirAccess.rename_absolute(kept + "-jeu", Bin.game_folder())
	root.remove_child(screen)
	screen.free()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()
