extends Control
# La page « Stockage » des paramètres du bureau (0.1.3.10, #458) : la place prise par tout OrbMeka, ce qui en prend, en images, et les sauvegardes.
# Un clic ouvre la page qui sait déjà supprimer cette chose (go) ; ici ne s'effacent que le cache et une sauvegarde, toujours demandé avant.
# Les mondes du dossier OrbMeka sont comptés, jamais proposés à effacer. Le calcul : storage.gd, dans un fil. Posée par desk_options.gd sous le titre.
const Storage = preload("res://scripts/launcher/storage.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const ZipBackup = preload("res://scripts/launcher/zip_backup.gd")
const TrashPage = preload("res://scripts/launcher/trash_page.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const Worlds = preload("res://scripts/launcher/launcher_worlds.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
# {partie: [image, nom, au survol]}.
const TILES := {
	Storage.VERSIONS: ["launcher_sur_pc", "Versions du jeu", "Elles se retéléchargent"],
	Storage.INSTANCES: ["launcher_depart_instances", "Instances", "Avec leurs mondes, leurs copies et leurs réglages, sans leurs versions du jeu"],
	Storage.WORLDS: ["reglage_monde", "Mondes", "Ceux de tes instances et des anciennes versions du jeu"],
	Storage.COPIES: ["launcher_copier_mondes", "Copies", "Les copies de sécurité de tes mondes"],
	Storage.SAVES: ["launcher_tout_sauvegarder", "Sauvegardes", "« Tout sauvegarder », les zips automatiques, et ce que « Réparer » a mis de côté"],
	Storage.BIN: ["launcher_depart_poubelle", "Poubelle", "Ce que tu as supprimé"],
	Storage.CACHED: ["launcher_vider", "Cache", "Le jeu le refait tout seul : à vider ici"],
}
# La page qui s'ouvre (go).
const PAGES := {Storage.VERSIONS: "launcher", Storage.INSTANCES: "instances", Storage.WORLDS: "instances", Storage.COPIES: "instances", Storage.BIN: "trash"}
const NOTE := "3 Go : un repère, pas une limite. Rien ne s'efface à cause de la place."
const NEVER := "Comptés seulement : OrbMeka n'y touche pas."
const NOT_KEPT := "Ce choix n'a pas pu être enregistré. Réessaie."
const PICTURE := 78.0
const ROW := 66.0
const MOST := 99

# page : « launcher », « instances » ou « trash » ; instance : son adresse. Vide, pour « launcher » : celui des anciennes versions du jeu.
signal go(page: String, instance: String)
# « Tout sauvegarder » (launcher_page.gd : back_up).
signal back_up_wanted

# Relie les sons des menus à un bouton.
var attach_sound := Callable():
	set(value):
		attach_sound = value
		if questions != null:
			questions.attach_sound = value
# Sur le Web, à regarder seulement (windows_preview.gd) : ce que donnerait storage.gd ; filled : appelé quand la page est remplie.
var examples := {}
var filled := Callable()
var scroll: ScrollContainer
var total: Label
var bar: ProgressBar
var note: Label
# {partie: {"button", "size"}}.
var tiles := {}
var save_button: Button
var saves: VBoxContainer
# Le nombre de zips automatiques gardés.
var fewer: Button
var more: Button
var all_button: Button
var number: Label
var number_words: Label
var number_note: Label
# Une partie, endroit par endroit, à la place du reste : son nom, et {adresse: sa ligne}.
var places: ScrollContainer
var places_title: Label
var places_list: VBoxContainer
var shown_part := ""
var questions: ColorRect
var status: Label
# Ce que storage.gd a compté ; {} : pas encore.
var found := {}
# Vrai : une sauvegarde ou le cache s'efface.
var busy := false
var _storage := Storage.new()
var _worker: Thread
# Un comptage de plus : la réponse d'un ancien, arrivée trop tard, ne compte pas.
var _turn := 0
var _doing := ""
# Le dernier nombre choisi, à retrouver après « Tous ».
var _number := ZipBackup.KEPT
# Le choix d'aujourd'hui ; 0 : tous.
var _kept := ZipBackup.KEPT
# Des comptages arrêtés, qui attendent encore une réponse d'un disque endormi.
var _late: Array[Thread] = []
# Au-delà, l'écran n'attend plus la fin d'un comptage arrêté.
const WAIT_MS := 100

func _ready() -> void:
	name = "StoragePage"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var column := _page()
	scroll = column.get_parent().get_parent()
	total = _label(column, true)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = Storage.WARNING * Storage.GIGA
	bar.custom_minimum_size = Vector2(620, 18)
	bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	column.add_child(bar)
	note = _label(column, true)
	note.text = NOTE
	var flow := _flow(column, HFlowContainer.ALIGNMENT_CENTER)
	for part: String in TILES:
		_add_tile(part, flow)
	status = _label(column, true)
	var top := _flow(column, HFlowContainer.ALIGNMENT_BEGIN)
	save_button = _button("Tout sauvegarder", top, func() -> void: back_up_wanted.emit(), "Mes mondes, mes instances et mes réglages dans un zip, gardé tant que je ne le supprime pas")
	save_button.icon = MenuImages.texture("launcher_tout_sauvegarder")
	save_button.add_theme_constant_override("icon_max_width", 40)
	save_button.custom_minimum_size = Vector2(260, 56)
	save_button.size_flags_vertical = SIZE_SHRINK_BEGIN
	_add_number(top)
	saves = VBoxContainer.new()
	saves.add_theme_constant_override("separation", 6)
	column.add_child(saves)
	places_list = _page()
	places = places_list.get_parent().get_parent()
	places_title = _label(places_list, true)
	places.hide()
	questions = Worlds.new()
	questions.attach_sound = attach_sound
	add_child(questions)
	questions.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Windows ne déplace pas un dossier en train d'être lu : plus rien n'est compté dès que la page n'est plus là.
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_stop_measuring())

# --- Petits outils ---

func _page() -> VBoxContainer:
	var place := ScrollContainer.new()
	place.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place.follow_focus = true
	add_child(place)
	place.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 22)
	place.offset_top = 0
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	# La barre qui défile a sa place à elle, à droite.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_child(column)
	place.add_child(margin)
	return column

