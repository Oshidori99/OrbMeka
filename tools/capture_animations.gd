extends SceneTree
# 0.0.8.115 (#315) : sans dossier donné, ses fichiers vont dans res://.godot/essais/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
# 0.0.8.59 (lot X2) : les animations des personnages (Blender → character_animations.gd), vues de côté dans le jeu :
# marcher, courir, se baisser, enjamber, tenir un outil, frapper, prendre dans le sac, tailler (O + F).
# Fenêtre hors écran, petite, sans clavier ni souris (jamais capturée) :
#   & '<Godot console>' --path . --position 20000,20000 --resolution 480x270 --script res://tools/capture_animations.gd -- <dossier> [personnage]
const Inventory = preload("res://scripts/items/inventory.gd")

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

# Fait avancer le corps entier (son squelette) de « seconds » secondes, à « speed » m/s.
func play(seconds: float, speed: float) -> void:
	var steps := maxi(1, int(seconds * 60.0))
	for index in range(steps):
		w.player.shadow_rig.update(1.0 / 60.0, speed, true)
		await process_frame

func shot(folder: String, name: String) -> void:
	await frames(3)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else Essais.captures()
	w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await frames(120)
	w.player.set_physics_process(false)
	w.player.body_key = ""
	if args.size() > 1:
		w.player.character = args[1]
	w.player.sync_body()
	w.day_time = 600.0
	w._update_day(0.0)
	w.set_game_mode(Inventory.SURVIVAL)
	for index in range(Inventory.BAR_SIZE):
		w.inventory._store().bar[index] = {}
	w.apply_held()
	w.player.camera.rotation.x = 0.0
	w.player.set_view("back")
	# De côté (à droite du personnage).
	w.player.view_camera.position = Vector3(2.1, -0.65, 0.35)
	w.player.view_camera.rotation = Vector3(0.0, PI * 0.5, 0.0)
	var rig: RefCounted = w.player.shadow_rig
	await play(1.2, 4.0)
	await shot(folder, "anim_marche")
	rig.running = true
	await play(1.0, 8.0)
	await shot(folder, "anim_course")
	rig.running = false
	await play(1.0, 0.0)
	rig.crouching = true
	await play(0.6, 0.0)
	await shot(folder, "anim_baisse")
	rig.crouching = false
	await play(0.6, 0.0)
	rig.play_step("D")
	await play(0.22, 0.0)
	await shot(folder, "anim_enjambe")
	await play(0.6, 0.0)
	w.inventory.put("bar", 0, {"objet": "hache_pierre", "pile": [Inventory.CATALOG_MODELS.hache_pierre.duplicate()]})
	w.inventory.select(0)
	w.apply_held()
	await play(0.6, 0.0)
	await shot(folder, "anim_tenir")
	rig.play("dig", "G")
	await play(0.14, 0.0)
	await shot(folder, "anim_frapper_haut")
	await play(0.16, 0.0)
	await shot(folder, "anim_frapper_bas")
	await play(0.5, 0.0)
	rig.play("fetch:sac", "G")
	await play(0.19, 0.0)
	await shot(folder, "anim_sac")
	await play(0.5, 0.0)
	rig.crafting = "tailler"
	await play(0.7, 0.0)
	await shot(folder, "anim_tailler")
	quit(0)
