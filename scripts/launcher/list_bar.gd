extends VBoxContainer
# Trier et filtrer, au-dessus d'une liste d'OrbMeka Bureau (0.4, #500, demande de l'utilisateur) : deux boutons en image (tools, posés par la page où elle veut), et sous
# eux un panneau pour chacun. Trier : autant de niveaux qu'on veut. Filtrer : un nom, puis un bouton par sujet ; ses choix s'ouvrent dessous. Les règles : list_sort.gd.
# La page donne ce qu'elle a (offer), écoute changed, puis dit combien de lignes restent (count). Cachée quand il n'y a presque rien à trier.
const Sort = preload("res://scripts/launcher/list_sort.gd")
const Versions = preload("res://scripts/menus/version_ranges.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
# En dessous, une liste se lit d'un coup d'œil.
const FEW := 3
const TALL := 42.0
const TOPICS := {"version": "tri_version", "genre": "launcher_dossier", "partie": "tri_partie", "creation": "tri_creation", "date": "tri_creation", "mondes": "reglage_monde", "taille": "launcher_stockage"}
const EVERYWHERE := "Tous les dossiers"
const NOT_KEPT := "Ce tri n'a pas pu être enregistré : il sert seulement pour cette fois."

# Remettre la liste en ordre ; rien n'est relu. everywhere : « Tous les dossiers » a changé.
signal changed
signal everywhere_changed

var sort := Sort.new()
var attach_sound := Callable()
# Faux : des exemples, rien ne se garde.
var keeps := true
# "trier", "filtrer" ou "" ; et le sujet du filtre ouvert.
var opened := ""
var topic := ""
var everywhere := false
var tools: HBoxContainer
var sort_button: Button
var filter_button: Button
var panels := {}
var levels_box: HFlowContainer
# Un par niveau : {"par", "sens", "avant", "enlever"}.
var levels := []
var add_button: Button
var name_field: LineEdit
# {sujet: bouton}, et ce qui s'ouvre dessous.
var topics := {}
var details: VBoxContainer
# {version ou genre: bouton}, [[de, à, enlever]], et les deux cases « au moins », « au plus ».
var choices := {}
var ranges := []
var add_range: Button
var limits := []
var strip: HBoxContainer
var everywhere_button: Button
var count_label: Label
var clear_button: Button
var _offered := []
var _versions := []
var _kinds := {}
var _many := 0
var _has_folders := false

# criteria : ceux du tri ; filters : les sujets du filtre, en plus du nom.
func setup(id: String, criteria: Array, filters: Array, keep := true) -> void:
	sort.id = id
	sort.offered = criteria
	keeps = keep
	_offered = filters
	sort.read(keep)

func _init() -> void:
	tools = HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	add_theme_constant_override("separation", 8)

func _ready() -> void:
	sort_button = _button("trier", "Trier", tools, toggle.bind("trier"))
	filter_button = _button("filtrer", "Filtrer", tools, toggle.bind("filtrer"))
	for each: Button in [sort_button, filter_button]:
		each.toggle_mode = true
		each.theme_type_variation = "LauncherTab"
	levels_box = _flow(_panel("trier"))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel("filtrer").add_child(column)
	var line := _flow(column)
	name_field = LineEdit.new()
	name_field.placeholder_text = "Nom"
	name_field.tooltip_text = "Chercher un nom"
	name_field.accessibility_name = "Chercher un nom"
	name_field.clear_button_enabled = true
	name_field.custom_minimum_size = Vector2(190, TALL)
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.text_changed.connect(func(text: String) -> void:
		sort.set_name_wanted(text)
		_filtered())
	line.add_child(name_field)
	for id: String in TOPICS:
		topics[id] = _button(TOPICS[id], Sort.CRITERIA[id].name, line, open_topic.bind(id), " ")
		topics[id].toggle_mode = true
		topics[id].theme_type_variation = "LauncherTab"
	details = VBoxContainer.new()
	details.add_theme_constant_override("separation", 8)
	column.add_child(details)
	strip = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 10)
	add_child(strip)
	everywhere_button = _button("tri_partout", "Toutes les instances ensemble, sans leurs dossiers. Rien ne change de place", strip, set_everywhere, EVERYWHERE)
	everywhere_button.toggle_mode = true
	everywhere_button.theme_type_variation = "LauncherTab"
	count_label = _label("", strip)
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clear_button = _button("filtrer_enlever", "Enlever tous les filtres", strip, clear_filter)
	_show()

# --- Petits outils ---

func _button(image: String, tip: String, parent: Node, action: Callable, words := "") -> Button:
	var button := Button.new()
	_dress(button, image, tip, words)
	button.pressed.connect(action)
	parent.add_child(button)
	# Sur le Web aussi (windows_preview.gd) : rien ne se lit, la liste montrée change seulement d'ordre.
	button.set_meta("free", true)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

