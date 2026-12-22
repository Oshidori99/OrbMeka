extends SceneTree
# 0.0.8.115 (#315) : sans dossier donné, ses fichiers vont dans res://.godot/essais/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
# 0.0.8.87 : ce que porte le personnage, avec un vrai inventaire (celui d'un joueur.json, ou un inventaire d'essai) :
# l'objet choisi en main, les sacs et ce qu'ils contiennent ; vu à la première personne, de dos et de face.
# Fenêtre hors écran, sans clavier ni souris (jamais capturée) :
#   & '<Godot console>' --path . --position 20000,20000 --resolution 960x540 --script res://tools/capture_porte.gd -- <dossier> [joueur.json] [personnage] [case]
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

func shot(folder: String, name: String) -> void:
	# Le joueur est arrêté (pas de physique) : ses bras prennent quand même leur pose (tenir un objet), image par image.
	for step in range(40):
		w.player._update_rigs(1.0 / 60.0)
		await process_frame
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else Essais.captures()
	var saved: String = args[1] if args.size() > 1 else ""
	w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await frames(120)
	w.player.set_physics_process(false)
	# Le personnage (3e argument, ex. « man ») : chacun a son squelette et ses mains.
	if args.size() > 2:
		w.player.character = args[2]
	w.player.body_key = ""
	w.player.sync_body()
	w.day_time = 600.0
	w._update_day(0.0)
	w.set_game_mode(Inventory.SURVIVAL)
	if saved != "":
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(saved))
		w.inventory.from_dict(data.inventaire)
		w.inventory.set_mode(Inventory.SURVIVAL)
		w.inventory.select(int(data.inventaire.survie.get("main", 0)))
	# 4e argument : la case choisie (0 et 1 : les mains, 2 à 5 : les poches, 6 à 9 : le sac).
	if args.size() > 3:
		w.inventory.select(int(args[3]))
	w.apply_held()
	w.player.set_view("first")
	w.player.camera.rotation.x = -0.25
	await shot(folder, "porte_1p")
	w.player.camera.rotation.x = 0.0
	print("CASE CHOISIE ", w.inventory.selected())
	w.player.set_view("back")
	await shot(folder, "porte_dos")
	# De plus près (la caméra de la vue reste là où on la met : le joueur ne bouge pas).
	w.player.view_camera.position = Vector3(0.0, -0.55, 2.2)
	await shot(folder, "porte_dos_pres")
	w.player.set_view("front")
	await shot(folder, "porte_face")
	w.player.view_camera.position = Vector3(0.0, -0.55, -2.2)
	await shot(folder, "porte_face_pres")
	var held: Dictionary = w.inventory.held()
	print("TENU ", held)
	var rig: RefCounted = w.player.shadow_rig
	if rig != null:
		for tag in ["G", "D"]:
			var node: Node3D = rig.held_node(tag)
			print("MAIN ", tag, " ", rig.holding.get(tag), " ", node, " ", node.global_transform if node != null else null, " visible ", node.is_visible_in_tree() if node != null else null)
	quit(0)
