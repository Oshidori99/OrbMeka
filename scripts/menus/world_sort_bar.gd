extends RefCounted
# « Mes mondes », trier et filtrer (0.1.4.1, #529) : les deux boutons, leurs deux panneaux, « Tous les dossiers », et la liste montrée dans cet ordre. Les règles :
# world_sort.gd. La liste se lit une fois (app_folders.gd : refresh_folders ; app.gd : refresh_world_list) ; une lettre tapée ou un niveau changé la remet
# seulement en ordre : le disque n'est pas relu, et rien n'y bouge.
const Sort = preload("res://scripts/menus/world_sort.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const EVERYWHERE_TIP := "Trier et filtrer les mondes de tous les dossiers. Rien ne change de place"
const NOTHING := "Aucun monde ne correspond au filtre."
const NOTHING_HERE := "Rien ici, mais dans ces dossiers, oui."
# La place du reste de la page, sans ces panneaux (app.gd : menu_reserved_heights).
var _room := 0.0

var app: Control
var sort := Sort.new()
# Le panneau ouvert : "trier", "filtrer" ou "".
var opened := ""
var sort_button: Button
var filter_button: Button
var panels := {}
var levels_box: HFlowContainer
# Un par niveau : {"par": MenuButton, "sens", "avant", "enlever"}.
var levels := []
var add_button: Button
var clear_sort_button: Button
var name_field: LineEdit
var mode_buttons := {}
var version_button: MenuButton
var played_button: MenuButton
var strip: HBoxContainer
var everywhere_button: Button
var count_label: RichTextLabel
var clear_filter_button: Button

# Les lignes telles que la liste vient d'être lue : [{"entry", "name", "icon", "tip", "color", "mark", "kind", "place"}], et ce qu'elle disait.
var lines := []
var said := ""
# Ce qu'on sait de chaque monde ({entrée: Sort.facts}), et les mondes de chaque dossier de la liste : lus quand il le faut, jusqu'à la prochaine lecture.
var _known := {}
var _inside := {}
var _items := {}
# Ce que la liste montre : les numéros de ses lignes.
var shown := []
var _as_read := true

# --- Construire ---

func build(menus: Control) -> void:
	app = menus
	sort.read(app.settings)
	var row: Node = app.new_folder_button.get_parent()
	sort_button = _tool(row, "trier", "Trier", toggle.bind("trier"), 58.0)
	filter_button = _tool(row, "filtrer", "Filtrer", toggle.bind("filtrer"), 58.0)
	var first: Control = app.opened_settings_button if app.real_folders else app.new_folder_button
	for button: Button in [sort_button, filter_button]:
		button.toggle_mode = true
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.move_child(button, first.get_index())
	_build_sort()
	_build_filter()
	strip = HBoxContainer.new()
	app._sep(strip, 10)
	everywhere_button = _tool(strip, "tri_partout", EVERYWHERE_TIP, func() -> void: set_everywhere(not sort.state.partout), 0.0, "Tous les dossiers")
	everywhere_button.theme_type_variation = "OrbTab"
	everywhere_button.toggle_mode = true
	everywhere_button.visible = app.real_folders
	count_label = app._text_label()
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	strip.add_child(count_label)
	clear_filter_button = _tool(strip, "filtrer_enlever", "Enlever tous les filtres", clear_filter)
	var page: Node = app.world_list.get_parent()
	for box: Control in [panels.trier, panels.filtrer, strip]:
		page.add_child(box)
		page.move_child(box, app.world_list.get_index())
		box.visible = false
		box.resized.connect(_fit)
		box.visibility_changed.connect(_fit)
	_room = app.menu_reserved_heights[app.world_list]
	app.world_list.draw.connect(_draw_places)

# Un bouton en image, son nom au survol ; words : un mot à côté.
func _tool(parent: Node, image: String, tip: String, action: Callable, wide := 46.0, words := "") -> Button:
	var button: Button = app._button("", parent, action)
	app._min_size(button, Vector2(wide, 46 if wide > 46.0 else 40))
	app._set_picture(button, image, tip, words)
	if not words.is_empty():
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return button

# Serré : trois niveaux tiennent sur une ligne dans une fenêtre de 1280 de large.
func _tighten(button: Button) -> void:
	button.add_theme_constant_override("icon_max_width", 24)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		for side: Side in [SIDE_LEFT, SIDE_RIGHT]:
			box.set_content_margin(side, 6.0)
		button.add_theme_stylebox_override(state, box)

func _panel(name: String) -> HFlowContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "OrbInsetDeep"
	panels[name] = panel
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 8)
	panel.add_child(flow)
	return flow

