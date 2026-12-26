extends "res://scripts/menus/app_controls.gd"
# Menus du jeu : le lien avec l'écran de départ et le launcher (0.1.3.1, #251), qui sont à part (scripts/launcher/). Le jeu
# normal commence par eux (scenes/start.tscn), qui préparent ces menus en dessous ; lancés seuls (tests, outils), les menus
# créent cet écran seulement si on le demande.
const StartScreen = preload("res://scripts/launcher/start_screen.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
# Les pages où la croix ramène au bureau (0.1.3.3) : ni les questions, ni pendant un chargement ; en partie : #196.
const DESK_PAGES := ["home", "history", "worlds", "create", "custom_world", "world_settings", "copies", "folder_properties", "settings"]

var start_screen: Node
# Paramètres ou Mondes ouverts depuis le launcher : en les fermant, on y revient.
var from_launcher := false
var desk_button: Button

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

# --- « Reprendre mes anciens mondes » (0.1.3.6, #448) : ceux du dossier OrbMeka, tant qu'ils n'ont pas tous été copiés dans « Mon jeu » ---

var old_worlds_button: Button

func _build_old_worlds_button(parent: Node) -> void:
	old_worlds_button = Button.new()
	old_worlds_button.text = "Reprendre mes anciens mondes"
	old_worlds_button.icon = MenuImages.texture("mondes_reprendre")
	old_worlds_button.add_theme_constant_override("icon_max_width", 30)
	old_worlds_button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	old_worlds_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	old_worlds_button.pressed.connect(func() -> void: start().take_old_worlds())
	parent.add_child(old_worlds_button)

func _show_old_worlds_button() -> void:
	if old_worlds_button != null:
		old_worlds_button.visible = world_subfolder.is_empty() and load("res://scripts/launcher/instances.gd").old_worlds_left()

func _build_desk_button() -> void:
	desk_button = LauncherTheme.cross(LauncherTheme.TO_DESK, leave_to_desk)
	menu_root.add_child(desk_button)
	LauncherTheme.in_corner(desk_button)
	_sounds().attach(desk_button)

func _show_desk_button() -> void:
	desk_button.visible = page in DESK_PAGES and not is_instance_valid(active_world)

# D'un coup, de n'importe quelle page ; elle est quittée comme avec « Retour » (les réglages s'appliquent).
func leave_to_desk() -> void:
	from_launcher = false
	if page != "home":
		show_page("home")
	start().open("start")

# L'écran de départ passe devant : menus cachés et muets, plus de 3D à dessiner ; ils continuent de se préparer.
func go_under_start() -> void:
	under_start = true
	from_launcher = false
	menu_root.hide()
	_send_combos(key_combos.release_all())
	_listen(false)
	GameMusic.of(self).ask("")

# L'écran de départ s'en va ; wanted : la page à ouvrir (« home », l'accueil, pour Jouer ; plus le dernier monde depuis la 0.1.3.3).
func leave_start(wanted: String) -> void:
	under_start = false
	_listen(true)
	menu_root.show()
	show_page(wanted)
	from_launcher = wanted != "home"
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

# Définies plus loin (app.gd).
func _shelves() -> RefCounted:
	return null

func shelves_on() -> bool:
	return false

func is_old_world(_item: Dictionary) -> bool:
	return false
