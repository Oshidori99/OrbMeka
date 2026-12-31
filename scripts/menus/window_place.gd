extends RefCounted
# La place de la fenêtre du jeu (0.1.4, #507) : la lire, et savoir où la remettre avec les écrans d'aujourd'hui. Ne charge rien d'autre : first_window.gd s'en sert avant
# tout le reste du jeu. Ce qui l'écrit et la suit pendant le jeu : full_screen.gd.
# Qui joue (0.1.4.1, #460) : chargé seulement s'il y a plusieurs personnes ici.
const PEOPLE := "res://scripts/menus/people.gd"
const PEOPLE_HOME := "personnes"
const LEAST := Vector2i(800, 450)
# Ce qui doit se voir de sa barre de titre, en largeur, pour l'attraper à côté de ses trois boutons.
const GRIP := 200
# Au-delà, ce n'est pas une place : un fichier abîmé.
const FAR := 100000
const FULL := Window.MODE_EXCLUSIVE_FULLSCREEN

# Les écrans, sans la barre des tâches, le principal d'abord.
static func screens() -> Array:
	var all := range(DisplayServer.get_screen_count())
	var main := DisplayServer.get_primary_screen()
	if main in all:
		all.erase(main)
		all.push_front(main)
	return all.map(func(index: int) -> Rect2i: return DisplayServer.screen_get_usable_rect(index))

# La hauteur de sa barre de titre : sa place est celle du jeu, dessous.
static func bar_of(window: Window) -> int:
	return clampi(window.position.y - window.get_position_with_decorations().y, 0, 200)

static func rect_of(window: Window) -> Rect2i:
	return Rect2i(window.position, window.size)

# Ouverte exprès hors des écrans (captures, mesures) : ni remise, ni notée.
static func aside(window: Window, all: Array) -> bool:
	return not most(rect_of(window), all).has_area()

# La fenêtre, là, agrandie ou en plein écran : ce qui l'est déjà ne bouge pas (Windows ne déplace pas une fenêtre agrandie, et le moteur la croirait plus petite).
static func put(window: Window, rect: Rect2i, large: bool, whole: bool) -> void:
	var mode := FULL if whole else (Window.MODE_MAXIMIZED if large else Window.MODE_WINDOWED)
	if window.mode == mode and mode != Window.MODE_WINDOWED:
		return
	if window.mode != Window.MODE_WINDOWED:
		window.mode = Window.MODE_WINDOWED
	if rect.has_area() and rect_of(window) != rect:
		window.size = rect.size
		window.position = rect.position
	if mode != Window.MODE_WINDOWED:
		window.mode = mode

# Ce que dit le fichier, vérifié : {rect, large, screen} ; {} : rien, ou abîmé.
static func clean(place: Variant) -> Dictionary:
	if not place is Dictionary:
		return {}
	var rect := _read_rect([place.get("x"), place.get("y"), place.get("largeur"), place.get("hauteur")])
	if not rect.has_area():
		return {}
	return {"rect": rect, "large": place.get("agrandie") is bool and place.agrandie, "screen": _read_rect(place.get("ecran"))}

static func _read_rect(numbers: Variant) -> Rect2i:
	if not numbers is Array or numbers.size() != 4 or not numbers.all(func(each: Variant) -> bool: return (each is int or each is float) and absf(each) <= FAR):
		return Rect2i()
	var rect := Rect2i(int(numbers[0]), int(numbers[1]), int(numbers[2]), int(numbers[3]))
	return rect if rect.size.x > 0 and rect.size.y > 0 else Rect2i()

