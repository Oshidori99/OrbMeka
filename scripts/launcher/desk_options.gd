extends Control
# Les réglages d'OrbMeka Bureau (0.1.3.9, #237) : une seule page pour le bureau, Instances et Launcher. Gardés dans OrbMeka-bureau/parametres/bureau.json.
# Lire et écrire un réglage (read, write) sert aussi au jeu, au gardien et à « Réparer ». Posée par start_screen.gd sous le titre.
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const ShortcutFile = preload("res://scripts/launcher/shortcut.gd")
const FILE := "bureau.json"
# Oui au départ : pendant la partie, il ne reste que son gardien, bien plus léger.
const CLOSES := "fermer_quand_le_jeu_s_ouvre"
# Oui au départ (demande de l'utilisateur) : comme avant, on revient au bureau en quittant le jeu. Le même réglage est dans les Paramètres du jeu.
const RETURNS := "revenir_apres_le_jeu"
# Pas gardé dans le fichier : le raccourci est posé dans Windows, ou il n'y est pas.
const SHORTCUT := "raccourci_du_bureau"
const ROWS := [
	{"key": CLOSES, "image": "launcher_fusee", "words": "Fermer OrbMeka Bureau quand le jeu s'ouvre", "yes": "Le jeu a alors toute la place dans la mémoire.", "no": "Il reste ouvert, réduit dans la barre des tâches."},
	{"key": RETURNS, "image": "launcher_depart_instances", "words": "Revenir à OrbMeka Bureau quand je quitte le jeu", "yes": "Il se rouvre tout seul après la partie.", "no": "Il ne revient que s'il a une question sur tes mondes."},
	{"key": SHORTCUT, "image": "launcher_bureau", "words": "Raccourci « OrbMeka Bureau » dans Windows", "yes": "Il est %s.", "no": "Pour l'ouvrir d'un double-clic, depuis le bureau de Windows ou le menu Démarrer."},
]
const VERSIONS := "Versions d'OrbMeka Bureau"
const VERSIONS_PAGE := "res://scripts/launcher/desk_versions_page.gd"
const NOT_KEPT := "Ce choix n'a pas pu être enregistré. Réessaie."
const PICTURE := 62.0

# Une autre version d'OrbMeka Bureau est ouverte : celle-ci se ferme.
signal moved(version: String)
# Le titre de ce qui est montré, à mettre en haut ; "" : celui des réglages.
signal titled(words: String)

# Donnés à la page des versions (desk_versions_page.gd).
var why_stay := Callable()
var online := true
var scroll: ScrollContainer
# {clé: {"yes", "no": les deux boutons, "note": la petite phrase}}.
var rows := {}
var versions_button: Button
var versions_page: Control
var _mode := "dark"

static func read(key: String, default: Variant) -> Variant:
	return Folders.read(_file()).get(key, default) if Instances.on() else default

# Les autres réglages du fichier restent. Faux : rien n'est écrit.
static func write(key: String, value: Variant) -> bool:
	if not Instances.on() or Instances.bureau_too_new():
		return false
	# Le jeu et le bureau écrivent ce fichier : chacun son tour, sinon le dernier effacerait ce que l'autre vient d'y mettre.
	return Instances.in_turn(_write_now.bind(key, value))

static func _write_now(key: String, value: Variant) -> bool:
	# Illisible maintenant : l'écrire effacerait ce qu'il contient.
	if Folders.unsure(_file()):
		return false
	var kept := Folders.read(_file())
	kept[key] = value
	return Folders.write(_file(), kept)

static func _file() -> String:
	return Instances.own_settings("start").path_join(FILE)

func _ready() -> void:
	name = "DeskOptions"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 22)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	center.add_child(column)
	for each: Dictionary in ROWS:
		_add_row(each, column)
	versions_button = Button.new()
	versions_button.text = VERSIONS
	versions_button.icon = MenuImages.texture("launcher_sur_pc")
	versions_button.add_theme_constant_override("icon_max_width", 44)
	versions_button.custom_minimum_size = Vector2(380, 66)
	versions_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	versions_button.pressed.connect(open_versions)
	column.add_child(versions_button)
	resized.connect(func() -> void: column.custom_minimum_size.x = minf(size.x - 60.0, 980.0))

