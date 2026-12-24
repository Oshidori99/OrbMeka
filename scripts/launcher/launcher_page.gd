extends Control
# Le launcher (0.1.3.1, #251, organisation choisie par l'utilisateur) : quatre onglets en haut (Jouer, Versions jouées, Versions
# enregistrées, Ajouter), une ligne par version avec ses boutons en image. Il ne connaît rien du jeu : il dit seulement ce qu'on
# lui demande (signaux), pour pouvoir devenir un programme à part (#237). Versions et téléchargement : scripts/menus/launcher.gd ;
# ce que le joueur garde : launcher_library.gd.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Library = preload("res://scripts/launcher/launcher_library.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const TABS := {"play": "Jouer", "played": "Versions jouées", "saved": "Versions enregistrées", "add": "Ajouter"}
const LAST_PLAYED := 3
const ICON := 30.0
# Les longues listes (350 versions) se remplissent peu à peu : quelques millisecondes par image.
const FILL_BUDGET_USEC := 4000

# Jouer à la version ouverte ; ouvrir les Paramètres ou les Mondes du jeu ; revenir à l'écran de départ.
signal play_here
signal settings_wanted
signal worlds_wanted
signal back_wanted

var launcher := Launcher.new()
var library := Library.new()
# Faux : ne pas interroger GitHub (tests).
var online := true
# Relie les sons des menus à un bouton (donné par le jeu, quand il est là).
var attach_sound := Callable()
var tab := "play"
var tab_buttons := {}
var tools := {}
var back_button: Button
var status: RichTextLabel
var play_box: VBoxContainer
var latest_button: Button
var search: LineEdit
var folder_row: HBoxContainer
var folder_field: LineEdit
var scroll: ScrollContainer
var list: VBoxContainer
var notes: ColorRect
# Lignes affichées : {version: {"row", "chevron", "info", "save", "play", "details" (créé au premier clic)}}.
var rows := {}
# Séries dépliées dans « Ajouter », dossiers repliés dans « Versions enregistrées », versions dépliées partout.
var open_series := {}
var closed_folders := {}
var open_versions := {}
var renaming := ""
var thread: Thread
var child := -1
var window_mode := Window.MODE_WINDOWED
var refreshed := false
var _left: Array = []
var _sizes := {}
var _message := ""

func _ready() -> void:
	name = "LauncherPage"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 14)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	# En haut : retour, les quatre onglets, puis à droite le dossier, les Mondes et les Paramètres.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	back_button = _button("←", top, func() -> void: back_wanted.emit(), "Retour à l'écran de départ")
	back_button.custom_minimum_size = Vector2(46, 42)
	for id: String in TABS:
		var button := _button(TABS[id], top, show_tab.bind(id))
		button.theme_type_variation = "LauncherTab"
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 42
		tab_buttons[id] = button
	tools.folder = _image_button("launcher_ouvrir_dossier", "Ouvrir le dossier du jeu (mondes, réglages, versions)", top, open_game_folder, 38.0)
	tools.folder.visible = not OS.has_feature("web")
	tools.worlds = _image_button("reglage_mondes", "Mondes", top, func() -> void: worlds_wanted.emit(), 38.0)
	tools.settings = _image_button("reglage_generaux", "Paramètres", top, func() -> void: settings_wanted.emit(), 38.0)
	# « Jouer » : le gros bouton vert, toujours la dernière version.
	play_box = VBoxContainer.new()
	play_box.add_theme_constant_override("separation", 14)
	column.add_child(play_box)
	latest_button = _button("Jouer", play_box, play_latest)
	latest_button.theme_type_variation = "OrbLaunch"
	latest_button.custom_minimum_size.y = 84
	latest_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var last_title := _text("Dernières versions jouées", play_box)
	last_title.theme_type_variation = "OrbSection"
	# « Ajouter » : la recherche.
	search = LineEdit.new()
	search.placeholder_text = "Chercher un numéro ou un mot"
	search.clear_button_enabled = true
	search.custom_minimum_size.y = 38
	search.text_changed.connect(func(_text: String) -> void: fill())
	column.add_child(search)
	# « Versions enregistrées » : un nouveau dossier.
	folder_row = HBoxContainer.new()
	folder_row.add_theme_constant_override("separation", 8)
	column.add_child(folder_row)
	folder_field = LineEdit.new()
	folder_field.max_length = Library.MAX_FOLDER_NAME
	folder_field.placeholder_text = "Nom d'un nouveau dossier"
	folder_field.custom_minimum_size = Vector2(320, 38)
	folder_field.text_submitted.connect(func(_text: String) -> void: add_folder())
	folder_row.add_child(folder_field)
	_image_button("pinceau_dossier_plus", "Créer le dossier", folder_row, add_folder)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	status = _text("", column)
	status.theme_type_variation = "OrbNote"
	notes = Notes.new()
	add_child(notes)
	notes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_tab("play")

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	notes.section_color = LauncherTheme.palette(mode).section

