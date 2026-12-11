extends SceneTree
# 0.0.8.115 (#315) : sans dossier donné, ses fichiers vont dans res://.godot/essais/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
# 0.0.8.60 (lot X3) : chaque animal joué comme personnage, vu de côté dans le jeu, à l'arrêt puis en marchant (pattes,
# queue en chaîne, mains). Fenêtre hors écran, petite, sans clavier ni souris (jamais capturée) :
#   & '<Godot console>' --path . --position 20000,20000 --resolution 480x270 --script res://tools/capture_animaux.gd -- <dossier>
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

func play(seconds: float, speed: float) -> void:
	for index in range(maxi(1, int(seconds * 60.0))):
		if w.player.body_rig != null:
			w.player.body_rig.update(1.0 / 60.0, speed, false)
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
	w.day_time = 600.0
	w._update_day(0.0)
	w.player.camera.rotation.x = 0.0
	for id in ["fox", "rabbit", "squirrel", "cat", "turtle"]:
		w.player.body_key = ""
		w.player.character = id
		w.player.sync_body()
		w.player.set_view("back")
		w.player.view_camera.position = Vector3(1.5, -1.05, 0.55)
		w.player.view_camera.rotation = Vector3(-0.15, PI * 0.42, 0.0)
		await play(0.5, 0.0)
		await shot(folder, "animal_%s_repos" % id)
		await play(0.45, 3.0)
		await shot(folder, "animal_%s_marche" % id)
	quit(0)