func _flow(parent: Node, side: FlowContainer.AlignmentMode) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.alignment = side
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	parent.add_child(flow)
	return flow

func _label(parent: Node, wraps := false) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	if wraps:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _button(words: String, parent: Node, action: Callable, tip: String) -> Button:
	var button := Button.new()
	button.text = words
	button.tooltip_text = tip
	button.accessibility_name = words if not words.is_empty() else tip
	button.pressed.connect(action)
	parent.add_child(button)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

func _picture(image: String, size: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(size, size)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	return picture

# Selon le thème choisi : kind, un type de texte des menus.
func _style(label: Label, kind: String, bigger := 1.0) -> void:
	label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", kind) * bigger))
	label.add_theme_color_override("font_color", get_theme_color("default_color", kind))

func _clear(box: Node, kept := 0) -> void:
	for node: Node in box.get_children().slice(kept):
		box.remove_child(node)
		node.queue_free()

func _add_tile(part: String, parent: Node) -> void:
	var button := _button("", parent, choose.bind(part), TILES[part][2])
	button.theme_type_variation = "LauncherTile"
	button.disabled = true
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	button.add_child(column)
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	column.add_child(_picture(TILES[part][0], PICTURE))
	var words := _label(column)
	words.text = TILES[part][1]
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var size := _label(column)
	size.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fit := func() -> void: button.custom_minimum_size = Vector2(maxf(162.0, column.get_combined_minimum_size().x + 24.0), column.get_combined_minimum_size().y + 20.0)
	column.minimum_size_changed.connect(fit)
	fit.call()
	tiles[part] = {"button": button, "words": words, "size": size}

# « Zips automatiques gardés : − 10 + Tous ».
func _add_number(parent: Node) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_END
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	number_words = _label(line)
	number_words.text = "Zips automatiques gardés :"
	fewer = _button("−", line, func() -> void: keep(_number - 1), "En garder un de moins")
	number = _label(line)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.custom_minimum_size.x = 44
	more = _button("+", line, func() -> void: keep(_number + 1), "En garder un de plus")
	all_button = _button("Tous", line, func() -> void: keep(_number if _kept == 0 else 0), "Aucun ne s'efface tout seul")
	all_button.toggle_mode = true
	for button: Button in [fewer, more, all_button]:
		button.custom_minimum_size = Vector2(46 if button != all_button else 84, 46)
	number_note = _label(box)
	number_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

# --- Afficher ---

func use_theme(made: Theme, _mode: String) -> void:
	theme = made
	_style(total, "RichTextLabel", 2.0)
	for label: Label in [note, status, number_note]:
		_style(label, "OrbNote")
	_style(number, "RichTextLabel", 1.3)
	_style(number_words, "RichTextLabel")
	_style(places_title, "RichTextLabel", 1.5)
	for tile: Dictionary in tiles.values():
		_style(tile.words, "RichTextLabel")
		_style(tile.size, "OrbNote", 1.1)
	if is_visible_in_tree() and not found.is_empty():
		_show()

func open() -> void:
	if busy:
		return
	questions.close()
	_show_places("")
	_say("")
	_show_number()
	if not examples.is_empty():
		found = examples
		_show()
		return
	_measure()

func focus_first() -> void:
	if questions.visible:
		questions.focus_first()
		return
	if places.visible:
		for row: Node in places_list.get_children():
			if row is Button:
				row.grab_focus()
				return
	var first: Button = tiles[Storage.VERSIONS].button
	(save_button if first.disabled else first).grab_focus()

# La flèche, ou Échap. Faux : rien à refermer.
func back() -> bool:
	if questions.visible:
		questions.safe_button.pressed.emit()
		return true
	if not places.visible:
		return false
	var part := shown_part
	_show_places("")
	tiles[part].button.grab_focus()
	return true

func busy_with() -> String:
	return _doing if busy else ""

func _say(words: String) -> void:
	status.text = words
	status.visible = not words.is_empty()

func _show_total(bytes: int, sure := true) -> void:
	total.text = Storage.total_text(bytes) + ("" if sure else "…")
	bar.value = bytes

func _show() -> void:
	_show_total(found.total)
	note.text = " ".join([NOTE] + (["Un dossier n'est pas compté : il ne se lit pas, ou il est rangé ailleurs par un lien de Windows."] if found.unsure else []))
	for part: String in tiles:
		var size: String = TrashPage.size_text(found.parts[part])
		tiles[part].size.text = size
		tiles[part].button.accessibility_name = "%s, %s" % [TILES[part][1], size]
	_show_saves()
	_show_number()
	_show_places(shown_part)
	_show_busy()
	if filled.is_valid():
		filled.call()

func _show_busy() -> void:
	for part: String in tiles:
		tiles[part].button.disabled = busy or found.is_empty()
	save_button.disabled = busy
	for button: Button in saves.find_children("*", "Button", true, false):
		button.disabled = busy

# Une ligne : image, nom, petite ligne dessous ; parent : la liste, ou un bouton à remplir.
func _fill_row(row: Control, image: String, words: String, under: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)
	if row is Button:
		line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
		line.minimum_size_changed.connect(func() -> void: row.custom_minimum_size.y = maxf(ROW, line.get_combined_minimum_size().y + 24.0))
	line.add_child(_picture(image, 46.0))
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 0)
	line.add_child(column)
	for each: Array in [[words, "RichTextLabel", 1.15], [under, "OrbNote", 1.0]]:
		var label := _label(column)
		label.text = each[0]
		label.visible = not each[0].is_empty()
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_style(label, each[1], each[2])
	return line