func _dress(button: Button, image: String, tip: String, words: String) -> void:
	button.icon = MenuImages.texture(image) if not image.is_empty() else null
	button.text = words
	button.add_theme_constant_override("icon_max_width", 28)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if not words.is_empty() else HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = tip
	button.accessibility_name = tip
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.custom_minimum_size = Vector2(50, TALL)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _menu(parent: Node, image: String, tip: String, words: String) -> MenuButton:
	var menu := MenuButton.new()
	menu.flat = false
	menu.focus_mode = Control.FOCUS_ALL
	_dress(menu, image, tip, words + " ▾")
	parent.add_child(menu)
	menu.set_meta("free", true)
	if attach_sound.is_valid():
		attach_sound.call(menu)
	return menu

func _panel(id: String) -> PanelContainer:
	panels[id] = PanelContainer.new()
	add_child(panels[id])
	return panels[id]

func _flow(parent: Node) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 8)
	parent.add_child(flow)
	return flow

func _label(words: String, parent: Node) -> Label:
	var label := Label.new()
	label.text = words
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	parent.add_child(label)
	_paint(label)
	return label

func _paint(label: Label) -> void:
	label.add_theme_color_override("font_color", get_theme_color("default_color", "RichTextLabel"))
	label.add_theme_font_size_override("font_size", get_theme_font_size("normal_font_size", "OrbNote"))

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and count_label != null:
		for label: Label in find_children("*", "Label", true, false):
			_paint(label)

static func _clear(box: Node) -> void:
	for node: Node in box.get_children():
		box.remove_child(node)
		node.queue_free()

# --- Ce que la page a ---

# many : combien de choses en tout ; versions : celles qui sont là ("" : pas connue) ; kinds : {sorte: nom} ; folders : il y a des dossiers à mélanger.
func offer(many: int, versions := [], kinds := {}, folders := false) -> void:
	var sorted := Versions.sorted(versions)
	# Rien de nouveau : rien n'est refait, on est peut-être en train d'écrire dans une de ses cases.
	if many == _many and sorted == _versions and kinds == _kinds and folders == _has_folders:
		return
	_many = many
	_versions = sorted
	_kinds = kinds
	_has_folders = folders
	_show()

func count(left: int, one: String, several: String) -> void:
	count_label.text = ("%d %s sur %d" % [left, one if left < 2 else several, _many]) if sort.filters() > 0 else "%d %s" % [_many, one if _many < 2 else several]

# Un autre sujet dans la même page (Stockage) : ce qui était filtré ne veut plus rien dire.
func change_filters(filters: Array) -> void:
	if filters != _offered:
		_offered = filters
		topic = ""
		sort.clear_filter()
		name_field.text = ""
		_show()

# --- Montrer ---

func _show() -> void:
	if strip == null:
		return
	var useful: bool = _many >= FEW or sort.filters() > 0 or everywhere
	tools.visible = useful
	if not useful:
		opened = ""
	for each: Array in [[sort_button, "trier", "Trier", sort.levels.size()], [filter_button, "filtrer", "Filtrer", sort.filters()]]:
		_dress(each[0], each[1], each[2], "" if each[3] == 0 else str(each[3]))
		each[0].set_pressed_no_signal(opened == each[1])
		panels[each[1]].visible = opened == each[1]
	everywhere_button.visible = _has_folders or everywhere
	everywhere_button.set_pressed_no_signal(everywhere)
	clear_button.visible = sort.filters() > 0
	strip.visible = not opened.is_empty() or sort.filters() > 0 or everywhere
	visible = strip.visible
	_show_levels()
	_show_topics()

func _show_topics() -> void:
	for id: String in topics:
		var words := _said(id)
		_dress(topics[id], TOPICS[id], Sort.CRITERIA[id].name, (Sort.CRITERIA[id].name if words.is_empty() else words) + (" ▴" if topic == id else " ▾"))
		topics[id].visible = id in _offered
		topics[id].set_pressed_no_signal(topic == id or not words.is_empty())
	_show_details()

# Ce qui est choisi pour ce sujet, en court ; "" : rien.
func _said(id: String) -> String:
	match id:
		"version":
			var all: Dictionary = sort.wanted.versions
			var number: int = all.seules.size() + all.plages.size()
			if number == 0:
				return ""
			if number > 1:
				return "%d choix" % number
			return Versions.text(all.seules[0]) if all.plages.is_empty() else "%s → %s" % all.plages[0]
		"genre":
			var some: Array = sort.wanted.genres
			return "" if some.is_empty() else (_kinds.get(some[0], "") if some.size() == 1 else "%d choix" % some.size())
	if not sort.wanted.bornes.has(id):
		return ""
	var ends: Array = sort.wanted.bornes[id]
	var unit: String = Sort.UNITS[id]
	if ends[1] == Sort.NO_LIMIT:
		return "%d %s ou plus" % [ends[0], unit]
	return "%d %s au plus" % [ends[1], unit] if ends[0] == Sort.NO_LIMIT else "%d à %d %s" % [mini(ends[0], ends[1]), maxi(ends[0], ends[1]), unit]

