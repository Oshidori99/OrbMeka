extends "res://scripts/menus/app_controls.gd"
# Menus du jeu, partie 3 sur 5 : le launcher (versions, installation, lancement, suppression).

# Launcher (0.0.4) : versions des Releases GitHub, groupées par 0.0.x, avec leur nom.
# refresh = false : garder la liste déjà connue (tests, sans GitHub).
func open_launcher(refresh := true) -> void:
	if is_instance_valid(active_world):
		return
	show_page("launcher")
	show_all_versions(false)
	# La version ouverte compte comme jouée (en bas de la liste des dernières versions jouées).
	if Launcher.supported():
		Launcher.note_played(Launcher.current_version())
	if not Launcher.supported():
		launcher_status.text = "Le launcher fonctionne seulement dans la version Windows."
	elif refresh and launcher_online and launcher_thread == null:
		launcher_status.text = "Recherche des versions…"
		_launcher_work(func(): return launcher.refresh(), func(_ok): fill_launcher())
		return
	fill_launcher()

func fill_launcher() -> void:
	_clear_launcher_rows(launcher_list)
	_clear_launcher_rows(launcher_played)
	launcher_play_buttons.clear()
	launcher_remove_buttons.clear()
	launcher_played_buttons.clear()
	var current := Launcher.current_version()
	var busy := launcher_thread != null or launcher_child != -1
	if not launcher.error.is_empty():
		launcher_status.text = launcher.error
	elif Launcher.supported() and not busy:
		launcher_status.text = "Version ouverte : %s. Les versions sont installées dans les données du jeu (AppData)." % current
	var names := {}
	for item in launcher.versions:
		names[item.version] = item.name
	# Dernières versions jouées : la plus récente en bas.
	var played := Launcher.played()
	launcher_played_title.visible = not played.is_empty()
	fit_menus_to_window()
	for version in played:
		launcher_played_buttons[version] = _launcher_row(launcher_played, version, launcher.title_of(version, names.get(version, "")), busy)
	# Gros bouton : toujours la dernière version.
	launcher_latest_button.disabled = launcher.versions.is_empty() or busy
	launcher_arrow_button.disabled = launcher.versions.is_empty()
	if launcher.versions.is_empty():
		launcher_latest_button.text = "▶ Jouer"
	else:
		var latest: Dictionary = launcher.versions[0]
		var latest_title: String = launcher.title_of(latest.version, latest.name)
		launcher_latest_button.text = "▶ Jouer — " + latest.version + (" · " + latest_title if not latest_title.is_empty() else "")
	# Toutes les versions (▼), de la plus ancienne à la dernière, tout en bas ; groupes 0.0.x espacés. 0.0.9.57 (#409) : une
	# longue liste (350 versions : 0,6 s d'un coup) se remplit peu à peu tant qu'elle est repliée et que le joueur ne fait
	# rien (app.gd _process) ; dépliée avant la fin, le reste est fait tout de suite.
	launcher_group = ""
	launcher_rows_left = launcher.versions.duplicate()
	if launcher_scroll.visible or launcher_rows_left.size() <= LAUNCHER_ROWS_AT_ONCE:
		_add_launcher_rows()
	if launcher_scroll.visible:
		_scroll_launcher_to_latest()

const LAUNCHER_ROWS_AT_ONCE := 20
var launcher_rows_left: Array = []
var launcher_group := ""

# Les lignes qui restent (budget en µs ; 0 : toutes).
func _add_launcher_rows(budget := 0) -> void:
	var start := Time.get_ticks_usec()
	var busy := launcher_thread != null or launcher_child != -1
	while not launcher_rows_left.is_empty() and (budget == 0 or Time.get_ticks_usec() - start < budget):
		var item: Dictionary = launcher_rows_left.pop_back()
		if Launcher.group_of(item.version) != launcher_group:
			launcher_group = Launcher.group_of(item.version)
			if launcher_list.get_child_count() > 0:
				var gap := Control.new()
				_min_size(gap, Vector2(0, CATEGORY_GAP))
				launcher_list.add_child(gap)
			var heading := _text_label()
			heading.text = launcher_group
			heading.theme_type_variation = "OrbSection"
			launcher_list.add_child(heading)
		launcher_play_buttons[item.version] = _launcher_row(launcher_list, item.version, launcher.title_of(item.version, item.name), busy)