func _size_label(line: Node, bytes: int) -> void:
	var label := _label(line)
	label.text = TrashPage.size_text(bytes)
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	_style(label, "RichTextLabel", 1.15)

# --- Les sauvegardes ---

static func date_text(date: String) -> String:
	return "%s/%s/%s à %sh%s" % [date.substr(8, 2), date.substr(5, 2), date.left(4), date.substr(11, 2), date.substr(14, 2)] if date.length() >= 16 else "Date inconnue"

func _show_saves() -> void:
	_clear(saves)
	for each: Dictionary in found.saves:
		var kind := "Zip automatique" if each.auto else ("Ancien dossier" if each.folder else "Tout sauvegarder")
		_add_save("launcher_dossier" if each.folder else "launcher_tout_sauvegarder", date_text(each.date), "%s · version du jeu %s" % [kind, each.version], each.size, each.path, ask_remove.bind(each))
	if found.aside > 0:
		_add_save("launcher_reparer", "Mis de côté par « Réparer »", "Avant de changer quelque chose", found.aside, Instances.common.get_base_dir().path_join(Instances.ASIDE), Callable())
	if not found.missing.is_empty():
		var label := _label(saves, true)
		label.text = "« %s » n'est pas là (clé USB retirée ?) : ses zips ne sont pas comptés." % found.missing.replace("/", "\\")
		_style(label, "OrbNote")

func _add_save(image: String, words: String, under: String, size: int, path: String, remove: Callable) -> void:
	var panel := PanelContainer.new()
	saves.add_child(panel)
	var line := _fill_row(panel, image, words, under)
	_size_label(line, size)
	var buttons := [["launcher_ouvrir_dossier", "Ouvrir le dossier : " + words, func() -> void: Files.show(path if DirAccess.dir_exists_absolute(path) else path.get_base_dir())]]
	if remove.is_valid():
		buttons.append(["launcher_corbeille", "Supprimer : " + words, remove])
	for each: Array in buttons:
		var button := _button("", line, each[2], each[1])
		button.theme_type_variation = "LauncherIcon"
		button.icon = MenuImages.texture(each[0])
		button.expand_icon = true
		button.custom_minimum_size = Vector2(46, 46)
		button.size_flags_vertical = SIZE_SHRINK_CENTER

