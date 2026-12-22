extends SceneTree
# 0.0.9.34 (#380) : les animaux et le joueur ensemble : la balle de fibres en main (1re personne, de dos), chaque animal
# qui joue avec (la balle entre ses pattes), puis qui la porte. Fenêtre hors écran, petite, sans clavier ni souris (jamais
# capturée), fermée dès la fin ; images dans res://.godot/essais/captures/ sans dossier donné :
#   & '<Godot>' --path . --position 20000,20000 --resolution 640x360 --script res://tools/capture_jeux.gd -- [dossier]
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const SEED := 2114718997
const DT := 1.0 / 60.0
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
	for tile in w.lawn_tiles.values():
		if is_instance_valid(tile):
			tile.visible = false
	await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func go_to(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)
	await frames(20)
	w.finish_terrain()
	await frames(20)

# La caméra du joueur regarde « at » depuis « from » (l'œil).
func look(from: Vector3, at: Vector3) -> void:
	w.player.global_position = from - Vector3.UP * w.player.camera.position.y
	w.player.camera.look_at(at)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	w = load("res://scenes/world.tscn").instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = "res://.godot/essais/monde-jeux"
	w.load_distance = 4
	root.add_child(w)
	await frames(60)
	w.player.set_physics_process(false)
	w.day_time = 600.0
	w._update_day(0.0)
	w.set_game_mode(Inventory.SURVIVAL)
	var home: Vector2 = w.terrain.brioche_home()
	await go_to(home + Vector2(1.5, 0.0))
	w.player.brush = 0
	w.inventory.put("bar", w.inventory.selected(), {"objet": "balle_fibres", "pile": [{"poids": 12.0}]})
	w.apply_held()
	w.player.set_view("first")
	w.player.camera.rotation.x = -0.25
	await frames(40)
	await shot("balle_1p")
	w.player.body_key = ""
	w.player.sync_body()
	w.player.set_view("back")
	for step in range(40):
		w.player._update_rigs(DT)
		await process_frame
	await shot("balle_dos")
	w.player.set_view("first")
	w.inventory._store().bar[w.inventory.held_index()] = {}
	w.apply_held()
	for species in ["brioche", "ecureuil", "renard"]:
		var family = null
		for one in w.animals.families:
			if one.species == species:
				family = one
				break
		if family == null:
			continue
		await go_to(family.home + Vector2(2.0, 0.0))
		await frames(20)
		if family.members.is_empty():
			print("PERSONNE ", species)
			continue
		var animal = family.members[0]
		animal.trust = 1.0
		animal.tree = null
		animal.airborne = false
		animal.leaping = false
		animal.position = Vector3(family.home.x, w._rest_height(Vector3(family.home.x, w.terrain.height_at(family.home.x, family.home.y), family.home.y)), family.home.y)
		animal.heading = 0.6
		var laid: int = w.ground.drop({"objet": "balle_fibres", "poids": 12.0}, w.animals.paws_of(animal, family), w.animals.paws_of(animal, family), w._rest_height, 0.0)
		w.animals.ball_thrown(w.ground.entries[laid].position)
		w.animals.ball_moving = false
		animal.toy = w.animals.TOY_CHASE
		animal.toy_left = 0
		w.animals._catch_ball(animal, family)
		var tall: float = float(family.info.height) * animal.size
		var side := 1.5 if species != "brioche" else -0.5
		var from: Vector3 = animal.position + Vector3(sin(side), 0.0, cos(side)) * tall * 2.6 + Vector3.UP * tall * 1.3
		for moment in range(3):
			for step in range(26):
				look(from, animal.position + Vector3.UP * tall * 0.45)
				await process_frame
			await shot("%s_joue_%d" % [species, moment + 1])
		# Il la porte (au trot).
		animal.toy = w.animals.TOY_BRING
		animal.state = Species.WALK
		animal.time_left = 5.0
		for step in range(20):
			animal.toy = w.animals.TOY_BRING
			look(animal.position + (from - animal.position), animal.position + Vector3.UP * tall * 0.45)
			await process_frame
		await shot("%s_porte" % species)
	root.remove_child(w)
	w.free()
	Essais.effacer("monde-jeux")
	quit(0)
