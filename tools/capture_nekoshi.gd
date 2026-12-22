extends SceneTree
# 0.0.9.35 (#388) : Nekoshi dans le jeu : chaque animation (planche), de près, au loin, le personnage jouable (de dos, de
# face), la carte du menu Personnage ; et le temps d'une image avec et sans sa fourrure. Fenêtre hors écran, petite, sans
# clavier ni souris (jamais capturée), fermée dès la fin ; images dans res://.godot/essais/captures/ sans dossier donné :
#   & '<Godot>' --path . --position 20000,20000 --resolution 480x360 --script res://tools/capture_nekoshi.gd -- [dossier] [clips]
# Web : ajouter --rendering-method gl_compatibility.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const CharacterPreview = preload("res://scripts/player/character_preview.gd")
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

func picture() -> Image:
	await process_frame
	var made := root.get_texture().get_image()
	made.convert(Image.FORMAT_RGB8)
	return made

func save(name: String, tiles: Array, columns: int) -> void:
	var size: Vector2i = tiles[0].get_size()
	var sheet := Image.create(size.x * columns, size.y * ceili(tiles.size() / float(columns)), false, Image.FORMAT_RGB8)
	for index in range(tiles.size()):
		sheet.blit_rect(tiles[index], Rect2i(Vector2i.ZERO, size), Vector2i(index % columns, index / columns) * size)
	sheet.save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func look(from: Vector3, at: Vector3) -> void:
	w.player.global_position = from - Vector3.UP * w.player.camera.position.y
	w.player.camera.look_at(at)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 and args[0] != "" else Essais.captures()
	w = load("res://scenes/world.tscn").instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = "res://.godot/essais/monde-nekoshi"
	w.load_distance = 4
	root.add_child(w)
	await frames(40)
	w.player.set_physics_process(false)
	w.day_time = 600.0
	w._update_day(0.0)
	w.set_game_mode(Inventory.SURVIVAL)
	var home: Vector2 = w.terrain.brioche_home()
	w.player.global_position = Vector3(home.x + 1.5, w.terrain.height_at(home.x + 1.5, home.y) + 0.05, home.y)
	await frames(15)
	w.finish_terrain()
	await frames(40)
	var family = w.animals.by_species.brioche[0]
	var animal = family.members[0]
	animal.heading = 0.6
	await frames(4)
	var slot: Dictionary = w.animals.view.slots[animal.slot]
	w.set_process(false)
	w.set_physics_process(false)
	# Sur une dalle d'herbe, au-dessus de la forêt : rien devant.
	var slab := MeshInstance3D.new()
	slab.mesh = BoxMesh.new()
	slab.scale = Vector3(30.0, 1.0, 30.0)
	slab.material_override = StandardMaterial3D.new()
	slab.material_override.albedo_color = Color(0.29, 0.42, 0.14)
	slab.material_override.roughness = 1.0
	w.add_child(slab)
	animal.position += Vector3(0.0, 40.0, 0.0)
	slab.position = animal.position - Vector3.UP * 0.5
	(slot.node as Node3D).position = animal.position
	for layer in w.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for tile in w.lawn_tiles.values():
		if is_instance_valid(tile):
			tile.visible = false
	w.player.set_view("first")
	for hand in [w.player.hand_view, w.player.right_hand_view]:
		if is_instance_valid(hand):
			hand.visible = false
	var tall: float = float(family.info.height)
	var player: AnimationPlayer = slot.player
	var from := func(turn: float, far: float, up: float) -> Vector3:
		return animal.position + Vector3(sin(animal.heading + turn), 0.0, cos(animal.heading + turn)) * tall * far + Vector3.UP * tall * up
	var wanted: Array = Array(args[1].split(",")) if args.size() > 1 else ["assis", "debout", "couche", "marche", "trot", "mange", "dort", "frotte", "sursaut", "feule", "caresse_1", "caresse_2", "caresse_3", "joue"]
	var tiles := []
	for clip: String in wanted:
		player.play(clip, 0.0)
		player.speed_scale = 0.0
		for share in ([0.05, 0.3, 0.55, 0.8] if wanted.size() < 5 else [0.4]):
			player.seek(player.get_animation(clip).length * share, true)
			look(from.call(0.55, 1.9, 1.0), animal.position + Vector3.UP * tall * 0.55)
			await frames(3)
			tiles.append(await picture())
	save("nekoshi_gestes", tiles, 4)
	player.play("assis", 0.0)
	player.seek(0.05, true)
	tiles = []
	for spot in [[0.3, 1.25, 0.95], [2.4, 1.6, 1.2], [1.57, 1.6, 0.6], [0.4, 9.0, 3.0]]:
		look(from.call(spot[0], spot[1], spot[2]), animal.position + Vector3.UP * tall * 0.6)
		await frames(4)
		tiles.append(await picture())
	save("nekoshi_de_pres", tiles, 2)
	# Le temps d'une image, avec et sans la fourrure (à 0,9 m, il remplit la vue).
	look(from.call(0.4, 1.6, 0.9), animal.position + Vector3.UP * tall * 0.6)
	var furry: MeshInstance3D = (slot.node as Node).find_child("Poils", true, false)
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for shown in [true, false, true, false]:
		furry.visible = shown
		player.speed_scale = 1.0
		await frames(20)
		var gpu := 0.0
		var cpu := 0.0
		for index in range(120):
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)
		print("IMAGE fourrure %s : carte graphique %.2f ms, processeur %.2f ms" % [shown, gpu / 120.0, cpu / 120.0])
	furry.visible = true
	# Le personnage jouable : de dos, de face, en marche ; la carte du menu.
	(slot.node as Node3D).visible = false
	w.player.global_position = animal.position
	w.player.character = "brioche"
	w.player.sync_body()
	tiles = []
	for shown: Array in [["back", 0.0, false], ["front", 0.0, false], ["back", 2.0, false], ["back", 5.0, false], ["front", 0.0, true]]:
		w.player.camera.rotation.x = -0.35
		w.player.set_view(shown[0])
		w.player.body_rig.crouching = shown[2]
		for step in range(30):
			w.player.body_rig.update(DT, shown[1], true)
			await process_frame
		tiles.append(await picture())
	w.player.set_view("first")
	w.player.camera.rotation.x = -1.2
	await frames(3)
	tiles.append(await picture())
	save("nekoshi_personnage", tiles, 3)
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var card: Control = CharacterPreview.new()
	card.character = "brioche"
	card.position = Vector2(100, 20)
	card.size = Vector2(240, 300)
	layer.add_child(card)
	await frames(12)
	save("nekoshi_carte", [await picture()], 1)
	root.remove_child(w)
	w.free()
	Essais.effacer("monde-nekoshi")
	quit(0)
