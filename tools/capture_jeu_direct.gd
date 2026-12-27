extends SceneTree
# 0.1.3.9 (#237) : le jeu sur Windows, à part d'OrbMeka Bureau : l'accueil qui le propose, qui le télécharge, puis avec son seul bouton ; la pause, « Quitter » qui
# finit son travail, un enregistrement raté, et le réglage. Sombre puis clair, dans un faux APPDATA. Fenêtre hors écran, sans clavier ni souris :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_jeu_direct.gd -- <dossier> <texte>
# Texte : la taille du texte en px (13 par défaut). Sans dossier : res://.godot/essais/captures/.
const Essais = preload("res://tools/essais.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const GameDoor = preload("res://scripts/launcher/game_door.gd")
const TRIAL := "capture-jeu-direct"

var folder := ""
var app: Control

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

func wait_for(done: Callable, most := 90000) -> void:
	var start := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - start < most:
		await process_frame

func shot(name: String) -> void:
	await frames(12)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(folder)
	await frames(2)
	root.size = Vector2i(1280, 720)
	var real := OS.get_environment("APPDATA")
	var trial := ProjectSettings.globalize_path(Essais.dossier(TRIAL))
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	Instances.common = trial.path_join(Instances.TAIL)
	DirAccess.make_dir_recursive_absolute(Instances.common)
	Desk.forced = false
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	if args.size() > 1:
		app.settings.values.text_px = float(args[1])
	app.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	root.add_child(app)
	current_scene = app
	app.leaving.close = func() -> void: pass
	await wait_for(func() -> bool: return app.showcase.build_queue.is_empty() and not app.showcase.runners.is_empty())
	var versions := Versions.new()
	app.desk_offer.versions = versions
	versions.ask = func(url: String) -> Dictionary:
		var asset := {"name": "OrbMeka-Bureau-0.1.zip", "size": 42781901, "digest": "sha256:0", "browser_download_url": Versions.FROM + "v1/OrbMeka-Bureau-0.1.zip"}
		return {"code": 200, "body": JSON.stringify([{"tag_name": "v1", "assets": [asset]}] if url.ends_with("page=1") else []).to_utf8_buffer()}
	versions.fetch = func(_version: String, _to: String) -> bool:
		versions.total = 42781901
		while not versions.cancelled:
			versions.got = mini(versions.got + 350000, 17500000)
			OS.delay_msec(60)
		return false
	for mode: String in ["dark", "light"]:
		var suffix: String = {"dark": "sombre", "light": "clair"}[mode]
		app.settings.values.theme_mode = mode
		app.apply_appearance()
		app.show_page("worlds")
		app.desk_offer._show("offer")
		app.show_page("home")
		await shot("1-accueil-proposition-" + suffix)
		app.desk_offer.download()
		await wait_for(func() -> bool: return versions.got > 16000000)
		await shot("2-telechargement-" + suffix)
		app.desk_offer.stop()
		await wait_for(func() -> bool: return not app.desk_offer.busy())
		app.desk_offer._show("")
		app.play_button.grab_focus()
		await shot("3-accueil-ensuite-" + suffix)
		app.show_page("worlds")
		Instances.news = "« Mon jeu » est maintenant dans la version du jeu 0.1.3.9."
		app.show_page("home")
		await shot("4-accueil-phrase-" + suffix)
		app.show_page("settings")
		app.show_settings_section("general")
		app.show_settings_page("OrbMeka Bureau")
		await shot("5-reglage-" + suffix)
		app.show_page("home")
	app.show_page("create")
	app.name_field.text = "Vallée"
	app.seed_field.text = "73"
	app.create_named_world()
	await wait_for(func() -> bool: return is_instance_valid(app.active_world) and app.page == "playing")
	await frames(120)
	app.pause_game()
	for mode: String in ["dark", "light"]:
		var suffix: String = {"dark": "sombre", "light": "clair"}[mode]
		app.settings.values.theme_mode = mode
		app.apply_appearance()
		app.show_page("pause")
		await shot("6-pause-" + suffix)
		app.quit_game()
		# Figé là : le monde ne s'enregistre pas pendant la photo.
		app.leaving.set_process(false)
		app.leaving.questions.show_work("Je finis %s, puis je me ferme tout seul." % app.leaving.of(app.leaving.SAVING), "Tu peux faire autre chose en attendant.")
		await shot("7-quitter-attend-" + suffix)
		app.active_world.save_error = "Sauvegarde impossible : regarde s'il reste de la place sur le disque."
		app.leaving.fail()
		await shot("8-quitter-rate-" + suffix)
		app.active_world.save_error = ""
		app.leaving.questions.close()
		app.leaving.set_process(true)
	paused = false
	root.remove_child(app)
	app.queue_free()
	await frames(3)
	Desk.forced = null
	Instances.common = ""
	OS.set_environment("APPDATA", real)
	Essais.effacer(TRIAL)
	quit()