# Où la remettre aujourd'hui. all : les écrans, le principal d'abord ; bar : sa barre de titre ; least : sa plus petite taille ; whole : elle prendra tout l'écran, donc
# surtout sur le bon.
static func placed(place: Dictionary, all: Array, bar: int, least: Vector2i, whole := false) -> Rect2i:
	var rect: Rect2i = place.rect
	if all.is_empty():
		return rect
	var before: Rect2i = place.screen
	var screen := most(before if before.has_area() else rect.grow_side(SIDE_TOP, bar), all)
	var gone := not screen.has_area()
	if gone:
		screen = all[0]
	var room := Rect2i(screen.position + Vector2i(0, bar), screen.size - Vector2i(0, bar))
	var size := rect.size.min(room.size).max(least)
	if gone:
		return Rect2i(room.position + ((room.size - size) / 2).max(Vector2i.ZERO), size)
	var here := Rect2i(rect.position, size)
	# Le même écran : la même place, même un peu dehors si le joueur l'a voulu. Un écran qui a changé : toute dedans.
	if (screen == before or not before.has_area()) and in_reach(here, all, bar) and (not whole or most(here, all) == screen):
		return here
	return Rect2i(here.position.min(room.end - size).max(room.position), size)

# L'écran qui en montre le plus ; vide : aucun.
static func most(rect: Rect2i, all: Array) -> Rect2i:
	var best := Rect2i()
	var seen := 0
	for screen: Rect2i in all:
		var part := screen.intersection(rect).get_area()
		if part > seen:
			seen = part
			best = screen
	return best

static func in_reach(rect: Rect2i, all: Array, bar: int) -> bool:
	var strip := Rect2i(rect.position - Vector2i(0, bar), Vector2i(rect.size.x, maxi(bar, 1)))
	return all.any(func(screen: Rect2i) -> bool:
		var part := screen.intersection(strip)
		return part.size.y == strip.size.y and part.size.x >= mini(GRIP, strip.size.x))

# --- Avant tout le reste (first_window.gd) ---

# Où seront les réglages du joueur, sans charger instances.gd (0,3 s) : lancé par OrbMeka Bureau, ils sont dans user:// ; ouvert depuis le dossier d'une instance, dans
# celle-là ; sinon, dans la dernière choisie. "" : on ne sait pas. Une erreur ici ne coûte qu'un saut de la fenêtre : full_screen.gd relit tout, avec les vraies règles.
static func settings_folder(user := OS.get_user_data_dir(), program := OS.get_executable_path(), given := OS.get_environment("ORBMEKA_INSTANCE")) -> String:
	if not given.is_empty():
		return user.path_join("parametres")
	var path := program.replace("\\", "/").get_base_dir().get_base_dir()
	if path.to_lower().ends_with("/launcher/versions"):
		return path.get_base_dir().get_base_dir().path_join("parametres")
	var root := user.get_base_dir().path_join("OrbMeka-bureau/instances")
	var chosen: Variant = _read(root.path_join("derniere-instance-ouverte.json")).get("choisie")
	if not chosen is String or chosen.is_empty() or chosen.is_absolute_path() or ".." in chosen:
		return ""
	return root.path_join(chosen).path_join("parametres")

static func _read(path: String) -> Dictionary:
	var parser := JSON.new()
	if not FileAccess.file_exists(path) or parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	return parser.data

# Seulement lire : rien ne se range ni ne s'écrit ici.
static func early(window: Window, folder: String, all: Array) -> void:
	if folder.is_empty() or aside(window, all):
		return
	# Celle de la dernière personne utilisée (0.1.4.1, #460).
	if DirAccess.dir_exists_absolute(folder.path_join(PEOPLE_HOME)):
		folder = load(PEOPLE).folder_now(folder)
	var place := clean(_read(folder.path_join("menus/menus.json")).get("fenetre"))
	var whole: bool = str(_read(folder.path_join("video/affichage-et-qualite.json")).get("window_mode", "")) == "full"
	if place.is_empty():
		if whole:
			put(window, Rect2i(), false, true)
		return
	window.min_size = LEAST
	put(window, placed(place, all, bar_of(window), LEAST, whole or place.large), place.large, whole)