func _menu(parent: Node) -> MenuButton:
	var menu := MenuButton.new()
	menu.flat = false
	menu.focus_mode = Control.FOCUS_ALL
	menu.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	app._min_size(menu, Vector2(46, 40))
	parent.add_child(menu)
	app._sounds().attach(menu)
	return menu

func _build_sort() -> void:
	levels_box = _panel("trier")

func _build_filter() -> void:
	var flow := _panel("filtrer")
	name_field = LineEdit.new()
	name_field.placeholder_text = "Nom"
	name_field.tooltip_text = "Chercher un nom"
	name_field.accessibility_name = "Chercher un nom"
	name_field.clear_button_enabled = true
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app._min_size(name_field, Vector2(140, 40))
	flow.add_child(name_field)
	name_field.text_changed.connect(func(text: String) -> void: choose_filter("nom", text))
	name_field.text_submitted.connect(func(_text: String) -> void: _to_list())
	name_field.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_DOWN:
			_to_list()
			name_field.accept_event())
	for each: Array in [[app.Catalog.GAME_SURVIVAL, "reglage_survie"], [app.Catalog.GAME_CREATIVE, "reglage_voler"]]:
		var words: String = app.Catalog.GAME_MODES[each[0]]
		var button := _tool(flow, each[1], "Seulement les mondes en %s" % words, func() -> void: choose_filter("mode", "" if sort.state.filtre.mode == each[0] else each[0]), 46.0, words)
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		mode_buttons[each[0]] = button
	version_button = _choices(flow, "version", _versions)
	played_button = _choices(flow, "partie", _played)

# Un choix du filtre dans un menu ; options : {valeur: texte}, lues quand il s'ouvre.
func _choices(parent: Node, what: String, options: Callable) -> MenuButton:
	var menu := _menu(parent)
	var popup := menu.get_popup()
	menu.about_to_popup.connect(func() -> void:
		popup.clear()
		var values: Dictionary = options.call()
		for value: String in values:
			popup.add_radio_check_item(values[value])
			popup.set_item_metadata(popup.item_count - 1, value)
			popup.set_item_checked(popup.item_count - 1, sort.state.filtre[what] == value))
	popup.index_pressed.connect(func(index: int) -> void: choose_filter(what, popup.get_item_metadata(index)))
	return menu

# Seulement les versions qui sont là. Celle qui est choisie reste, même si son dernier monde est parti.
func _versions() -> Dictionary:
	var options := {"": "Toutes"}
	for version: String in Sort.versions_in(_all_known()):
		options[version] = "Inconnue" if version == Sort.UNKNOWN else version
	var chosen: String = sort.state.filtre.version
	options.get_or_add(chosen, "Inconnue" if chosen == Sort.UNKNOWN else chosen)
	return options

func _played() -> Dictionary:
	var options := {"": "Toutes"}
	options.merge(Sort.PLAYED)
	if sort.state.filtre.partie == Sort.UNKNOWN or _all_known().any(func(facts: Dictionary) -> bool: return facts.partie.is_empty()):
		options[Sort.UNKNOWN] = "Inconnue"
	return options

# --- Lire ce que la liste vient de recevoir ---

# preferred : la ligne à choisir. Le filtre ne la cache jamais (un monde qu'on vient de créer, de renommer, de quitter) : il s'enlève.
func take(preferred: String) -> void:
	var list: ItemList = app.world_list
	lines = range(list.item_count).map(func(index: int) -> Dictionary:
		var entry := str(list.get_item_metadata(index))
		return {"entry": entry, "name": app.world_names[index], "icon": list.get_item_icon(index), "tip": list.get_item_tooltip(index), "color": list.get_item_custom_fg_color(index),
			"mark": app.world_marks[index], "kind": _kind(entry), "place": app.line_places.get(entry, "")})
	said = app.list_message.text
	_known = {}
	_inside = {}
	_items = {}
	shown = range(lines.size())
	_as_read = true
	var rows := _rows()
	if sort.filtering() and not preferred.is_empty() and lines.any(func(line: Dictionary) -> bool: return line.entry == preferred) and not rows.any(func(index: int) -> bool: return lines[index].entry == preferred):
		sort.clear_filter()
		rows = _rows()
	# Refaits avec la page : le thème et la taille du texte ont pu changer.
	add_button = null
	_put(rows, preferred)

