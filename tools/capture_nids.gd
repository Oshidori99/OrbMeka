extends SceneTree
# 0.0.9.45 (#395) : le nid d'une famille d'écureuils et la loge d'un couple de pics, au tout début (HEAD_START) puis finis :
# l'animal qui y dort doit y tenir. Rien n'est enregistré. Fenêtre hors écran, sans clavier ni souris :
#   & '<Godot>' --path . --position 20000,20000 --resolution 480x270 --script res://tools/capture_nids.gd -- <dossier>
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const SEED := 2114718997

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
	var folder: String = args[0] if args.size() > 0 else "res://.godot/essais/captures"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var w: Node3D = load("res://scenes/world.tscn").instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.load_distance = 4
	root.add_child(w)
	await frames(10)
	w.player.set_physics_process(false)
	w.day_time = 720.0
	var camera := Camera3D.new()
	camera.fov = 40.0
	w.add_child(camera)
	var manager = w.animals
	for species: String in ["ecureuil", "pic"]:
		var family = null
		for candidate in manager.by_species[species]:
			if manager.territory_trees(candidate).size() >= 4:
				family = candidate
				break
		w.player.global_position = Vector3(family.home.x + 14.0, w.terrain.height_at(family.home.x + 14.0, family.home.y) + 0.1, family.home.y)
		await frames(60)
		w.finish_terrain()
		await frames(30)
		var home: Dictionary = manager.pic_loge(family) if species == "pic" else manager.squirrel_home(family)
		var out := Vector3(cos(float(home.angle)), 0.0, sin(float(home.angle)))
		camera.global_position = (home.at as Vector3) + out * 1.6 + Vector3(0.0, 0.1, 0.0)
		camera.look_at(home.at)
		camera.make_current()
		for step: Array in [["debut", 0.24], ["fini", 1.0]]:
			family.work_from = manager.minutes_now() - float(step[1]) * (3.0 if species == "pic" else 2.0) * DayNight.DAY - 1.0
			await frames(40)
			root.get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [species, step[0]]))
	quit()
