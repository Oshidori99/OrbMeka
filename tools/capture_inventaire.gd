extends SceneTree
# 0.0.8.115 (#315) : sans dossier donné, ses fichiers vont dans res://.godot/essais/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
# 0.0.8.64 : l'inventaire de Survie (O + I) avec deux sacs portés : sa hauteur, les poches à droite des mains, le cadre
# orange des contenants de la barre ; puis le 2e sac mis dans la barre (S + H). Fenêtre hors écran, petite, sans clavier
# ni souris (jamais capturée) :
#   & '<Godot console>' --path . --position 20000,20000 --resolution 960x540 --script res://tools/capture_inventaire.gd -- <dossier>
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
	await frames(10)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else Essais.captures()
	w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await frames(90)
	w.player.set_physics_process(false)
	w.set_game_mode(Inventory.SURVIVAL)
	var inv = w.inventory
	for index in range(Inventory.BAR_SIZE):
		inv._store().bar[index] = {}
	inv.wear_bag({"objet": "sac_filet", "lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0})
	inv.wear_bag({"objet": "sac_filet", "lien": 0, "rangees": 8, "bretelle": 1, "poids": 90.0})
	inv.put("bar", 0, {"objet": "caillou", "pile": [{"taille": 3}]})
	inv.put("bar", 2, {"objet": "noisette", "pile": [{"diametre": 0.02}, {"diametre": 0.02}]})
	inv.put("bar", 6, {"objet": "pomme", "pile": [{"taille": 2, "couleur": 1}]})
	inv.put("sac", 0, {"objet": "ficelle_lin", "pile": [{"longueur": 0.33}]})
	w.apply_held()
	w.open_inventory()
	await shot(folder, "inventaire")
	inv.swap_bag2_bar()
	await shot(folder, "inventaire_sac2_barre")
	# 0.0.9.14 (#356, #357) : le Créatif rangé comme la Survie (grille de 5 × 10 au-dessus des mains et des poches), puis le
	# cadeau de Brioche : les objets, puis combien.
	w.close_inventory(false)
	w.set_game_mode(Inventory.CREATIVE)
	inv.put("grid", 0, {"objet": "terre", "nombre": 99})
	inv.put("grid", 12, {"objet": "caillou", "pile": [{"taille": 4}]})
	w.open_inventory()
	await shot(folder, "inventaire_creatif")
	w.close_inventory(false)
	w.open_gift()
	await shot(folder, "cadeau_objets")
	w.gift_ui.choose("noisette")
	w.gift_ui.set_amount(12)
	await shot(folder, "cadeau_combien")
	w.close_gift()
	# 0.0.9.15 (#353) : O + F, l'épieu sans rien en main : la loupe « Trouver » sous chaque objet qui manque.
	w.set_game_mode(Inventory.SURVIVAL)
	for place in inv.carried_places():
		inv.put(place[0], place[1], {})
	w.open_crafting()
	w.crafting_ui.action = "epieu"
	w.crafting_ui.refresh()
	await shot(folder, "fabrication_trouver")
	w.close_crafting(false)
	quit(0)
