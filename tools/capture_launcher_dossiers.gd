extends SceneTree
# 0.1.3.4 (#441) : la page Instances et ses questions quand les mondes sont dans de vrais dossiers, en sombre puis en clair : le bon nombre de mondes, « Tout
# cocher », la place de chaque monde, l'avertissement d'une version du jeu plus ancienne, une longue copie, ce qui n'a pas pu être copié. Fenêtre hors écran,
# sans clavier ni souris ; données, mondes et instances d'essai, rien du joueur, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_launcher_dossiers.gd -- <dossier> [taille du texte] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Copies = preload("res://scripts/world/world_copies.gd")

var folder := ""

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	process_frame.connect(func() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	# Sans bord, la fenêtre a gagné la place de son cadre.
	DisplayServer.window_set_size(Vector2i(1280, 720))
	call_deferred("_run")

func shot(name: String) -> void:
	for index in range(12):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join("launcher_" + name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	# Depuis la 0.1.3.9 (#237), cet écran est celui d'OrbMeka Bureau, un programme à part.
	Desk.forced = true
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-%d" % OS.get_process_id()
	var trial := ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join(Instances.TAIL)
	Instances.prepare_folders(Instances.common)
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	if not ProjectSettings.globalize_path("user://parametres/video.json").get_base_dir().get_base_dir().begins_with(trial):
		print("RATÉ : pas dans le dossier d'essai, rien n'est écrit.")
		OS.set_environment("APPDATA", real)
		quit(1)
		return
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	var catalog: RefCounted = load("res://scripts/world/world_catalog.gd").new()
	var ids := []
	for name: String in ["Vallée des pommiers", "Cabane du lac", "Montagne", "Une île au très long nom, tout au bout", "Château", "Grande forêt", "Premier essai", "Ne pas toucher"]:
		ids.append(catalog.create_world(name, "12").id)
	var made := ["0.0.2.4", "0.0.9.8", "0.0.6.4", "0.1.3.2", "0.0.9.32", "0.0.9.32", "0.0.2.10", "0.1.2.6"]
	var played := ["0.0.9.8", "0.0.9.8", "0.0.7.12", "0.1.3.2", "0.0.9.32", "0.1.2.6", "0.0.4.1", "0.1.3.3"]
	for index in range(ids.size()):
		var world: String = catalog.world_folder(ids[index])
		var stats: Dictionary = Copies.WorldMetadata.read_stats(world)
		stats.version_creation = made[index]
		stats.version_ouverture = played[index]
		Copies.WorldMetadata.write_stats(world, stats)
	var shelves: RefCounted = load("res://scripts/world/world_shelves.gd").new(catalog)
	shelves.create_folder("default", "En famille")
	shelves.put_in_folder(ids[4], "En famille")
	shelves.put_in_folder(ids[0], "En famille")
	shelves.move_world(ids[2], "versions")
	shelves.move_world(ids[6], "versions")
	shelves.move_world(ids[7], "secure")
	var souvenirs := Instances.create_folder("", "Souvenirs")
	var full := Instances.create(souvenirs, "Tous mes mondes", "0.1.3.4")
	for id: String in ids:
		if Copies.send(Instances.index_of(""), id, Instances.index_of(full), "0.1.3.4").is_empty():
			print("RATÉ : ", Copies.last_error)
	var older := Instances.create(souvenirs, "Mes débuts", "0.0.9.8")
	for id: String in ids.slice(0, 2):
		Copies.send(Instances.index_of(""), id, Instances.index_of(older), "0.0.9.8")
	var empty := Instances.create("", "Essais", "0.1.3.4")
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	if args.size() > 1 and args[1].is_valid_int():
		screen.settings.values.text_px = float(args[1])
	while screen.launcher_page == null or screen.launcher_page.busy():
		await process_frame
	var names := Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	screen.launcher_page.launcher.versions = Launcher.build_list(names.keys(), names)
	for mode: String in ([args[2]] if args.size() > 2 else ["dark", "light"]):
		var suffix := "_clair" if mode == "light" else "_sombre"
		screen.settings.values.theme_mode = mode
		screen.open("instances")
		var page: Control = screen.instances_page
		var counted := func() -> void:
			while page.rows.values().any(func(row: Dictionary) -> bool: return row.under.text.ends_with("…")):
				await process_frame
		await counted.call()
		await shot("1_instances" + suffix)
		page.copy_worlds("")
		var press := func(start: String) -> void:
			var button: Button = page.questions.rows.find_children("*", "Button", true, false).filter(func(each: Button) -> bool: return each.text.begins_with(start) and not each.is_queued_for_deletion())[0]
			button.button_pressed = true
			button.pressed.emit()
		press.call("Essais")
		await shot("2_tout_cocher" + suffix)
		page.questions.tick_button.pressed.emit()
		await shot("3_tout_est_coche" + suffix)
		page.questions.close()
		# Dans le launcher de l'instance (0.1.3.5) : ses mondes changent de place avec cette version du jeu.
		page.open_launcher(full)
		while screen.launcher_page.busy():
			await process_frame
		screen.launcher_page._change_and_play("0.1.2.6")
		await shot("4_version_plus_ancienne" + suffix)
		screen.launcher_page.worlds.close()
		screen.open("instances")
		page.enter("")
		await counted.call()
		page.remove(full)
		await shot("5_poubelle" + suffix)
		page.questions.close()
		page._copy_to("", older, ids.slice(0, 4), {ids[0]: "Vallée des pommiers", ids[1]: "Cabane du lac", ids[2]: "Montagne", ids[3]: "Une île"})
		await shot("6_deja_la" + suffix)
		page.questions.close()
		page.say("Copie des mondes… 12 sur 84")
		page.show_progress(11, 84)
		await shot("7_copie_en_cours" + suffix)
		page.show_progress(0, -1)
		screen.launcher_page.left = {"to": empty, "worlds": [
			{"from": "", "id": ids[1], "name": "Cabane du lac", "why": "Le dossier de ce monde est introuvable."},
			{"from": "", "id": ids[3], "name": "Une île au très long nom, tout au bout", "why": "« Une île au très long nom, tout au bout » n'a pas pu être copié (place sur le disque ?)."}]}
		page._ask_left()
		await shot("8_pas_copies" + suffix)
		page.questions.close()
	root.remove_child(screen)
	screen.free()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()
