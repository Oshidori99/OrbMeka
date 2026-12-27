extends Control
# L'application « Rapport de plantage » (0.1.3.10, #313), posée par start_screen.gd. Deux écrans :
# - « Le jeu s'est arrêté » (show_crash), tout seul après un plantage : relancer, relancer en réglages légers pour cette fois, voir le rapport ;
# - les rapports gardés (open) : le texte en entier tout de suite, tel que dans son fichier. Copier, enregistrer ailleurs, ou voir le fichier : rien n'est jamais envoyé.
# Ce qui cherche et écrit : crash_report.gd. Sur le Web : un exemple à regarder.
const Reports = preload("res://scripts/launcher/crash_report.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const PICTURE := "launcher_depart_plantage"
const NONE := "Aucun plantage"
const NONE_MORE := "Si le jeu s'arrête d'un coup, son rapport sera ici."
const SENT := "Rien n'est envoyé : ce texte reste sur ton PC."
const LIST_WIDTH := 236.0
const BIG := 150.0

# light : en réglages légers, pour cette fois.
signal relaunch(version: String, instance: String, light: bool)

# Relie un son à un bouton.
var attach_sound := Callable()
# Sur le Web, à regarder seulement : ces rapports-là, sans lire le disque ; filled : appelé quand la page est remplie.
var examples := []
var filled := Callable()

var empty: CenterContainer
var crash: CenterContainer
var reading: HBoxContainer
var title: Label
var saved: Label
var version_line: Label
var again_button: Button
var light_button: Button
var report_button: Button
var list: VBoxContainer
var rows: Array[Button] = []
var words: RichTextLabel
var status: Label
var copy_button: Button
var save_button: Button
var folder_button: Button
# Le plantage montré, le rapport lu, et ceux de la liste.
var report := {}
var shown := {}
var _all := []
var _from_crash := false
# [texte, sa taille, sa couleur] : refaits avec le thème.
var _labels := []

static func example() -> Array:
	return Reports.example()

func _ready() -> void:
	name = "CrashPage"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_build_empty()
	_build_crash()
	_build_reading()
	crash.hide()
	reading.hide()

func use_theme(made: Theme, _mode: String) -> void:
	theme = made
	for each: Array in _labels:
		each[0].add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", "RichTextLabel") * each[1]))
		each[0].add_theme_color_override("font_color", get_theme_color("default_color", each[2]))

# --- Petits outils ---

func _center() -> CenterContainer:
	var made := CenterContainer.new()
	add_child(made)
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return made

func _column(parent: Node, gap: int) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	parent.add_child(made)
	return made

func _label(text: String, parent: Node, bigger := 1.0, kind := "RichTextLabel") -> Label:
	var made := Label.new()
	made.text = text
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)
	_labels.append([made, bigger, kind])
	return made

func _picture(image: String, side: float, parent: Node) -> void:
	var made := TextureRect.new()
	made.texture = MenuImages.texture(image)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.custom_minimum_size = Vector2(side, side)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)

func _button(text: String, parent: Node, action: Callable, image := "") -> Button:
	var made := Button.new()
	made.text = text
	made.accessibility_name = text
	if not image.is_empty():
		made.icon = MenuImages.texture(image)
		made.add_theme_constant_override("icon_max_width", 32)
	made.pressed.connect(action)
	parent.add_child(made)
	if attach_sound.is_valid():
		attach_sound.call(made)
	return made

# Une grande image, son nom, et une petite ligne.
func _big(image: String, text: String, more: String, parent: Node, action: Callable) -> Button:
	var made := _button("", parent, action)
	made.theme_type_variation = "LauncherTile"
	made.accessibility_name = text if more.is_empty() else "%s, %s" % [text, more]
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := _column(made, 8)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	_picture(image, BIG, column)
	_label(text, column, 1.15)
	if not more.is_empty():
		_label(more, column, 0.9, "OrbNote")
	var fit := func() -> void: made.custom_minimum_size.y = column.get_combined_minimum_size().y + 32.0
	column.minimum_size_changed.connect(fit)
	fit.call()
	return made

# --- Construire ---

func _build_empty() -> void:
	empty = _center()
	var column := _column(empty, 14)
	_picture(PICTURE, 190.0, column)
	_label(NONE, column, 1.5)
	_label(NONE_MORE, column, 1.0, "OrbNote")
	column.custom_minimum_size.x = 620.0

func _build_crash() -> void:
	crash = _center()
	var column := _column(crash, 12)
	title = _label("Le jeu s'est arrêté", column, 1.8)
	saved = _label("", column, 1.2)
	version_line = _label("", column, 1.0, "OrbNote")
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	column.add_child(line)
	again_button = _big("launcher_jouer", "Relancer", "", line, func() -> void: relaunch.emit(report.version, report.instance, false))
	light_button = _big("reglage_images_seconde", "Relancer en réglages légers", "Pour cette fois seulement", line, func() -> void: relaunch.emit(report.version, report.instance, true))
	report_button = _big(PICTURE, "Voir le rapport", "", line, func() -> void:
		_from_crash = true
		_list()
		_read(report)
		focus_first())
	resized.connect(func() -> void: column.custom_minimum_size.x = minf(size.x - 60.0, 960.0))

