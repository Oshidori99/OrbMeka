extends "res://scripts/menus/app_controls.gd"
# Menus du jeu : le lien avec l'écran de départ et le launcher (0.1.3.1, #251), qui sont à part (scripts/launcher/). Le jeu
# normal commence par eux (scenes/start.tscn), qui préparent ces menus en dessous ; lancés seuls (tests, outils), les menus
# créent cet écran seulement si on le demande.
# 0.1.3.9 (#237) : sur Windows (GameDoor.on), le bureau et le launcher sont un autre programme, OrbMeka Bureau : l'accueil l'ouvre ou le propose (desk_offer.gd), et
# quitter le jeu le ferme vraiment (leaving.gd ; en plein écran, dans une partie : leave_cross.gd). Ailleurs, rien n'a changé.
const GameDoor = preload("res://scripts/launcher/game_door.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const StartScreen = preload("res://scripts/launcher/start_screen.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
# Les pages où la croix ramène au bureau (0.1.3.3) : ni les questions, ni pendant un chargement ; en partie : #196.
const DESK_PAGES := ["home", "history", "worlds", "create", "custom_world", "world_settings", "copies", "folder_properties", "settings"]

var start_screen: Node
# Paramètres ou Mondes ouverts depuis le launcher : en les fermant, on y revient.
var from_launcher := false
var desk_button: Button
# Windows seulement ; null ailleurs.
var desk_offer: VBoxContainer
var leaving: CanvasLayer
var leave_cross: CanvasLayer
var home_news: RichTextLabel

func start() -> Node:
	if start_screen == null:
		start_screen = StartScreen.new()
		start_screen.app = self
		start_screen.settings = settings
		add_child(start_screen)
	return start_screen

# « Aller au launcher » (accueil) ; sur Windows, « OrbMeka Bureau » (desk_offer.gd).
func open_launcher() -> void:
	if not is_instance_valid(active_world):
		start().open("launcher")

func _build_launcher_button(home: Node) -> void:
	if not GameDoor.on():
		launcher_button = _button("Aller au launcher", home, open_launcher)
		return
	desk_offer = preload("res://scripts/menus/desk_offer.gd").new()
	desk_offer.app = self
	home.add_child(desk_offer)
	desk_offer.build()
	launcher_button = desk_offer.button

# Ce qu'Instances a laissé à dire en ouvrant le jeu (« Mon jeu » passée à une nouvelle version du jeu…), avant dans la page Instances : une fois, sous le numéro de version.
func _build_home_news(home: Node) -> void:
	home_news = _text_label()
	home_news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_news.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_news.visible = false
	home.add_child(home_news)

# L'accueil s'affiche, vraiment à l'écran ; again : il y était déjà.
func _arrive_home(again: bool) -> void:
	if not GameDoor.on() or under_start:
		return
	if not again or not Instances.news.is_empty():
		home_news.text = Instances.news
		home_news.visible = not Instances.news.is_empty()
		Instances.news = ""
	desk_offer.arrive()

func _build_leaving() -> void:
	if not GameDoor.on():
		return
	leaving = preload("res://scripts/menus/leaving.gd").new()
	leaving.app = self
	add_child(leaving)
	leave_cross = preload("res://scripts/menus/leave_cross.gd").new()
	leave_cross.app = self
	add_child(leave_cross)
	# La croix de Windows : le jeu enregistre et attend d'abord (app.gd, _notification).
	get_tree().auto_accept_quit = false

func is_leaving() -> bool:
	return leaving != null and leaving.on

# Ces menus s'en vont sans que le programme s'arrête (l'écran de départ est refait) : la croix de Windows ferme de nouveau toute seule.
func _exit_tree() -> void:
	if leaving != null:
		get_tree().auto_accept_quit = true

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
	desk_button = LauncherTheme.cross("Quitter le jeu", quit_game) if GameDoor.on() else LauncherTheme.cross(LauncherTheme.TO_DESK, leave_to_desk)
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
	from_launcher = wanted != "home" and not GameDoor.on()
	GameMusic.of(self).ask("accueil", true)
	if not Instances.going.is_empty():
		_arrive_by_shortcut()

# --- En visite (OrbMeka Bureau 0.3, #451) : un raccourci ouvre son monde dans son instance à lui, et rien que lui. « Mes mondes » et l'accueil de là-bas ne se
# montrent pas : y arriver, c'est revenir d'où l'on vient (Instances.going) ---

# Le jeu d'ici s'en va : plus aucune page ne s'ouvre.
var passing := false

# Pourquoi on ne peut pas y aller ; "" : on y va. shortcut et found : world_shortcuts.gd (list, find).
func visit_world(shortcut: Dictionary, found: Dictionary) -> String:
	if passing or is_instance_valid(active_world) or start_screen == null or not start_screen.alone:
		return "Ce monde s'ouvre depuis « Mes mondes »."
	var why := Instances.why_not_visit(found.instance)
	if why.is_empty():
		Instances.going = {"back": Instances.here, "id": shortcut.id, "name": found.name, "file": shortcut.file}
		_pass_to(found.instance)
	return why

func _pass_to(path: String) -> void:
	passing = true
	start_screen.pass_to(path)

# Vrai : on était en visite, et on rentre. words : à dire là-bas. Jamais avec un monde ouvert : return_to_worlds l'enregistre et le ferme d'abord.
func leaves_visit(words := "") -> bool:
	if str(Instances.going.get("back", "")).is_empty() or Instances.going.has("id") or under_start or is_instance_valid(active_world):
		return false
	if not words.is_empty():
		Instances.going.words = words
	if not passing:
		_pass_to(Instances.going.back)
	return true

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
func quit_game() -> void:
	pass

func _shelves() -> RefCounted:
	return null

func shelves_on() -> bool:
	return false

func is_old_world(_item: Dictionary) -> bool:
	return false

func _arrive_by_shortcut() -> void:
	pass
