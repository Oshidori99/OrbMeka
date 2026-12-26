extends SceneTree
# 0.1.3.3 (#442) : l'écran de départ en trois colonnes, la page Instances et ses questions, en sombre puis en clair. 0.1.3.5 (#445) : ses six
# boutons, « Tout copier », le launcher d'une instance, sa case et l'avertissement des anciennes versions du jeu. Fenêtre hors écran, sans clavier ni souris ; données, mondes et instances d'essai, rien du joueur, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_instances.gd -- <dossier> [taille du texte] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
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
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

var screen: Node
var page: Control

# L'écran du moment, prêt : entrer dans une instance de la version de ce programme le refait en entier. mode : "dark" ou "light".
func take(made: Node, mode: String) -> void:
	screen = made
	screen._build_instances()
	page = screen.instances_page
	var names := Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	screen.launcher_page.launcher.versions = Launcher.build_list(names.keys(), names)
	screen.settings.values.theme_mode = mode
	# Avec les anciennes versions du jeu, ce programme n'ouvre pas le jeu (0.1.3.6).
	while (screen.app == null and screen._game_here()) or screen.launcher_page.busy():
		await process_frame

# Entre dans path, puis reprend l'écran refait.
func enter(path: String, mode: String) -> void:
	screen.open("instances")
	var before := screen.get_instance_id()
	page.enter(path)
	while current_scene == null or current_scene.get_instance_id() == before:
		await process_frame
	await take(current_scene, mode)
	screen.open("instances")

# Replié, et la surbrillance rendue à la ligne où l'on est.
func fold(path: String) -> void:
	page.closed[path] = true
	page.picked = Instances.chosen
	page.fill()