# "monde", "raccourci", "bloqué" (il ne peut pas s'ouvrir), "supprimé" (ses copies restent), "dossier", ou "" (« revenir »).
func _kind(entry: String) -> String:
	for each: Array in [[app.FOLDER_ENTRY, "dossier"], [app.SHORTCUT_ENTRY, "raccourci"], [app.BLOCKED_ENTRY, "bloqué"], [app.FUTURE_ENTRY, "bloqué"], [app.REMOVED_ENTRY, "supprimé"]]:
		if entry.begins_with(each[0]):
			return each[1]
	return "" if entry == app.UP_ENTRY else "monde"

static func is_world(kind: String) -> bool:
	return kind in ["monde", "raccourci", "bloqué"]

func _facts(entry: String) -> Dictionary:
	if not _known.has(entry):
		_known[entry] = _read(entry)
	return _known[entry]

func _read(entry: String) -> Dictionary:
	match _kind(entry):
		"monde":
			var shelf: RefCounted = app._shelves()
			# Tous d'un coup : chercher chaque monde dans la liste serait long quand il y en a beaucoup.
			if _items.is_empty():
				for list: String in shelf.catalogs:
					for item: Dictionary in shelf.catalogs[list].worlds:
						_items[item.id] = item
			var item: Dictionary = _items.get(entry, {})
			return Sort.facts(str(item.get("name", "")), item.get("game_mode", app.Catalog.GAME_CREATIVE), item.get("created"), shelf.stats_of(entry))
		"raccourci":
			for each: Dictionary in app.shortcuts:
				if app.SHORTCUT_ENTRY + each.shortcut.file == entry:
					return _from_folder(each.found.name, each.found.folder)
		"bloqué":
			for each: Dictionary in app._tree().blocked if app.real_folders else []:
				if entry in [app.BLOCKED_ENTRY + each.folder, app.BLOCKED_ENTRY + each.id]:
					return _from_folder(each.name, each.folder)
			var place: Dictionary = app.special_places.get(entry, {})
			return _from_folder(place.get("name", ""), place.get("folder", ""))
	return Sort.facts(app.special_places.get(entry, {}).get("name", ""), "", null, {})

# Pas dans le catalogue : ce que disent ses propres fichiers, seulement lus.
func _from_folder(name: String, folder: String) -> Dictionary:
	var parser := JSON.new()
	var path := folder.path_join("monde.json")
	var said_there: Variant = parser.data if not folder.is_empty() and FileAccess.file_exists(path) and parser.parse(Sort.Metadata.Store.Files.text_of(path)) == OK else null
	var base: Dictionary = said_there if said_there is Dictionary else {}
	var mode := str(base.get("mode_de_jeu", app.Catalog.GAME_CREATIVE)) if not base.is_empty() else ""
	return Sort.facts(name, mode, base.get("creation"), Sort.Metadata.read_stats(folder))

# Les mondes d'un dossier de la liste, sous-dossiers compris.
func _worlds_inside(entry: String) -> Array:
	if not _inside.has(entry):
		var path := entry.trim_prefix(app.FOLDER_ENTRY)
		if not app.real_folders:
			_inside[entry] = app._shelves().worlds_in(app.world_list_name, path).map(func(item: Dictionary) -> String: return item.id)
			return _inside[entry]
		var tree: RefCounted = app._tree()
		var under := func(place: String) -> bool: return (place + "/").begins_with(path + "/")
		var found := []
		for item: Dictionary in tree.worlds:
			if under.call(tree.places.get(item.id, "")):
				found.append(item.id)
		for each: Dictionary in tree.blocked:
			if under.call(each.place):
				found.append(app.BLOCKED_ENTRY + (each.folder if not each.folder.is_empty() else each.id))
		for each: Dictionary in app.shortcuts:
			if under.call(tree.shown_place(each.shortcut.inside)):
				found.append(app.SHORTCUT_ENTRY + each.shortcut.file)
		_inside[entry] = found
	return _inside[entry]

# Tout ce que le filtre regarde : ces lignes, et ce qu'il y a dans leurs dossiers.
func _all_known() -> Array:
	var result := []
	for line: Dictionary in lines:
		if is_world(line.kind):
			result.append(_facts(line.entry))
		elif line.kind == "dossier":
			result.append_array(_worlds_inside(line.entry).map(_facts))
	return result

# --- Montrer ---