func _show_details() -> void:
	_clear(details)
	choices = {}
	ranges = []
	limits = []
	add_range = null
	details.visible = not topic.is_empty()
	match topic:
		"":
			pass
		"version":
			_show_versions()
		"genre":
			var line := _flow(details)
			for kind: String in _kinds:
				_choice(line, kind, _kinds[kind], sort.wanted.genres)
		_:
			_show_limits()

# Un bouton à cocher ; some : la liste de ce qui est coché.
func _choice(parent: Node, value: String, words: String, some: Array) -> void:
	var button := _button("", words, parent, func() -> void:
		if value in some:
			some.erase(value)
		else:
			some.append(value)
		_filtered([value]), words)
	button.toggle_mode = true
	button.theme_type_variation = "LauncherTab"
	button.set_pressed_no_signal(value in some)
	choices[value] = button

# Chaque version se coche ; dessous, les plages, « de telle version à telle version », autant qu'on veut.
func _show_versions() -> void:
	var wanted: Dictionary = sort.wanted.versions
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	details.add_child(scroll)
	var line := _flow(scroll)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Beaucoup de versions : deux lignes et demie, le reste en défilant.
	line.minimum_size_changed.connect(func() -> void: scroll.custom_minimum_size.y = minf(line.get_combined_minimum_size().y, TALL * 2.6))
	line.resized.connect(func() -> void: scroll.custom_minimum_size.y = minf(line.get_combined_minimum_size().y, TALL * 2.6))
	# Celle qui est cochée reste, même si sa dernière ligne est partie.
	for version: String in Versions.sorted(_versions + wanted.seules):
		_choice(line, version, Versions.text(version), wanted.seules)
	var known := _versions.filter(func(version: String) -> bool: return version != Versions.UNKNOWN)
	var below := _flow(details)
	for index in range(wanted.plages.size()):
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		below.add_child(box)
		var made := []
		for at in range(2):
			_label(["De", "à"][at], box)
			made.append(_end_menu(box, index, at, known))
		made.append(_button("touche_supprimer", "Enlever cette plage", box, func() -> void:
			wanted.plages.remove_at(index)
			_filtered(["plage"])))
		ranges.append(made)
	add_range = _button("launcher_plus", "Ajouter : de telle version à telle version", below, func() -> void:
		wanted.plages.append([known[-1], known[0]])
		_filtered([wanted.plages.size() - 1, 0]), "De … à …")
	add_range.disabled = known.size() < 2

func _end_menu(parent: Node, index: int, at: int, known: Array) -> MenuButton:
	var ends: Array = sort.wanted.versions.plages[index]
	var menu := _menu(parent, "", ["De cette version", "À cette version"][at] + " : " + ends[at], ends[at])
	var popup := menu.get_popup()
	for version: String in Versions.sorted(known + [ends[at]]):
		popup.add_radio_check_item(version)
		popup.set_item_metadata(popup.item_count - 1, version)
		popup.set_item_checked(popup.item_count - 1, version == ends[at])
	popup.index_pressed.connect(func(chosen: int) -> void:
		ends[at] = popup.get_item_metadata(chosen)
		_filtered([index, at]))
	return menu

# Au moins, au plus : des nombres à écrire. Vide : pas de limite.
func _show_limits() -> void:
	var id := topic
	var line := _flow(details)
	var ends: Array = sort.wanted.bornes.get(id, [Sort.NO_LIMIT, Sort.NO_LIMIT])
	for at in range(2):
		_label(["De", "à"][at], line)
		var field := LineEdit.new()
		field.placeholder_text = ["min.", "max."][at]
		field.tooltip_text = "%s (%s)" % [["Au moins", "Au plus"][at], Sort.UNITS[id]]
		field.accessibility_name = field.tooltip_text
		field.custom_minimum_size = Vector2(96, TALL)
		field.max_length = 6
		field.text = "" if ends[at] == Sort.NO_LIMIT else str(ends[at])
		field.text_changed.connect(func(text: String) -> void:
			var digits := "".join(Array(text.split("")).filter(func(letter: String) -> bool: return letter.is_valid_int()))
			if digits != text:
				var caret := field.caret_column
				field.text = digits
				field.caret_column = caret - 1
			sort.set_limit(id, at, int(digits) if not digits.is_empty() else Sort.NO_LIMIT)
			# Pas refait : on est en train d'y écrire.
			_changed_quietly())
		line.add_child(field)
		limits.append(field)
	_label(Sort.UNITS[id] + {"partie": " depuis la dernière partie", "creation": " depuis la création", "date": " depuis"}.get(id, ""), line)