func ask_remove(save: Dictionary) -> void:
	questions.ask("Supprimer cette sauvegarde pour toujours ?", "Celle du %s (%s). Tes mondes et tes instances ne changent pas." % [date_text(save.date), TrashPage.size_text(save.size)],
		[["Supprimer pour toujours", _remove.bind(save)]])

func _remove(save: Dictionary) -> void:
	_work("supprimer une sauvegarde", "La sauvegarde s'efface…", Storage.remove_save.bind(save.path), "Sauvegarde supprimée.")

# --- Combien de zips automatiques garder ---

# Moins qu'avant n'efface rien maintenant : c'est dit, et le prochain zip automatique le fera.
func keep(count: int) -> void:
	var done := ZipBackup.set_kept(clampi(count, 0, MOST))
	_show_number()
	if not done:
		number_note.text = NOT_KEPT

func _show_number() -> void:
	_kept = ZipBackup.kept()
	if _kept > 0:
		_number = _kept
	number.text = str(_number) if _kept > 0 else "—"
	fewer.disabled = _kept <= 1
	more.disabled = _kept == 0 or _kept >= MOST
	all_button.set_pressed_no_signal(_kept == 0)
	# Compté avec le reste, dans le fil : le disque des zips peut dormir.
	var going := ZipBackup.going(_kept, found.get("autos", 0))
	var words := "Aucun ne s'efface tout seul." if _kept == 0 else ("Au prochain, les plus anciens en trop s'effaceront." if found.is_empty() else "")
	if going == 1:
		words = "Au prochain, le plus ancien s'effacera."
	elif going > 1:
		words = "Rien ne s'efface maintenant. Au prochain, les %d plus anciens s'effaceront." % going
	number_note.text = (words + " Ceux de « Tout sauvegarder » ne comptent pas.").strip_edges()

# --- Un clic sur une image ---

func choose(part: String) -> void:
	if part == Storage.SAVES:
		scroll.ensure_control_visible(saves)
		save_button.grab_focus()
	elif part == Storage.CACHED:
		ask_cache()
	elif part == Storage.BIN:
		_go(part, "")
	else:
		var there := _places_of(part)
		# Un seul endroit : inutile de demander lequel.
		if there.size() == 1 and _opens(part, there[0]):
			_go(part, there[0].path)
		elif there.is_empty():
			_go(part, "")
		else:
			_show_places(part)
			focus_first()

func _go(part: String, instance: String) -> void:
	_stop_measuring()
	go.emit(PAGES[part], instance)

static func _size_in(part: String, place: Dictionary) -> int:
	return place.worlds + place.copies + place.other if part == Storage.INSTANCES else place[part]

func _places_of(part: String) -> Array:
	return found.places.filter(func(place: Dictionary) -> bool: return _size_in(part, place) > 0 and not (part == Storage.INSTANCES and place.path.is_empty()))

# Les mondes des anciennes versions du jeu ne sont jamais proposés à effacer.
static func _opens(part: String, place: Dictionary) -> bool:
	return part == Storage.VERSIONS or not place.path.is_empty()

# "" : retour à toute la page.
func _show_places(part: String) -> void:
	shown_part = part
	places.visible = not part.is_empty()
	scroll.visible = part.is_empty()
	_clear(places_list, 1)
	if part.is_empty():
		return
	places_title.text = TILES[part][1]
	var there := _places_of(part)
	there.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _size_in(part, a) > _size_in(part, b))
	for place: Dictionary in there:
		var opens := _opens(part, place)
		var row: Control = _button("", places_list, _go.bind(part, place.path), "Ouvrir « %s »" % place.name) if opens else PanelContainer.new()
		if opens:
			row.theme_type_variation = "LauncherTab"
			row.custom_minimum_size.y = ROW
			row.accessibility_name = "%s, %s" % [place.name, TrashPage.size_text(_size_in(part, place))]
		else:
			places_list.add_child(row)
		_size_label(_fill_row(row, "launcher_anciennes" if place.path.is_empty() else ("launcher_mon_jeu" if place.name == Instances.MINE else "launcher_instance"), place.name, "" if opens else NEVER), _size_in(part, place))
	if part == Storage.VERSIONS and there.size() > 1:
		var label := _label(places_list, true)
		label.text = "La même version du jeu à plusieurs endroits ne prend sa place qu'une fois : %s en tout." % TrashPage.size_text(found.parts[part])
		_style(label, "OrbNote")