# Ligne « 0.0.3.27 — Titre court », son bouton (Ouverte, Jouer ou Installer et jouer), et tout à droite son « i ».
func _launcher_row(parent: Node, version: String, version_name: String, busy: bool) -> Button:
	_row_line(parent)
	var row := HBoxContainer.new()
	_sep(row, 10)
	parent.add_child(row)
	var label := _text_label()
	label.text = version + (" — " + version_name if not version_name.is_empty() else "")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var text := "Ouverte" if version == Launcher.current_version() else ("Jouer" if not Launcher.executable(version).is_empty() else "Installer et jouer")
	var button := _button(text, row, func(): play_version(version))
	button.theme_type_variation = "OrbLauncherButton"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 0.0.4.16 : lignes plus basses, pour voir plus de versions.
	_min_size(button, Vector2(170, 30))
	button.disabled = busy or not Launcher.supported()
	# 0.0.4.21 : une version installée (sauf celle ouverte) peut être supprimée, pour la place.
	if version != Launcher.current_version() and not Launcher.executable(version).is_empty():
		var remove := _button("Supprimer", row, func(): remove_installed_version(version))
		remove.theme_type_variation = "OrbFold"
		remove.tooltip_text = "Supprimer cette version de l'ordinateur (environ 100 Mo) ; elle peut être réinstallée"
		remove.disabled = busy
		launcher_remove_buttons[version] = remove
	# 0.1.1.2 (#419, demande de l'utilisateur) : tout ce que la version a apporté.
	var info := _button("i", row, func(): open_version_notes(version))
	info.theme_type_variation = "OrbLauncherButton"
	info.tooltip_text = "Tout ce qui a changé dans cette version"
	info.accessibility_name = "Nouveautés de la version " + version
	_min_size(info, Vector2(34, 30))
	info.disabled = launcher.entry_of(version).is_empty()
	return button

# --- 0.1.1.2 (#419) : le « i » : toutes les nouveautés d'une version, par-dessus la page du launcher. Fait au premier clic,
# puis gardé ; Échap ou « Fermer » reviennent à la liste, là où elle était. ---
class NotesPanel extends ColorRect:
	signal closed

	# Avant le jeu (app.gd _input) : Échap ferme les nouveautés, pas la page du launcher.
	func _input(event: InputEvent) -> void:
		if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
			get_viewport().set_input_as_handled()
			closed.emit()

const NOTES_WIDTH := 0.72
const NOTES_KEYWORD_MAX := 60
var notes_panel: NotesPanel
var notes_box: PanelContainer
var notes_title: RichTextLabel
var notes_scroll: ScrollContainer
var notes_text: RichTextLabel
var notes_close: Button
var notes_from: Control

func _build_version_notes() -> void:
	notes_panel = NotesPanel.new()
	notes_panel.name = "VersionNotes"
	notes_panel.color = Color(0.04, 0.045, 0.06, 0.8)
	notes_panel.visible = false
	menu_root.add_child(notes_panel)
	notes_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notes_panel.closed.connect(close_version_notes)
	var center := CenterContainer.new()
	notes_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notes_box = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.LAUNCHER_PANEL
	style.border_color = Color("#454a56")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	notes_box.add_theme_stylebox_override("panel", style)
	center.add_child(notes_box)
	var page_box := VBoxContainer.new()
	_sep(page_box, 10)
	notes_box.add_child(page_box)
	notes_title = _text_label()
	notes_title.theme_type_variation = "OrbSection"
	notes_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page_box.add_child(notes_title)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "OrbInset"
	page_box.add_child(inset)
	notes_scroll = ScrollContainer.new()
	notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inset.add_child(notes_scroll)
	notes_text = _text_label()
	notes_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_scroll.add_child(notes_text)
	notes_close = _button("Fermer", page_box, close_version_notes)
	notes_close.theme_type_variation = "OrbLauncherButton"
	notes_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_min_size(notes_close, Vector2(170, 34))
	# Le texte passe à la ligne selon la largeur : la hauteur suit, sans dépasser la fenêtre.
	notes_text.minimum_size_changed.connect(_fit_version_notes)
	notes_panel.resized.connect(_fit_version_notes)
	# Une autre page (la fenêtre du jeu qui revient, « Retour au jeu ») : les nouveautés ne restent pas dessus.
	pages.launcher.visibility_changed.connect(func() -> void:
		if not pages.launcher.visible:
			close_version_notes())

func open_version_notes(version: String) -> void:
	var shown := launcher.notes_of(version)
	if page != "launcher" or shown.is_empty():
		return
	if notes_panel == null:
		_build_version_notes()
	notes_from = get_viewport().gui_get_focus_owner()
	notes_title.text = version + " — " + launcher.title_of(version)
	_fill_version_notes(shown)
	notes_panel.visible = true
	# La page dessous ne prend plus le clavier (Tab, flèches) tant que les nouveautés sont ouvertes.
	pages.launcher.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	notes_scroll.scroll_vertical = 0
	notes_close.grab_focus()
	_fit_version_notes.call_deferred()

