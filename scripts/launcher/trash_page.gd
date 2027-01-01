extends Control
# La page « Poubelle » du bureau (0.1.3.6, #444) : les instances et les mondes supprimés, le plus récent en haut, chacun avec les jours qui lui restent, et deux
# boutons : le remettre à sa place, ou l'effacer pour toujours (toujours demandé avant). En bas : la place utilisée, et tout vider.
# 0.1.4 (#521, #196, #488) : aussi ce que le jeu y met : un pinceau gardé (l'image de sa forme, ses mesures), une sauvegarde de partie, une qualité vidéo.
# Ce qui touche au disque : trash_bin.gd, dans un fil : la page ne se fige pas et dit ce qui se fait. Même aspect que la page Instances (launcher_instances.gd).
const Instances = preload("res://scripts/launcher/instances.gd")
const Bin = preload("res://scripts/launcher/trash_bin.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const Worlds = preload("res://scripts/launcher/launcher_worlds.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const ListBar = preload("res://scripts/launcher/list_bar.gd")
const ListColumns = preload("res://scripts/launcher/list_columns.gd")
const IMAGES := {Bin.INSTANCE: "launcher_instance", Bin.WORLD: "reglage_monde", Bin.SAVE: "pause_sauvegarder", Bin.BRUSH: "pinceau_perso", Bin.QUALITY: "qualite_perso", Bin.PERSON: "launcher_joueur", "": "launcher_dossier"}
# Les formes d'un pinceau (gesture_shapes.gd, brush.gd) : leurs noms dans son fichier, et les images de son menu. Pas son dessin à lui : il lui faudrait tout le terrain.
const SHAPES := {"cube": "pinceau_cube", "pave": "pinceau_pave", "escalier_monte": "pinceau_escalier_monte", "escalier_descend": "pinceau_escalier_descend"}
const WHAT := {Bin.INSTANCE: "Instance", Bin.WORLD: "Monde", Bin.SAVE: "Sauvegarde de partie", Bin.BRUSH: "Pinceau", Bin.QUALITY: "Qualité vidéo", Bin.PERSON: "Réglages d'une personne", "": "Dossier inconnu"}
# « effacé », « revenu », et non « effacée ».
const HE := [Bin.WORLD, Bin.BRUSH, ""]
# Dans la question : un, plusieurs.
const COUNTED := [[Bin.INSTANCE, "1 instance, avec tous ses mondes", "%d instances, avec tous leurs mondes"], [Bin.WORLD, "1 monde", "%d mondes"], [Bin.SAVE, "1 sauvegarde de partie", "%d sauvegardes de partie"],
	[Bin.BRUSH, "1 pinceau", "%d pinceaux"], [Bin.QUALITY, "1 qualité vidéo", "%d qualités vidéo"],
	[Bin.PERSON, "les réglages d'1 personne", "les réglages de %d personnes"]]
const NO_MORE := {Bin.INSTANCE: "L'instance et tous ses mondes ne pourront plus revenir.", Bin.WORLD: "Ce monde et ses copies de sécurité ne pourront plus revenir.",
	Bin.SAVE: "Cette sauvegarde ne pourra plus revenir. Son monde ne change pas.", Bin.BRUSH: "Ce pinceau ne pourra plus revenir.", Bin.QUALITY: "Cette qualité ne pourra plus revenir.",
	Bin.PERSON: "Ses réglages, ses touches et ses pinceaux ne pourront plus revenir. Les mondes ne changent pas."}
const EMPTY := "launcher_corbeille"
const ICON := 32.0
const BIG := 42.0
const ROW := 74.0

signal back_wanted
signal desk_wanted
signal options_wanted
# Un monde est revenu dans cette instance.
signal worlds_changed(path: String)

# Relie les sons des menus à un bouton.
var attach_sound := Callable():
	set(value):
		attach_sound = value
		if questions != null:
			questions.attach_sound = value
var back_button: Button
var gear_button: Button
var desk_button: Button
var scroll: ScrollContainer
# Deux colonnes s'il y a la place ; trier et filtrer (OrbMeka Bureau 0.4, #500).
var list: ListColumns
var sorting: ListBar
# À la place de la liste quand il n'y a rien.
var empty: CenterContainer
var empty_words: Label
var status: RichTextLabel
var bar: ProgressBar
var empty_button: Button
var questions: ColorRect
# Lignes affichées : {identifiant: {"item", "row", "under", "restore" ou "folder", "erase"}}.
var rows := {}
# Sur le Web, à regarder seulement (windows_preview.gd) : ces choses-là, sans lire le disque ; filled : appelé quand la page est remplie.
var examples := []
var filled := Callable()
# Quelque chose est remis ou effacé.
var busy := false
# Ce qui a raté en dernier (0.1.3.9) : dit si le bureau se ferme pendant ce temps. "" : rien.
var wrong := ""
var _worker: Thread
var _measuring := false
var _message := ""
# Combien de choses sont à d'autres joueurs (#271) : seulement dit, sans nom.
var _others := 0
var _mode := "dark"

func _ready() -> void:
	name = "TrashPage"
	# Les images sont bien plus grandes que leur place.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 14)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	column.add_child(top)
	back_button = _button("←", top, func() -> void: back_wanted.emit(), "Retour")
	back_button.custom_minimum_size = Vector2(46, 42)
	var title := _text("Poubelle", top, "OrbSection")
	gear_button = LauncherTheme.gear("Paramètres de la Poubelle", func() -> void: options_wanted.emit())
	top.add_child(gear_button)
	LauncherTheme.beside_title(title, gear_button)
	sorting = ListBar.new()
	sorting.attach_sound = attach_sound
	sorting.setup("poubelle", ["nom", "date", "taille", "genre"], ["genre", "date", "taille"], examples.is_empty())
	top.add_child(sorting.tools)
	desk_button = LauncherTheme.cross(LauncherTheme.TO_DESK, func() -> void: desk_wanted.emit())
	top.add_child(desk_button)
	column.add_child(sorting)
	sorting.changed.connect(_arrange)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	list = ListColumns.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	empty = CenterContainer.new()
	empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(empty)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 18)
	empty.add_child(middle)
	middle.add_child(_picture(EMPTY, 170.0))
	empty_words = Label.new()
	empty_words.text = "La Poubelle est vide."
	empty_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(empty_words)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.indeterminate = true
	bar.custom_minimum_size.y = 14
	bar.hide()
	column.add_child(bar)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	column.add_child(bottom)
	status = _text("", bottom, "OrbNote")
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	empty_button = _button("Tout vider", bottom, ask_empty, "Tout effacer pour toujours")
	empty_button.icon = MenuImages.texture("launcher_vider")
	empty_button.add_theme_constant_override("icon_max_width", 40)
	empty_button.custom_minimum_size = Vector2(190, 54)
	questions = Worlds.new()
	questions.attach_sound = attach_sound
	add_child(questions)
	questions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	_mode = mode
	empty_words.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", "RichTextLabel") * 1.5))
	empty_words.add_theme_color_override("font_color", get_theme_color("default_color", "RichTextLabel"))
	if is_visible_in_tree():
		fill()

