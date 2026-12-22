extends SceneTree
# 0.0.9.36 (#364) : les gestes avec les animaux, comme le joueur les voit : caresser (Nekoshi, un écureuil, un renard qui
# accepte et un qui refuse), tendre à manger, agiter la pelote, poser un animal ; à la première personne, puis de dos.
# Fenêtre hors écran, petite, sans clavier ni souris (jamais capturée), fermée dès la fin ; images dans
# res://.godot/essais/captures/ sans dossier donné ; « quoi » : seulement ces gestes (caresse_brioche, tendre_ecureuil…) :
#   & '<Godot>' --path . --position 20000,20000 --resolution 640x360 --script res://tools/capture_gestes.gd -- [dossier] [quoi,quoi]
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const SEED := 2114718997
const DT := 1.0 / 60.0
# Une vue de côté (« cote »), pour voir le corps : à droite du joueur.
var side_camera: Camera3D
const MOMENTS := [0.25, 0.55, 1.0, 1.35, 1.7, 2.1, 2.6, 3.3]
var w: Node3D
var folder := ""
var only: PackedStringArray = []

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

func picture() -> Image:
	for tile in w.lawn_tiles.values():
		if is_instance_valid(tile):
			tile.visible = false
	return root.get_texture().get_image()

func go_to(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)
	w.player.velocity = Vector3.ZERO
	await frames(15)
	w.finish_terrain()
	await frames(15)

# Une planche : les images prises aux moments donnés, côte à côte.
func sheet(name: String, begin: Callable, view: String) -> void:
	if not only.is_empty() and not only.has(name):
		return
	w.player.set_view("back" if view == "cote" else view)
	await frames(3)
	begin.call()
	var time := 0.0
	var tiles: Array[Image] = []
	for moment: float in MOMENTS:
		while time < moment:
			await process_frame
			time += root.get_process_delta_time()
			if view == "cote":
				if side_camera == null:
					side_camera = Camera3D.new()
					side_camera.fov = 50.0
					root.add_child(side_camera)
				var body: Transform3D = w.player.global_transform
				side_camera.look_at_from_position(body * Vector3(-1.75, 1.0, -1.2), body * Vector3(0.0, 0.6, -0.3))
				side_camera.current = true
		tiles.append(picture())
		if w.animal_gesture.animal != null:
			print("  ", name, " ", moment, " phase ", w.animal_gesture.phase, " etat ", w.animal_gesture.animal.state, " reste ", snappedf(w.animal_gesture.animal.time_left, 0.01), " vitesse ", snappedf(w.animals.observer_speed, 0.01), " loin ", snappedf(w.animal_gesture.animal.distance, 0.01), " ips ", Engine.get_frames_per_second())
	var size := tiles[0].get_size()
	var made := Image.create(size.x * 4, size.y * 2, false, tiles[0].get_format())
	for index in range(tiles.size()):
		made.blit_rect(tiles[index], Rect2i(Vector2i.ZERO, size), Vector2i(index % 4 * size.x, index / 4 * size.y))
	made.save_png(folder.path_join("%s_%s.png" % [name, "1p" if view == "first" else ("dos" if view == "back" else "cote")]))
	print("CAPTURE ", name, " ", view, " geste ", w.animal_gesture.phase, " animal ", w.animal_gesture.animal != null)
	w.animal_gesture.stop()
	await frames(40)

func empty_hand() -> void:
	w.inventory._store().bar[w.inventory.held_index()] = {}
	w.apply_held()

func hold(value: Dictionary) -> void:
	w.inventory._store().bar[w.inventory.held_index()] = value
	w.apply_held()

func ready_animal(species: String, trust: float, ahead: float) -> Array:
	for family in w.animals.families:
		if family.species != species or family.members.is_empty():
			continue
		var animal = family.members[0]
		for other in family.members:
			if not other.young:
				animal = other
		var me: Vector3 = w.player.global_position
		var forward: Vector3 = -w.player.global_transform.basis.z
		var at := me + forward * ahead
		animal.position = Vector3(at.x, w.terrain.height_at(at.x, at.z), at.z)
		animal.heading = 0.8
		animal.trust = trust
		animal.grudge = 0.0
		animal.met = true
		animal.seen = true
		animal.fleeing = false
		animal.airborne = false
		animal.leaping = false
		animal.tree = null
		animal.state = Species.WATCH
		animal.time_left = 3.0
		animal.think = 0.5
		w.player.camera.rotation.x = -atan2(1.4, ahead)
		return [animal, family]
	return []

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	if args.size() > 1:
		only = args[1].split(",")
	w = load("res://scenes/world.tscn").instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = "res://.godot/essais/monde-gestes"
	w.load_distance = 3
	root.add_child(w)
	await frames(40)
	w.day_time = 700.0
	w._update_day(0.0)
	w.set_game_mode(Inventory.SURVIVAL)
	w.player.brush = 0
	w.gift_at = Time.get_unix_time_from_system()
	w.player.body_key = ""
	w.player.sync_body()
	var home: Vector2 = w.terrain.brioche_home()
	for species in ["brioche", "ecureuil", "renard"]:
		if not only.is_empty() and not Array(only).any(func(name: String) -> bool: return name.contains(species) or species == "brioche" and name in ["pelote", "poser"]):
			continue
		var family = null
		for one in w.animals.families:
			if one.species == species:
				family = one
				break
		if family == null:
			continue
		await go_to(home + Vector2(1.5, 0.0) if species == "brioche" else family.home)
		empty_hand()
		for view in (["first", "back", "cote"] if args.size() < 3 else args[2].split(",")):
			var caress := func() -> void:
				var seen := ready_animal(species, 1.0, 2.2)
				if not seen.is_empty():
					w.start_caress(seen[0], seen[1])
			await sheet("caresse_" + species, caress, view)
			if species == "renard":
				var refuse := func() -> void:
					var seen := ready_animal(species, 0.2, 1.3)
					w.start_caress(seen[0], seen[1])
				await sheet("refus_renard", refuse, view)
			var food := "ronronnelle" if species == "brioche" else ("noisette" if species == "ecureuil" else "pomme")
			hold({"objet": food, "pile": [{}, {}]} if species == "brioche" else {"objet": food, "pile": [{"diametre": 0.06 if species == "renard" else 0.02}, {"diametre": 0.06 if species == "renard" else 0.02}]})
			var offer := func() -> void:
				var seen := ready_animal(species, 1.0, 2.0)
				if not seen.is_empty():
					w.animal_gesture.start("tendre", seen[0], seen[1], true, w.give_food.bind(seen[0], seen[1], food), food)
			await sheet("tendre_" + species, offer, view)
			empty_hand()
			if species == "brioche":
				hold({"objet": "pelote", "pile": [{}]})
				var wave := func() -> void:
					ready_animal(species, 1.0, 1.3)
					w.feed_aimed_animal()
				await sheet("pelote", wave, view)
				empty_hand()
				var put := func() -> void:
					w.player.hand_view.strike("lacher")
				await sheet("poser", put, view)
	root.remove_child(w)
	w.free()
	Essais.effacer("monde-gestes")
	quit(0)