# Un point par ligne, son mot-clé en couleur ; ancienne version : sa ligne entière. Texte ajouté tel quel, jamais lu comme des
# balises : il vient d'Internet.
func _fill_version_notes(shown: Array) -> void:
	var accent: Color = UiTheme.palette(settings.values.theme_mode).section
	notes_text.clear()
	for index in range(shown.size()):
		var entry: Dictionary = launcher.entry_of(shown[index])
		if index > 0:
			notes_text.add_text("\n\n")
			notes_text.push_color(accent)
			notes_text.add_text(shown[index] + " — " + entry.title)
			notes_text.pop()
			notes_text.add_text("\n")
		var lines: Array = entry.more.duplicate()
		if entry.points.is_empty() and index == 0:
			lines.push_front(entry.title)
		notes_text.add_text("\n".join(lines))
		if entry.points.is_empty():
			continue
		if not lines.is_empty():
			notes_text.add_text("\n")
		notes_text.push_list(0, RichTextLabel.LIST_DOTS, false)
		for number in range(entry.points.size()):
			var point: String = entry.points[number]
			var cut := point.find(" : ")
			if number > 0:
				notes_text.add_text("\n")
			if cut > 0 and cut <= NOTES_KEYWORD_MAX:
				notes_text.push_color(accent)
				notes_text.add_text(point.left(cut))
				notes_text.pop()
				point = point.substr(cut)
			notes_text.add_text(point)
		notes_text.pop()

func _fit_version_notes() -> void:
	if notes_panel == null or not notes_panel.visible:
		return
	var view := get_viewport().get_visible_rect().size
	notes_box.custom_minimum_size.x = view.x * NOTES_WIDTH
	var around := notes_box.get_combined_minimum_size().y - notes_scroll.get_combined_minimum_size().y
	notes_scroll.custom_minimum_size.y = minf(notes_text.get_combined_minimum_size().y, maxf(80.0, view.y * 0.92 - around))

func close_version_notes() -> void:
	if notes_panel == null or not notes_panel.visible:
		return
	notes_panel.visible = false
	pages.launcher.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if page != "launcher":
		return
	if is_instance_valid(notes_from) and notes_from.is_visible_in_tree():
		notes_from.grab_focus()
	else:
		launcher_latest_button.grab_focus()

func _clear_launcher_rows(container: Node) -> void:
	for child in container.get_children():
		for node in [child] + child.find_children("*", "Control", true, false):
			scaled_sizes.erase(node)
			scaled_separations.erase(node)
			font_sizes.erase(node)
		container.remove_child(child)
		child.queue_free()

# ▼ : déplie (ou replie) toutes les versions sous le bouton Jouer, la dernière visible en bas.
func show_all_versions(open: bool) -> void:
	launcher_arrow_button.set_pressed_no_signal(open)
	launcher_scroll.visible = open
	if open:
		_add_launcher_rows()
	_queue_fit()
	if open:
		_scroll_launcher_to_latest()

func _scroll_launcher_to_latest() -> void:
	(func():
		await get_tree().process_frame
		launcher_scroll.scroll_vertical = int(launcher_scroll.get_v_scroll_bar().max_value)).call()

func play_latest_version() -> void:
	if not launcher.versions.is_empty():
		play_version(launcher.versions[0].version)

# La version ouverte : retour à l'accueil. Une autre : installée au besoin, puis lancée ;
# cette fenêtre se réduit et revient quand l'autre version est fermée.
func remove_installed_version(version: String) -> void:
	if launcher_thread != null or launcher_child != -1:
		return
	var removed := Launcher.remove_version(version)
	fill_launcher()
	launcher_status.text = ("Version %s supprimée de l'ordinateur." if removed else "Impossible de supprimer la version %s.") % version

func play_version(version: String) -> void:
	if version == Launcher.current_version():
		show_page("home")
		return
	if launcher_thread != null or launcher_child != -1 or not Launcher.supported():
		return
	if Launcher.executable(version).is_empty():
		launcher_status.text = "Téléchargement de %s…" % version
		_launcher_work(func(): return launcher.install(version), func(ok): _start_version(version) if ok else fill_launcher())
		fill_launcher()
		return
	_start_version(version)

func _start_version(version: String) -> void:
	var pid := Launcher.launch(version)
	if pid == -1:
		launcher_status.text = "Impossible de lancer la version %s." % version
		fill_launcher()
		return
	Launcher.note_played(version)
	# 0.0.4.21 : seules les versions jouées récemment restent installées.
	Launcher.cleanup(version)
	launcher_child = pid
	launcher_status.text = "Version %s ouverte : fermez-la pour revenir ici." % version
	fill_launcher()
	launcher_window_mode = get_window().mode
	get_window().mode = Window.MODE_MINIMIZED

# Travail long (gh, décompression) dans un fil à part ; done(résultat) ensuite, ici.
func _launcher_work(work: Callable, done: Callable) -> void:
	launcher_thread = Thread.new()
	launcher_thread.start(func():
		var ok: bool = work.call()
		call_deferred("_launcher_finished", done, ok))

func _launcher_finished(done: Callable, ok: bool) -> void:
	launcher_thread.wait_to_finish()
	launcher_thread = null
	done.call(ok)