func counted() -> void:
	while page.rows.values().any(func(row: Dictionary) -> bool: return row.under.text.ends_with("…")):
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-instances-%d" % OS.get_process_id()
	var trial := ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join(Instances.TAIL)
	Instances.prepare_folders(Instances.common)
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	# Des versions du jeu « sur ce PC » : de faux fichiers, à la taille d'un vrai ; jamais rien d'Internet.
	Launcher.sources = Instances.sources
	for version: String in ["0.1.3.5", "0.1.2.6"]:
		DirAccess.make_dir_recursive_absolute(Launcher.root.path_join(version))
		var program := FileAccess.open(Launcher.root.path_join(version).path_join("OrbMeka.exe"), FileAccess.WRITE)
		program.seek(100000000)
		program.store_8(0)
		program.close()
	var catalog: RefCounted = load("res://scripts/world/world_catalog.gd").new()
	var ids := []
	for name: String in ["Vallée des pommiers", "Cabane du lac", "Montagne", "Une île au très long nom, tout au bout", "Château", "Grande forêt"]:
		ids.append(catalog.create_world(name, "12").id)
	# Faits et joués dans des versions différentes, comme de vrais mondes.
	var made := ["0.0.2.4", "0.0.9.8", "0.0.6.4", "0.1.3.2", "0.0.9.32", "0.0.9.32"]
	var played := ["0.0.9.8", "0.0.9.8", "0.0.7.12", "0.1.3.2", "0.0.9.32", "0.1.2.6"]
	for index in range(ids.size()):
		var world: String = catalog.world_folder(ids[index])
		var stats: Dictionary = Copies.WorldMetadata.read_stats(world)
		stats.version_creation = made[index]
		stats.version_ouverture = played[index]
		Copies.WorldMetadata.write_stats(world, stats)
	# Rangés aussi : un sous-dossier, et un monde dans « Versions sécurisées ».
	var shelves: RefCounted = load("res://scripts/world/world_shelves.gd").new(catalog)
	shelves.create_folder("default", "En famille")
	shelves.put_in_folder(ids[4], "En famille")
	shelves.move_world(ids[2], "versions")
	var souvenirs := Instances.create_folder("", "Souvenirs")
	var first := Instances.create(souvenirs, "Mes débuts", "0.0.9.8")
	var older := Instances.create_folder(souvenirs, "Très vieux")
	var oldest := Instances.create(older, "Première version", "0.0.2.10")
	var essais := Instances.create("", "Essais", "0.1.2.6")
	# Le nom le plus long, dans la version de ce programme ; et un dossier d'avant la 0.1.3.5, avec le numéro dans son nom.
	var family := Instances.create("", "Mondes de la famille et des amis", Launcher.current_version())
	var test := Instances.root.path_join("Test - 0.1.3.4")
	DirAccess.rename_absolute(Instances.create("", "Test", "0.1.3.4"), test)
	Instances._write(test.path_join(Instances.NOTE), {"version": "0.1.3.4", "rangement": 1})
	for step: Array in [[ids[3], family], [ids[4], family], [ids[5], family], [ids[0], test]]:
		Copies.send(Instances.index_of(""), step[0], Instances.index_of(step[1]), Instances.version_of(step[1]))
	for step: Array in [[ids[0], first, "0.0.9.8"], [ids[1], first, "0.0.9.8"], [ids[2], oldest, "0.0.2.10"]]:
		Copies.send(Instances.index_of(""), step[0], Instances.index_of(step[1]), step[2])
	# « Mon jeu », ses anciens mondes déjà refusés : sa question a ses propres captures (capture_launcher_mon_jeu.gd).
	var mine := Instances.make_default()
	Instances.choose(mine)
	Instances.answer_old_worlds("plus_tard")
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	if args.size() > 1:
		screen.settings.values.text_px = float(args[1])
	await take(screen, "dark")
	for mode: String in ([args[2]] if args.size() > 2 else ["dark", "light"]):
		var suffix := "_clair" if mode == "light" else "_sombre"
		screen.settings.values.theme_mode = mode
		screen.open("start")
		await shot("1_depart" + suffix)
		screen.open_options("start")
		await shot("1b_parametres_bureau" + suffix)
		screen.open("crash")
		await shot("1c_plantage" + suffix)
		screen.open("launcher")
		screen.launcher_page.show_tab("play")
		await shot("1d_launcher" + suffix)
		screen.open("instances")
		# Un dossier replié : les quatre instances du dessus tiennent à l'écran.
		fold(older)
		await counted()
		await shot("2_instances" + suffix)
		page.toggle(older)
		page.copy_all()
		await shot("16_tout_copier" + suffix)
		page.questions.close()
		page.rows[souvenirs].row.pressed.emit()
		page.rows[souvenirs].row.pressed.emit()
		await shot("2b_dossier_choisi" + suffix)
		page.new_folder(souvenirs)
		await shot("3_nouveau_dossier" + suffix)
		page.questions.close()
		page.new_instance()
		await shot("4_choisir_version" + suffix)
		screen.launcher_page.play_version("0.0.9.32")
		page.questions.rows.find_children("*", "Button", true, false).back().button_pressed = true
		var press := func(start: String) -> void:
			var button: Button = page.questions.rows.find_children("*", "Button", true, false).filter(func(each: Button) -> bool: return each.text.begins_with(start) and not each.is_queued_for_deletion())[0]
			button.button_pressed = true
			button.pressed.emit()
		press.call("Mes débuts")
		await shot("5_nouvelle_instance" + suffix)
		press.call(Instances.MAIN)
		press.call("Grande forêt")
		await shot("5b_mondes_ranges" + suffix)
		press.call("Par défaut › En famille")
		await shot("5c_dossier_de_mondes" + suffix)
		page.questions.settings_button.pressed.emit()
		await shot("5e_reglages_de" + suffix)
		# Une longue liste : le code couleur reste visible.
		var many: Array = Copies.worlds_of(Instances.index_of(""))
		for index in range(40):
			many.append(many[index % 6].merged({"id": "long-%d" % index, "name": "Monde %d" % index}, true))
		page.questions.ask_copy_to("Mondes de « Mon jeu »", many, [{"path": "", "name": "Essais", "version": "0.0.9.32"}], func(_to: String, _ids: Array) -> void: pass)
		await shot("5d_longue_liste" + suffix)
		page.questions.close()
		page.edit(first)
		page.questions.place_button.pressed.emit()
		await shot("6_renommer_ranger" + suffix)
		page.questions.close()
		page.copy_worlds("")
		await shot("7_copier_mondes" + suffix)
		page.questions.close()
		page.remove(first)
		await shot("8_poubelle" + suffix)
		page.questions.close()
		# Le launcher des anciennes versions du jeu.
		await enter("", mode)
		screen.open("launcher")
		screen.launcher_page.show_tab("play")
		while screen.launcher_page.busy():
			await process_frame
		await shot("9_launcher_anciennes" + suffix)
		screen.launcher_page._ask_mine(Launcher.current_version())
		await shot("9b_nouvelle_version" + suffix)
		screen.launcher_page.worlds.close()
		var seen: Dictionary = screen.launcher_page._look_at_worlds("0.0.9.8") if screen.launcher_page.copies() != null else {}
		screen.launcher_page._ask_danger("0.0.9.8", seen)
		await shot("9c_zone_dangereuse" + suffix)
		screen.launcher_page.worlds.close()
		page.highlight(oldest)
		page.enter(first)
		page.highlight(oldest)
		await shot("11_entree" + suffix)
		page.remove(first)
		await shot("12_dedans" + suffix)
		page.questions.close()
		screen.open("start")
		await shot("10_depart_instance" + suffix)
		# Le launcher d'une instance (la fusée) : ancienne, sa case est déjà cochée ; récente, la cocher prévient d'abord.
		screen.open("instances")
		page.open_launcher(essais)
		await take(screen, mode)
		screen.launcher_page.show_tab("play")
		await shot("14_launcher_instance_ancienne" + suffix)
		await enter(family, mode)
		fold(older)
		await counted()
		await shot("2c_tu_es_ici" + suffix)
		page.open_launcher(family)
		await take(screen, mode)
		screen.launcher_page.show_tab("play")
		await shot("14b_launcher_instance" + suffix)
		screen.launcher_page.show_tab("add")
		await shot("14c_launcher_ajouter" + suffix)
		screen.launcher_page.old_box.button_pressed = true
		await shot("15_anciennes_versions" + suffix)
		screen.launcher_page.worlds.close()
		await enter(mine, mode)
		# La même instance ouverte dans une autre fenêtre ; et des mondes dont la copie s'est arrêtée en route.
		var held := family.path_join("launcher/ouverte-1.txt")
		FileAccess.open(held, FileAccess.WRITE).close()
		var window := FileAccess.open(held, FileAccess.READ)
		Instances.note_copying(essais, true)
		screen.open("instances")
		fold(older)
		await counted()
		page.enter(family)
		await shot("17_deux_fenetres" + suffix)
		window = null
		Instances.note_copying(essais, false)
		screen.ask("home")
		for name: String in ["home", "worlds", "settings", "create"]:
			screen.app.show_page(name)
			await shot("13_jeu_%s" % name + suffix)
		screen.app.leave_to_desk()
	# Le monde se lit peut-être encore sur un autre fil : fermer au milieu donne des erreurs.
	if ResourceLoader.load_threaded_get_status("res://scenes/world.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get("res://scenes/world.tscn")
	root.remove_child(screen)
	screen.free()
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()
