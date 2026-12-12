extends Control
# 0.0.9.3 (#324, Paramètres → Vidéo → Animaux) : barre à deux poignées (début et fin d'une plage, ex. la simulation
# proche de 0 à 12 zones). Elle ne garde aucune valeur elle-même : elle montre et règle deux barres ordinaires cachées
# (start, end), celles des réglages (app_settings.gd), qui remplissent leurs champs et enregistrent comme les autres.
# La poignée du début peut être réservée au mode développeur (start_enabled faux : grisée, immobile).

const TRACK_HEIGHT := 6.0
const GRABBER_RADIUS := 8.0
const TRACK_COLOR := Color(1.0, 1.0, 1.0, 0.18)
const FILL_COLOR := Color(0.95, 0.62, 0.25)
const GRABBER_COLOR := Color(0.96, 0.95, 0.98)
const GRABBER_EDGE := Color(0.1, 0.08, 0.14, 0.9)

var start: HSlider
var end: HSlider
var start_enabled := true
var _dragging := 0
var _drawn := Vector2(NAN, NAN)

func setup(start_slider: HSlider, end_slider: HSlider) -> void:
	start = start_slider
	end = end_slider
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.y = GRABBER_RADIUS * 2.0 + 4.0

func set_start_enabled(on: bool) -> void:
	start_enabled = on
	queue_redraw()

func _process(_delta: float) -> void:
	if start == null or not is_visible_in_tree():
		return
	var now := Vector2(start.value, end.value)
	if now != _drawn:
		queue_redraw()

func _span() -> Vector2:
	return Vector2(end.min_value, end.max_value)

# Position (pixels) d'une valeur sur la barre.
func x_of(value: float) -> float:
	var span := _span()
	var width := maxf(size.x - GRABBER_RADIUS * 2.0, 1.0)
	return GRABBER_RADIUS + width * clampf((value - span.x) / maxf(span.y - span.x, 0.0001), 0.0, 1.0)

func value_at(x: float) -> float:
	var span := _span()
	var width := maxf(size.x - GRABBER_RADIUS * 2.0, 1.0)
	var value := span.x + clampf((x - GRABBER_RADIUS) / width, 0.0, 1.0) * (span.y - span.x)
	return snappedf(value, end.step) if end.step > 0.0 else value

func _draw() -> void:
	if start == null:
		return
	_drawn = Vector2(start.value, end.value)
	var y := size.y / 2.0
	draw_rect(Rect2(GRABBER_RADIUS, y - TRACK_HEIGHT / 2.0, size.x - GRABBER_RADIUS * 2.0, TRACK_HEIGHT), TRACK_COLOR)
	var low := x_of(minf(start.value, end.value))
	var high := x_of(end.value)
	draw_rect(Rect2(low, y - TRACK_HEIGHT / 2.0, maxf(high - low, 1.0), TRACK_HEIGHT), FILL_COLOR)
	var start_color := GRABBER_COLOR if start_enabled else Color(GRABBER_COLOR, 0.35)
	draw_circle(Vector2(low, y), GRABBER_RADIUS, GRABBER_EDGE)
	draw_circle(Vector2(low, y), GRABBER_RADIUS - 1.5, start_color)
	draw_circle(Vector2(high, y), GRABBER_RADIUS, GRABBER_EDGE)
	draw_circle(Vector2(high, y), GRABBER_RADIUS - 1.5, GRABBER_COLOR)

func _gui_input(event: InputEvent) -> void:
	if start == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			# La poignée la plus proche du clic (celle du début seulement si elle est réglable).
			var to_start := absf(event.position.x - x_of(start.value))
			var to_end := absf(event.position.x - x_of(end.value))
			_dragging = 1 if start_enabled and (to_start < to_end or (to_start == to_end and event.position.x < x_of(end.value))) else 2
			_move(event.position.x)
		else:
			_dragging = 0
		accept_event()
	elif event is InputEventMouseMotion and _dragging != 0:
		_move(event.position.x)
		accept_event()

# Une poignée ne passe jamais l'autre.
func _move(x: float) -> void:
	var value := value_at(x)
	if _dragging == 1:
		start.value = minf(value, end.value)
	else:
		end.value = maxf(value, start.value if start_enabled else end.min_value)
		if start.value > end.value:
			start.value = end.value
	queue_redraw()
