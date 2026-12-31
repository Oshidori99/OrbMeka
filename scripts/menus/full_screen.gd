extends Node
# Plein écran du jeu, sur Windows (0.1.3.11, #505, demande de l'utilisateur) : le réglage de Paramètres > Vidéo, et F11 partout (accueil, partie, pause, carnet, écran
# de départ). Appliqué dès que les réglages du joueur sont lus (user_settings.gd), avant la première image. Jamais sur le Web (F11 y est au navigateur), ni dans
# OrbMeka Bureau, ni dans les essais (--script, sans fenêtre).
# EXCLUSIVE_FULLSCREEN plutôt que FULLSCREEN : celui-ci garde sous Windows un bord d'un point, qui se voit en bas ou sur les côtés, et empêche Windows d'envoyer
# l'image directement à l'écran. La résolution de l'écran ne change dans aucun des deux.
# Le réglage dit comment le jeu s'ouvre ; « Basculer », F11 et Échap changent l'écran pour maintenant seulement (choix de l'utilisateur).
# Échap tenu une seconde sort aussi du plein écran, partout (choix de l'utilisateur). On ne sait qu'au relâchement si l'appui est court : en plein écran, il est donc
# retenu ici, puis rejoué tel quel. En fenêtre, Échap n'est jamais retenu.
# 0.1.4 (#507) : la fenêtre se rouvre comme on l'a laissée : sa taille, sa place, son écran, agrandie ou non (plus bas, « Comme on l'a laissée »).
const Files = preload("res://scripts/launcher/safe_files.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Place = preload("res://scripts/menus/window_place.gd")
const KEY := "window_mode"
const WHOLE := "full"
const FRAMED := "window"
const FULL := Place.FULL

static var current: Node

var settings: RefCounted
var window: Window
# Vrai : F11 ne fait rien maintenant (Paramètres, une touche en train d'être choisie).
var refuses := Callable()
# Les essais mettent les leurs.
var screens := Place.screens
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
	_later = Timer.new()
	_later.one_shot = true
	_later.wait_time = REST
	_later.ignore_time_scale = true
	_later.timeout.connect(_keep)
	add_child(_later)
	window.size_changed.connect(_note_place)
	# Toujours le dernier : il reçoit F11 avant l'écran de départ, les menus et la partie.
	get_parent().child_entered_tree.connect(func(_child: Node) -> void: _go_last.call_deferred())
	_note_place()
	set_process(false)

func _exit_tree() -> void:
	_keep()
	if current == self:
		current = null

func _go_last() -> void:
	if is_inside_tree() and get_index() != get_parent().get_child_count() - 1:
		get_parent().move_child(self, -1)

func use(from: RefCounted) -> void:
	settings = from
	# Une autre personne, mêmes réglages au même endroit (0.1.4.1, #460) : sa place à elle. Une visite dans une autre instance n'en est pas une.
	if not _home.is_empty() and _where() != _home and _home.begins_with(_place() + " "):
		_home = ""
	# Une question est à l'écran avant de lire les vrais réglages : la place aussi attend.
	var first := _home.is_empty() and not Instances.waiting
	if first:
		_home = _where()
		_put_back()
	# Appelé à chaque enregistrement : un autre réglage qui change n'annule pas une bascule.
	if settings.values[KEY] != _asked:
		apply()
	if first:
		_note_place()
		_noted = _now()

# La personne s'en va (0.1.4.1, #460) : la place se note encore chez elle, puis plus rien ne s'y écrit jusqu'aux réglages de la suivante (use).
func leave_person() -> void:
	_keep()
	settings = null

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
		_full = true
		window.mode = FULL
		return
	window.mode = Window.MODE_WINDOWED
	if _rect.has_area():
		var all: Array = screens.call()
		# Un écran débranché depuis : au centre de l'écran principal.
		var bar := Place.bar_of(window)
		var back := _rect if all.is_empty() or Place.in_reach(_rect, all, bar) else Place.placed({"rect": _rect, "screen": Rect2i()}, all, bar, window.min_size, _large)
		window.size = back.size
		window.position = back.position
	if _large:
		window.mode = Window.MODE_MAXIMIZED
	_full = false

func _note_place() -> void:
	if _full or _placing or not window.mode in [Window.MODE_WINDOWED, Window.MODE_MAXIMIZED]:
		return
	_last = Place.rect_of(window)
	_large = window.mode == Window.MODE_MAXIMIZED
	if not _large:
		_rect = _last
	if _later != null and _later.is_inside_tree():
		_later.start()

# --- Comme on l'a laissée (0.1.4, #507) ---
# Notée dans menus.json (user_settings.gd : set_window_place) deux secondes après le dernier mouvement, et à la fermeture ; jamais si le joueur n'y a pas touché : un
# écran débranché un jour ne fait pas oublier la place qu'elle y avait. first_window.gd l'a déjà mise à sa place, avant tout le reste ; ici, avec les vraies règles.
# Le réglage dit toujours comment le jeu s'ouvre (choix de l'utilisateur, #505) : « Fenêtre », dans la fenêtre d'avant, même fermé en plein écran avec F11 ; « Plein écran »,
# sur l'écran où elle était, et F11 la rend comme avant.
const REST := 2.0
var _later: Timer
# Où elle est maintenant, agrandie ou non : son écran.
var _last := Rect2i()
var _placing := false
# Ouverte exprès hors des écrans (captures, mesures) : ni remise, ni notée.
var _aside := false
# Les réglages d'où vient sa place : en visite dans une autre instance (#451), rien ne s'y note.
var _home := ""
# Ce qui est déjà dans le fichier, ou ce que l'ouverture en a fait.
var _noted := {}

func _place() -> String:
	return "%s %s" % [OS.get_user_data_dir(), settings.storage_path]

func _where() -> String:
	return "%s %s" % [_place(), settings.folder()]

func _put_back() -> void:
	var all: Array = screens.call()
	_aside = Place.aside(window, all)
	if _aside:
		return
	var whole: bool = settings.values[KEY] == WHOLE
	var place := Place.clean(settings.window_place)
	_placing = true
	if not place.is_empty():
		_rect = Place.placed(place, all, Place.bar_of(window), window.min_size, whole or place.large)
		_last = _rect
		_large = place.large
		Place.put(window, _rect, _large, whole)
	elif on(window) and not whole:
		# first_window.gd a lu les réglages d'une autre instance.
		window.mode = Window.MODE_WINDOWED
	_placing = false
	_full = on(window)
	_asked = WHOLE if _full else FRAMED

func _now() -> Dictionary:
	var screen := Place.most(_last, screens.call())
	return {"x": _rect.position.x, "y": _rect.position.y, "largeur": _rect.size.x, "hauteur": _rect.size.y, "agrandie": _large,
		"ecran": [screen.position.x, screen.position.y, screen.size.x, screen.size.y]}

func _keep() -> void:
	if _aside or settings == null or _home != _where() or not _rect.has_area():
		return
	var now := _now()
	if now != _noted and settings.set_window_place(now):
		_noted = now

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
