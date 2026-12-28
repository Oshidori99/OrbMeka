extends Control
# En haut, au milieu, dans OrbMeka Bureau (0.1.3.9, #237, demande de l'utilisateur) : le nom de l'application où l'on est et sa version, avec un petit « i » qui ouvre ses
# notes de mise à jour. Posé par start_screen.gd par-dessus ses pages, entre leurs boutons de gauche et de droite : les pages n'ont rien à savoir.
const Desk = preload("res://scripts/launcher/desk.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const HISTORY := "res://docs/BUREAU-HISTORIQUE.txt"
const NAMES := {"start": "OrbMeka Bureau", "instances": "Instances", "launcher": "Launcher", "crash": "Rapport de plantage", "trash": "Poubelle", "repair": "Réparer", "storage": "Stockage", "mods": "Mods", "players": "Joueurs"}
const NEWS := "Notes de mise à jour"
const TOP := 14.0
const HEIGHT := 42.0
const GAP := 14.0

var line: HBoxContainer
var words: Label
var button: Button
var notes: ColorRect
var app := ""
# Ce qui est à sa gauche et à sa droite dans la page montrée (null : rien).
var _left: Control
var _right: Control
var _placed := []
# {application : ses notes}, lues une fois.
var _read := {}

# Les notes d'une application, comme launcher_notes.gd les demande : une « version » s'appelle ici « Launcher 0.1 ».
class AppNotes extends RefCounted:
	var entries := {}

	func _init(id: String) -> void:
		var text := FileAccess.get_file_as_string(HISTORY) if FileAccess.file_exists(HISTORY) else ""
		var all := Launcher.entries_from_history(text)
		var of_app := RegEx.create_from_string("^(%s) (\\d+(?:\\.\\d+)+) : (.+)$" % "|".join(NAMES.values()))
		for version: String in all:
			for point: String in all[version].points:
				var found := of_app.search(point)
				var mine := found == null if id == "start" else false
				var number := version
				var said := point
				if found != null and found.get_string(1) == NAMES[id]:
					mine = true
					number = found.get_string(2)
					said = found.get_string(3)
					said = said.left(1).to_upper() + said.substr(1)
				if mine:
					var name := "%s %s" % [NAMES[id], number]
					if not entries.has(name):
						entries[name] = {"title": NEWS, "points": [], "more": []}
					entries[name].points.append(said)

	func entry_of(name: String) -> Dictionary:
		return entries.get(name, {})

	func title_of(_name: String, _other := "") -> String:
		return NEWS

	# Toutes, la plus récente d'abord, comme dans l'historique.
	func notes_of(_name: String) -> Array:
		return entries.keys()

static func version_of(id: String) -> String:
	return Desk.VERSION if id == "start" else str(Desk.APPS.get(id, ""))

func _init() -> void:
	name = "DeskHeader"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	line = HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	words = Label.new()
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	button = Button.new()
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture("launcher_info")
	button.expand_icon = true
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.custom_minimum_size = Vector2(38, 38)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(open_notes)
	line.add_child(button)
	notes = Notes.new()
	add_child(notes)
	notes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func use_theme(made: Theme, mode: String, text_size: int, color: Color) -> void:
	theme = made
	notes.section_color = made.get_color("default_color", "OrbSection")
	words.add_theme_font_size_override("font_size", text_size)
	words.add_theme_color_override("font_color", color)
	_placed = []

func show_for(id: String, left: Control, right: Control) -> void:
	app = id
	_left = left
	_right = right
	words.text = ("%s %s" % [NAMES[id], version_of(id)]).strip_edges()
	button.tooltip_text = "%s : %s" % [words.text, NEWS.to_lower()]
	button.accessibility_name = button.tooltip_text
	if not _read.has(id):
		_read[id] = AppNotes.new(id)
	# Rien à lire : pas de bouton qui n'ouvrirait rien.
	button.visible = not _read[id].entries.is_empty()
	line.show()
	_placed = []

func hide_words() -> void:
	line.hide()

func open_notes() -> void:
	var made: AppNotes = _read[app]
	if not made.entries.is_empty():
		notes.open(made, made.entries.keys()[0])

# Au milieu de l'écran, jamais sur les boutons de la page : décalé si ça suffit, sinon sans son nom (il reste au survol).
func _process(_delta: float) -> void:
	if not line.visible or not is_visible_in_tree():
		return
	var from := _edge(_left, true)
	var to := _edge(_right, false)
	var now := [from, to, size.x, words.text, words.get_minimum_size().x]
	if now == _placed:
		return
	_placed = now
	words.visible = to - from >= words.get_minimum_size().x + button.custom_minimum_size.x + 4.0
	line.reset_size()
	var wide := line.get_combined_minimum_size()
	line.size = wide
	line.position = Vector2(clampf((size.x - wide.x) / 2.0, from, maxf(from, to - wide.x)), TOP + (HEIGHT - wide.y) / 2.0)

func _edge(beside: Control, left: bool) -> float:
	if beside == null or not beside.is_visible_in_tree():
		return GAP if left else size.x - GAP
	var rect := beside.get_global_rect()
	return rect.end.x + GAP if left else rect.position.x - GAP