# Les numéros des lignes à montrer, dans l'ordre. Les dossiers restent en haut, puis les mondes, les raccourcis, ceux qui ne s'ouvrent pas et les supprimés, comme
# sans tri. Pas de tri : l'ordre où la liste a été lue.
func _rows() -> Array:
	var rows := range(lines.size())
	if sort.filtering():
		var now := Time.get_datetime_string_from_system()
		rows = rows.filter(func(index: int) -> bool: return _suits(lines[index], now))
	if sort.state.tri.is_empty():
		return rows
	var groups := {}
	for index: int in rows:
		groups.get_or_add(lines[index].kind, []).append(index)
	var result := []
	for kind: String in groups:
		var group: Array = groups[kind]
		result.append_array(sort.order(group.map(func(index: int) -> Dictionary: return _facts(lines[index].entry))).map(func(at: int) -> int: return group[at]) if is_world(kind) else group)
	return result

func _suits(line: Dictionary, now: String) -> bool:
	if is_world(line.kind):
		return sort.suits(_facts(line.entry), now)
	# Un dossier reste s'il contient un monde trouvé ; un nom seul trouve aussi les dossiers et les mondes supprimés.
	line.found = _worlds_inside(line.entry).filter(func(entry: String) -> bool: return sort.suits(_facts(entry), now)).size() if line.kind == "dossier" else 0
	return line.kind.is_empty() or line.found > 0 or (sort.filters() == 1 and not sort.state.filtre.nom.is_empty() and Sort.plain(line.name).contains(sort._wanted))

# Seulement l'affichage : remis en ordre sans rien relire. chosen : la ligne à garder choisie ("" : celle qui l'est).
func show(chosen := "") -> void:
	_put(_rows(), chosen if not chosen.is_empty() else app._selected_entry())
	app.fit_world_names()
	app._update_world_actions()

func _put(rows: Array, chosen: String) -> void:
	var list: ItemList = app.world_list
	var plain: bool = not sort.filtering() and not sort.state.partout and rows == range(lines.size())
	_two_lines(sort.state.partout)
	if not (plain and _as_read):
		list.clear()
		app.world_names = []
		app.world_marks = []
		for index: int in rows:
			var line: Dictionary = lines[index]
			app._add_list_entry(line.name, line.entry)
			var at := list.item_count - 1
			if line.icon != null:
				list.set_item_icon(at, line.icon)
			if not line.tip.is_empty():
				list.set_item_tooltip(at, line.tip)
			if line.color != Color():
				list.set_item_custom_fg_color(at, line.color if not sort.state.partout else Color(line.color, 0.0))
			var found: bool = sort.filtering() and line.kind == "dossier" and line.found > 0
			app.world_marks.append(line.mark if not found else {"text": "1 trouvé" if line.found == 1 else "%d trouvés" % line.found, "state": "same"})
		_as_read = plain
	shown = rows
	if list.item_count > 0:
		var at: int = rows.find_custom(func(index: int) -> bool: return lines[index].entry == chosen)
		list.select(maxi(at, 0))
		list.ensure_current_is_visible()
	_say()
	_show_bar()

func counts() -> Array:
	return [shown, range(lines.size())].map(func(rows: Array) -> int: return rows.filter(func(index: int) -> bool: return is_world(lines[index].kind)).size())

func _say() -> void:
	if not sort.filtering() or counts()[0] > 0:
		app.list_message.text = said
		return
	var words := said.split("\n")
	words[0] = NOTHING if shown.all(func(index: int) -> bool: return lines[index].kind != "dossier") else NOTHING_HERE
	app.list_message.text = "\n".join(words)