# Une image, la question et sa petite phrase, puis Oui et Non.
func _add_row(about: Dictionary, parent: Node) -> void:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	panel.add_child(line)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(about.image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(PICTURE, PICTURE)
	line.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 2)
	line.add_child(words)
	_label(about.words, words)
	var row := {"note": _label("", words)}
	var group := ButtonGroup.new()
	for each: Array in [["yes", "Oui"], ["no", "Non"]]:
		var button := Button.new()
		button.text = each[1]
		button.accessibility_name = "%s : %s" % [about.words, each[1]]
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(84, 50)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(choose.bind(about.key, each[0] == "yes"))
		line.add_child(button)
		row[each[0]] = button
	rows[about.key] = row

func _label(text: String, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	_mode = mode
	for row: Dictionary in rows.values():
		row.note.add_theme_color_override("font_color", get_theme_color("default_color", "OrbNote"))
		row.note.add_theme_font_size_override("font_size", get_theme_font_size("normal_font_size", "OrbNote"))
	if versions_page != null:
		versions_page.use_theme(made, mode)

func open() -> void:
	_show_versions(false)
	for about: Dictionary in ROWS:
		_show_row(about)

func _show_row(about: Dictionary, wrong := "") -> void:
	var places := ShortcutFile.made(ShortcutFile.DESK) if about.key == SHORTCUT else []
	var on := bool(read(about.key, true)) if about.key != SHORTCUT else not places.is_empty()
	rows[about.key].yes.set_pressed_no_signal(on)
	rows[about.key].no.set_pressed_no_signal(not on)
	rows[about.key].note.text = wrong if not wrong.is_empty() else about.no if not on else about.yes if places.is_empty() \
		else about.yes % " et ".join(places.map(func(place: String) -> String: return ShortcutFile.PLACES[place]))

func choose(key: String, on: bool) -> void:
	var wrong := ""
	if key == SHORTCUT:
		wrong = ShortcutFile.make(ShortcutFile.DESK) if on else ShortcutFile.remove(ShortcutFile.DESK)
	elif not write(key, on):
		wrong = NOT_KEPT
	for about: Dictionary in ROWS:
		if about.key == key:
			_show_row(about, wrong)

func focus_first() -> void:
	if versions_page != null and versions_page.visible:
		versions_page.focus_first()
		return
	var first: Dictionary = rows[CLOSES]
	(first.yes if first.yes.button_pressed else first.no).grab_focus()

# --- « Versions d'OrbMeka Bureau », sur la même page (desk_versions_page.gd) ---

func open_versions() -> void:
	if versions_page == null:
		versions_page = load(VERSIONS_PAGE).new()
		versions_page.online = online
		versions_page.why_stay = why_stay
		add_child(versions_page)
		versions_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		versions_page.moved.connect(func(version: String) -> void: moved.emit(version))
		versions_page.use_theme(theme, _mode)
	_show_versions(true)
	versions_page.open()
	versions_page.focus_first()

func _show_versions(on: bool) -> void:
	scroll.visible = not on
	if versions_page != null:
		versions_page.visible = on
	titled.emit(VERSIONS if on else "")

# Pour « Je finis de … » : poser une version d'OrbMeka Bureau déjà téléchargée. Le téléchargement, lui, s'arrête sans rien abîmer.
func busy_with() -> String:
	return "poser la nouvelle version d'OrbMeka Bureau" if versions_page != null and versions_page.busy() and versions_page.versions.step == "unpack" else ""

# La flèche, ou Échap. Faux : rien à refermer, la page peut s'en aller.
func back() -> bool:
	if versions_page == null or not versions_page.visible:
		return false
	if not versions_page.back():
		_show_versions(false)
		versions_button.grab_focus()
	return true
