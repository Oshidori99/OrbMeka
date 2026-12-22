extends SceneTree
# 0.0.8.115 (#315) : sans dossier donné, ses fichiers vont dans res://.godot/essais/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
# 0.0.8.67 : les coups (hache, pioche, creuser, casser) à leurs moments (élan, armé, frappe, impact, rebond, retour,
# relance), vus à la première personne puis de côté (le corps), en planches d'images : une par coup et par vue.
# Fenêtre hors écran, petite, sans clavier ni souris (jamais capturée) :
#   & '<Godot console>' --path . --position 20000,20000 --resolution 480x270 --script res://tools/capture_coups.gd -- <dossier> [coup]
const Inventory = preload("res://scripts/items/inventory.gd")
const GestureClock = preload("res://scripts/player/gesture_clock.gd")
const Animations = preload("res://scripts/player/character_animations.gd")

var w: Node3D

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

# Fige le coup à un instant (part : le clip ou sa relance).
func hold(clip: String, part: String, at: float) -> void:
	var clock: RefCounted = w.player.hand_view.clock
	clock.clip = clip
	clock.part = part
	clock.u = at
	clock.weight = 1.0
	clock.blend = 1.0
	clock.phase = GestureClock.TENUE
	clock._hold = 999.0

func sheet(folder: String, name: String, clip: String, body: bool) -> void:
	var made: Dictionary = GestureClock.spec(clip)
	var again: String = made.relance
	var armed: float = made.arme
	var hit: float = made.impact
	var moments := [[clip, 0.0], [clip, armed * 0.6], [clip, armed], [clip, (armed + hit) * 0.5], [clip, hit], [clip, hit + (1.0 - hit) * 0.16], [clip, hit + (1.0 - hit) * 0.6], [again, 0.55]]
	var size := root.size
	var board := Image.create(size.x * 4, size.y * 2, false, Image.FORMAT_RGBA8)
	for index in range(moments.size()):
		hold(clip, moments[index][0], moments[index][1])
		for step in range(12):
			if body:
				w.player._update_rigs(1.0 / 60.0)
			await process_frame
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		board.blit_rect(shot, Rect2i(Vector2i.ZERO, size), Vector2i((index % 4) * size.x, (index / 4) * size.y))
	board.save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func give(id: String) -> void:
	for index in range(Inventory.BAR_SIZE):
		w.inventory._store().bar[index] = {}
	if id != "":
		w.inventory._store().bar[2] = {"objet": id, "pile": [Inventory.CATALOG_MODELS[id].duplicate()]}
	w.inventory.select(2)
	w.apply_held()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else Essais.captures()
	var only: String = args[1] if args.size() > 1 else ""
	w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await frames(120)
	w.player.set_physics_process(false)
	w.player.body_key = ""
	w.player.sync_body()
	w.day_time = 600.0
	w._update_day(0.0)
	w.set_game_mode(Inventory.SURVIVAL)
	# 0.0.8.74 : poser et ramasser aussi. 0.0.8.83 : épieu et gourdin.
	var tools := {"coup_hache": "hache_pierre", "coup_pioche": "pioche_pierre", "creuser_main": "", "casser_main": "", "poser": "", "ramasser": "", "coup_epieu": "epieu", "coup_gourdin": "gourdin"}
	for clip: String in tools:
		if only != "" and only != clip:
			continue
		give(tools[clip])
		w.player.set_view("first")
		w.player.camera.rotation.x = -0.2
		await frames(20)
		await sheet(folder, "coup_1p_" + clip, clip, false)
		w.player.camera.rotation.x = 0.0
		w.player.set_view("back")
		# De trois quarts devant, à gauche du personnage (du côté de l'outil).
		w.player.view_camera.position = Vector3(1.7, -0.6, -1.5)
		w.player.view_camera.rotation = Vector3(0.0, PI * 0.5 + 0.72, 0.0)
		# 0.0.8.74 : le corps vise ce qu'on regarde : on regarde là où le geste touche (le geste tel qu'il est dessiné),
		# la caméra de la vue restant à sa place.
		var seen: Transform3D = w.player.view_camera.global_transform
		w.player.view_camera.top_level = true
		w.player.view_camera.global_transform = seen
		w.player.camera.rotation.x = deg_to_rad(float(Animations.CLIPS[clip].get("vise", 0.0)))
		await frames(10)
		await sheet(folder, "coup_corps_" + clip, clip, true)
		w.player.view_camera.top_level = false
	if only == "" or only == "fer":
		# La pioche de fer du Créatif (dessinée à part).
		w.set_game_mode(Inventory.CREATIVE)
		w.player.selected_type = w.PICKAXE
		w.player.set_view("first")
		w.player.camera.rotation.x = -0.2
		await frames(20)
		await sheet(folder, "coup_1p_pioche_fer", "coup_pioche", false)
	quit(0)