# Les boutons, les panneaux et le compte, d'après ce qui est choisi.
func _show_bar() -> void:
	var total := 0
	for list: String in app._shelves().catalogs:
		total += app._shelves().catalogs[list].worlds.size()
	var filtering := sort.filtering()
	# Un seul monde : rien à trier.
	var useful: bool = total > 1 or filtering or sort.state.partout
	if not useful:
		opened = ""
	for each: Array in [[sort_button, "trier", "Trier", sort.state.tri.size()], [filter_button, "filtrer", "Filtrer", sort.filters()]]:
		var button: Button = each[0]
		button.visible = useful
		button.set_pressed_no_signal(opened == each[1])
		app._set_picture(button, each[1], each[2], "" if each[3] == 0 else str(each[3]))
		if each[3] > 0:
			button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		panels[each[1]].visible = opened == each[1]
	strip.visible = not opened.is_empty() or filtering or sort.state.partout
	everywhere_button.set_pressed_no_signal(sort.state.partout)
	clear_filter_button.visible = filtering
	var many := counts()
	count_label.text = "%d monde%s sur %d" % [many[0], "s" if many[0] > 1 else "", many[1]] if filtering else ("1 monde" if many[1] == 1 else "%d mondes" % many[1])
	if opened == "trier" and (add_button == null or levels.size() != sort.state.tri.size()):
		_show_levels()
	if name_field.text != sort.state.filtre.nom:
		name_field.text = sort.state.filtre.nom
	for mode: String in mode_buttons:
		mode_buttons[mode].set_pressed_no_signal(sort.state.filtre.mode == mode)
	var version: String = sort.state.filtre.version
	_show_choice(version_button, "tri_version", "Version", "Version de création", "Inconnue" if version == Sort.UNKNOWN else version)
	var played: String = sort.state.filtre.partie
	_show_choice(played_button, "tri_partie", "Partie", "Dernière partie", "Inconnue" if played == Sort.UNKNOWN else Sort.PLAYED.get(played, ""))

func _show_choice(menu: MenuButton, image: String, name: String, tip: String, chosen: String) -> void:
	app._set_picture(menu, image, tip if chosen.is_empty() else "%s : %s" % [tip, chosen], (name if chosen.is_empty() else chosen) + " ▾")
	menu.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Choisi : comme un bouton choisi.
	menu.theme_type_variation = "" if chosen.is_empty() else "OrbTab"
	if chosen.is_empty():
		menu.remove_theme_stylebox_override("normal")
	else:
		menu.add_theme_stylebox_override("normal", menu.get_theme_stylebox("pressed"))

# La liste laisse à ces panneaux la place qu'ils prennent.
func _fit() -> void:
	var taken := 0.0
	for box: Control in [panels.trier, panels.filtrer, strip]:
		if box.visible:
			taken += box.size.y + 10.0
	if not is_equal_approx(app.menu_reserved_heights[app.world_list], _room + taken):
		app.menu_reserved_heights[app.world_list] = _room + taken
		_fit_page.call_deferred()

# La ligne choisie reste en vue dans la liste plus petite.
func _fit_page() -> void:
	if not is_instance_valid(app) or not app.is_inside_tree():
		return
	app.fit_menus_to_window()
	await app.get_tree().process_frame
	if is_instance_valid(app):
		app.world_list.ensure_current_is_visible()

# --- Les deux boutons ---

# L'un ferme l'autre ; ce qui est choisi dans chacun ne change pas.
func toggle(name: String) -> void:
	opened = "" if opened == name else name
	_show_bar()
	if opened == "trier":
		(add_button if levels.is_empty() else levels[0].par).grab_focus()
	elif opened == "filtrer":
		name_field.grab_focus()

# Échap, dans un panneau : ce qui est écrit s'efface, puis le panneau se ferme. Faux : rien à faire ici, la page se quitte.
func back() -> bool:
	var focus: Control = app.get_viewport().gui_get_focus_owner()
	if opened.is_empty() or focus == null or not panels[opened].is_ancestor_of(focus):
		return false
	if focus == name_field and not name_field.text.is_empty():
		choose_filter("nom", "")
		return true
	var button: Button = sort_button if opened == "trier" else filter_button
	toggle(opened)
	button.grab_focus()
	return true

func set_everywhere(on: bool) -> void:
	sort.state.partout = on
	var entry: String = app._selected_entry()
	app.refresh_world_list("" if _kind(entry) == "dossier" else entry)

func _to_list() -> void:
	if app.world_list.item_count > 0:
		app.world_list.grab_focus()

# --- Filtrer ---

func choose_filter(what: String, value: String) -> void:
	sort.set_filter(what, value)
	show()

func clear_filter() -> void:
	sort.clear_filter()
	show()
	if opened == "filtrer":
		name_field.grab_focus()
	else:
		filter_button.grab_focus()

# --- Trier ---

# focused : [niveau, bouton] où remettre le clavier.
func _changed(focused: Array) -> void:
	if not sort.keep(app.settings):
		said = app.settings.last_error
	_show_levels()
	show()
	if focused.is_empty():
		add_button.grab_focus()
		return
	var button: Button = levels[focused[0]][focused[1]]
	(levels[focused[0]].par if button.disabled else button).grab_focus()

