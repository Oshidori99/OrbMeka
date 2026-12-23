extends SceneTree
# 0.1.1.1 (#417) : l'accueil du jeu, menu affiché : le décor de la série (« 0.1 » en pierre, textes, frise) au milieu et aux
# deux bouts du tour de tête de la caméra, puis l'image fixe des petits PC. Fenêtre hors écran, sans clavier ni souris (jamais capturée), réglages d'essai :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_accueil.gd -- <dossier> <préfixe> <taille> <texte>
# Taille : rien (1280 × 720), 1080, petit, large (21:9), haut (16:10) ou carre (4:3). Puis la taille du texte en px (13 par défaut).
# Rendu du Web : ajouter --rendering-method gl_compatibility. Sans dossier : res://.godot/essais/captures/.
const Essais = preload("res://tools/essais.gd")

const SIZES := {"1080": Vector2i(1920, 1080), "petit": Vector2i(960, 540), "large": Vector2i(1720, 720), "haut": Vector2i(1280, 800), "carre": Vector2i(1024, 768)}

var folder := ""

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

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	var prefix: String = args[1] if args.size() > 1 else "accueil"
	# La taille demandée, une fois la fenêtre sans bord.
	await frames(2)
	root.size = SIZES.get(args[2] if args.size() > 2 else "", Vector2i(1280, 720))
	var trial := Essais.dossier("capture-accueil")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	if args.size() > 3:
		app.settings.values.text_px = float(args[3])
	app.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	root.add_child(app)
	current_scene = app
	var start := Time.get_ticks_msec()
	while (not app.showcase.build_queue.is_empty() or app.showcase.runners.is_empty()) and Time.get_ticks_msec() - start < 90_000:
		await process_frame
	print("CONSTRUIT en %d ms, étapes lentes %s" % [Time.get_ticks_msec() - start, app.showcase.slow_steps])
	# Milieu du tour de tête, puis les deux bouts (sin = 0, 1, -1).
	var turn: float = TAU / app.showcase.PAN_SPEED
	for view in [["milieu", 0.0], ["gauche", 0.25], ["droite", 0.75]]:
		app.showcase.elapsed = turn * float(view[1])
		await frames(30)
		root.get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [prefix, view[0]]))
		print("CAPTURE ", prefix, "_", view[0], " ", root.size)
	# L'image fixe des petits PC (app.gd freeze_home).
	app.showcase.elapsed = 0.0
	await frames(5)
	app.freeze_home()
	await frames(10)
	root.get_texture().get_image().save_png(folder.path_join(prefix + "_fige.png"))
	print("CAPTURE ", prefix, "_fige")
	app.queue_free()
	await frames(3)
	Essais.effacer("capture-accueil")
	quit()
