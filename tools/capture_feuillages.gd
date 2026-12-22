extends SceneTree
# 0.0.9.41 (#393) : les arbres au loin en marchant, avec les réglages « Magnifique » : une image par pas, et la part de
# l'image noircie par l'occlusion à l'écran (taches dans les feuillages). Fenêtre hors écran :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_feuillages.gd -- <dossier> <graine> <x> <z> <heure en minutes> <cap en degrés> [pas]
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const WorldBasics = preload("res://scripts/world/world_basics.gd")
const Inventory = preload("res://scripts/items/inventory.gd")

var w: Node3D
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

func shot(name: String) -> void:
	await frames(6)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func stand(x: float, z: float) -> void:
	w.player.global_position = Vector3(x, w.terrain.height_at(x, z) + 0.05, z)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(folder)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var x := float(args[2])
	var z := float(args[3])
	var heading := deg_to_rad(float(args[5]))
	var steps := int(args[6]) if args.size() > 6 else 6
	root.msaa_3d = Viewport.MSAA_4X
	WorldBasics.apply_shadow_atlas(8192)
	w = load("res://scenes/world.tscn").instantiate()
	w.terrain_seed = int(args[1])
	w.generation_options = Generation.defaults()
	w.save_folder = "res://.godot/essais/monde-feuillages"
	w.shadow_quality = "very_far"
	w.underground_shade = "soft_shadows"
	w.grass_density = "high"
	w.grass_distance = 48.0
	w.load_distance = 13
	w.far_distance = 30
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)
	w.set_game_mode(Inventory.CREATIVE)
	stand(x, z)
	w.player.rotation.y = heading
	w.player.camera.rotation.x = -0.05
	w.day_time = float(args[4])
	var until := Time.get_ticks_msec() + 22000
	while Time.get_ticks_msec() < until:
		await process_frame
	w.finish_terrain()
	w._update_day(0.0)
	var forward := Vector3(-sin(heading), 0.0, -cos(heading))
	# À chaque pas : avec et sans l'occlusion ; part de l'image nettement noircie par elle (moins de 60 % de la lumière).
	var total := 0.0
	for index in range(steps):
		stand(x + forward.x * index, z + forward.z * index)
		w.day_time = float(args[4])
		await shot("pas_%02d" % index)
		var with_it := small_view()
		w.environment.ssao_enabled = false
		await frames(4)
		var share := darkened(with_it, small_view())
		w._apply_screen_occlusion()
		total += share
		print("TACHES pas %d : %.2f %%" % [index, share * 100.0])
	print("TACHES moyenne : %.2f %%" % (total / steps * 100.0))
	quit(0)

func small_view() -> Image:
	var image := root.get_texture().get_image()
	image.resize(320, 180, Image.INTERPOLATE_BILINEAR)
	return image

func darkened(with_it: Image, without: Image) -> float:
	var count := 0
	for y in range(with_it.get_height()):
		for x in range(with_it.get_width()):
			if with_it.get_pixel(x, y).get_luminance() < without.get_pixel(x, y).get_luminance() * 0.6:
				count += 1
	return float(count) / (with_it.get_width() * with_it.get_height())
