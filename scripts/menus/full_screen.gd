extends Node
# Plein écran du jeu, sur Windows (0.1.3.11, #505, demande de l'utilisateur) : le réglage de Paramètres > Vidéo, et F11 partout (accueil, partie, pause, carnet, écran
# de départ). Appliqué dès que les réglages du joueur sont lus (user_settings.gd), avant la première image. Jamais sur le Web (F11 y est au navigateur), ni dans
# OrbMeka Bureau, ni dans les essais (--script, sans fenêtre).
# EXCLUSIVE_FULLSCREEN plutôt que FULLSCREEN : celui-ci garde sous Windows un bord d'un point, qui se voit en bas ou sur les côtés, et empêche Windows d'envoyer
# l'image directement à l'écran. La résolution de l'écran ne change dans aucun des deux.
# Le réglage dit comment le jeu s'ouvre ; « Basculer », F11 et Échap changent l'écran pour maintenant seulement (choix de l'utilisateur).
# Échap tenu une seconde sort aussi du plein écran, partout (choix de l'utilisateur). On ne sait qu'au relâchement si l'appui est court : en plein écran, il est donc
# retenu ici, puis rejoué tel quel. En fenêtre, Échap n'est jamais retenu.
const Files = preload("res://scripts/launcher/safe_files.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const KEY := "window_mode"
const WHOLE := "full"
const FRAMED := "window"
const FULL := Window.MODE_EXCLUSIVE_FULLSCREEN

static var current: Node

var settings: RefCounted
var window: Window
# Vrai : F11 ne fait rien maintenant (Paramètres, une touche en train d'être choisie).
var refuses := Callable()
# Les essais mettent les leurs.
var screens := func() -> Array:
	return range(DisplayServer.get_screen_count()).map(func(index: int) -> Rect2i: return DisplayServer.screen_get_usable_rect(index))
# Vrai : une partie est ouverte, ou s'ouvre (Paramètres).
var playing := Callable()
# Le réglage appliqué en dernier.
var _asked := FRAMED
# La bascule du moment a déjà servi dans une partie.
var _served := false
var _full := false
# La fenêtre d'avant le plein écran : sa place et sa taille quand elle n'est pas agrandie, et si elle l'était. Le moteur oublie « agrandie » quand la fenêtre se réduit.
var _rect := Rect2i()
var _large := false
const HOLD_MS := 1000
# Le temps réel, jamais celui du jeu (pause, images lentes). Les essais mettent le leur.
var clock := func() -> int: return Time.get_ticks_msec()
# Échap, retenu : l'appui à rejouer, et depuis quand.
var _held: InputEventKey
var _held_at := 0
# L'appui a déjà servi, ou il est oublié : ses répétitions et son relâchement ne vont à personne.
var _spent := false
var _replaying := false

# Vrai : cette fenêtre prend tout l'écran (la croix rouge de leave_cross.gd ne se montre que là).
static func on(which: Window) -> bool:
	return which != null and which.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

# Le réglage se montre.
static func offered() -> bool:
	return not OS.has_feature("web") and not Desk.on()

# Il peut agir sur une vraie fenêtre. Dans l'éditeur, le jeu montré dans son onglet n'a pas de fenêtre à lui.
static func works() -> bool:
	return OS.has_feature("windows") and not Desk.on() and not Files.trying() and DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()

# Les réglages du joueur, lus ou changés : la fenêtre les suit.
static func follow(from: RefCounted) -> void:
	if current == null:
		if not works():
			return
		current = load("res://scripts/menus/full_screen.gd").new()
		current.window = (Engine.get_main_loop() as SceneTree).root
		current.window.add_child.call_deferred(current)
	current.use(from)

func _init() -> void:
	name = "FullScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	window.size_changed.connect(_note_place)
	# Toujours le dernier : il reçoit F11 avant l'écran de départ, les menus et la partie.
	get_parent().child_entered_tree.connect(func(_child: Node) -> void: _go_last.call_deferred())
	_note_place()
	set_process(false)

func _exit_tree() -> void:
	if current == self:
		current = null

func _go_last() -> void:
	if is_inside_tree() and get_index() != get_parent().get_child_count() - 1:
		get_parent().move_child(self, -1)

func use(from: RefCounted) -> void:
	settings = from
	# Appelé à chaque enregistrement : un autre réglage qui change n'annule pas une bascule.
	if settings.values[KEY] != _asked:
		apply()

func toggle() -> void:
	if refuses.is_valid() and refuses.call():
		return
	_change(not _full)

# Échap : à l'accueil (app.gd, _cancel_page), ou tenu. En fenêtre : rien.
func leave() -> void:
	if _full:
		_change(false)

# « Basculer », F11 et Échap : pour maintenant. Le réglage et son fichier ne changent pas.
func _change(full: bool) -> void:
	_served = playing.is_valid() and playing.call()
	_show(full)

# Un monde s'ouvre (app.gd). Une bascule faite dans les menus tient en y entrant ; celle qui a déjà servi dans une partie est finie : le réglage reprend.
func world_opens() -> void:
	if _served:
		apply()
	else:
		_served = true

# L'écran comme le dit le réglage.
func apply() -> void:
	_asked = settings.values[KEY]
	_served = false
	_show(_asked == WHOLE)

func _show(full: bool) -> void:
	if full == _full:
		return
	_forget()
	if full:
		_note_place()
		_large = window.mode == Window.MODE_MAXIMIZED
		_full = true
		window.mode = FULL
		return
	window.mode = Window.MODE_WINDOWED
	if _rect.has_area():
		window.size = _rect.size
		# Un écran débranché depuis : la place que Windows lui donne.
		if screens.call().any(func(screen: Rect2i) -> bool: return screen.intersects(_rect)):
			window.position = _rect.position
	if _large:
		window.mode = Window.MODE_MAXIMIZED
	_full = false

func _note_place() -> void:
	if not _full and window.mode == Window.MODE_WINDOWED:
		_rect = Rect2i(window.position, window.size)

func _notification(what: int) -> void:
	if window == null:
		return
	if what == NOTIFICATION_WM_POSITION_CHANGED:
		_note_place()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_come_back.call_deferred()
	elif what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		# Le relâchement se fera peut-être ailleurs.
		_forget()

# Réduite, puis rouverte en fenêtre (finish_first.gd, quand le joueur l'avait déjà réduite) : de nouveau tout l'écran.
func _come_back() -> void:
	if _full and not on(window) and window.mode != Window.MODE_MINIMIZED:
		window.mode = FULL

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or _replaying:
		return
	if KEY_F11 in [event.keycode, event.physical_keycode]:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			toggle()
	elif event.keycode == KEY_ESCAPE and _keeps_escape(event):
		get_viewport().set_input_as_handled()

# Vrai : cet Échap est pour le plein écran, personne d'autre ne le reçoit maintenant.
func _keeps_escape(event: InputEventKey) -> bool:
	if event.pressed and not event.echo:
		_spent = false
		_held = event.duplicate() if _full else null
		_held_at = clock.call()
		set_process(_held != null)
		return _held != null
	if event.pressed:
		return _held != null or _spent
	if _held != null:
		# Relâché avant que la seconde soit vue : un appui court. Après l'événement en cours, pas dedans.
		_replay.call_deferred(_held, event.duplicate())
		_held = null
		set_process(false)
		return true
	var mine := _spent
	_spent = false
	return mine

func _process(_delta: float) -> void:
	if _held != null and clock.call() - _held_at >= HOLD_MS:
		_forget()
		leave()

func _forget() -> void:
	if _held != null:
		_held = null
		_spent = true
	set_process(false)

# Par le même chemin qu'une vraie touche : petites fenêtres, champs, menus, partie.
func _replay(press: InputEventKey, release: InputEventKey) -> void:
	_replaying = true
	for event: InputEventKey in [press, release]:
		if is_inside_tree():
			get_viewport().push_input(event)
	_replaying = false
