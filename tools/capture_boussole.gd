extends SceneTree
# 0.0.9.40 (#391) : les boussoles des animaux : en main avec la boussole à l'écran, la liste ouverte, les huit au sol, et
# l'onglet Animaux du Créatif avec le « + » ouvert. Fenêtre hors écran, sans clavier ni souris (jamais capturée) :
#   & '<Godot>' --path . --position 20000,20000 --resolution 960x540 --script res://tools/capture_boussole.gd -- <dossier>
const Essais = preload("res://tools/essais.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Detector = preload("res://scripts/animals/animal_detector.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")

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
	await create_timer(0.5).timeout
	await frames(12)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func hold(value: Dictionary) -> void:
	w.inventory.put("bar", w.inventory.selected(), {})
	w.inventory.put("bar", w.inventory.selected(), value)
	w.apply_held()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	w = load("res://scenes/world.tscn").instantiate()
	w.terrain_seed = 2114718997
	w.generation_options = Generation.defaults()
	w.save_folder = "res://.godot/essais/monde-boussole"
	w.load_distance = 5
	root.add_child(w)
	await frames(90)
	w.player.set_physics_process(false)
	w.day_time = 600.0
	w._update_day(0.0)
	w.set_game_mode(Inventory.CREATIVE)
	w.player.camera.rotation.x = -0.12
	hold(Inventory.catalog_item(Detector.ID))
	await shot("boussole_main")
	w.compass_next()
	w.compass_next(0, true)
	await shot("boussole_liste")
	w.detector_hud.close_list()
	w.detector_species = "brioche"
	await shot("boussole_choix")
	hold({"objet": "boussole_renard", "pile": [{}]})
	await shot("boussole_renard")
	# Au sol, devant soi.
	var here: Vector3 = w.player.global_position
	var ahead: Vector3 = -w.player.camera.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var side := ahead.cross(Vector3.UP)
	var rank := 0
	for id: String in Detector.ids():
		var spot: Vector3 = here + ahead * (0.75 + 0.14 * (rank / 4)) + side * (0.14 * (rank % 4) - 0.21)
		w.ground.drop({"objet": id, "rotation": 0.0}, spot + Vector3.UP, spot, w._rest_height, 0.0)
		rank += 1
	hold({})
	w.player.camera.rotation.x = -1.05
	await create_timer(0.8).timeout
	await shot("boussole_sol")
	w.inventory_ui.open()
	w.inventory_ui.show_category(w.inventory_ui.ANIMALS_TAB)
	w.inventory_ui._toggle_more(w.inventory_ui.compass_slot, true)
	await shot("boussole_creatif")
	quit(0)
