extends SceneTree
# 0.0.8.115 (#315) : sans dossier donné, ses fichiers vont dans res://.godot/essais/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
# 0.0.8.75 : les gestes de la fabrication (O + F), en planches d'images : les deux mains de la scène, action par action,
# à huit moments du geste. Fenêtre hors écran, petite, sans clavier ni souris (jamais capturée) :
#   & '<Godot console>' --path . --position 20000,20000 --resolution 480x270 --script res://tools/capture_fabrication.gd -- <dossier> [action]
const Inventory = preload("res://scripts/items/inventory.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
const SIZE := Vector2i(440, 380)
# Clic maintenu : huit instants (secondes) ; les autres : un clic, puis une image toutes les CLICK_FRAMES images.
const HOLD_TIMES := [0.0, 0.12, 0.24, 0.36, 0.48, 0.6, 0.72, 0.84]
const CLICK_FRAMES := 3

var w: Node3D
var ui: Node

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

func shot() -> Image:
	var image: Image = ui.view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	# Sur un fond uni (la scène est transparente).
	var board := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	board.fill(Color(0.32, 0.36, 0.4))
	# La scène garde la taille de sa case : on l'agrandit à la taille de la planche.
	image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	board.blend_rect(image, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	return board

# Choisit le premier objet de chaque rôle (Créatif : le catalogue) ; faux si un rôle n'a rien.
func choose(action: String) -> bool:
	ui.choose_action(action)
	for turn in range(4):
		for role: String in ui._roles():
			if ui.picks.has(role):
				continue
			var list: Array = ui._list(role)
			if list.is_empty():
				print("RIEN POUR ", action, " / ", role)
				return false
			ui.pick(role, list[0])
	return ui.ready_to_work()

func sheet(folder: String, action: String) -> void:
	if not choose(action):
		return
	await frames(6)
	var board := Image.create(SIZE.x * 4, SIZE.y * 2, false, Image.FORMAT_RGBA8)
	var held: bool = action in ui.HOLD_ACTIONS
	if not held:
		match action:
			"tailler":
				ui.strike()
			"assembler":
				ui.assemble()
			"torche":
				ui.make_torch()
			"archet":
				ui.make_bow()
			"feu":
				ui.make_fire()
			"defaire":
				ui.undo()
	for index in range(8):
		if held:
			ui.holding = true
			ui.hold_time = float(HOLD_TIMES[index])
			ui._process(0.0001)
			await frames(3)
		else:
			await frames(CLICK_FRAMES if index > 0 else 1)
		board.blit_rect(shot(), Rect2i(Vector2i.ZERO, SIZE), Vector2i((index % 4) * SIZE.x, (index / 4) * SIZE.y))
	ui.holding = false
	ui.hold_time = 0.0
	ui._rest_hands()
	board.save_png(folder.path_join("fabrication_" + action + ".png"))
	print("CAPTURE ", action)
	await frames(30)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else Essais.captures()
	var only: String = args[1] if args.size() > 1 else ""
	w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await frames(120)
	w.player.set_physics_process(false)
	w.set_game_mode(Inventory.CREATIVE)
	w.open_crafting()
	await frames(8)
	ui = w.crafting_ui
	ui.set_process(false)
	await frames(4)
	for action: String in Rules.ACTIONS:
		if only != "" and only != action:
			continue
		ui.set_process(not (action in ui.HOLD_ACTIONS))
		await sheet(folder, action)
	w.queue_free()
	await frames(2)
	quit(0)
