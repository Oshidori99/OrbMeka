extends SceneTree
# 0.1.1.3 (#289) : le monde de test vu d'en haut, coin par coin, au bord et dans la grotte. Sans dossier donné, les images vont
# dans res://.godot/essais/captures/. Fenêtre hors écran, sans clavier ni souris :
#   & '<Godot>' --path . --position 20000,20000 --resolution 960x540 --script res://tools/capture_monde_test.gd -- [dossier] [heure en minutes]
# (rendu du Web : ajouter --rendering-method gl_compatibility avant --script)
const Essais = preload("res://tools/essais.gd")
const TestTerrain = preload("res://scripts/terrain/test_terrain.gd")
var w: Node3D
var camera: Camera3D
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

func shot(name: String, from: Vector3, to: Vector3) -> void:
	w.player.position = Vector3(clampf(from.x, -29.0, 29.0), from.y, clampf(from.z, -29.0, 29.0))
	camera.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.FORWARD)
	for index in range(45):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	w = load("res://scenes/world.tscn").instantiate()
	w.generation_options = TestTerrain.options()
	w.terrain_seed = TestTerrain.SEED
	w.world_name = "Monde de test"
	w.load_distance = 8
	w.far_distance = 24
	root.add_child(w)
	w.player.set_physics_process(false)
	w.finish_terrain()
	w.day_time = float(args[1]) if args.size() > 1 else 660.0
	w._update_day(0.0)
	w._set_hud_visible(false)
	camera = Camera3D.new()
	camera.far = 500.0
	root.add_child(camera)
	camera.make_current()
	for index in range(120):
		await process_frame
	await shot("1_dessus", Vector3(0, 52, 0.1), Vector3.ZERO)
	await shot("2_arrivee", Vector3(0.5, 1.7, 0.5), Vector3(0.5, 1.2, -12.0))
	await shot("3_bois", Vector3(-1.0, 9.0, -8.0), Vector3(-18.0, 1.0, -21.0))
	await shot("4_colline", Vector3(2.0, 7.0, -6.0), Vector3(18.0, 1.0, -18.0))
	await shot("5_matieres", Vector3(1.0, 9.0, 12.0), Vector3(1.0, 0.0, 20.0))
	await shot("6_etang", Vector3(-7.0, 6.0, 9.0), Vector3(-19.0, 0.0, 19.0))
	await shot("7_pins", Vector3(8.0, 5.0, 10.0), Vector3(21.0, 1.0, 20.0))
	await shot("8_rochers", Vector3(-17.0, 6.0, 9.0), Vector3(-20.0, 0.0, -3.0))
	await shot("9_cailloux", Vector3(17.5, 4.0, 7.5), Vector3(19.0, 0.0, 0.0))
	await shot("10_bord", Vector3(29.5, 1.7, 3.0), Vector3(40.0, 1.0, 10.0))
	await shot("11_coin", Vector3(-29.0, 2.5, 29.0), Vector3(-45.0, -2.0, 45.0))
	var entry := TestTerrain.CAVE_CENTER + Vector2.from_angle(TestTerrain.CAVE_FROM) * TestTerrain.CAVE_TURN
	var ground: float = w.terrain.height_at(entry.x, entry.y)
	var before := TestTerrain.CAVE_CENTER + Vector2.from_angle(TestTerrain.CAVE_FROM - 0.7) * (TestTerrain.CAVE_TURN + 1.0)
	await shot("12_grotte_entree", Vector3(before.x, ground + 3.5, before.y), Vector3(entry.x, ground - 1.0, entry.y))
	await shot("13_dehors", Vector3(60.0, 25.0, 60.0), Vector3(0.0, -2.0, 0.0))
	quit(0)
