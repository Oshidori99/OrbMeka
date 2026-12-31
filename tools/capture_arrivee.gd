extends SceneTree
# 0.1.4.1 (#373, #408) : la barre de chargement (sombre, puis clair), l'arrivée juste après elle, puis le même endroit quand tout est là. AVEC fenêtre, hors de l'écran :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --audio-driver Dummy --script res://tools/capture_arrivee.gd -- <dossier des images>
# Variables : GRAINE, QUALITE (défaut balanced), REGARD (degrés, défaut 0), HAUTEUR (m au-dessus du sol, défaut 0), NOM (début du nom des images), SUITE (1 : aussi chaque demi-seconde).
const Generation = preload("res://scripts/terrain/world_generation.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Essais = preload("res://tools/essais.gd")

var out := ""
# Enregistrées à la fin : écrire une image prend plus de temps que la dessiner.
var kept := {}

func _initialize() -> void:
	process_frame.connect(func() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run")

func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return fallback if value.is_empty() else value

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	kept[name] = root.get_texture().get_image()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://.godot/essais/captures")
	DirAccess.make_dir_recursive_absolute(out)
	var folder := Essais.dossier("capture-arrivee")
	SmoothTerrain.plan_folder = folder.path_join("plans") + "/"
	DirAccess.make_dir_recursive_absolute(SmoothTerrain.plan_folder)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = UserSettings.new(folder.path_join("essai.json"))
	app.settings.quality_hint_done = true
	app.catalog = load("res://scripts/world/world_catalog.gd").new(folder.path_join("essai.json.worlds"))
	var quality := _env("QUALITE", "balanced")
	app.settings.values.merge(UserSettings.preset_values(quality, false), true)
	app.settings.values.quality = quality
	root.add_child(app)
	for wait in range(40):
		await process_frame
	while not app.world_ready():
		await process_frame
	var item: Dictionary = app.catalog.create_world("Vallée du matin", _env("GRAINE", "3463503054"), "default", false, Generation.defaults())
	app.catalog.set_game_mode(item.id, "creative")
	for mode: String in ["dark", "light"]:
		app.settings.values.theme_mode = mode
		app.apply_appearance()
		for wait in range(20):
			await process_frame
		app.open_world_loading(item.id)
		var shot := false
		while app.page != "playing":
			await process_frame
			if not shot and app.loading_bar.value > (40.0 if mode == "dark" else 71.0):
				shot = true
				await _shot("barre-sombre" if mode == "dark" else "barre-clair")
		if mode == "dark":
			await _arrival(app)
		app.return_to_worlds()
		for wait in range(20):
			await process_frame
	for name: String in kept:
		kept[name].save_png(out.path_join("%s%s.png" % [_env("NOM", ""), name]))
		print("IMAGE ", name)
	Essais.effacer("capture-arrivee")
	quit(0)

func _all_there(world: Node3D) -> bool:
	return world.terrain_queue.is_empty() and world.tree_queue.is_empty() and world.detail_queue.is_empty() and world.far_queue.is_empty() and world.get("arrival") == null

func _arrival(app: Control) -> void:
	var world: Node3D = app.active_world
	var player: Node3D = world.player
	player.rotation.y += deg_to_rad(float(_env("REGARD", "0")))
	player.position.y += float(_env("HAUTEUR", "0"))
	if float(_env("HAUTEUR", "0")) > 0.0:
		player.flying = true
	Engine.max_fps = 60
	await process_frame
	await _shot("arrivee-brume")
	var start := Time.get_ticks_msec()
	var next := 500
	while (_env("SUITE", "0") == "1" and next <= 5000 or not _all_there(world)) and Time.get_ticks_msec() - start < 60000:
		await process_frame
		if _env("SUITE", "0") == "1" and Time.get_ticks_msec() - start > next and next <= 5000:
			await _shot("suite-%04d" % next)
			next += 500
	for wait in range(60):
		await process_frame
	await _shot("arrivee-tout-construit")
