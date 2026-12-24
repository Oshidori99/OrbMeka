extends VBoxContainer
# 0.1.2.4 (#199, #274) : panneau de commandes : une page de réglages, dessinée d'après sa liste (scripts/world/rules.gd) : une ligne par réglage,
# avec son image, son nom, sa valeur entre deux crans de chaque côté (−10 % −1 % … +1 % +10 %, demande de l'utilisateur), la valeur d'origine toujours écrite (demande de l'utilisateur) et ↻ pour y revenir.
# Plusieurs pages à la fois (« Tout voir ») : un titre pour chacune, les boutons du bas pour toutes.
# Chaque changement compte tout de suite ; la molette marche aussi, et on peut taper un nombre.
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const Rules = preload("res://scripts/world/rules.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")

var panel: CommandPanel
var rows: Array = []
# Par clé : le champ (ou l'interrupteur), le bouton d'origine, et le résultat d'un temps multiplié par un facteur.
var fields := {}
var resets := {}
var results := {}
var steps := {}
var reset_all: Button
# La même phrase pour plusieurs parties de « Tout voir » : écrite une fois.
var _last_note := ""

func setup(owner_panel: CommandPanel, pages: Array) -> void:
	panel = owner_panel
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", panel.px(12))
	for page: Dictionary in pages:
		_section(page, panel.showing_all)
	var buttons := panel.tile_flow(self)
	reset_all = panel.button("Tout d'origine", buttons, _reset_page)
	panel.picture_button("Copier vers un autre monde", "reglage_mondes", buttons, panel.open_folder.bind("monde/copier"))
	refresh()

func _section(page: Dictionary, titled: bool) -> void:
	# Une seule ligne du même nom : elle suffit.
	if titled and not (page.rows.size() == 1 and page.rows[0].name == page.name):
		panel.heading(page.get("title", page.name), page.image, self)
	if page.has("note") and page.note != _last_note:
		_last_note = page.note
		var note := _label(page.note, self)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_color_override("font_color", panel._colors().text_dim)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", panel.px(14))
	grid.add_theme_constant_override("v_separation", panel.px(8))
	add_child(grid)
	for row: Dictionary in page.rows:
		_line(grid, row)
	rows.append_array(page.rows)

func _line(grid: GridContainer, row: Dictionary) -> void:
	var image := TextureRect.new()
	image.texture = CommandPanel.picture(row.image)
	image.custom_minimum_size = Vector2.ONE * panel.px(40)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	grid.add_child(image)
	# La valeur d'origine sous le nom : la ligne tient aussi avec un gros texte.
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.custom_minimum_size.x = 130.0 * panel.text_scale()
	texts.add_theme_constant_override("separation", 0)
	grid.add_child(texts)
	_label(row.name, texts).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var origin := _label("D'origine : " + str(row.get("origin_text", value_text(row, row.origin))), texts)
	origin.add_theme_color_override("font_color", panel._colors().text_dim)
	origin.add_theme_font_size_override("font_size", UiTheme.scaled(16, panel.text_scale()))
	if row.has("switch"):
		_switch(grid, row)
	else:
		_stepper(grid, row)
	results[row.key] = _label("", grid)
	var back := panel.button("↻", grid, revert.bind(row))
	back.tooltip_text = "Revenir à l'origine"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	resets[row.key] = back

func _switch(grid: GridContainer, row: Dictionary) -> void:
	var toggle := CheckButton.new()
	toggle.tooltip_text = row.name
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toggle.toggled.connect(func(on: bool) -> void: change(row, 1.0 if on else 0.0))
	panel.app._sounds().attach(toggle)
	grid.add_child(toggle)
	fields[row.key] = toggle

func _stepper(grid: GridContainer, row: Dictionary) -> void:
	var box := HBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(box)
	var less := [_step_button(row, -Rules.BIG_STEP, box), _step_button(row, -1.0, box)]
	var field := LineEdit.new()
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.select_all_on_focus = true
	field.context_menu_enabled = false
	field.editable = row.low < row.high
	field.custom_minimum_size.x = 96.0 * panel.text_scale()
	field.text_submitted.connect(func(_text: String) -> void: _commit(row))
	field.focus_exited.connect(_commit.bind(row))
	box.add_child(field)
	field.gui_input.connect(_wheel.bind(row, field, 1.0))
	var more := [_step_button(row, 1.0, box), _step_button(row, Rules.BIG_STEP, box)]
	fields[row.key] = field
	steps[row.key] = less + more

