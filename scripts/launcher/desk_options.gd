extends Control
# Les réglages d'OrbMeka Bureau (0.1.3.9, #237) : une seule page pour le bureau, Instances et Launcher. Gardés dans OrbMeka-bureau/parametres/bureau.json.
# Lire et écrire un réglage (read, write) sert aussi au jeu, au gardien et à « Réparer ». Posée par start_screen.gd sous le titre.
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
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
# Les sons de ses boutons (0.1.3.10, #447), en pour cent ; 0 : muet. Le même départ que le « Volume des menus » du jeu, mais à lui.
const VOLUME := "volume_des_boutons"
const VOLUME_BASE := 60.0
const VOLUME_WORDS := "Sons des boutons d'OrbMeka Bureau"
# Enregistré, et un exemple joué, quand le curseur ne bouge plus.
const VOLUME_WAIT := 0.25
const VERSIONS := "Versions d'OrbMeka Bureau"
const VERSIONS_PAGE := "res://scripts/launcher/desk_versions_page.gd"
const STORAGE := "Stockage"
const STORAGE_PAGE := "res://scripts/launcher/storage_page.gd"
const NOT_KEPT := "Ce choix n'a pas pu être enregistré. Réessaie."
const PICTURE := 62.0
const GRABBER := 24

# Une autre version d'OrbMeka Bureau est ouverte : celle-ci se ferme.
signal moved(version: String)
# Le titre de ce qui est montré, à mettre en haut ; "" : celui des réglages.
signal titled(words: String)
# Pendant qu'on règle ; still : le curseur ne bouge plus.
signal volume_changed(percent: float, still: bool)
# Demandés par « Stockage » (storage_page.gd).
signal go(page: String, instance: String)
signal back_up_wanted

# Donnés à la page des versions (desk_versions_page.gd).
var why_stay := Callable()
var online := true
var scroll: ScrollContainer
# {clé: {"yes", "no": les deux boutons, "note": la petite phrase}}.
var rows := {}
var volume_bar: HSlider
var volume_note: Label
var _volume_timer: Timer
var versions_button: Button
var versions_page: Control
var storage_button: Button
var storage_page: Control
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

# Écrit autrement à la main dans le fichier : celui du départ.
static func volume() -> float:
	var kept: Variant = read(VOLUME, VOLUME_BASE)
	return clampf(kept, 0.0, 100.0) if kept is float or kept is int else VOLUME_BASE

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
	_add_volume(column)
	var more := HFlowContainer.new()
	more.alignment = FlowContainer.ALIGNMENT_CENTER
	more.add_theme_constant_override("h_separation", 16)
	more.add_theme_constant_override("v_separation", 10)
	column.add_child(more)
	storage_button = _page_button(STORAGE, "launcher_stockage", open_storage, more)
	versions_button = _page_button(VERSIONS, "launcher_sur_pc", open_versions, more)
	resized.connect(func() -> void: column.custom_minimum_size.x = minf(size.x - 60.0, 980.0))

func _page_button(words: String, image: String, action: Callable, parent: Node) -> Button:
	var button := Button.new()
	button.text = words
	button.icon = MenuImages.texture(image)
	button.add_theme_constant_override("icon_max_width", 44)
	button.custom_minimum_size = Vector2(380, 66)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

# Une image, la question et sa petite phrase, puis Oui et Non.
func _add_row(about: Dictionary, parent: Node) -> void:
	var row := _add_line(about.image, about.words, parent)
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
		row.line.add_child(button)
		row[each[0]] = button
	rows[about.key] = row

# {"line": où mettre les boutons, "note": la petite phrase}.
func _add_line(image: String, title: String, parent: Node) -> Dictionary:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	panel.add_child(line)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(PICTURE, PICTURE)
	line.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 2)
	line.add_child(words)
	_label(title, words)
	return {"line": line, "note": _label("", words)}

func _add_volume(parent: Node) -> void:
	var row := _add_line("reglage_son", VOLUME_WORDS, parent)
	volume_note = row.note
	volume_bar = HSlider.new()
	volume_bar.max_value = 100.0
	volume_bar.step = 5.0
	volume_bar.accessibility_name = VOLUME_WORDS
	volume_bar.custom_minimum_size = Vector2(260, 50)
	volume_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume_bar.value_changed.connect(func(percent: float) -> void:
		_show_volume(percent)
		volume_changed.emit(percent, false)
		_volume_timer.start())
	row.line.add_child(volume_bar)
	_volume_timer = Timer.new()
	_volume_timer.one_shot = true
	_volume_timer.wait_time = VOLUME_WAIT
	_volume_timer.timeout.connect(_keep_volume)
	add_child(_volume_timer)