func _changed_quietly() -> void:
	var words := _said(topic)
	topics[topic].text = (Sort.CRITERIA[topic].name if words.is_empty() else words) + " ▴"
	_dress(filter_button, "filtrer", "Filtrer", "" if sort.filters() == 0 else str(sort.filters()))
	clear_button.visible = sort.filters() > 0
	changed.emit()

# --- Les gestes ---

# L'un ferme l'autre ; ce qui est choisi dans chacun ne change pas.
func toggle(id: String) -> void:
	opened = "" if opened == id else id
	_show()
	if opened == "trier":
		(add_button if levels.is_empty() else levels[0].par).grab_focus()
	elif opened == "filtrer":
		name_field.grab_focus()

func open_topic(id: String) -> void:
	topic = "" if topic == id else id
	_show_topics()
	if not limits.is_empty():
		limits[0].grab_focus()
	else:
		topics[id].grab_focus()

# Échap : le sujet ouvert se referme, puis le panneau. Faux : rien à refermer ici.
func back() -> bool:
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if opened.is_empty() or focus == null or not (panels[opened].is_ancestor_of(focus) or tools.is_ancestor_of(focus)):
		return false
	if opened == "filtrer" and not topic.is_empty():
		open_topic(topic)
		return true
	var button: Button = sort_button if opened == "trier" else filter_button
	toggle(opened)
	button.grab_focus()
	return true

func set_everywhere() -> void:
	everywhere = not everywhere
	_show()
	everywhere_changed.emit()

func clear_filter() -> void:
	sort.clear_filter()
	name_field.text = ""
	_filtered()
	filter_button.grab_focus()

# focused : où remettre le clavier dans ce qui vient d'être refait : [valeur cochée], [plage, bout], ou ["plage"].
func _filtered(focused := []) -> void:
	var writing := name_field.has_focus()
	_show()
	if writing:
		name_field.grab_focus()
	elif focused.size() == 2 and focused[0] < ranges.size():
		ranges[focused[0]][focused[1]].grab_focus()
	elif focused.size() == 1:
		choices.get(focused[0], add_range if add_range != null else filter_button).grab_focus()
	changed.emit()

# --- Les niveaux du tri ---

# focused : [niveau, bouton] où remettre le clavier.
func _sorted(focused: Array) -> void:
	var kept := not keeps or sort.write()
	_show()
	changed.emit()
	if not kept:
		count_label.text = NOT_KEPT
	if focused.is_empty() or focused[0] < 0:
		add_button.grab_focus()
		return
	var button: Button = levels[focused[0]][focused[1]]
	(levels[focused[0]].par if button.disabled else button).grab_focus()

func _show_levels() -> void:
	_clear(levels_box)
	levels = []
	for index in range(sort.levels.size()):
		var level: Dictionary = sort.levels[index]
		var about: Dictionary = Sort.CRITERIA[level.par]
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		levels_box.add_child(box)
		var menu := _menu(box, about.image, about.name, about.name)
		var popup := menu.get_popup()
		for par: String in sort.offered:
			popup.add_icon_item(MenuImages.texture(Sort.CRITERIA[par].image), Sort.CRITERIA[par].name)
			popup.set_item_icon_max_width(popup.item_count - 1, 28)
			popup.set_item_metadata(popup.item_count - 1, par)
		popup.index_pressed.connect(func(at: int) -> void:
			sort.choose(index, popup.get_item_metadata(at))
			_sorted([index, "par"]))
		var made := {"par": menu}
		made.sens = _button("tri_montant" if level.sens == Sort.UP else "tri_descendant", about[level.sens], box, func() -> void:
			sort.turn(index)
			_sorted([index, "sens"]))
		made.avant = _button("tri_avant", "Passer avant", box, func() -> void:
			sort.move_level(index, index - 1)
			_sorted([index - 1, "avant"]))
		made.avant.disabled = index == 0
		made.enlever = _button("touche_supprimer", "Enlever", box, func() -> void:
			sort.levels.remove_at(index)
			_sorted([mini(index, sort.levels.size() - 1), "enlever"]))
		levels.append(made)
	add_button = _button("launcher_plus", "Ajouter un niveau" if not sort.free_criteria().is_empty() else "Tout est déjà là", levels_box, func() -> void:
		sort.add_level()
		_sorted([sort.levels.size() - 1, "par"]))
	add_button.disabled = sort.free_criteria().is_empty()
	if not sort.levels.is_empty():
		_button("trier_enlever", "Enlever tout le tri", levels_box, func() -> void:
			sort.levels = []
			_sorted([]))
