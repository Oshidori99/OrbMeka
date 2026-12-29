extends CanvasLayer
# 0.1.3.11 (#494, demande de l'utilisateur) : en plein écran, la croix de Windows n'est plus là. Dans la pause et ses pages, et à bout de forces, une croix rouge apparaît
# en haut à droite quand la souris monte tout en haut, et s'en va quand elle redescend. Un clic fait comme la croix de Windows (leaving.gd) : le monde d'abord.
# Windows seulement (app_launcher.gd, _build_leaving). En fenêtre, à l'accueil et dans les Mondes, une croix est déjà là. Clavier et manette : pas de croix, c'est voulu.
const FullScreen = preload("res://scripts/menus/full_screen.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
# « Tout en haut », puis de quoi descendre sous la croix sans qu'elle s'en aille (en points de l'écran du jeu).
const EDGE := 4.0
const MARGIN := 60.0
# Pas par accident : ni au bout du mouvement qui vient de la montrer, ni avec le deuxième clic d'un double-clic commencé ailleurs.
const JUST_SHOWN_MS := 300
const DOUBLE_CLICK_MS := 500

var app: Control
var button: Button
# Les essais mettent la leur.
var full := func() -> bool: return FullScreen.on(get_window())
var _shown_at := -JUST_SHOWN_MS
var _elsewhere_at := -DOUBLE_CLICK_MS
var _meant := false

func _ready() -> void:
	name = "LeaveCross"
	# Au-dessus des menus (10), sous les questions (quality_hint.gd : 30, leaving.gd : 100).
	layer = 20
	button = LauncherTheme.cross("Quitter le jeu", _clicked)
	button.focus_mode = Control.FOCUS_NONE
	# Pas de bulle : dans le coin, elle couvrirait la croix.
	button.tooltip_text = ""
	button.button_down.connect(func() -> void: _meant = _on_purpose())
	button.mouse_entered.connect(func() -> void: app._sounds().play("hover"))
	add_child(button)
	# Tout au bout du coin : la souris poussée en haut à droite est dessus.
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	button.hide()
	set_process(false)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if button.visible:
			if event.position.y > button.size.y + MARGIN:
				_show(false)
		# Un bouton de la souris tenu (une barre qu'on tire) : pas maintenant.
		elif event.position.y <= EDGE and event.button_mask == 0 and allowed():
			_show(true)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not button.visible or not button.get_global_rect().has_point(event.position):
			_elsewhere_at = Time.get_ticks_msec()

# Seulement tant qu'elle est là : la page peut changer sans que la souris bouge.
func _process(_delta: float) -> void:
	if not allowed():
		_show(false)

func allowed() -> bool:
	if not is_instance_valid(app.active_world) or app.under_start or app.is_leaving() or app.leaving.questions.visible:
		return false
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE or not app.capturing_action.is_empty() or not full.call():
		return false
	# Une question dans sa propre petite fenêtre (« Touche déjà utilisée »).
	if get_viewport().get_embedded_subwindows().any(func(window: Window) -> bool: return window.exclusive):
		return false
	return app.active_world.death_open if app.page == "playing" else app.menu_root.visible and app.page != "loading"

func _show(wanted: bool) -> void:
	if wanted:
		button.theme = app.menu_root.theme
		_shown_at = Time.get_ticks_msec()
	else:
		# Cachée pendant qu'on appuie dessus, le moteur la relâche lui-même, comme un vrai clic : jamais compté.
		_meant = false
	button.visible = wanted
	set_process(wanted)

func _on_purpose() -> bool:
	var now := Time.get_ticks_msec()
	return now - _shown_at >= JUST_SHOWN_MS and now - _elsewhere_at >= DOUBLE_CLICK_MS

func _clicked() -> void:
	if _meant and allowed():
		app._sounds().play("click")
		_show(false)
		app.quit_game()
