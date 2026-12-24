extends ColorRect
# Le « i » d'une version (0.1.1.2, #419 ; à part depuis la 0.1.3.1) : toutes ses nouveautés, dans un panneau au milieu, par-dessus
# la page du launcher. Échap ou « Fermer » y reviennent, là où elle était.
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const WIDTH := 0.72
const KEYWORD_MAX := 60

signal closed

var box: PanelContainer
var title: RichTextLabel
var scroll: ScrollContainer
var text: RichTextLabel
var close_button: Button
var section_color := Color.WHITE
var _from: Control

func _init() -> void:
	name = "VersionNotes"
	color = Color(0.02, 0.025, 0.035, 0.75)
	visible = false
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = PanelContainer.new()
	center.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	box.add_child(column)
	title = _label()
	title.theme_type_variation = "OrbSection"
	column.add_child(title)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	text = _label()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(text)
	close_button = Button.new()
	close_button.text = "Fermer"
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.custom_minimum_size = Vector2(170, 34)
	close_button.pressed.connect(close)
	column.add_child(close_button)
	# Le texte passe à la ligne selon la largeur : la hauteur suit, sans dépasser la fenêtre.
	text.minimum_size_changed.connect(_fit)
	resized.connect(_fit)

static func _label() -> RichTextLabel:
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.selection_enabled = true
	label.context_menu_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close()

func open(launcher: RefCounted, version: String) -> bool:
	var shown: Array = launcher.notes_of(version)
	if shown.is_empty():
		return false
	_from = get_viewport().gui_get_focus_owner()
	title.text = version + " — " + launcher.title_of(version)
	_fill(launcher, shown)
	visible = true
	scroll.scroll_vertical = 0
	close_button.grab_focus()
	_fit.call_deferred()
	return true

func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
	if is_instance_valid(_from) and _from.is_visible_in_tree():
		_from.grab_focus()

# Un point par ligne, son mot-clé en couleur ; ancienne version : sa ligne entière. Texte ajouté tel quel, jamais lu comme des
# balises : il vient d'Internet.
func _fill(launcher: RefCounted, shown: Array) -> void:
	text.clear()
	for index in range(shown.size()):
		var entry: Dictionary = launcher.entry_of(shown[index])
		if index > 0:
			text.add_text("\n\n")
			_colored(shown[index] + " — " + entry.title)
			text.add_text("\n")
		var lines: Array = entry.more.duplicate()
		if entry.points.is_empty() and index == 0:
			lines.push_front(entry.title)
		text.add_text("\n".join(lines))
		if entry.points.is_empty():
			continue
		if not lines.is_empty():
			text.add_text("\n")
		text.push_list(0, RichTextLabel.LIST_DOTS, false)
		for number in range(entry.points.size()):
			var point: String = entry.points[number]
			var cut := point.find(" : ")
			if number > 0:
				text.add_text("\n")
			if cut > 0 and cut <= KEYWORD_MAX:
				_colored(point.left(cut))
				point = point.substr(cut)
			text.add_text(point)
		text.pop()

func _colored(words: String) -> void:
	text.push_color(section_color)
	text.add_text(words)
	text.pop()

func _fit() -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	box.custom_minimum_size.x = view.x * WIDTH
	var around := box.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(text.get_combined_minimum_size().y, maxf(80.0, view.y * 0.92 - around))