func _show_levels() -> void:
	app._clear(levels_box)
	levels = []
	for index in range(sort.state.tri.size()):
		var level: Dictionary = sort.state.tri[index]
		var about: Dictionary = Sort.CRITERIA[level.par]
		var box := HBoxContainer.new()
		app._sep(box, 2)
		levels_box.add_child(box)
		var menu := _menu(box)
		app._set_picture(menu, about.image, about.name, about.short + " ▾")
		menu.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var popup := menu.get_popup()
		for id: String in Sort.CRITERIA:
			popup.add_icon_item(MenuImages.texture(Sort.CRITERIA[id].image), Sort.CRITERIA[id].name)
			popup.set_item_icon_max_width(popup.item_count - 1, app.LINE_IMAGE)
			popup.set_item_metadata(popup.item_count - 1, id)
		popup.index_pressed.connect(func(at: int) -> void:
			sort.choose(index, popup.get_item_metadata(at))
			_changed([index, "par"]))
		var made := {"par": menu}
		made.sens = _tool(box, "tri_montant" if level.sens == Sort.UP else "tri_descendant", about[level.sens], func() -> void:
			sort.turn(index)
			_changed([index, "sens"]))
		made.avant = _tool(box, "tri_avant", "Passer avant", func() -> void:
			sort.move_level(index, index - 1)
			_changed([index - 1, "avant"]))
		made.avant.disabled = index == 0
		made.enlever = _tool(box, "touche_supprimer", "Enlever", func() -> void:
			sort.remove_level(index)
			_changed([] if sort.state.tri.is_empty() else [mini(index, sort.state.tri.size() - 1), "enlever"]))
		for button: Button in made.values():
			app._min_size(button, Vector2(36, 40))
			_tighten(button)
		levels.append(made)
	add_button = _tool(levels_box, "launcher_plus", "Ajouter un niveau" if not sort.free_criteria().is_empty() else "Tout est déjà là", func() -> void:
		sort.add_level()
		_changed([sort.state.tri.size() - 1, "par"]))
	add_button.disabled = sort.free_criteria().is_empty()
	_tighten(add_button)
	clear_sort_button = _tool(levels_box, "trier_enlever", "Enlever tout le tri", func() -> void:
		sort.state.tri = []
		_changed([]))
	clear_sort_button.visible = not sort.state.tri.is_empty()
	_tighten(clear_sort_button)

# --- « Tous les dossiers » : sous chaque monde, en petit, celui où il est ---

func _small() -> int:
	return roundi(app.world_list.get_theme_font_size("font_size") * 0.68)

# Les deux lignes se dessinent ici (_draw_places) : la liste garde le nom pour le clavier et la voix, sans le montrer.
func _two_lines(on: bool) -> void:
	var list: ItemList = app.world_list
	for color: String in ["font_color", "font_hovered_color", "font_selected_color", "font_hovered_selected_color"]:
		if on:
			list.add_theme_color_override(color, Color.TRANSPARENT)
		else:
			list.remove_theme_color_override(color)
	if on:
		list.add_theme_constant_override("v_separation", 8 + roundi(list.get_theme_font("font").get_height(_small())))
	else:
		list.remove_theme_constant_override("v_separation")

func _draw_places() -> void:
	if not sort.state.partout:
		return
	var list: ItemList = app.world_list
	var font := list.get_theme_font("font")
	var size := list.get_theme_font_size("font_size")
	var small := _small()
	var tall := font.get_height(size)
	var colors: Dictionary = UiTheme.palette(app.settings.theme())
	var scrolled := list.get_v_scroll_bar().value
	for at in range(mini(list.item_count, shown.size())):
		var rect := list.get_item_rect(at)
		if rect.end.y < scrolled or rect.position.y - scrolled > list.size.y:
			continue
		var line: Dictionary = lines[shown[at]]
		var chosen := list.is_selected(at)
		var color: Color = colors.chosen_text if chosen else (line.color if line.color != Color() else colors.text)
		var left := rect.position.x + 2.0 + (0.0 if line.icon == null else float(list.fixed_icon_size.x + list.get_theme_constant("h_separation")))
		var top := rect.position.y - scrolled + (rect.size.y - tall - font.get_height(small)) / 2.0
		list.draw_string(font, Vector2(left, top + font.get_ascent(size)), list.get_item_text(at), HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		list.draw_string(font, Vector2(left, top + tall + font.get_ascent(small)), app.path_text(line.place), HORIZONTAL_ALIGNMENT_LEFT, list.size.x - left - 220.0, small, Color(color, 0.75) if chosen else colors.text_dim)
