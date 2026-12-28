extends Control
# La page « Versions d'OrbMeka Bureau » (0.1.3.9, #237, demande de l'utilisateur) : à gauche la liste, la plus récente en haut ; à droite, les notes de celle qu'on
# regarde (le bureau et ses applications), puis seulement ses boutons : télécharger, ou ouvrir. « Revenir à la plus récente » reste en bas tant qu'on n'y est pas.
# Regarder ne télécharge rien. Tout ce qui se fait vraiment est dans desk_versions.gd. Posée par start_screen.gd sous le titre, comme « Réparer ».
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const LauncherPage = preload("res://scripts/launcher/launcher_page.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const EDGE := 22
const BAR_MS := 200
const ALL_TOGETHER := "Changer de version change OrbMeka Bureau et toutes ses applications."
const LOOKING := "OrbMeka regarde s'il y en a de nouvelles…"
const ONLY_HERE := " Voici ce qui est déjà connu sur ce PC."
const NO_NOTES := "Ses notes ne sont pas sur ce PC. Elles viendront avec Internet."
const THIS_TIME := "Elle s'ouvre pour cette fois : la plus récente revient au prochain départ."
const STAYS := "Elle s'ouvrira aussi aux prochains départs, jusqu'à ce que tu en changes."
const BACK := "Revenir à la plus récente"

# Une autre version est ouverte : ce bureau-ci n'a plus qu'à se fermer.
signal moved(version: String)

# Pourquoi ce bureau ne peut pas laisser sa place maintenant (des mondes se copient…) ; "" : il peut.
var why_stay := Callable()
# Les essais mettent les leurs.
var online := true
var switch := func(version: String) -> bool: return await Versions.pass_on(version, [], get_tree())
var versions := Versions.new()
# Appelé chaque fois que la page est remplie.
var filled := Callable()

# Ce que la page montre, et les notes : pris quand aucun fil ne travaille, car lui change ceux de versions.
var shown: Array = []
var entries := {}
var picked := ""
# {"version", "error"} : le téléchargement en cours, ou raté.
var job := {}
# Une autre version s'ouvre : plus rien à cliquer.
var leaving := false
var margin: MarginContainer
var scroll: ScrollContainer
var list: VBoxContainer
var rows := {}
var heading: Label
var state: Label
var notes: RichTextLabel
var job_box: VBoxContainer
var job_text: Label
var job_bar: ProgressBar
var stop_button: Button
var download_button: Button
var open_button: Button
var remove_button: Button
var status: Label
var newest_button: Button
var cover: Control
var _thread: Thread
var _mode := "dark"
# Le joueur a choisi une ligne : la liste relue ne la change plus.
var _chose := false
var _speed := 0.0
var _measured := 0
var _measured_at := 0

func _ready() -> void:
	name = "DeskVersionsPage"
	# Les images sont bien plus grandes que leur place.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	margin = MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, EDGE)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 14)
	column.add_child(middle)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 0.62
	middle.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	_build_details(middle)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	column.add_child(bottom)
	status = _label(ALL_TOGETHER, bottom)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	newest_button = _button(BACK, bottom, go_newest, "launcher_fusee")
	cover = Control.new()
	cover.top_level = true
	cover.visible = false
	cover.mouse_default_cursor_shape = Control.CURSOR_WAIT
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill()

func _build_details(parent: Node) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	heading = _label("", column)
	state = _label("", column)
	notes = Notes._label()
	notes.fit_content = false
	# Au clavier et à la manette : les flèches font défiler ce qui dépasse.
	notes.scroll_active = true
	notes.focus_mode = Control.FOCUS_ALL
	notes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notes.custom_minimum_size.y = 90
	column.add_child(notes)
	job_box = VBoxContainer.new()
	job_box.add_theme_constant_override("separation", 6)
	column.add_child(job_box)
	job_text = _label("", job_box)
	job_bar = ProgressBar.new()
	job_bar.show_percentage = false
	job_bar.custom_minimum_size.y = 14
	job_box.add_child(job_bar)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 10)
	actions.add_theme_constant_override("v_separation", 8)
	column.add_child(actions)
	open_button = _button("Ouvrir cette version", actions, func() -> void: open_version(picked), "launcher_entrer")
	download_button = _button("Télécharger", actions, func() -> void: download(picked), "launcher_telecharger")
	stop_button = _button("Annuler", actions, stop, "")
	remove_button = Button.new()
	remove_button.theme_type_variation = "LauncherIcon"
	remove_button.icon = MenuImages.texture("launcher_corbeille")
	remove_button.expand_icon = true
	remove_button.custom_minimum_size = Vector2(54, 54)
	remove_button.pressed.connect(func() -> void: remove(picked))
	actions.add_child(remove_button)

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	_mode = mode
	# Le titre posé au-dessus grandit avec le texte (Paramètres → Vidéo) : la page descend d'autant.
	margin.add_theme_constant_override("margin_top", maxi(0, roundi(get_theme_font_size("normal_font_size", "RichTextLabel") * 2.9) - 46))
	notes.add_theme_stylebox_override("focus", get_theme_stylebox("focus", "Button"))
	fill()

