extends SceneTree
# 0.1.2.1 (#424) : Paramètres : la colonne normale, puis chaque sous-menu demandé (tous par défaut), sans ouvrir de monde.
# Fenêtre hors écran, sans clavier ni souris (jamais capturée), réglages d'essai :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_parametres.gd -- <dossier> [taille du texte] [thème] [dossiers des Paramètres, séparés par des virgules] [réponse de Windows pour le thème « auto » : dark ou light]
# Rendu du Web : ajouter --rendering-method gl_compatibility.
const Essais = preload("res://tools/essais.gd")

var trial_name := "capture-parametres-%d" % OS.get_process_id()

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	call_deferred("_run")

func shot(folder: String, name: String) -> void:
	for index in range(8):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else Essais.captures()
	var trial := Essais.dossier(trial_name)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	if args.size() > 1:
		app.settings.values.text_px = float(args[1])
	if args.size() > 2:
		app.settings.values.theme_mode = args[2]
	if args.size() > 4:
		load("res://scripts/menus/look.gd").pretend(args[4])
	app.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	app.show_page("settings")
	await shot(folder, "parametres")
	var sections: Array = Array(args[3].split(",")) if args.size() > 3 else app.settings_sections.keys()
	for section: String in sections:
		app.show_settings_section(section)
		for page_name: String in app.settings_pages.get(section, {"": null}):
			if not page_name.is_empty():
				app.show_settings_page(page_name)
			await shot(folder, "parametres_%s_%s" % [section, page_name.to_lower().replace(" ", "_")])
			# Une page plus haute que la fenêtre : son bas aussi.
			var bar: VScrollBar = app.settings_scroll.get_v_scroll_bar()
			if bar.max_value > bar.page + 1.0:
				app.settings_scroll.scroll_vertical = int(bar.max_value)
				await shot(folder, "parametres_%s_%s_bas" % [section, page_name.to_lower().replace(" ", "_")])
	app.queue_free()
	await process_frame
	Essais.effacer(trial_name)
	quit()