func _show_volume(percent: float) -> void:
	volume_note.text = "Muet." if percent <= 0.0 else "%d %%. Tout à gauche : muet." % roundi(percent)

func _keep_volume() -> void:
	_volume_timer.stop()
	if write(VOLUME, volume_bar.value):
		volume_changed.emit(volume_bar.value, true)
		return
	volume_changed.emit(volume(), false)
	volume_bar.set_value_no_signal(volume())
	volume_note.text = NOT_KEPT

# Fermé, ou la page quittée, avant que le curseur ait fini de bouger : gardé quand même.
func _exit_tree() -> void:
	if not _volume_timer.is_stopped():
		write(VOLUME, volume_bar.value)

func _label(text: String, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	_mode = mode
	for note: Label in rows.values().map(func(row: Dictionary) -> Label: return row.note) + [volume_note]:
		note.add_theme_color_override("font_color", get_theme_color("default_color", "OrbNote"))
		note.add_theme_font_size_override("font_size", get_theme_font_size("normal_font_size", "OrbNote"))
	# Celui du thème est blanc : on ne le voit pas en clair.
	var grabber := _round(LauncherTheme.palette(mode).chosen_edge)
	for state in ["grabber", "grabber_highlight"]:
		volume_bar.add_theme_icon_override(state, grabber)
	for page: Control in [versions_page, storage_page]:
		if page != null:
			page.use_theme(made, mode)

static func _round(color: Color) -> GradientTexture2D:
	var made := GradientTexture2D.new()
	made.width = GRABBER
	made.height = GRABBER
	made.fill = GradientTexture2D.FILL_RADIAL
	made.fill_from = Vector2(0.5, 0.5)
	made.fill_to = Vector2(1.0, 0.5)
	made.gradient = Gradient.new()
	made.gradient.offsets = PackedFloat32Array([0.0, 0.88, 1.0])
	made.gradient.colors = PackedColorArray([color, color, Color(color, 0.0)])
	return made

func open() -> void:
	_show_page(null)
	for about: Dictionary in ROWS:
		_show_row(about)
	if _volume_timer.is_stopped():
		volume_bar.set_value_no_signal(volume())
		_show_volume(volume_bar.value)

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
	for page: Control in [versions_page, storage_page]:
		if page != null and page.visible:
			page.focus_first()
			return
	var first: Dictionary = rows[CLOSES]
	(first.yes if first.yes.button_pressed else first.no).grab_focus()

# --- « Stockage » et « Versions d'OrbMeka Bureau », sur la même page (storage_page.gd, desk_versions_page.gd) ---

func open_storage() -> void:
	if storage_page == null:
		storage_page = load(STORAGE_PAGE).new()
		add_child(storage_page)
		storage_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		storage_page.go.connect(func(page: String, instance: String) -> void: go.emit(page, instance))
		storage_page.back_up_wanted.connect(func() -> void: back_up_wanted.emit())
		storage_page.use_theme(theme, _mode)
	_show_page(storage_page, STORAGE)
	storage_page.open()
	storage_page.focus_first()

func open_versions() -> void:
	if versions_page == null:
		versions_page = load(VERSIONS_PAGE).new()
		versions_page.online = online
		versions_page.why_stay = why_stay
		add_child(versions_page)
		versions_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		versions_page.moved.connect(func(version: String) -> void: moved.emit(version))
		versions_page.use_theme(theme, _mode)
	_show_page(versions_page, VERSIONS)
	versions_page.open()
	versions_page.focus_first()

# null : les réglages.
func _show_page(shown: Control, title := "") -> void:
	scroll.visible = shown == null
	for page: Control in [versions_page, storage_page]:
		if page != null:
			page.visible = page == shown
	titled.emit(title)

# Pour « Je finis de … » : poser une version d'OrbMeka Bureau déjà téléchargée. Le téléchargement, lui, s'arrête sans rien abîmer.
func busy_with() -> String:
	if storage_page != null and not storage_page.busy_with().is_empty():
		return storage_page.busy_with()
	return "poser la nouvelle version d'OrbMeka Bureau" if versions_page != null and versions_page.busy() and versions_page.versions.step == "unpack" else ""

# La flèche, ou Échap. Faux : rien à refermer, la page peut s'en aller.
func back() -> bool:
	for each: Array in [[versions_page, versions_button], [storage_page, storage_button]]:
		if each[0] != null and each[0].visible:
			if not each[0].back():
				_show_page(null)
				each[1].grab_focus()
			return true
	return false
