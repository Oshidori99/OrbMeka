extends VBoxContainer
# Panneau de commandes (0.1.2.3, #199) : Attributs du monde › Temps : l'heure et le jour.
# À gauche, l'heure du jeu ; à côté, l'heure voulue « 09 H 07 », et pareil pour le jour : + et −, molette ou chiffres tapés.
# À droite, l'heure et le jour d'origine, toujours écrits (demande de l'utilisateur), même si rien n'a été changé.
# Chaque changement s'applique et se voit tout de suite (world_base.gd : set_clock, set_day, reset_time).
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const REFRESH_EVERY := 0.25

var world: Node
var text_scale := 1.0
# Champs réglables : « hour », « minute », « day » → LineEdit ; leur valeur voulue ; ceux que le joueur a réglés (les autres
# suivent l'heure du jeu) ; et les boutons + et −.
var fields: Dictionary = {}
var wanted: Dictionary = {"hour": 0, "minute": 0, "day": 1}
var limits: Dictionary = {}
var step_buttons: Array[Button] = []
var clock_now: Label
var day_now: Label
var clock_origin: Label
var day_origin: Label
var reset_button: Button
var frozen_note: Label
var _touched: Dictionary = {}

# Appelé par command_panel.gd, qui a mis ce contenu à droite ; le monde peut être en pause.
func setup(world_node: Node, scale: float) -> void:
	world = world_node
	text_scale = scale
	limits = {"hour": Vector2i(0, 23), "minute": Vector2i(0, 59), "day": Vector2i(1, int(world.LAST_DAY))}
	add_theme_constant_override("separation", _size(16))
	# 0.1.2.4 (demande de l'utilisateur) : un trait entre les colonnes et entre les lignes, chaque titre centré sur ses chiffres.
	var rows := GridContainer.new()
	rows.columns = 7
	rows.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rows.add_theme_constant_override("h_separation", 0)
	rows.add_theme_constant_override("v_separation", 0)
	add_child(rows)
	var image := TextureRect.new()
	image.texture = MenuImages.texture("reglage_jour_nuit")
	image.custom_minimum_size = Vector2.ONE * _size(56)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cell(rows).add_child(image)
	for title in ["Maintenant", "Voulu", "D'origine"]:
		_trait(rows)
		_label(title, _cell(rows))
	_line(rows)
	_label("Heure", _cell(rows))
	_trait(rows)
	clock_now = _label("", _cell(rows), 28)
	_trait(rows)
	var clock := HBoxContainer.new()
	clock.add_theme_constant_override("separation", _size(10))
	_cell(rows).add_child(clock)
	_stepper("hour", 2, clock)
	_label("H", clock, 28)
	_stepper("minute", 2, clock)
	_trait(rows)
	clock_origin = _label("", _cell(rows), 28)
	_line(rows)
	_label("Jour", _cell(rows))
	_trait(rows)
	day_now = _label("", _cell(rows), 28)
	_trait(rows)
	_stepper("day", 4, _cell(rows))
	_trait(rows)
	day_origin = _label("", _cell(rows), 28)
	reset_button = Button.new()
	reset_button.name = "TempsOrigine"
	reset_button.text = "Temps d'origine"
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset_button.pressed.connect(_reset)
	add_child(reset_button)
	frozen_note = _label("", self)
	# L'heure du jeu avance si le monde continue derrière le panneau : regardée quatre fois par seconde, pas à chaque image.
	var timer := Timer.new()
	timer.wait_time = REFRESH_EVERY
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		if is_visible_in_tree():
			refresh())
	add_child(timer)
	refresh()

func _size(pixels: int) -> int:
	return roundi(pixels * text_scale)

# Une case du tableau : son contenu au milieu, avec un peu d'air autour.
func _cell(rows: GridContainer) -> CenterContainer:
	var edge := MarginContainer.new()
	for side in ["left", "right"]:
		edge.add_theme_constant_override("margin_" + side, _size(22))
	for side in ["top", "bottom"]:
		edge.add_theme_constant_override("margin_" + side, _size(10))
	rows.add_child(edge)
	var middle := CenterContainer.new()
	edge.add_child(middle)
	return middle

func _trait(rows: GridContainer) -> void:
	rows.add_child(_bar(Vector2(2, 0)))

# Un trait d'un bout à l'autre du tableau.
func _line(rows: GridContainer) -> void:
	for column in range(rows.columns):
		rows.add_child(_bar(Vector2(0, 2)))

func _bar(thick: Vector2) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = Color(UiTheme.ACCENT, 0.45)
	bar.custom_minimum_size = thick
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar

