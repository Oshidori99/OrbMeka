extends SceneTree
# 0.1.2.3 (#375, #422) : tous les menus où l'on choisit, pour juger d'un coup d'œil les boutons (normal, souris dessus,
# choisi, grisé) : fabrication (Tailler → Éclat, un silex choisi), inventaire, menu des actions, carnet et ses animaux,
# Paramètres et création d'un monde (dans les thèmes demandés),
# grande carte, cadeau, et panneau de commandes (#199). Fenêtre hors écran, sans clavier ni souris (jamais
# capturée), réglages d'essai :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_boutons.gd -- <dossier> [début du nom des images] [thèmes : dark,default,light] [jeu, menus, panneau ou tout]
# Rendu du Web : ajouter --rendering-method gl_compatibility.
const Essais = preload("res://tools/essais.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const CarnetUI = preload("res://scripts/items/carnet_ui.gd")

var folder := ""
var start := ""
var trial_name := "capture-boutons-%d" % OS.get_process_id()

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
	await frames(10)
	root.get_texture().get_image().save_png(folder.path_join(start + name + ".png"))
	print("CAPTURE ", start + name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	start = args[1] if args.size() > 1 else ""
	var modes: PackedStringArray = (args[2] if args.size() > 2 else "default").split(",")
	var part: String = args[3] if args.size() > 3 else "tout"
	if part in ["jeu", "tout"]:
		await _game()
		await _notebook()
	if part in ["menus", "tout"]:
		await _menus(modes)
	if part in ["panneau", "tout"]:
		await _panel(modes)
	quit()

func _game() -> void:
	var w: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await frames(90)
	w.player.set_physics_process(false)
	w.set_game_mode(Inventory.CREATIVE)
	w.open_crafting()
	var ui = w.crafting_ui
	ui.choose_action("tailler")
	ui.choose_in_group("tailler", "eclat")
	await shot("fabrication_eclat")
	for role: String in ui._roles():
		var list: Array = ui._list(role)
		if not ui.picks.has(role) and not list.is_empty():
			ui.pick(role, list[0])
	await shot("fabrication_eclat_pierre")
	w.close_crafting(false)
	w.inventory.put("grid", 0, {"objet": "terre", "nombre": 99})
	w.open_inventory()
	await shot("inventaire")
	w.close_inventory(false)
	w.action_menu.open(1, 0)
	await shot("menu_actions")
	w.action_menu.close()
	# Survie, rien en main : la loupe « Trouver » à côté de ce qui manque.
	w.set_game_mode(Inventory.SURVIVAL)
	for place in w.inventory.carried_places():
		w.inventory.put(place[0], place[1], {})
	w.open_crafting()
	ui.choose_action("tailler")
	await shot("fabrication_loupe")
	w.close_crafting(false)
	w.queue_free()
	await frames(3)

func _notebook() -> void:
	var book := Carnet.new()
	for id in ["tresser", "eclat", "deplacer", "inventaire", "cailloux", "fibres"]:
		book.mark(id)
	var ui := CarnetUI.new()
	ui.setup(book, 1.0)
	root.add_child(ui)
	ui.meetings = {"ecureuil": {"premier_jour": 0, "premiere_heure": 512, "vus": 7, "nourris": 5}, "rat_demon": {"premier_jour": 1, "premiere_heure": 1290, "vus": 2}}
	ui.open()
	ui.choose("hache" if ui.tiles.has("hache") else "eclat")
	await shot("carnet")
	ui.choose_tab("animaux")
	await shot("carnet_animaux")
	ui.queue_free()
	await frames(3)

func _menus(modes: PackedStringArray) -> void:
	var trial := Essais.dossier(trial_name)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	app.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	app.catalog.worlds.append({"id": "essai", "name": "Essai", "seed": 123, "game_mode": "survival"})
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await frames(5)
	for mode in modes:
		app.settings.values.theme_mode = mode
		app.apply_appearance()
		app.show_page("settings")
		app.show_settings_section("video")
		await shot("parametres_" + mode)
		app.show_settings_page("Menus")
		await shot("parametres_menus_" + mode)
		app.show_page("create")
		await shot("creation_" + mode)
		app.show_page("worlds")
		# Deux boutons grisés, à côté des mêmes en état de marche.
		app.open_button.disabled = true
		app.rename_button.disabled = true
		await shot("mondes_" + mode)
	app.queue_free()
	await frames(3)
	Essais.effacer(trial_name)

# Le panneau de commandes, la grande carte et le cadeau. Le monde est posé directement, sans entrer en partie : c'est l'entrée
# (open_world, resume_game) qui prend la souris.
func _panel(modes: PackedStringArray) -> void:
	var trial := Essais.dossier(trial_name)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	app.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	var w: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await frames(90)
	w.player.set_physics_process(false)
	w.set_game_mode(Inventory.CREATIVE)
	app.menu_root.hide()
	w.open_map()
	await shot("grande_carte")
	w.close_map(false)
	w.open_gift()
	await shot("cadeau")
	w.gift_ui.hide()
	w.gift_open = false
	app.menu_root.show()
	app.active_world = w
	for mode in modes:
		app.settings.values.theme_mode = mode
		# 5e argument : la taille du texte en px (13 par défaut).
		var args := OS.get_cmdline_user_args()
		if args.size() > 4:
			app.settings.values.text_px = float(args[4])
			app.layout_values.text_px = float(args[4])
		app.apply_appearance()
		app.page = "playing"
		app.open_commands()
		await shot("panneau_" + mode)
		for path: String in ["monde/temps/heure", "monde/temps/journees", "monde/copier", "monde/", "joueur/", "joueur/creuser", "joueur/creuser/main", "joueur/creuser/pioche_pierre", "joueur/bois/eclats", "joueur/recolter/eclats", "joueur/fabriquer", "joueur/manger", "joueur/feu/durees", "joueur/usure", "monde/regles/dangers", "monde/regles/dangers/", "monde/regles/dangers/animaux", "monde/regles/dangers/ortie", "ouvrir/menus", "ouvrir/sons", "ouvrir/sons/terrain"]:
			app.commands_panel.open_folder(path.trim_suffix("/"), path.ends_with("/"))
			await shot("panneau_%s_%s" % [path.trim_suffix("/").get_file() + ("_tout" if path.ends_with("/") else ""), mode])
		w.set_game_mode(Inventory.SURVIVAL)
		app.commands_panel.open_folder("")
		await shot("panneau_survie_" + mode)
		# 0.1.2.4 : l'avertissement avant le premier passage en Créatif (Paramètres → Monde).
		var made: Dictionary = app.catalog.create_world("")
		app.catalog.set_game_mode(made.id, Inventory.SURVIVAL)
		app.current_world_id = made.id
		app.show_page("settings")
		app.show_settings_section("world")
		app.ask_world_game_mode(Inventory.CREATIVE)
		await shot("avertissement_creatif_" + mode)
		w.set_game_mode(Inventory.CREATIVE)
	Essais.effacer(trial_name)