# --- Petits outils ---

func _label(text: String, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	parent.add_child(label)
	return label

# La taille et la couleur d'un texte du thème.
func _dress(label: Label, kind := "RichTextLabel", bigger := 1.0) -> Label:
	label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", kind) * bigger))
	label.add_theme_color_override("font_color", get_theme_color("default_color", kind))
	return label

func _button(text: String, parent: Node, action: Callable, image: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(150, 54)
	if not image.is_empty():
		button.icon = MenuImages.texture(image)
		button.add_theme_constant_override("icon_max_width", 40)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _good() -> Color:
	return LauncherTheme.VERSION_COLORS.same[1 if _mode == "light" else 0]

func _say(words: String) -> void:
	status.text = words if not words.is_empty() else ALL_TOGETHER

func busy() -> bool:
	return _thread != null

# --- Afficher ---

func open() -> void:
	leaving = false
	cover.visible = false
	_chose = false
	if not busy():
		job = {}
		versions.renew()
		_say(Versions.news)
	fill()
	if online and not busy():
		look()

# La flèche, ou Échap. Faux : rien à refermer, la page peut s'en aller.
func back() -> bool:
	return leaving

func focus_first() -> void:
	if rows.has(picked):
		rows[picked].grab_focus()

# Sur Internet, dans un fil : la liste d'avant reste à l'écran.
func look(again := false) -> void:
	if busy():
		return
	if Versions.news.is_empty():
		_say(LOOKING)
	_work(versions.refresh.bind(again), func(ok: bool) -> void:
		if status.text == LOOKING:
			_say("" if ok else Versions.last_error + ONLY_HERE)
		fill())
	_show_actions()

# La liste, refaite ; celle qu'on regarde le reste.
func fill() -> void:
	if not busy() or shown.is_empty():
		shown = versions.versions
		entries = versions.entries
	var held := list.is_ancestor_of(get_viewport().gui_get_focus_owner()) if is_inside_tree() and get_viewport().gui_get_focus_owner() != null else false
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	rows = {}
	if not _chose or not shown.any(func(each: Dictionary) -> bool: return each.version == picked):
		picked = "" if shown.is_empty() else shown[0].version
	var group := ButtonGroup.new()
	for each: Dictionary in shown:
		_add_row(each, group)
	_show_picked()
	if held:
		focus_first()
	if filled.is_valid():
		filled.call()

func _add_row(about: Dictionary, group: ButtonGroup) -> void:
	var row := Button.new()
	row.theme_type_variation = "LauncherTab"
	row.toggle_mode = true
	row.button_group = group
	row.button_pressed = about.version == picked
	row.pressed.connect(pick.bind(about.version))
	list.add_child(row)
	rows[about.version] = row
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	# La ligne grandit avec ses textes.
	line.minimum_size_changed.connect(func() -> void: row.custom_minimum_size.y = line.get_combined_minimum_size().y + 20.0)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	_dress(_label(about.version, words), "RichTextLabel", 1.3)
	if not about.name.is_empty():
		_dress(_label(about.name, words), "OrbNote")
	var mine: bool = about.version == Versions.mine
	if mine:
		_dress(_label("Ouverte", words)).add_theme_color_override("font_color", _good())
	if about.on_pc:
		var picture := TextureRect.new()
		picture.texture = MenuImages.texture("launcher_sur_pc")
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(34, 34)
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(picture)
		row.tooltip_text = "Sur ce PC"
	row.accessibility_name = "OrbMeka Bureau %s, %s%s" % [about.version, "ouverte" if mine else ("sur ce PC" if about.on_pc else "à télécharger"), "" if about.name.is_empty() else " : " + about.name]

func pick(version: String) -> void:
	_chose = true
	picked = version
	# Une seule allumée, choisie au clic ou par la page ; cliquée encore, elle le reste.
	for each: String in rows:
		rows[each].set_pressed_no_signal(each == version)
	_show_picked()

func _about(version: String) -> Dictionary:
	for each: Dictionary in shown:
		if each.version == version:
			return each
	return {"version": version, "name": "", "size": 0, "on_pc": false}

func _show_picked() -> void:
	var about := _about(picked)
	var entry: Dictionary = entries.get(picked, {})
	_dress(heading, "OrbSection").text = "" if picked.is_empty() else ("OrbMeka Bureau %s" % picked) + ("" if about.name.is_empty() else " — " + about.name)
	_dress(state, "OrbNote").text = _state_of(about)
	if picked == Versions.mine:
		state.add_theme_color_override("font_color", _good())
	notes.clear()
	# Texte ajouté tel quel, jamais lu comme des balises : il vient d'Internet.
	if entry.is_empty():
		notes.add_text(NO_NOTES if not picked.is_empty() else "")
	else:
		notes.add_text("\n".join(entry.more))
		if not entry.more.is_empty() and not entry.points.is_empty():
			notes.add_text("\n")
		notes.push_list(0, RichTextLabel.LIST_DOTS, false)
		for index in range(entry.points.size()):
			if index > 0:
				notes.add_text("\n")
			Notes.add_point(notes, entry.points[index], LauncherTheme.palette(_mode).section)
		notes.pop()
	notes.scroll_to_line(0)
	_show_actions()

func _state_of(about: Dictionary) -> String:
	if picked.is_empty():
		return ""
	if picked == Versions.mine:
		return "C'est celle qui est ouverte."
	if Launcher.older(picked, Versions.mine):
		return "Plus ancienne que celle qui est ouverte. " + _how_long()
	return "Plus récente que celle qui est ouverte." + (" Elle est sur ce PC." if about.on_pc else "") + (" " + _how_long() if Launcher.older(picked, Versions.newest()) else "")

# Une ancienne version : pour cette fois, ou jusqu'à la prochaine choisie (réglage « Version à l'ouverture d'OrbMeka Bureau »).
func _how_long() -> String:
	return STAYS if Versions.opens_last() else THIS_TIME

func _show_actions() -> void:
	var about := _about(picked)
	var here: bool = about.on_pc
	var other := not picked.is_empty() and picked != Versions.mine
	var loading: bool = not job.is_empty() and job.error.is_empty()
	open_button.visible = other and here
	open_button.disabled = busy()
	download_button.visible = other and not here and about.size > 0 and not (loading and job.version == picked)
	download_button.disabled = busy()
	download_button.text = ("Réessayer (%s)" if not job.is_empty() and job.version == picked else "Télécharger (%s)") % LauncherPage.size_text(about.size)
	stop_button.visible = loading
	remove_button.visible = other and here and Versions.can_remove(picked)
	remove_button.disabled = busy()
	remove_button.tooltip_text = "Supprimer du PC (%s) ; elle pourra se retélécharger" % LauncherPage.size_text(Versions.size_of(picked))
	remove_button.accessibility_name = remove_button.tooltip_text
	for button: Button in [open_button, download_button, remove_button]:
		button.modulate.a = 0.45 if button.disabled else 1.0
	_dress(status, "OrbNote")
	var newest := Versions.newest()
	newest_button.visible = not newest.is_empty() and Launcher.older(Versions.mine, newest)
	newest_button.disabled = busy()
	newest_button.tooltip_text = "OrbMeka Bureau %s, déjà sur ce PC" % newest
	_show_job()

func _show_job() -> void:
	job_box.visible = not job.is_empty()
	if job.is_empty():
		return
	_dress(job_text)
	var wrong: bool = not job.error.is_empty()
	job_bar.visible = not wrong
	job_text.text = job.error if wrong else "OrbMeka Bureau %s : %s" % [job.version, "Décompression…" if versions.step == "unpack" else LauncherPage.progress_text(versions.got, versions.total, _speed)]
	if wrong:
		job_text.add_theme_color_override("font_color", LauncherTheme.VERSION_COLORS.newer[1 if _mode == "light" else 0])
	job_bar.indeterminate = versions.total <= 0
	job_bar.max_value = maxf(1.0, versions.total)
	job_bar.value = versions.got

# --- Télécharger, supprimer ---

func download(version: String) -> void:
	if busy() or version.is_empty():
		return
	job = {"version": version, "error": ""}
	_speed = 0.0
	_measured = 0
	_measured_at = Time.get_ticks_msec()
	_say("")
	_work(versions.install.bind(version), _downloaded)
	stop_button.disabled = false
	_show_actions()
	stop_button.grab_focus()

func _downloaded(ok: bool) -> void:
	var version: String = job.version
	var held := stop_button.has_focus()
	if ok:
		job = {}
		versions.renew()
		_say("OrbMeka Bureau %s est prêt." % version)
	elif versions.cancelled:
		job = {}
		_say("Téléchargement annulé.")
	else:
		job.error = Versions.last_error if not Versions.last_error.is_empty() else "Téléchargement impossible."
	fill()
	if held:
		for button: Button in [open_button, download_button]:
			if button.is_visible_in_tree():
				button.grab_focus()
				return
		focus_first()

func stop() -> void:
	stop_button.disabled = true
	versions.cancel()

func remove(version: String) -> void:
	if busy():
		return
	var ok := Versions.remove(version)
	_say(("OrbMeka Bureau %s est supprimé de ce PC." if ok else "Impossible de supprimer OrbMeka Bureau %s : encore ouvert ?") % version)
	versions.renew()
	fill()
	focus_first()

# --- Changer de version ---

func go_newest() -> void:
	if busy() or leaving:
		return
	var newest := Versions.newest()
	# Téléchargée, mais elle ne s'ouvre pas : celle de la place fixe s'est déjà ouverte sur ce PC.
	if not await open_version(newest) and not leaving and not Versions.placed() in ["", newest, Versions.mine]:
		await open_version(Versions.placed())

# Vrai : elle est ouverte, et celle-ci se ferme.
func open_version(version: String) -> bool:
	if busy() or leaving or version.is_empty():
		return false
	var why: String = why_stay.call() if why_stay.is_valid() else ""
	if not why.is_empty():
		_say(why)
		return false
	leaving = true
	cover.visible = true
	_say("OrbMeka Bureau %s s'ouvre…" % version)
	# Un deuxième clic est peut-être en train de regarder si un bureau est ouvert : une seconde lui suffit. Ensuite, personne n'entre avant la réponse.
	for time in range(50):
		if Versions.take_turn():
			break
		await get_tree().create_timer(0.1).timeout
	var before := Versions.chosen()
	Versions.choose(version)
	# Un seul bureau à la fois : le signe est rendu, et repris si l'autre ne s'est pas ouverte.
	Instances.leave_desk()
	var ok: bool = await switch.call(version)
	if not ok:
		Versions.choose(before)
	# Pas repris parce qu'un autre bureau l'a : celui-ci se ferme, jamais deux.
	var gone := ok or (not Instances.take_desk() and Instances.desk_open())
	Versions.leave_turn()
	if gone:
		moved.emit(version)
		return true
	leaving = false
	cover.visible = false
	# Elle peut maintenant se supprimer, pour la retélécharger (can_remove).
	_show_actions()
	_say("OrbMeka Bureau %s ne s'est pas ouvert. Rien n'a changé." % version)
	return false

# Pendant qu'une autre version s'ouvre, le clavier ne touche à rien non plus.
func _input(event: InputEvent) -> void:
	if leaving and is_visible_in_tree() and (event is InputEventKey or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

# --- Dans un fil ---

func _work(work: Callable, done: Callable) -> void:
	_thread = Thread.new()
	_thread.start(func() -> void:
		var ok: bool = work.call()
		_finished.call_deferred(done, ok))

func _finished(done: Callable, ok: bool) -> void:
	if _thread == null:
		return
	_thread.wait_to_finish()
	_thread = null
	done.call(ok)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _thread == null or job.is_empty() or now - _measured_at < BAR_MS:
		return
	# Vitesse lissée, comme dans le launcher : une mesure compte pour un quart.
	if versions.got < _measured:
		_speed = 0.0
	elif versions.got > 0:
		var latest := (versions.got - _measured) * 1000.0 / (now - _measured_at)
		_speed = latest if _speed <= 0.0 else lerpf(_speed, latest, 0.25)
	_measured = versions.got
	_measured_at = now
	_show_job()

func _exit_tree() -> void:
	if _thread != null:
		versions.cancel()
		_thread.wait_to_finish()
		_thread = null