func _label(text: String, parent: Node, font_size: int = 0) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if font_size > 0:
		label.add_theme_font_size_override("font_size", _size(font_size))
	parent.add_child(label)
	return label

# Un nombre réglable : + au-dessus, − en dessous.
func _stepper(key: String, digits: int, parent: Node) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", _size(4))
	parent.add_child(column)
	_step_button(key, 1, column)
	var field := LineEdit.new()
	field.max_length = digits
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.select_all_on_focus = true
	field.context_menu_enabled = false
	field.custom_minimum_size.x = _size(34 + 18 * digits)
	field.add_theme_font_size_override("font_size", _size(28))
	field.text_changed.connect(_typed.bind(key))
	field.text_submitted.connect(func(_text: String) -> void: _commit(key))
	field.focus_exited.connect(_commit.bind(key))
	field.gui_input.connect(_wheel.bind(key, field))
	column.add_child(field)
	fields[key] = field
	_step_button(key, -1, column)

func _step_button(key: String, by: int, parent: Node) -> void:
	var button := Button.new()
	button.text = "+" if by > 0 else "−"
	button.pressed.connect(step.bind(key, by))
	button.gui_input.connect(_wheel.bind(key, button))
	parent.add_child(button)
	step_buttons.append(button)

func _wheel(event: InputEvent, key: String, control: Control) -> void:
	if not event is InputEventMouseButton or not event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	# Toujours prise ici : la page ne défile pas sous la souris.
	control.accept_event()
	if event.pressed:
		step(key, 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)

# Un de plus ou de moins ; l'heure et les minutes font le tour (23 → 00, 59 → 00).
func step(key: String, by: int) -> void:
	var limit: Vector2i = limits[key]
	var value := int(wanted[key]) + by
	change(key, clampi(value, limit.x, limit.y) if key == "day" else wrapi(value, limit.x, limit.y + 1))

func change(key: String, value: int) -> void:
	var limit: Vector2i = limits[key]
	if is_instance_valid(world) and world.can_set_time() and value >= limit.x and value <= limit.y:
		wanted[key] = value
		if key == "day":
			_touched.day = true
			world.set_day(value)
		else:
			_touched.hour = true
			_touched.minute = true
			world.set_clock(int(wanted.hour), int(wanted.minute))
	# Refusé (ex. 37 heures) : le nombre d'avant revient.
	_show_wanted(key)
	refresh()

# Chiffres seulement ; deux chiffres tapés pour l'heure ou les minutes : appliqués aussitôt (le jour : Entrée).
func _typed(text: String, key: String) -> void:
	var field: LineEdit = fields[key]
	var digits := ""
	for letter in text:
		if letter >= "0" and letter <= "9":
			digits += letter
	if digits != text:
		var caret := field.caret_column - (text.length() - digits.length())
		field.text = digits
		field.caret_column = maxi(caret, 0)
	if key != "day" and digits.length() == field.max_length:
		_commit(key)
		field.select_all()

func _commit(key: String) -> void:
	var text: String = fields[key].text
	if not is_inside_tree() or text == _written(key):
		return
	if text.is_empty():
		_show_wanted(key)
		return
	change(key, int(text))

func _written(key: String) -> String:
	return str(wanted[key]) if key == "day" else "%02d" % wanted[key]

func _show_wanted(key: String) -> void:
	fields[key].text = _written(key)

func _reset() -> void:
	if world.reset_time():
		_touched.clear()
	refresh(true)

# L'heure du jeu à gauche ; un nombre jamais réglé la suit, sauf pendant qu'on l'écrit.
func refresh(all: bool = false) -> void:
	if not is_instance_valid(world):
		return
	var minutes := int(world.day_time)
	var now := {"hour": minutes / 60, "minute": minutes % 60, "day": int(world.day_count) + 1}
	clock_now.text = _clock_text(minutes)
	day_now.text = str(now.day)
	clock_origin.text = _clock_text(int(world.normal_time))
	day_origin.text = str(int(world.normal_day) + 1)
	var free: bool = world.can_set_time()
	for key: String in fields:
		var field: LineEdit = fields[key]
		if not _touched.has(key) and (all or not field.has_focus()):
			wanted[key] = now[key]
			_show_wanted(key)
		field.editable = free
	for button in step_buttons:
		button.disabled = not free
	# 0.1.2.4 : figée par « Figer l'heure » (page Journées) : on peut toujours la régler.
	frozen_note.text = "Heure figée." if free else "« Toujours le jour » : l'heure est figée."
	frozen_note.visible = not free or world.hour_frozen()
	reset_button.disabled = not free or not world.time_changed()

func _clock_text(minutes: int) -> String:
	return "%02d H %02d" % [minutes / 60, minutes % 60]
