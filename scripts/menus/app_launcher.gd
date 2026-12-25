extends "res://scripts/menus/app_controls.gd"
# Menus du jeu : le lien avec l'écran de départ et le launcher (0.1.3.1, #251), qui sont à part (scripts/launcher/). Le jeu
# normal commence par eux (scenes/start.tscn), qui préparent ces menus en dessous ; lancés seuls (tests, outils), les menus
# créent cet écran seulement si on le demande.
const StartScreen = preload("res://scripts/launcher/start_screen.gd")

var start_screen: Node
# Paramètres ou Mondes ouverts depuis le launcher : en les fermant, on y revient.
var from_launcher := false

func start() -> Node:
	if start_screen == null:
		start_screen = StartScreen.new()
		start_screen.app = self
		start_screen.settings = settings
		add_child(start_screen)
	return start_screen

# « Aller au launcher » (accueil).
func open_launcher() -> void:
	if not is_instance_valid(active_world):
		start().open("launcher")

# L'écran de départ passe devant : menus cachés et muets, plus de 3D à dessiner ; ils continuent de se préparer.
func go_under_start() -> void:
	under_start = true
	from_launcher = false
	menu_root.hide()
	_send_combos(key_combos.release_all())
	_listen(false)
	GameMusic.of(self).ask("")

# L'écran de départ s'en va ; page : la page à ouvrir, ou « continue » : le dernier monde joué.
func leave_start(wanted: String) -> void:
	under_start = false
	_listen(true)
	menu_root.show()
	if wanted == "continue":
		continue_last_world()
	else:
		show_page(wanted)
		from_launcher = wanted != "home"
	if not is_instance_valid(active_world) and page != "loading":
		GameMusic.of(self).ask("accueil", true)

func _listen(on: bool) -> void:
	set_process_input(on)
	set_process_unhandled_input(on)
	set_process_unhandled_key_input(on)

func _back_to_launcher() -> bool:
	if not from_launcher or is_instance_valid(active_world):
		return false
	from_launcher = false
	start().open("launcher")
	return true

# Le monde ouvert le plus récemment : {"list": sa liste, "id"} ; {} si aucun n'a encore été ouvert.
func last_world() -> Dictionary:
	var found := {}
	var latest := ""
	var shelf: RefCounted = _shelves()
	for list: String in WorldShelves.LISTS if shelves_on() else ["default"]:
		var worlds: RefCounted = shelf.catalogs[list]
		for item: Dictionary in worlds.worlds:
			# « 2026-12-24T18:05:00 » : l'ordre des lettres est celui du temps.
			var opened := str(Catalog.WorldMetadata.read_stats(worlds.world_folder(item.id)).get("derniere_ouverture", ""))
			if opened > latest:
				latest = opened
				found = {"list": list, "id": item.id}
	return found

# « Jouer » peut répondre tout de suite ? Oui s'il n'y a pas de monde à rouvrir, ou seulement un avertissement à montrer ;
# sinon, une fois le code du monde lu en arrière-plan (demandé ici si ce n'est pas déjà fait).
func can_continue() -> bool:
	var last := last_world()
	if last.is_empty() or is_newer_world(last.id) or is_old_world(_shelves().catalogs[last.list].find_world(last.id)):
		return true
	read_world_ahead()
	return world_read()

func world_read() -> bool:
	return ResourceLoader.load_threaded_get_status(WORLD_SCENE_PATH) != ResourceLoader.THREAD_LOAD_IN_PROGRESS

# « Jouer » de l'écran de départ : le dernier monde, ou l'accueil du jeu la première fois.
func continue_last_world() -> void:
	var last := last_world()
	if last.is_empty():
		show_page("home")
		return
	world_list_name = last.list
	world_subfolder = ""
	catalog = _shelves().catalogs[last.list]
	open_checked_world(last.id)

# Définies plus loin (app.gd).
func _shelves() -> RefCounted:
	return null

func shelves_on() -> bool:
	return false

func is_newer_world(_id: String) -> bool:
	return false

func is_old_world(_item: Dictionary) -> bool:
	return false

func open_checked_world(_id: String) -> void:
	pass
