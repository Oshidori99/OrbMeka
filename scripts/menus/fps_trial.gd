extends CanvasLayer
# 0.1.2.2 (#426, demande de l'utilisateur) : essai des images par seconde : sans aucune limite (ni celle du jeu, ni l'écran), pour
# voir le vrai maximum de l'ordinateur avec les réglages choisis. Rien n'est enregistré : à l'arrêt, ou au prochain lancement, le
# nombre réglé revient. L'essai continue menus fermés : le résultat reste écrit en haut de l'écran, dans les menus et en jeu.
# Web : pas d'essai, le navigateur suit toujours l'écran.
const INTERVAL := 0.5
# Après un changement de page (monde qui s'ouvre, pause…), on attend avant de compter.
const SETTLE_SECONDS := 1.5

var app: Node
var running := false
var label: Label
var average := 0.0
var lowest := 0.0
var _vsync := DisplayServer.VSYNC_ENABLED
var _page := ""
var _wait := 0.0
var _slice_time := 0.0
var _slice_frames := 0
var _time := 0.0
var _frames := 0

func _ready() -> void:
	# Au-dessus des menus (10), et aussi pendant la pause.
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.07, 0.15, 0.85)
	back.set_corner_radius_all(6)
	back.content_margin_left = 10
	back.content_margin_right = 10
	back.content_margin_top = 1
	back.content_margin_bottom = 1
	label.add_theme_stylebox_override("normal", back)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	visible = false
	set_process(false)

func start() -> void:
	if running:
		return
	running = true
	_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	restart()
	visible = true
	set_process(true)

func stop() -> void:
	if not running:
		return
	running = false
	DisplayServer.window_set_vsync_mode(_vsync)
	visible = false
	set_process(false)

# Moyenne et minimum repartent de zéro.
func restart() -> void:
	_wait = SETTLE_SECONDS
	_slice_time = 0.0
	_slice_frames = 0
	_time = 0.0
	_frames = 0
	average = 0.0
	lowest = 0.0
	label.text = "Essai sans limite…"

func _process(delta: float) -> void:
	if app != null and app.page != _page:
		_page = app.page
		restart()
	count(delta)

# Une image de plus, qui a duré « delta » secondes.
func count(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		return
	_slice_time += delta
	_slice_frames += 1
	if _slice_time < INTERVAL:
		return
	var now := _slice_frames / _slice_time
	_time += _slice_time
	_frames += _slice_frames
	average = _frames / _time
	lowest = now if lowest == 0.0 else minf(lowest, now)
	_slice_time = 0.0
	_slice_frames = 0
	label.text = "%d images/s  ·  moyenne %d  ·  minimum %d" % [roundi(now), roundi(average), roundi(lowest)]

func _exit_tree() -> void:
	stop()