# --- Petits outils ---

func _button(text: String, parent: Node, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.accessibility_name = tip if not tip.is_empty() else text
	button.pressed.connect(action)
	parent.add_child(button)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

# Un bouton en image, son nom au survol.
func _image_button(image: String, tip: String, parent: Node, action: Callable, size := ICON) -> Button:
	var button := _button("", parent, action, tip)
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture(image)
	button.expand_icon = true
	button.custom_minimum_size = Vector2(size + 10.0, size + 10.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button

func _text(words: String, parent: Node) -> RichTextLabel:
	var label: RichTextLabel = Notes._label()
	label.text = words
	parent.add_child(label)
	return label

static func size_text(bytes: int) -> String:
	return "%d Mo" % roundi(bytes / 1048576.0) if bytes < 1073741824 else ("%.1f Go" % (bytes / 1073741824.0)).replace(".", ",")

func _size_of(version: String) -> int:
	if not _sizes.has(version):
		_sizes[version] = 0 if Launcher.executable(version).is_empty() else Launcher.installed_size(version)
	return _sizes[version]

func busy() -> bool:
	return thread != null or child != -1

# --- Ouvrir, choisir un onglet ---

# Lit les versions sur GitHub, une fois par ouverture du jeu ; en attendant (ou sans Internet) : l'historique du jeu ouvert.
func open() -> void:
	if not refreshed and online and Launcher.supported() and not busy():
		refreshed = true
		_message = "Recherche des versions…"
		_work(func() -> bool: return launcher.refresh(), func(_ok: bool) -> void:
			_message = ""
			fill())
	fill()

func show_tab(id: String) -> void:
	tab = id
	renaming = ""
	for other: String in tab_buttons:
		tab_buttons[other].set_pressed_no_signal(other == id)
	play_box.visible = id == "play"
	search.visible = id == "add"
	folder_row.visible = id == "saved"
	scroll.scroll_vertical = 0
	fill()

func focus_first() -> void:
	if tab == "play" and not latest_button.disabled:
		latest_button.grab_focus()
	else:
		tab_buttons[tab].grab_focus()

# Toutes les versions connues, de la plus récente à la plus ancienne.
func all_versions() -> Array:
	if not launcher.versions.is_empty():
		return launcher.versions.map(func(item: Dictionary) -> String: return item.version)
	launcher.entry_of("")
	return launcher.entries.keys()

func latest_version() -> String:
	return Launcher.current_version() if launcher.versions.is_empty() else launcher.versions[0].version

func _title(version: String) -> String:
	for item in launcher.versions:
		if item.version == version:
			return launcher.title_of(version, item.name)
	return launcher.title_of(version)

# --- Remplir ---

func fill() -> void:
	if list == null:
		return
	_left = []
	rows = {}
	_sizes = {}
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	var latest := latest_version()
	var title := _title(latest)
	latest_button.text = "Jouer — " + latest + (" · " + title if not title.is_empty() else "")
	latest_button.disabled = busy()
	match tab:
		"play":
			_add_versions(library.last_played(LAST_PLAYED), "Aucune version jouée pour l'instant.")
		"played":
			_add_versions(library.last_played(), "Aucune version jouée pour l'instant.")
		"saved":
			_fill_saved()
		"add":
			_fill_all()
	_refresh_status()
	fill_more(FILL_BUDGET_USEC)

func _add_versions(versions: Array, nothing: String) -> void:
	if versions.is_empty():
		_left.append(func() -> void: _text(nothing, list))
	for version: String in versions:
		_left.append(_add_row.bind(version, list))

func _fill_saved() -> void:
	if library.saved.is_empty() and library.folders.is_empty():
		_left.append(func() -> void: _text("Le signet d'une version la garde ici, même si elle n'est pas sur le PC.", list))
		return
	for folder: String in library.folders:
		_left.append(_add_folder_heading.bind(folder))
		if not closed_folders.has(folder):
			for version: String in library.versions_in(folder):
				_left.append(_add_row.bind(version, list))
	var loose := library.versions_in("")
	if not loose.is_empty() and not library.folders.is_empty():
		_left.append(func() -> void: _text("Sans dossier", list).theme_type_variation = "OrbSection")
	for version: String in loose:
		_left.append(_add_row.bind(version, list))

# Par série, la plus récente en haut et dépliée ; une recherche montre tout ce qu'elle trouve.
func _fill_all() -> void:
	var words := search.text.strip_edges().to_lower()
	var series := {}
	for version: String in all_versions():
		if words.is_empty() or version.contains(words) or _title(version).to_lower().contains(words):
			series.get_or_add(Launcher.group_of(version), []).append(version)
	if series.is_empty():
		_left.append(func() -> void: _text("Aucune version ne correspond.", list))
		return
	if open_series.is_empty():
		open_series[series.keys()[0]] = true
	var names := Launcher.series_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	for group: String in series:
		var open: bool = not words.is_empty() or open_series.get(group, false)
		_left.append(_add_series_heading.bind(group, names.get(group, ""), series[group].size(), open))
		if open:
			for version: String in series[group]:
				_left.append(_add_row.bind(version, list))

# Le reste de la liste (budget en µs ; 0 : tout).
func fill_more(budget := 0) -> void:
	var start := Time.get_ticks_usec()
	while not _left.is_empty() and (budget == 0 or Time.get_ticks_usec() - start < budget):
		_left.pop_front().call()

func _refresh_status() -> void:
	if not launcher.error.is_empty():
		status.text = launcher.error
	elif not _message.is_empty():
		status.text = _message
	elif not Launcher.supported():
		status.text = "Installer une version : seulement dans le jeu pour Windows."
	else:
		var total := 0
		var kept := Launcher.installed()
		for version: String in kept:
			total += _size_of(version)
		status.text = "Version ouverte : %s · versions sur ce PC : %s" % [Launcher.current_version(), size_text(total)]

# --- Une ligne : chevron, numéro et titre, marque « sur ce PC », puis « i », signet et jouer ---

func _add_row(version: String, parent: Node) -> void:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	var chevron := _chevron(row, toggle_version.bind(version), "Voir les informations de cette version")
	var title := _title(version)
	var label := _text(version + (" — " + title if not title.is_empty() else ""), row)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var on_pc := _size_of(version)
	if on_pc > 0:
		var mark := TextureRect.new()
		mark.texture = MenuImages.texture("launcher_sur_pc")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size = Vector2(26, 26)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.tooltip_text = "Sur ce PC"
		row.add_child(mark)
		var size_label := _text(size_text(on_pc), row)
		size_label.theme_type_variation = "OrbNote"
		size_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		size_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var info := _image_button("launcher_info", "Nouveautés de cette version", row, open_notes.bind(version))
	info.disabled = launcher.entry_of(version).is_empty()
	info.modulate.a = 0.35 if info.disabled else 1.0
	var save := _image_button("launcher_signet", "", row, toggle_saved.bind(version))
	var play := _image_button("launcher_jouer", "", row, play_version.bind(version))
	var here := version == Launcher.current_version()
	play.tooltip_text = "Jouer" if here or on_pc > 0 else ("Télécharger et jouer" if Launcher.supported() else "Seulement dans le jeu pour Windows")
	play.accessibility_name = play.tooltip_text
	play.disabled = busy() or not (here or Launcher.supported())
	play.modulate.a = 0.35 if play.disabled else 1.0
	rows[version] = {"panel": panel, "column": column, "chevron": chevron, "info": info, "save": save, "play": play, "details": null}
	_show_saved(version)
	if open_versions.has(version):
		_show_details(version, true)

func _chevron(parent: Node, action: Callable, tip: String, open := false) -> Button:
	return _image_button("launcher_chevron_ouvert" if open else "launcher_chevron", tip, parent, action, 22.0)

func _show_saved(version: String) -> void:
	var button: Button = rows[version].save
	var kept := library.is_saved(version)
	button.icon = MenuImages.texture("launcher_signet_plein" if kept else "launcher_signet")
	button.tooltip_text = "Enregistrée : cliquer pour l'enlever" if kept else "Enregistrer"
	button.accessibility_name = button.tooltip_text

func toggle_saved(version: String) -> void:
	library.toggle_saved(version)
	_say(library.last_error)
	if tab == "saved":
		fill()
	elif rows.has(version):
		_show_saved(version)
		if open_versions.has(version):
			_show_details(version, true)

func toggle_version(version: String) -> void:
	if open_versions.has(version):
		open_versions.erase(version)
	else:
		open_versions[version] = true
	_show_details(version, open_versions.has(version))

# Sous la ligne : le titre entier d'une ancienne version, si elle est sur le PC, son dossier, et la supprimer du PC.
func _show_details(version: String, open: bool) -> void:
	# Pas encore affichée (longue liste) : elle s'ouvrira en arrivant.
	if not rows.has(version):
		return
	var row: Dictionary = rows[version]
	row.chevron.icon = MenuImages.texture("launcher_chevron_ouvert" if open else "launcher_chevron")
	if is_instance_valid(row.details):
		row.column.remove_child(row.details)
		row.details.queue_free()
		row.details = null
	if not open:
		return
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	row.column.add_child(box)
	row.details = box
	var entry: Dictionary = launcher.entry_of(version)
	if not entry.is_empty() and entry.points.is_empty():
		_text(entry.title, box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	var size := _size_of(version)
	var place := "Sur ce PC : " + size_text(size) if size > 0 else "Pas sur ce PC"
	if version == Launcher.current_version():
		place = "Version ouverte" + ("" if size == 0 else " · " + place)
	var words := _text(place + ("" if entry.is_empty() or entry.points.is_empty() else " · %d nouveautés" % entry.points.size()), line)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if size > 0:
		row.open_folder = _image_button("launcher_ouvrir_dossier", "Ouvrir le dossier de cette version", line, open_version_folder.bind(version))
		if version != Launcher.current_version():
			row.remove = _image_button("touche_supprimer", "Supprimer du PC (%s) ; elle reste dans vos listes" % size_text(size), line, remove_version.bind(version))
			row.remove.disabled = busy()
	if library.is_saved(version) and not library.folders.is_empty():
		var choices := HFlowContainer.new()
		box.add_child(choices)
		var where := _text("Rangée dans :", choices)
		where.autowrap_mode = TextServer.AUTOWRAP_OFF
		where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for folder: String in [""] + library.folders:
			var choice := _button(folder if not folder.is_empty() else "Sans dossier", choices, put_in.bind(version, folder))
			choice.theme_type_variation = "LauncherTab"
			choice.toggle_mode = true
			choice.set_pressed_no_signal(library.saved[version] == folder)

func put_in(version: String, folder: String) -> void:
	library.put_in(version, folder)
	_say(library.last_error)
	if tab == "saved":
		fill()
	else:
		_show_details(version, true)

func open_notes(version: String) -> void:
	notes.open(launcher, version)

# --- Titres : une série (Ajouter), un dossier (Versions enregistrées) ---

func _heading(words: String, count: int, open: bool, action: Callable, image := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	list.add_child(row)
	_chevron(row, action, "Déplier ou replier", open)
	if not image.is_empty():
		var picture := TextureRect.new()
		picture.texture = MenuImages.texture(image)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(ICON, ICON)
		row.add_child(picture)
	var label := _text("%s (%d)" % [words, count], row)
	label.theme_type_variation = "OrbSection"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			action.call_deferred())
	return row

func _add_series_heading(group: String, words: String, count: int, open: bool) -> void:
	_heading(group + (" — " + words if not words.is_empty() else ""), count, open, toggle_series.bind(group))

func toggle_series(group: String) -> void:
	open_series[group] = not open_series.get(group, false)
	fill()

func _add_folder_heading(folder: String) -> void:
	if renaming == folder:
		var row := HBoxContainer.new()
		list.add_child(row)
		var field := LineEdit.new()
		field.text = folder
		field.max_length = Library.MAX_FOLDER_NAME
		field.custom_minimum_size = Vector2(320, 38)
		field.text_submitted.connect(func(words: String) -> void: rename_folder(folder, words))
		row.add_child(field)
		_button("Renommer", row, func() -> void: rename_folder(folder, field.text))
		field.grab_focus()
		field.select_all()
		return
	var heading := _heading(folder, library.versions_in(folder).size(), not closed_folders.has(folder), toggle_folder.bind(folder), "launcher_dossier")
	_image_button("pinceau_renommer", "Renommer le dossier", heading, func() -> void:
		renaming = folder
		fill())
	_image_button("touche_supprimer", "Enlever le dossier ; ses versions restent enregistrées", heading, remove_folder.bind(folder))

func toggle_folder(folder: String) -> void:
	if closed_folders.has(folder):
		closed_folders.erase(folder)
	else:
		closed_folders[folder] = true
	fill()

func add_folder() -> void:
	if library.add_folder(folder_field.text):
		folder_field.clear()
	_after_library()

func rename_folder(folder: String, words: String) -> void:
	if words.strip_edges() == folder or library.rename_folder(folder, words):
		renaming = ""
		library.last_error = ""
	_after_library()

func remove_folder(folder: String) -> void:
	library.remove_folder(folder)
	_after_library()

func _after_library() -> void:
	_message = library.last_error
	fill()
	_message = ""

func _say(words: String) -> void:
	if not words.is_empty():
		status.text = words

# --- Jouer, télécharger, supprimer ---

func play_latest() -> void:
	play_version(latest_version())

# La version ouverte : le jeu. Une autre : téléchargée au besoin, puis lancée ; cette fenêtre se réduit et revient ensuite.
func play_version(version: String) -> void:
	if version == Launcher.current_version():
		play_here.emit()
		return
	if busy() or not Launcher.supported():
		return
	if not Launcher.executable(version).is_empty():
		_start(version)
		return
	_message = "Téléchargement de %s…" % version
	_work(func() -> bool: return launcher.install(version), func(ok: bool) -> void:
		_message = ""
		if ok:
			_start(version)
		else:
			fill())
	fill()

func _start(version: String) -> void:
	var pid := Launcher.launch(version)
	if pid == -1:
		launcher.error = "Impossible de lancer la version %s." % version
		fill()
		launcher.error = ""
		return
	library.note_played(version)
	child = pid
	_message = "Version %s ouverte : fermez-la pour revenir ici." % version
	fill()
	window_mode = get_window().mode
	get_window().mode = Window.MODE_MINIMIZED

func remove_version(version: String) -> void:
	if busy():
		return
	# Elle garde sa place dans les listes, même si elle n'y était que parce qu'elle était installée.
	library._save()
	_message = ("Version %s supprimée du PC." if Launcher.remove_version(version) else "Impossible de supprimer la version %s.") % version
	fill()
	_message = ""

func open_version_folder(version: String) -> void:
	OS.shell_open(ProjectSettings.globalize_path(Launcher.folder(version)))

# #192 : le dossier du jeu sur l'ordinateur : mondes, réglages, versions installées.
func open_game_folder() -> void:
	OS.shell_open(ProjectSettings.globalize_path("user://"))

# --- Travail long (Internet, décompression) dans un fil à part ; done(résultat) ensuite, ici ---

func _work(work: Callable, done: Callable) -> void:
	launcher.error = ""
	thread = Thread.new()
	thread.start(func() -> void:
		var ok: bool = work.call()
		_finished.call_deferred(done, ok))

func _finished(done: Callable, ok: bool) -> void:
	if thread == null:
		return
	thread.wait_to_finish()
	thread = null
	done.call(ok)

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		fill_more(FILL_BUDGET_USEC)
	if child != -1 and not OS.is_process_running(child):
		child = -1
		_message = ""
		get_window().mode = window_mode
		get_window().grab_focus()
		library.reload()
		fill()

func _exit_tree() -> void:
	if thread != null:
		thread.wait_to_finish()
		thread = null