# « −10 % », « +0,1 » : le cran écrit sur le bouton, les grands vers l'extérieur.
func _step_button(row: Dictionary, by: float, parent: Node) -> Button:
	var made := panel.button(("−" if by < 0.0 else "+") + _number(row, absf(by) * row.step) + (" %" if row.unit == "%" else ""), parent, step.bind(row, by))
	# La même largeur pour des secondes et des pourcentages : les colonnes sont droites.
	made.custom_minimum_size.x = panel.px(70 if absf(by) > 1.0 else 62)
	made.gui_input.connect(_wheel.bind(row, made, absf(by)))
	return made

func _label(text: String, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label

static func value_text(row: Dictionary, value: float) -> String:
	if row.has("switch"):
		return "oui" if value > 0.0 else "non"
	return _number(row, value) + " " + row.unit

# Le nombre tel qu'il s'écrit : 0,6 ; 1 ; 100 pour un facteur de 1 (en pourcentage).
static func _number(row: Dictionary, value: float) -> String:
	return UserSettings.number_text(value * _scale(row)).trim_suffix(",0")

static func _scale(row: Dictionary) -> float:
	return 100.0 if row.unit == "%" else 1.0

func _wheel(event: InputEvent, row: Dictionary, control: Control, by: float) -> void:
	if not event is InputEventMouseButton or not event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	# Toujours prise ici : la page ne défile pas sous la souris.
	control.accept_event()
	if event.pressed:
		step(row, by if event.button_index == MOUSE_BUTTON_WHEEL_UP else -by)

# Autant de petits crans en plus ou en moins.
func step(row: Dictionary, by: float) -> void:
	change(row, snappedf(panel.app.rule_value(row) + by * row.step, row.step))

func change(row: Dictionary, value: float) -> void:
	if panel.allowed(CommandPanel.BUILDER):
		panel.app.set_rule(row, clampf(value, row.low, row.high))
		panel.save_soon()
	refresh()

func revert(row: Dictionary) -> void:
	if panel.allowed(CommandPanel.BUILDER):
		panel.app.reset_rule(row)
		panel.save_soon()
	refresh()

func _commit(row: Dictionary) -> void:
	if not is_inside_tree():
		return
	var text: String = fields[row.key].text.replace(str(row.unit), "").replace(",", ".").strip_edges()
	# Pas un nombre, ou rien de changé : la valeur d'avant revient.
	if text.is_valid_float() and not value_text(row, float(text) / _scale(row)) == value_text(row, panel.app.rule_value(row)):
		change(row, float(text) / _scale(row))
	else:
		refresh()

func _reset_page() -> void:
	if panel.allowed(CommandPanel.BUILDER):
		for row: Dictionary in rows:
			if panel.app.rule_changed(row):
				panel.app.reset_rule(row)
		panel.save_soon()
	refresh()

func refresh() -> void:
	var changed := false
	for row: Dictionary in rows:
		var value: float = panel.app.rule_value(row)
		var same: bool = not panel.app.rule_changed(row)
		changed = changed or not same
		resets[row.key].disabled = same
		if row.has("switch"):
			fields[row.key].set_pressed_no_signal(value > 0.0)
			continue
		fields[row.key].text = value_text(row, value)
		for index in range(4):
			steps[row.key][index].disabled = value <= row.low if index < 2 else value >= row.high
		if row.has("hit"):
			# Ce qu'on perd vraiment, avec le facteur du danger et la difficulté du monde.
			var lost := float(panel.world.scaled_damage(roundi(value))) * float(Rules.stored.get(row.hit, 1.0))
			results[row.key].text = "" if is_equal_approx(lost, value) else "→ " + value_text(row, snappedf(lost, 0.1))
		if row.has("time"):
			var real := Rules.real_time(row)
			results[row.key].text = "" if is_equal_approx(real, value) else "→ " + value_text(row, real)
	reset_all.disabled = not changed