func _build_reading() -> void:
	reading = HBoxContainer.new()
	add_child(reading)
	reading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reading.offset_left = 22
	reading.offset_right = -22
	reading.offset_top = 8
	reading.offset_bottom = -14
	reading.add_theme_constant_override("separation", 14)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.x = LIST_WIDTH
	reading.add_child(scroll)
	list = _column(scroll, 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := _column(reading, 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(panel)
	# Le texte peut être choisi à la souris ; au clavier, les flèches le font défiler.
	words = RichTextLabel.new()
	words.selection_enabled = true
	words.focus_mode = Control.FOCUS_ALL
	words.accessibility_name = "Le rapport"
	panel.add_child(words)
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 10)
	line.add_theme_constant_override("v_separation", 8)
	column.add_child(line)
	copy_button = _button("Copier", line, copy, "reglage_textes")
	save_button = _button("Enregistrer dans un fichier", line, ask_save, "launcher_tout_sauvegarder")
	folder_button = _button("Voir le fichier", line, show_file, "launcher_ouvrir_dossier")
	folder_button.tooltip_text = "Le montrer dans l'explorateur"
	for each: Button in [copy_button, save_button, folder_button]:
		each.custom_minimum_size.y = 50
	status = _label(SENT, line, 0.9, "OrbNote")
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER

# --- Montrer ---

# La liste, et le dernier rapport déjà ouvert. Un nouveau plantage y est aussi, même si le bureau ne l'a pas encore montré.
func open() -> void:
	_from_crash = false
	if examples.is_empty():
		Reports.look()
	_list()
	if _all.is_empty():
		_show(empty)
	else:
		_read(_all[0])

# Le bureau vient d'apprendre ce plantage : une seule fois, il est alors vu.
func show_crash(found: Dictionary) -> void:
	report = found
	if examples.is_empty():
		Reports.seen(found)
	var date := int(found.get("date", 0))
	var last := int(found.get("saved", 0))
	var ago := Reports.now() - last
	saved.text = "Dernière sauvegarde : " + ("il y a %s" % Reports.span(ago) if ago < 3600 else "le %s" % Reports.date_text(last))
	# Aucun monde ouvert : rien à craindre, rien à dire.
	saved.visible = last > 0 or found.get("world", false)
	if last <= 0:
		saved.text = "Pas encore de sauvegarde depuis l'ouverture du monde"
	version_line.text = "Version du jeu %s, le %s" % [found.get("version", ""), Reports.date_text(date)]
	var known: bool = found.get("known", false) and Launcher.valid_version(str(found.get("version", "")))
	again_button.visible = known
	light_button.visible = known and not Launcher.older(found.version, Reports.SINCE)
	_show(crash)
	if is_visible_in_tree():
		focus_first()

func _show(part: Control) -> void:
	for each: Control in [empty, crash, reading]:
		each.visible = each == part
	if filled.is_valid():
		filled.call()

func _list() -> void:
	_all = Reports.all() if examples.is_empty() else examples
	rows.clear()
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	var group := ButtonGroup.new()
	for each: Dictionary in _all:
		var row := _button("%s\nVersion du jeu %s" % [Reports.date_text(each.date), each.version], list, _read.bind(each))
		row.theme_type_variation = "LauncherTab"
		row.toggle_mode = true
		row.button_group = group
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 62
		rows.append(row)

func _read(found: Dictionary) -> void:
	shown = found
	words.text = found.text
	words.scroll_to_line(0)
	status.text = SENT
	for at in range(_all.size()):
		rows[at].set_pressed_no_signal(_all[at].file == found.file)
	# Sur le Web, il n'y a aucun fichier à voir.
	folder_button.visible = not str(found.path).is_empty()
	_show(reading)

func focus_first() -> void:
	if crash.visible:
		(again_button if again_button.visible else report_button).grab_focus()
	elif reading.visible:
		for row: Button in rows:
			if row.button_pressed:
				row.grab_focus()

# Faux : rien à refermer.
func back() -> bool:
	if not _from_crash or not reading.visible:
		return false
	_from_crash = false
	_show(crash)
	report_button.grab_focus()
	return true

func busy_with() -> String:
	return ""

# --- Ce que le joueur en fait ---

func copy() -> void:
	DisplayServer.clipboard_set(shown.text)
	status.text = "Copié."

# La fenêtre de Windows. Jamais pendant un essai.
func ask_save() -> void:
	if Files.trying() or not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		return
	DisplayServer.file_dialog_show("Enregistrer le rapport", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), shown.file, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.txt;Texte"]),
		func(chosen: bool, paths: PackedStringArray, _filter: int) -> void:
			if chosen and not paths.is_empty():
				save_to.call_deferred(paths[0]))

func save_to(path: String) -> void:
	var wanted := path
	if path.get_extension().to_lower() != "txt":
		path += ".txt"
		# Windows n'a rien demandé pour ce nom-là : un autre fichier du joueur y est peut-être déjà.
		var number := 2
		while FileAccess.file_exists(path):
			path = "%s (%d).txt" % [wanted, number]
			number += 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(shown.text)
		file.close()
	status.text = "Enregistré." if file != null and Files.whole(path, shown.text) else "Impossible d'écrire là : choisis un autre dossier."

# L'explorateur, avec ce fichier déjà choisi. Jamais pendant un essai.
func show_file() -> bool:
	if Files.trying():
		return false
	if not FileAccess.file_exists(shown.path):
		status.text = "Ce fichier n'est plus là."
		return false
	return OS.shell_show_in_file_manager(shown.path, true) == OK