# --- Le cache ---

func ask_cache() -> void:
	questions.ask("Vider le cache (%s) ?" % TrashPage.size_text(found.parts[Storage.CACHED]),
		"Le jeu le refait tout seul : son prochain départ sera plus long, une seule fois. Tes mondes et tes réglages ne changent pas.\nUne version du jeu d'avant la 0.1.3.3 peut s'arrêter à ce premier départ : relance-la.",
		[["Vider le cache", _empty_cache]], "Annuler", "launcher_vider")

func _empty_cache() -> void:
	if busy:
		return
	_stop_measuring()
	_storage = Storage.new()
	_work("vider le cache", "Le cache se vide…", _storage.empty_cache, "Cache vidé.")

# --- Dans un fil ---

func _measure() -> void:
	_stop_measuring()
	# Un neuf : celui d'avant finit peut-être encore de s'arrêter.
	_storage = Storage.new()
	var storage := _storage
	_show_total(0, false)
	_show_busy()
	_turn += 1
	var turn := _turn
	_worker = Thread.new()
	_worker.start(func() -> void:
		var seen := storage.measure(func(bytes: int) -> void: _counted.call_deferred(bytes, turn))
		_measured.call_deferred(seen, turn))

func _counted(bytes: int, turn: int) -> void:
	if turn == _turn:
		_show_total(bytes, false)

func _measured(seen: Dictionary, turn: int) -> void:
	if turn != _turn:
		return
	_worker.wait_to_finish()
	_worker = null
	found = seen
	var had_focus := save_button.has_focus()
	_show()
	if had_focus:
		focus_first()

# Il s'arrête au fichier suivant : presque toujours tout de suite.
func _stop_measuring() -> void:
	if _worker == null or busy:
		return
	_storage.stopping = true
	_turn += 1
	var end := Time.get_ticks_msec() + WAIT_MS
	while _worker.is_alive() and Time.get_ticks_msec() < end:
		OS.delay_msec(1)
	_late.append(_worker)
	_worker = null
	_end_late()

func _end_late(wait := false) -> void:
	for thread: Thread in _late.duplicate():
		if wait or not thread.is_alive():
			thread.wait_to_finish()
			_late.erase(thread)

func _process(_delta: float) -> void:
	if not _late.is_empty():
		_end_late()

# job() -> String : "" si tout va bien, sinon pourquoi. doing : pour « Je finis de … ».
func _work(doing: String, words: String, job: Callable, done: String) -> void:
	if busy:
		return
	_stop_measuring()
	busy = true
	_doing = doing
	_say(words)
	_show_busy()
	_worker = Thread.new()
	_worker.start(func() -> void: _worked.call_deferred(job.call(), done))

func _worked(wrong: String, done: String) -> void:
	_worker.wait_to_finish()
	_worker = null
	busy = false
	_say(done if wrong.is_empty() else wrong)
	if is_visible_in_tree():
		_measure()
		focus_first()

# OrbMeka se ferme : une sauvegarde qui s'efface finit de s'effacer, le reste s'arrête.
func _exit_tree() -> void:
	if _worker != null:
		_storage.stopping = true
		_worker.wait_to_finish()
		_worker = null
	_end_late(true)

# --- L'exemple, sur le Web ---

static func example() -> Variant:
	var mega := 1048576
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	return {"total": 1024 * mega, "parts": {Storage.VERSIONS: 610 * mega, Storage.INSTANCES: 96 * mega, Storage.WORLDS: 74 * mega, Storage.COPIES: 41 * mega, Storage.SAVES: 58 * mega, Storage.BIN: 21 * mega, Storage.CACHED: 205 * mega},
		"other": 15 * mega, "aside": 0, "missing": "", "autos": 1, "unsure": false,
		"places": [
			{"path": "", "name": Instances.MAIN, "versions": 300 * mega, "worlds": 19 * mega, "copies": 0, "cache": 205 * mega, "other": 0},
			{"path": "exemple/Mon jeu", "name": Instances.MINE, "versions": 310 * mega, "worlds": 40 * mega, "copies": 30 * mega, "cache": 0, "other": mega},
			{"path": "exemple/Exemple", "name": "Instance d'exemple", "versions": 0, "worlds": 15 * mega, "copies": 11 * mega, "cache": 0, "other": 0}],
		"saves": [
			{"path": "exemple/b.zip", "date": "2026-12-27T14:05:00", "version": version, "size": 30 * mega, "auto": false, "folder": false},
			{"path": "exemple/a.zip", "date": "2026-12-20T18:30:00", "version": version, "size": 28 * mega, "auto": true, "folder": false}]}
