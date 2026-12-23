extends SceneTree
# 0.1.1.1 (#272, #325) : le Carnet de route, onglet par onglet, puis la page des animaux (Survie, Créatif), avec des
# souvenirs d'exemple. Fenêtre hors écran, sans clavier ni souris (jamais capturée) :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/capture_carnet.gd -- <dossier> [taille du texte]
const Essais = preload("res://tools/essais.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const CarnetUI = preload("res://scripts/items/carnet_ui.gd")

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	call_deferred("_run")

func shot(folder: String, name: String) -> void:
	for index in range(6):
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else Essais.captures()
	var book := Carnet.new()
	for id in ["tresser", "eclat", "feu_monte", "deplacer", "inventaire", "cailloux", "fibres"]:
		book.mark(id)
	var ui := CarnetUI.new()
	ui.setup(book, float(args[1]) if args.size() > 1 else 1.0)
	root.add_child(ui)
	ui.meetings = {
		"ecureuil": {"premier_jour": 0, "premiere_heure": 512, "vus": 7, "nourris": 5, "repas": {"noisette": 4, "noisette_decortiquee": 1}, "caresses": 3, "balles": 2, "pelote": 1, "combattus": 1, "confiance_min": 0.12, "confiance_max": 0.74},
		"rat_demon": {"premier_jour": 1, "premiere_heure": 1290, "vus": 2, "combattus": 6, "battus": 1},
	}
	ui.open()
	await shot(folder, "carnet_fabrication")
	ui.choose("inventaire")
	for id in ["commandes", "recuperer", "animaux"]:
		ui.choose_tab(id)
		if id == "commandes":
			ui.choose("inventaire")
		await shot(folder, "carnet_" + id)
	ui.animals_page.choose("rat_demon")
	await shot(folder, "carnet_animaux_rat")
	ui.creative = true
	ui.refresh()
	ui.animals_page.choose("brioche")
	await shot(folder, "carnet_animaux_creatif")
	quit()
