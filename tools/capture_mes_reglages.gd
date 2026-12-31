extends SceneTree
# 0.1.4.1 (#460) : la page « Qui joue ? » (scripts/menus/people_page.gd), en sombre puis en clair, ses questions, et le très grand texte. Fenêtre hors écran, sans clavier ni souris ;
# données d'essai, rien du joueur, sans Internet :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_mes_reglages.gd -- <dossier>
# Ensuite « accueil » : le vrai accueil du jeu, avec le nom de qui joue, sombre puis clair, et le temps d'attente en changeant de personne (ajouter --audio-driver Dummy : il a de
# la musique).
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const People = preload("res://scripts/menus/people.gd")
const PeoplePage = preload("res://scripts/menus/people_page.gd")

var folder := ""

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
	for index in range(30):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var trial_name := "cmr-%d" % OS.get_process_id()
	var trial := ProjectSettings.globalize_path(Essais.dossier(trial_name))
	if "accueil" in args:
		await _home(trial)
		Essais.effacer(trial_name)
		quit()
		return
	Instances.common = trial.path_join(Instances.TAIL)
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	# Le dossier du projet allonge les adresses d'ici.
	People.deepest = 400
	var settings := Instances.data_of(Instances.create("", "Essai", "0.1.4.1", Instances.FRESH), true).path_join("parametres")
	Folders.write(settings.path_join("personnage/apparence-du-personnage.json"), {"character": "boy14", "skin": "light"})
	People.rename(settings, "", "Sami")
	var hers := ""
	for one: Array in [["Léa", "girl9", "brown"], ["Papa", "man", "dark"], ["Mamie", "cat", "light"]]:
		var id := People.create(settings, one[0])
		Folders.write(People.folder_of(settings, id).path_join("personnage/apparence-du-personnage.json"), {"character": one[1], "skin": one[2]})
		if hers.is_empty():
			hers = id
	People.choose(settings, hers)
	for mode: String in ["dark", "light"]:
		var suffix := "-clair" if mode == "light" else "-sombre"
		var page: Control = PeoplePage.new()
		page.settings = settings
		root.add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.use_theme(LauncherTheme.build(1.0, mode), mode)
		page.open()
		page.focus_first()
		await shot("mes-reglages" + suffix)
		page.ask_new()
		await shot("mes-reglages-nouvelle" + suffix)
		page.questions.close()
		page.ask_remove(People.all(settings)[1])
		await shot("mes-reglages-supprimer" + suffix)
		page.questions.close()
		page.use_theme(LauncherTheme.build(2.0, mode), mode)
		page.open()
		await shot("mes-reglages-grand-texte" + suffix)
		DisplayServer.window_set_size(Vector2i(800, 450))
		await shot("mes-reglages-petite-fenetre" + suffix)
		DisplayServer.window_set_size(Vector2i(1280, 720))
		root.remove_child(page)
		page.free()
	Essais.effacer(trial_name)
	quit()

func _wait_home() -> void:
	while true:
		await process_frame
		var screen := root.get_node_or_null("StartScreen")
		if screen != null and is_instance_valid(screen.app) and not screen.layer.visible and screen.app.page == "home" and not screen.app.passing:
			return

func _home(trial: String) -> void:
	var real := OS.get_environment("APPDATA")
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	if not (OS.get_user_data_dir().replace("\\", "/") + "/").begins_with(trial + "/"):
		push_error("Les données ne sont pas dans le dossier d'essai : rien n'est fait.")
		OS.set_environment("APPDATA", real)
		return
	load("res://scripts/diagnostic/crash_sign.gd").forced = false
	load("res://scripts/launcher/desk.gd").forced = false
	People.deepest = 400
	Instances.begin()
	var settings := Instances.here.path_join("parametres")
	Folders.write(settings.path_join("video/affichage-et-qualite.json"), {"theme_mode": "light", "text_px": 13.0})
	Folders.write(settings.path_join("personnage/apparence-du-personnage.json"), {"character": "boy14", "skin": "light"})
	People.rename(settings, "", "Sami")
	var hers := People.create(settings, "Léa")
	Folders.write(People.folder_of(settings, hers).path_join("video/affichage-et-qualite.json"), {"theme_mode": "dark", "text_px": 13.0})
	Folders.write(People.folder_of(settings, hers).path_join("personnage/apparence-du-personnage.json"), {"character": "girl9", "skin": "brown"})
	People.choose(settings, hers)
	root.add_child(load("res://scenes/start.tscn").instantiate())
	var waits := []
	for turn in range(6):
		await _wait_home()
		if turn > 0:
			waits.append(Time.get_ticks_msec() - waits.pop_back())
		var game: Control = root.get_node("StartScreen").app
		if turn < 2:
			# Le petit monde derrière finit de se construire.
			await create_timer(8.0).timeout
			await shot("accueil-personne" + ("-sombre" if turn == 0 else "-clair"))
			if turn == 0:
				game.people_button.pressed.emit()
				await shot("accueil-qui-joue-sombre")
				game.people_page.left.emit()
		if turn == 5:
			break
		await create_timer(1.0).timeout
		game.people_button.pressed.emit()
		await process_frame
		waits.append(Time.get_ticks_msec())
		game.people_page.tiles["" if turn % 2 == 0 else hers].tile.pressed.emit()
		if turn == 0:
			for index in range(3):
				await process_frame
			root.get_texture().get_image().save_png(folder.path_join("accueil-changement.png"))
	print("MESURE: %s ms, du clic à l'accueil de l'autre" % [waits])
	root.get_node("StartScreen").free()
	Instances._stay_in("")
	OS.set_environment("APPDATA", real)
