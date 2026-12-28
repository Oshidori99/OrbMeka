extends ColorRect
# Le « i » d'une version (0.1.1.2, #419 ; à part depuis la 0.1.3.1) : toutes ses nouveautés, dans un panneau au milieu, par-dessus
# la page du launcher. Échap ou « Fermer » y reviennent, là où elle était.
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const WIDTH := 0.72
const KEYWORD_MAX := 60
# Mots abrégés : leur point ne finit pas une phrase (« etc. », lui, peut la finir).
const SHORT_WORDS := ["ex", "p", "env", "min", "max", "cf", "vs", "n"]

signal closed

var box: PanelContainer
var title: RichTextLabel
var scroll: ScrollContainer
var text: RichTextLabel
var close_button: Button
# Les mots-clés déjà écrits la prennent aussi : avec « Automatique » (#485), Windows peut changer d'apparence pendant qu'on lit.
var section_color := Color.WHITE:
	set(value):
		if value != section_color:
			section_color = value
			if visible and _write.is_valid():
				_write.call()
var _write := Callable()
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
	_write = _fill.bind(launcher, shown)
	_write.call()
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
			if number > 0:
				text.add_text("\n")
			add_point(text, entry.points[number], section_color)
		text.pop()

func _colored(words: String) -> void:
	text.push_color(section_color)
	text.add_text(words)
	text.pop()

# Un point, son mot-clé en couleur.
static func add_point(label: RichTextLabel, point: String, color: Color) -> void:
	var cut := _keyword_end(point)
	if cut > 0:
		label.push_color(color)
		label.add_text(point.left(cut))
		label.pop()
	label.add_text(point.substr(cut))

# Où finit le mot-clé d'un point (« Pinceau : … ») ; 0 : il n'en a pas (dans une parenthèse, « : » ne finit rien).
static func _keyword_end(point: String) -> int:
	var cut := point.find(" : ")
	if point.left(cut).count("(") > point.left(cut).count(")"):
		return 0
	return cut if cut > 0 and cut <= KEYWORD_MAX else 0

# 0.1.3.2 (#273) : un point en court, sous le chevron d'une version : son mot-clé et sa première phrase, sans les parenthèses.
static func short_point(point: String) -> String:
	var words := _without_brackets(point)
	if words.is_empty():
		return point
	var cut := _keyword_end(words)
	var from := cut + 3 if cut > 0 else 0
	var short := words.left(_sentence_end(words, from))
	# Ce qui suit un « ; » est une autre idée : le « i » la montre.
	var second := short.find(" ; ", from)
	return short if second == -1 else short.left(second) + "."

# Parenthèses enlevées, même l'une dans l'autre ; mal fermées : le texte reste tel quel.
static func _without_brackets(point: String) -> String:
	var kept := ""
	var depth := 0
	for letter in point:
		if letter == "(":
			depth += 1
		elif letter == ")":
			depth -= 1
			if depth < 0:
				return point
		elif depth == 0 and not (letter == " " and (kept.is_empty() or kept.ends_with(" "))):
			# L'espace d'avant la parenthèse ne reste pas devant un point ou une virgule.
			if letter in [".", ",", "…"] and kept.ends_with(" "):
				kept = kept.left(-1)
			kept += letter
	return kept.strip_edges() if depth == 0 else point

# Fin de la première phrase à partir de « from » : « . », « ! », « ? » ou « … », puis une espace et une majuscule (jamais le point
# d'un numéro de version, ni celui de « ex. »).
static func _sentence_end(words: String, from: int) -> int:
	for index in range(from, words.length()):
		if not words[index] in [".", "!", "?", "…"]:
			continue
		var end := index + 1
		# « Prêt ? » : le guillemet fermant fait partie de la phrase.
		if words.substr(end, 2) == " »":
			end += 2
		if end >= words.length():
			break
		if words[end] != " ":
			continue
		var next := words.substr(end).lstrip(" «")
		if next.is_empty() or next[0] != next[0].to_upper():
			continue
		var before := words.left(index)
		if words[index] == "." and before.substr(before.rfind(" ") + 1).to_lower() in SHORT_WORDS:
			continue
		return end
	return words.length()

func _fit() -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	box.custom_minimum_size.x = view.x * WIDTH
	var around := box.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(text.get_combined_minimum_size().y, maxf(80.0, view.y * 0.92 - around))
