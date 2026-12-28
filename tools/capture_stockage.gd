extends SceneTree
# 0.1.3.10 (#458, #483) : la page « Stockage » (storage_page.gd) seule, avec ses listes et ses questions, puis « Tout sauvegarder » dans le launcher (où ranger le zip, en
# cours, fait, raté) ; en sombre puis en clair. Fenêtre hors écran, sans clavier ni souris ; données d'essai, rien du joueur :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_stockage.gd -- <dossier> [taille du texte] [stockage ou sauvegarde seulement]
const Essais = preload("res://tools/essais.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const Zip = preload("res://scripts/launcher/zip_backup.gd")
const Storage = preload("res://scripts/launcher/storage.gd")
const Page = preload("res://scripts/launcher/storage_page.gd")
# Rien n'existe ici : les questions s'ouvrent sans rien regarder d'abord.
class Shown extends "res://scripts/launcher/storage_page.gd":
	func _first(_key: String, _check: Callable, then: Callable) -> void:
		then.call()

const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
# Comme start_screen.gd.
const TOP := 66

var folder := ""
var trial := ""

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

func put(path: String, size: int) -> void:
	if Essais.dedans(path, trial):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var bytes := PackedByteArray()
		bytes.resize(size)
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(bytes)

func _run() -> void:
	Desk.forced = true
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var real := OS.get_environment("APPDATA")
	var trial_name := "capture-stockage-%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	Zip.home = trial.path_join("Utilisateur")
	DirAccess.make_dir_recursive_absolute(Zip.home)
	Backup.calm = 0.0
	var only: String = args[2] if args.size() > 2 else ""
	var size := float(args[1]) if args.size() > 1 else 20.0
	if only != "sauvegarde":
		await _storage(size / 20.0)
	if only != "stockage":
		await _saving(size)
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	quit()

# Remplie comme chez un joueur, sans toucher au disque.
func _storage(text_scale: float) -> void:
	Instances.common = trial.path_join("a/OrbMeka")
	Instances.root = trial.path_join("a").path_join(Instances.FOLDER)
	Zip.set_place(Zip.proposed())
	for day in range(1, 13):
		var name := "OrbMeka 2026-12-%02d 18h30 - version 0.1.3.9.zip" % day
		put(Zip.place().path_join(name), day)
		Zip._keep({Zip.MADE_KEY: Zip._ours().merged({name: day})})
	var data: Dictionary = Page.example()
	data.saves.insert(1, {"path": "exemple/ancien", "date": "2026-12-26T21:12:00", "version": "0.1.3.7", "size": 47 * 1048576, "auto": false, "folder": true})
	data.aside = 3 * 1048576
	data.autos = 12
	data.parts[Storage.SAVES] = 108 * 1048576
	for mode: String in ["dark", "light"]:
		var suffix := "_clair" if mode == "light" else "_sombre"
		var theme := LauncherTheme.build(text_scale, mode)
		var back := ColorRect.new()
		back.color = LauncherTheme.palette(mode).screen
		root.add_child(back)
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var page: Control = Shown.new()
		page.examples = data
		back.add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.offset_top = TOP
		page.use_theme(theme, mode)
		page.open()
		await shot("1_stockage" + suffix)
		# Chaque liste dépliée, le bas de la page montré.
		var here := "exemple/Mon jeu"
		for each: Array in [[Storage.VERSIONS, "versions"], [Storage.WORLDS, "mondes"], [Storage.COPIES, "copies"], [Storage.INSTANCES, "instances"], [Storage.BIN, "poubelle"]]:
			page.opened = {"versions|": true, "worlds|exemple/Exemple": true, "versions|" + here: true, "worlds|": true, "worlds|" + here: true, "instances|" + here: true, "copies|" + here: true,
				"copies|%s|exemple/mondes/En famille/Vallée du lac" % here: true, "trash||monde": true}
			page.choose(each[0])
			await shot("2_%s%s" % [each[1], suffix])
			page.scroll.scroll_vertical = 330
			await shot("2_%s_suite%s" % [each[1], suffix])
			page.scroll.scroll_vertical = 0
		page.choose(Storage.VERSIONS)
		page.scroll.scroll_vertical = 330
		page.ask_version(data.places[1], data.places[1]["items"].versions[0], false)
		await shot("3_supprimer_ici" + suffix)
		page.back()
		page.ask_version(data.places[1], data.places[1]["items"].versions[0], true)
		await shot("3_supprimer_de_partout" + suffix)
		page.back()
		page.ask_copies(data.places[1], data.places[1]["items"].copies[0], data.places[1]["items"].copies[0].copies)
		await shot("3_supprimer_des_copies" + suffix)
		page.back()
		page.ask_world(data.places[1], data.places[1]["items"].worlds[0])
		await shot("3_supprimer_un_monde" + suffix)
		page.back()
		page.ask_instance(data.places[2])
		await shot("3_supprimer_une_instance" + suffix)
		page.back()
		page._refuse("worlds|%s|exemple/mondes/Petite cabane" % here, Storage.PLAYING % "Mon jeu")
		page.choose(Storage.WORLDS)
		await shot("4_refus" + suffix)
		page.thrown = [{"id": "1", "size": 126 * 1048576}]
		page.leave(func() -> void: pass)
		await shot("4_en_quittant" + suffix)
		page.back()
		page.choose(Storage.SAVES)
		await shot("5_sauvegardes" + suffix)
		page.ask_cache()
		await shot("5_vider_le_cache" + suffix)
		page.back()
		page.ask_remove(data.saves[1])
		await shot("6_supprimer_une_sauvegarde" + suffix)
		page.back()
		page.examples = data.merged({"total": int(5.2 * Storage.GIGA), "missing": "E:/Sauvegardes OrbMeka"}, true)
		page.scroll.scroll_vertical = 0
		page.open()
		await shot("7_plus_de_3_go" + suffix)
		back.free()

# Les vrais écrans du launcher, dans l'ordre où le joueur les voit.
func _saving(text_px: float) -> void:
	Instances.common = ""
	Instances.root = ""
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	screen.set_process(false)
	screen.settings.values.text_px = text_px
	screen.open("launcher")
	var page: Control = screen.launcher_page
	var free := func() -> void:
		while screen.launcher_page == null or screen.launcher_page.busy():
			await process_frame
	await free.call()
	page = screen.launcher_page
	for number in range(40):
		put(Instances.data_of(Instances.chosen).path_join("parametres/essai_%d.bin" % number), 200000 + number)
	for mode: String in ["dark", "light"]:
		var suffix := "_clair" if mode == "light" else "_sombre"
		screen.settings.values.theme_mode = mode
		screen.open("start")
		screen.open("launcher")
		await free.call()
		Zip._keep({Zip.PLACE_KEY: ""})
		page.back_up()
		await shot("1_ou_ranger" + suffix)
		page.worlds.close()
		print("ENDROIT : ", Zip.set_place(Zip.proposed()))
		# Le zip attend un moment au milieu, le temps de l'image.
		var turns := [0]
		Backup.free_space = func() -> int:
			turns[0] += 1
			if turns[0] == 2:
				OS.delay_msec(2500)
			return 1 << 40
		page.back_up()
		while turns[0] < 2:
			await process_frame
		await shot("2_en_cours" + suffix)
		await free.call()
		await shot("3_tout_est_sauvegarde" + suffix)
		page.worlds.close()
		Backup.free_space = func() -> int: return 1048576
		page.back_up()
		await free.call()
		await shot("4_rate" + suffix)
		page.worlds.close()
		Backup.free_space = Callable()
		page.show_sign("0.1.3.5")
		await free.call()
		await shot("5_panneau" + suffix)
		page.worlds.close()
	root.remove_child(screen)
	screen.free()
	Instances.choose("")