# --- Petits outils ---

func _text(words: String, parent: Node, kind := "") -> RichTextLabel:
	var label: RichTextLabel = Notes._label()
	label.text = words
	label.theme_type_variation = kind
	parent.add_child(label)
	return label

func _button(words: String, parent: Node, action: Callable, tip: String) -> Button:
	var button := Button.new()
	button.text = words
	button.tooltip_text = tip
	button.accessibility_name = tip
	button.pressed.connect(action)
	parent.add_child(button)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

func _image_button(image: String, tip: String, parent: Node, action: Callable, size: float) -> Button:
	var button := _button("", parent, action, tip)
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture(image)
	button.expand_icon = true
	button.custom_minimum_size = Vector2(size + 10.0, size + 10.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button

func _picture(image: String, size: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(size, size)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

# Une seule ligne ; short : finit par « … » si la place manque, au lieu de pousser les boutons hors de l'écran.
func _line(words: String, parent: Node, kind: String, bigger := 1.0, short := true) -> Label:
	var label := Label.new()
	label.text = words
	label.clip_text = short
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if short else TextServer.OVERRUN_NO_TRIMMING
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", kind) * bigger))
	label.add_theme_color_override("font_color", get_theme_color("default_color", kind))
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	parent.add_child(label)
	return label

static func size_text(bytes: int) -> String:
	if bytes < 1048576:
		return "%d Ko" % ceili(bytes / 1024.0)
	return "%d Mo" % roundi(bytes / 1048576.0) if bytes < 1073741824 else ("%.1f Go" % (bytes / 1073741824.0)).replace(".", ",")

# Le jour, à l'heure de ce PC.
static func date_text(date: int) -> String:
	if date <= 0:
		return "date inconnue"
	var day := Time.get_date_dict_from_unix_time(date + int(Time.get_time_zone_from_system().bias) * 60)
	return "%02d/%02d/%d" % [day.day, day.month, day.year]

static func days_text(item: Dictionary) -> String:
	if item.days_left < 0:
		return ""
	if item.days_left == 0:
		return "bientôt effacé" if item.kind in HE else "bientôt effacée"
	return "encore 1 jour" if item.days_left == 1 else "encore %d jours" % item.days_left

static func image_of(item: Dictionary) -> String:
	if item.kind == Bin.INSTANCE and item.name == Instances.MINE:
		return "launcher_mon_jeu"
	return SHAPES.get(item.get("shape", ""), IMAGES[item.kind])

# « 4 × 2 × 1 » (sous-cellules), ou « 9 marches ».
static func sizes_text(item: Dictionary) -> String:
	var sizes: Variant = item.get("sizes")
	if not sizes is Dictionary:
		return ""
	var count := func(key: String) -> int: return Bin._number(sizes.get(key))
	if count.call("marches") > 0:
		return "1 marche" if count.call("marches") == 1 else "%d marches" % count.call("marches")
	if count.call("cote") > 0:
		return "%d × %d × %d" % [count.call("cote"), count.call("cote"), count.call("cote")]
	var sides := ["largeur", "hauteur", "profondeur"].map(count)
	return "" if 0 in sides else "%d × %d × %d" % sides

# --- Afficher ---

func open() -> void:
	if not busy:
		questions.close()
		_message = ""
		fill()

func focus_first() -> void:
	if questions.visible:
		questions.focus_first()
	elif rows.is_empty():
		back_button.grab_focus()
	else:
		rows.values()[0].row.grab_focus()

func fill() -> void:
	_stop_measuring()
	rows = {}
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	var seen: Dictionary = Bin.looked() if examples.is_empty() else {}
	_others = Bin.others(seen) if examples.is_empty() else 0
	for item: Dictionary in Bin.items(false, seen) if examples.is_empty() else examples:
		_add(item)
	scroll.visible = not rows.is_empty()
	empty.visible = rows.is_empty()
	_arrange()
	_show_status()
	_show_busy()
	_measure()
	if filled.is_valid():
		filled.call()

# --- Trier et filtrer (OrbMeka Bureau 0.4, #500) ---

func bar_back() -> bool:
	return not questions.visible and sorting.back()

static func _facts(item: Dictionary) -> Dictionary:
	return {"nom": item.name, "date": item.date, "taille": item.size, "genre": WHAT.keys().find(item.kind), "sorte": item.kind}

# Sans tri : la plus récente en haut, comme les lignes sont lues. Rien n'est relu.
func _arrange() -> void:
	var ids := rows.keys()
	var known := ids.map(func(id: String) -> Dictionary: return _facts(rows[id].item))
	var now := int(Time.get_unix_time_from_system())
	var left := 0
	var order := sorting.sort.order(known)
	for at in range(order.size()):
		var row: Button = rows[ids[order[at]]].row
		row.visible = sorting.sort.suits(known[order[at]], now)
		left += int(row.visible)
		list.move_child(row, at)
	var kinds := {}
	for kind: String in WHAT:
		if known.any(func(facts: Dictionary) -> bool: return facts.sorte == kind):
			kinds[kind] = WHAT[kind]
	sorting.offer(rows.size(), [], kinds)
	sorting.count(left, "chose", "choses")
	# Un filtre en cache peut-être : « Tout vider » effacerait aussi ce qui ne se voit pas.
	empty_button.visible = not rows.is_empty() and sorting.sort.filters() == 0
	list.queue_sort()

# La largeur où son nom et l'essentiel se lisent en entier (list_columns.gd).
func _needs(id: String) -> float:
	var row: Dictionary = rows[id]
	return row.line.get_combined_minimum_size().x + 18.0 + maxf(ListColumns.text_width(row.title), row.under.get_theme_font("font").get_string_size(_brief(row.item), HORIZONTAL_ALIGNMENT_LEFT, -1, row.under.get_theme_font_size("font_size")).x)

# En colonnes, la place manque : d'où il vient et sa taille ; son image dit déjà ce que c'est, les jours qui restent sont à côté, et tout est au survol.
static func _brief(item: Dictionary) -> String:
	return " · ".join([item.from, "…" if item.size < 0 else size_text(item.size)].filter(func(part: String) -> bool: return not part.is_empty()))

func _add(item: Dictionary) -> void:
	var button := Button.new()
	button.theme_type_variation = "LauncherTab"
	button.custom_minimum_size.y = ROW
	list.add_child(button)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	# Textes agrandis (Paramètres → Vidéo) : la ligne grandit avec eux.
	line.minimum_size_changed.connect(func() -> void: button.custom_minimum_size.y = maxf(ROW, line.get_combined_minimum_size().y + 16.0))
	line.add_child(_picture(image_of(item), 54.0))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(words)
	var title := _line(item.name, words, "RichTextLabel", 1.3)
	var row := {"item": item, "row": button, "line": line, "title": title, "under": _line("", words, "OrbNote")}
	var left := _line(days_text(item), line, "RichTextLabel", 1.0, false)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if item.days_left == 0:
		left.add_theme_color_override("font_color", LauncherTheme.VERSION_COLORS.newer[1 if _mode == "light" else 0])
	if item.kind.is_empty():
		row.folder = _image_button("launcher_ouvrir_dossier", "Ouvrir « %s » dans l'explorateur" % item.name, line, func() -> void: Bin.Files.show(Bin.place_of(item.id)), BIG)
	else:
		row.restore = _image_button("launcher_remettre", ("Reprendre « %s » : une copie de sécurité de son monde" if item.kind == Bin.SAVE else "Remettre « %s » à sa place") % item.name, line, restore.bind(item.id), BIG)
		row.erase = _image_button("launcher_corbeille_original" if item.kind == Bin.WORLD else "launcher_corbeille_rouge", "Effacer « %s » pour toujours" % item.name, line, ask_erase.bind(item.id), ICON)
	rows[item.id] = row
	button.set_meta("needs", _needs.bind(item.id))
	row.under.resized.connect(_show_about.bind(item.id))
	_show_about(item.id)

# La petite ligne sous le nom ; en entier au survol, même coupée à l'écran.
func _show_about(id: String) -> void:
	var item: Dictionary = rows[id].item
	var parts: Array = [WHAT[item.kind], sizes_text(item), item.get("made", ""), item.from, date_text(item.date) if item.date > 0 else "", "…" if item.size < 0 else size_text(item.size)].filter(func(part: String) -> bool: return not part.is_empty())
	var about := " · ".join(parts)
	rows[id].under.text = about
	if rows[id].under.size.x > 1.0 and ListColumns.text_width(rows[id].under) > rows[id].under.size.x:
		rows[id].under.text = _brief(item)
	rows[id].row.tooltip_text = "%s\n%s" % [item.name, about]
	rows[id].row.accessibility_name = ", ".join([item.name, about, days_text(item)].filter(func(part: String) -> bool: return not part.is_empty()))

func used_text() -> String:
	var sizes: Array = rows.values().map(func(row: Dictionary) -> int: return row.item.size)
	return "…" if -1 in sizes else size_text(sizes.reduce(func(sum: int, size: int) -> int: return sum + size, 0))

func _show_status() -> void:
	var used := "" if rows.is_empty() else "Place utilisée : " + used_text()
	status.text = "\n".join([_message, used, "" if _others == 0 else Bin.others_text(_others)].filter(func(part: String) -> bool: return not part.is_empty()))

func _show_busy() -> void:
	bar.visible = busy
	empty_button.disabled = busy
	for row: Dictionary in rows.values():
		for key: String in ["restore", "erase"]:
			if row.has(key):
				row[key].disabled = busy

# --- Dans un fil ---

# Pour « Je finis de … » (0.1.3.9).
func busy_with() -> String:
	return "changer la Poubelle" if busy else ""

# Les tailles pas encore comptées ; au premier geste, ça s'arrête (Windows ne déplace pas un dossier en train d'être lu).
func _measure() -> void:
	var todo := rows.keys().filter(func(id: String) -> bool: return rows[id].item.size < 0)
	if busy or todo.is_empty():
		return
	_measuring = true
	_worker = Thread.new()
	_worker.start(func() -> void:
		for id: String in todo:
			var size := Bin.measure(id) if _measuring else 0
			if size > 0:
				_measured.call_deferred(id, size))

func _measured(id: String, size: int) -> void:
	if rows.has(id):
		rows[id].item.size = size
		_show_about(id)
		if sorting.sort.levels.any(func(level: Dictionary) -> bool: return level.par == "taille") or sorting.sort.wanted.bornes.has("taille"):
			_arrange()
		_show_status()

func _stop_measuring() -> void:
	if _measuring:
		_measuring = false
		Bin.stop_measuring()
		_worker.wait_to_finish()
		_worker = null

# job dans un fil, puis done(ce qu'il renvoie) ici.
func _work(words: String, job: Callable, done: Callable) -> void:
	if busy:
		return
	_stop_measuring()
	busy = true
	wrong = ""
	_message = words
	_show_status()
	_show_busy()
	_worker = Thread.new()
	_worker.start(func() -> void: _worked.call_deferred(job.call(), done))

func _worked(result: Variant, done: Callable) -> void:
	_worker.wait_to_finish()
	_worker = null
	busy = false
	_message = done.call(result)
	wrong = _message if _message == Bin.last_error else ""
	if is_visible_in_tree():
		var had_focus := not questions.visible
		fill()
		if had_focus:
			focus_first()

# OrbMeka se ferme : ce qui bouge finit de bouger ; un long effacement s'arrête, le prochain départ le finit (tidy).
func _exit_tree() -> void:
	_stop_measuring()
	if _worker != null:
		Bin.stopping = true
		_worker.wait_to_finish()
		_worker = null
		Bin.stopping = false

# --- Les gestes ---

func restore(id: String, to_instance := "") -> void:
	var item: Dictionary = rows[id].item
	_work("« %s » revient…" % item.name, Bin.restore.bind(id, to_instance), func(path: String) -> String:
		if Bin.needs_place:
			ask_place(item)
			return ""
		if path.is_empty():
			return Bin.last_error
		var landed: Dictionary = Bin.landed
		if item.kind in [Bin.WORLD, Bin.SAVE] and not item.get("old", false):
			worlds_changed.emit(landed.instance)
		if not Bin.last_error.is_empty():
			return Bin.last_error
		if item.kind == Bin.INSTANCE:
			return "« %s » est revenue." % landed.name
		if item.get("old", false):
			return "« %s » est revenu dans les « %s »." % [landed.name, Instances.MAIN]
		if not Instances.shown(landed.instance):
			return "« %s » est chez un autre joueur." % landed.name
		if item.kind == Bin.SAVE:
			return "« %s » est maintenant une copie de sécurité, dans « %s ». Pour y jouer : « Copies de ce monde », dans le jeu." % [landed.name, Instances.name_of(landed.instance)]
		if item.kind in Bin.GAME_KINDS:
			return "« %s » est de nouveau dans « %s »%s%s." % [landed.name, Instances.name_of(landed.instance), "" if str(landed.get("person", "")).is_empty() else ", chez « %s »" % landed.person, "" if landed.inside.is_empty() else ", dossier « %s »" % landed.inside]
		return ("Les copies de sécurité de « %s » sont revenues dans « %s »." if landed.only_copies else "« %s » est revenu dans « %s ».") % [landed.name, Instances.name_of(landed.instance)])

# L'instance d'où vient ce monde n'est plus là : laquelle prend sa place ? Dans la liste qui défile : il peut y en avoir beaucoup.
func ask_place(item: Dictionary) -> void:
	var instances := Instances.scan().filter(func(entry: Dictionary) -> bool: return not entry.folder)
	questions._clear("Dans quelle instance remettre « %s » ?" % item.name)
	questions.text.text = "La sienne n'est plus là." if not instances.is_empty() else "La sienne n'est plus là, et il n'y en a pas d'autre : en créer une d'abord."
	for entry: Dictionary in instances:
		questions._button(entry.name, func() -> void:
			questions.close()
			restore(item.id, entry.path), questions.rows)
	questions._safe("Annuler", questions.close)
	questions._show()

func ask_erase(id: String) -> void:
	var item: Dictionary = rows[id].item
	questions.ask("Effacer « %s » pour toujours ?" % item.name, NO_MORE[item.kind],
		[["Effacer pour toujours", _erase.bind(item)]])

func _erase(item: Dictionary) -> void:
	_work("« %s » s'efface…" % item.name, Bin.erase.bind(item.id), func(done: bool) -> String:
		if done and item.kind == Bin.PERSON:
			return "Les réglages de « %s » sont effacés." % item.name
		return ("« %s » est effacé%s." % [item.name, "" if item.kind in HE else "e"]) if done else Bin.last_error)

func ask_empty() -> void:
	var known := rows.values().filter(func(row: Dictionary) -> bool: return not row.item.kind.is_empty())
	var parts := []
	for each: Array in COUNTED:
		var count := known.filter(func(row: Dictionary) -> bool: return row.item.kind == each[0]).size()
		if count > 0:
			parts.append(each[1] if count == 1 else each[2] % count)
	questions.ask("Vider la Poubelle pour toujours ?", "%s.\nRien ne pourra plus revenir." % " ; ".join(parts),
		[["Tout effacer pour toujours", _erase_all.bind(rows.keys())]])

# ids : ce que la question a compté ; la liste a pu être refaite depuis.
func _erase_all(ids: Array) -> void:
	_work("La Poubelle se vide…", Bin.erase_all.bind(ids), func(done: bool) -> String: return "" if done else Bin.last_error)
