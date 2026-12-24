extends MarginContainer
# 0.1.2.3 (#199, demande de l'utilisateur) : panneau de commandes (Alt + C) : il se parcourt comme des dossiers, rien à taper.
# En haut, la flèche qui quitte, le chevron qui recule d'un dossier et le chemin (Commandes › Attributs du monde › Temps), cliquable ; à gauche, les dossiers ; à côté, le contenu ; en bas,
# « Le jeu continue pendant la pause », le même réglage que dans le menu Échap.
# app.gd l'ouvre (open_commands), le ferme (leave_commands) et met le monde en pause ; fait à l'ouverture, une page seulement quand on y entre.
# Ici : la fenêtre, le chemin, la navigation et la règle des modes. Le contenu : un fichier par dossier du premier niveau (FILES).
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Rules = preload("res://scripts/world/rules.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const PILE := "tas:"

# Règle de chaque entrée : permise partout, ou en mode développeur et dans un monde déjà passé en Créatif (world.rules_open).
const EVERYWHERE := "partout"
const BUILDER := "creatif_ou_developpeur"
const LOCKED_TIP := "Créatif ou mode développeur"
const ROOT_NAME := "Commandes"
# 0.1.2.4 (demande de l'utilisateur) : la petite flèche collée à droite d'un dossier : tous ses réglages sur une seule page.
const ALL_NAME := "Tout voir"
const ALL_TIP := "Tous les réglages de « %s »"
const ALL_ARROW := "›"
# Un premier dossier de plus : son fichier et une ligne ici. Le fichier a FOLDER (« name », « image », « rule »), « panel » et
# pages() : {chemin dans le dossier : « name », « image », « rule », et « build » (func(parent) qui construit la page)}. Une
# entrée sans « build » est un dossier : elle montre les entrées rangées dessous (« sons », puis « sons/pas »). Vide : pas montrée.
# « settings » (0.1.2.4) : ce qui se règle dans la page (rules.gd), ou [] pour une page à part ; elle paraît dans « Tout voir ».
const FILES := {
	"monde": "res://scripts/menus/commands/folder_world.gd",
	"joueur": "res://scripts/menus/commands/folder_player.gd",
	"ouvrir": "res://scripts/menus/commands/folder_open.gd",
}
const TILE := Vector2(156, 172)
const COLUMN := 330.0
const MARGIN := 0.07

var app: Control
var world: Node
# La page de réglages ouverte (command_rules.gd).
var rules_page: Control
var _save_wait: Timer
# Les fichiers de dossier : {"monde": …} ; et toutes les entrées par chemin : « monde », « monde/temps »…
var sources := {}
var folders := {}
# Dossier ouvert (« » : Commandes).
var folder := ""
# Tous ses réglages à la fois (« Tout voir ») ; et les petites flèches, par dossier.
var showing_all := false
var all_arrows := {}
# Le dossier dont la liste de gauche montre les entrées (« » : les premiers dossiers), et le bouton qui remonte cette liste.
var column_base := ""
var column_back: Button
var crumbs := {}
var tabs := {}
var tiles := {}
var pause_switch: CheckButton
var pause_note: Label
# Les entrées réservées étaient-elles permises quand on a montré ce dossier ?
var _builder := false
# 0.1.2.5 (demande de l'utilisateur) : la flèche quitte le panneau, le chevron recule d'un dossier dans le chemin.
var leave_button: Button
var up_button: Button
var _path_row: HFlowContainer
var _column: VBoxContainer
var _column_head: MarginContainer
var _content: VBoxContainer

func setup(app_node: Control, world_node: Node) -> void:
	app = app_node
	world = world_node
	name = "PanneauDeCommandes"
	_read_folders()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)
	_fit()
	var panel := PanelContainer.new()
	_tight_left(panel, 10)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", px(10))
	panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", px(10))
	box.add_child(header)
	leave_button = button("←", header, func() -> void: app.leave_commands())
	leave_button.tooltip_text = ("Quitter : retour au jeu" if app.commands_origin.is_empty() else "Quitter : retour aux Paramètres") + " (%s)" % Controls.label(app.settings.controls.commands)
	up_button = button("‹", header, back)
	up_button.tooltip_text = "Reculer d'un dossier"
	for each: Button in [leave_button, up_button]:
		each.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		each.custom_minimum_size.x = px(48)
		each.add_theme_font_size_override("font_size", UiTheme.scaled(24, text_scale()))
	_redden(leave_button)
	_path_row = HFlowContainer.new()
	_path_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_row.add_theme_constant_override("h_separation", px(8))
	header.add_child(_path_row)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "OrbInset"
	_tight_left(inset, 3)
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(inset)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", px(16))
	inset.add_child(body)
	# Le bouton de la liste reste en haut, toujours visible ; seule la liste défile dessous.
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = COLUMN * minf(text_scale(), 0.9)
	left.add_theme_constant_override("separation", 0)
	body.add_child(left)
	_column_head = MarginContainer.new()
	for side in ["left", "right", "top"]:
		_column_head.add_theme_constant_override("margin_" + side, 4)
	left.add_child(_column_head)
	_column = _scrolled(left)
	_content = _scrolled(body)
	# Un très gros texte : la page défile aussi de côté, le panneau ne sort jamais de l'écran.
	(_content.get_parent() as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_build_pause(box)
	open_folder("")
	# 0.1.2.5 (#433) : ses cases du carnet de route.
	if world.rules_open():
		world.notebook_mark(world.Carnet.CREATIVE_HEAD)
	world.notebook_mark("panneau")

# 0.1.2.5 (demande de l'utilisateur) : la flèche qui quitte est rouge, sur un fond sombre pour bien la voir dans tous les thèmes.
const LEAVE_RED := Color("#ff6257")
const LEAVE_DARK := Color("#2b1115")

func _redden(each: Button) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		var box: StyleBoxFlat = each.get_theme_stylebox(state).duplicate()
		box.bg_color = LEAVE_DARK if state == "normal" else LEAVE_DARK.lightened(0.14)
		box.border_color = LEAVE_RED
		each.add_theme_stylebox_override(state, box)
	for color: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		each.add_theme_color_override(color, LEAVE_RED)

func _build_pause(parent: Node) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var label := Label.new()
	label.text = UserSettings.CHOICES.pause_continues.label
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(label)
	pause_note = Label.new()
	pause_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_note.add_theme_font_size_override("font_size", UiTheme.scaled(16, text_scale()))
	pause_note.add_theme_color_override("font_color", _colors().text_dim)
	texts.add_child(pause_note)
	pause_switch = CheckButton.new()
	pause_switch.tooltip_text = label.text
	pause_switch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pause_switch.toggled.connect(func(on: bool) -> void:
		app.set_pause_continues(on)
		_refresh_pause())
	app._sounds().attach(pause_switch)
	row.add_child(pause_switch)
	_refresh_pause()

func _refresh_pause() -> void:
	pause_switch.set_pressed_no_signal(app.pause_continues())
	pause_note.text = app.pause_continues_note.text

# --- Les dossiers ---

func _read_folders() -> void:
	for id: String in FILES:
		var source: RefCounted = load(FILES[id]).new()
		source.panel = self
		sources[id] = source
		folders[id] = source.FOLDER
		var pages: Dictionary = source.pages()
		for path: String in pages:
			if path.is_empty():
				# Des réglages du dossier lui-même : seulement dans « Tout voir », en premier.
				folders[id] = source.FOLDER.merged({"settings": pages[path].settings})
			else:
				folders[id + "/" + path] = pages[path]

# 0.1.2.4 : les pages de réglages d'une liste (scripts/world/rules.gd), pour pages() d'un fichier de dossier.
static func rule_pages(list: String, build: Callable) -> Dictionary:
	var result := {}
	var pages: Dictionary = Rules.pages(list)
	for path: String in pages:
		var page: Dictionary = pages[path]
		result[path] = {"name": page.name, "image": page.image, "rule": BUILDER}
		if page.has("rows"):
			result[path].settings = [page]
			if not path.is_empty():
				result[path].build = build.bind([page])
	return result

func build_rules(parent: Node, pages: Array) -> void:
	rules_page = load("res://scripts/menus/commands/command_rules.gd").new()
	parent.add_child(rules_page)
	rules_page.setup(self, pages)

# Un réglage changé : il compte tout de suite, et s'enregistre un peu après le dernier changement.
func save_soon() -> void:
	if _save_wait == null:
		_save_wait = Timer.new()
		_save_wait.one_shot = true
		_save_wait.wait_time = app.SPEED_SAVE_DELAY
		_save_wait.timeout.connect(app.store_rules)
		add_child(_save_wait)
	_save_wait.start()

func allowed(rule: String) -> bool:
	return rule == EVERYWHERE or world.rules_open()

# Du premier dossier à celui-ci : « ouvrir/sons » : ["ouvrir", "ouvrir/sons"].
func path_of(id: String) -> Array:
	var path := []
	while not id.is_empty():
		path.push_front(id)
		id = id.get_base_dir()
	return path

func can_open(id: String) -> bool:
	return path_of(id).all(func(step: String) -> bool: return folders.has(step) and allowed(folders[step].rule)) and (id.is_empty() or _filled(id))

# Les entrées d'un dossier, sans les dossiers vides.
func children_of(id: String) -> Array:
	return folders.keys().filter(func(other: String) -> bool: return other.get_base_dir() == id and _filled(other))

func _filled(id: String) -> bool:
	return folders[id].has("build") or not children_of(id).is_empty()

# La règle est vérifiée ici aussi : un dossier réservé ne s'ouvre pas, d'où que vienne l'appel.
func open_folder(id: String, all := false) -> bool:
	if not can_open(id) or (all and not has_all(id)):
		return false
	folder = id
	showing_all = all
	_builder = allowed(BUILDER)
	var path := path_of(id)
	up_button.disabled = id.is_empty()
	_show_path(path)
	column_base = _last_two(id)
	_show_column(path)
	_show_content()
	(_content.get_parent() as ScrollContainer).scroll_vertical = 0
	focus_first()
	return true

# Mode changé pendant que le panneau est ouvert (passage en Survie…) : une page réservée se ferme aussitôt, et les cadenas suivent.
# Regardé à chaque image, et avant chaque touche ou clic, pris ici : ni la page ni le bouton qui la remplace ne le reçoit.
func keep_rule() -> bool:
	if allowed(BUILDER) == _builder:
		return true
	# Un nombre à moitié écrit ne s'applique pas en quittant son champ.
	var field := get_viewport().gui_get_focus_owner()
	if field is LineEdit and _content.is_ancestor_of(field):
		field.set_block_signals(true)
	var id := folder
	while not can_open(id):
		id = id.get_base_dir()
	open_folder(id, showing_all and id == folder)
	return false

func _process(_delta: float) -> void:
	keep_rule()

func _input(event: InputEvent) -> void:
	if not keep_rule() and (event is InputEventKey or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()

# Remonte d'un dossier (de « Tout voir » : au dossier lui-même) ; faux : déjà tout en haut.
func back() -> bool:
	return not folder.is_empty() and open_folder(folder if showing_all else folder.get_base_dir())

# --- « Tout voir » (0.1.2.4) ---

# Les pages de réglages d'un dossier et de tous ses sous-dossiers, dans l'ordre de la liste.
func settings_under(id: String) -> Array:
	return folders.keys().filter(func(other: String) -> bool: return folders[other].has("settings") and (other == id or other.begins_with(id + "/")))

# Un dossier qui a des réglages dessous ; une simple page les montre déjà tous.
func has_all(id: String) -> bool:
	return not id.is_empty() and not folders[id].has("build") and not settings_under(id).is_empty()

func _show_all(id: String) -> void:
	var rules := []
	for other: String in settings_under(id):
		# 0.1.2.5 : une page d'un sous-dossier dit lequel (« Bois : À la main ») : plusieurs portent le même nom.
		var parent := other.get_base_dir()
		var title: String = folders[other].name if parent == id or other == id else "%s : %s" % [folders[parent].name, folders[other].name]
		if folders[other].settings.is_empty():
			heading(title, folders[other].image, _content)
			folders[other].build.call(_content)
		for page: Dictionary in folders[other].settings:
			rules.append(page.merged({"title": title}))
	if not rules.is_empty():
		build_rules(_content, rules)

# Le titre d'une partie de « Tout voir ».
func heading(text: String, image: String, parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", px(10))
	parent.add_child(row)
	var drawing := TextureRect.new()
	drawing.texture = picture(image)
	drawing.custom_minimum_size = Vector2.ONE * px(32)
	drawing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawing.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	drawing.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	row.add_child(drawing)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UiTheme.scaled(24, text_scale()))
	label.add_theme_color_override("font_color", _colors().accent)
	row.add_child(label)

func focus_first() -> void:
	if not is_visible_in_tree():
		return
	for each: Button in tiles.values() + tabs.values():
		if not each.disabled:
			each.grab_focus()
			return

func _show_path(path: Array) -> void:
	_empty(_path_row)
	crumbs = {}
	for id: String in [""] + path:
		if not id.is_empty():
			_chevron()
		var crumb := button(ROOT_NAME if id.is_empty() else str(folders[id].name), _path_row, open_folder.bind(id))
		_choose(crumb, id == folder and not showing_all)
		crumbs[id] = crumb
	if showing_all:
		_chevron()
		crumbs[folder + "/"] = button(ALL_NAME, _path_row, open_folder.bind(folder, true))
		_choose(crumbs[folder + "/"], true)

func _chevron() -> void:
	var chevron := Label.new()
	chevron.text = "›"
	chevron.add_theme_font_size_override("font_size", UiTheme.scaled(24, text_scale()))
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_path_row.add_child(chevron)

# 0.1.2.4 (demande de l'utilisateur) : la liste de gauche ne montre que les deux derniers niveaux.
func _last_two(id: String) -> String:
	return (id.get_base_dir() if children_of(id).is_empty() else id).get_base_dir()

# Le bouton en haut de la liste : les deux niveaux d'avant ; la page ouverte à droite reste.
func _column_up() -> void:
	column_base = column_base.get_base_dir()
	_show_column(path_of(folder))
	(_column.get_parent() as ScrollContainer).scroll_vertical = 0
	for id: String in path_of(folder):
		if tabs.has(id):
			tabs[id].grab_focus()

# À gauche : les entrées de column_base, et sous celle où l'on est, les siennes.
func _show_column(path: Array) -> void:
	_empty(_column)
	_empty(_column_head)
	tabs = {}
	all_arrows = {}
	column_back = null
	_column_head.visible = not column_base.is_empty()
	if not column_base.is_empty():
		column_back = button("← " + str(folders[column_base].name), _column_head, _column_up)
		column_back.alignment = HORIZONTAL_ALIGNMENT_LEFT
		column_back.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column_back.tooltip_text = "Remonter dans la liste"
	for id: String in children_of(column_base):
		_tab(_column, id, path)
		if id in path:
			var margin := MarginContainer.new()
			margin.add_theme_constant_override("margin_left", px(18))
			_column.add_child(margin)
			var inside := VBoxContainer.new()
			inside.add_theme_constant_override("separation", px(6))
			margin.add_child(inside)
			for child: String in children_of(id):
				_tab(inside, child, path)

func _tab(parent: Node, id: String, path: Array) -> void:
	var arrow := has_all(id)
	if arrow:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		parent.add_child(row)
		parent = row
	var tab := button(folders[id].name, parent, open_folder.bind(id))
	tab.theme_type_variation = "OrbTab"
	tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_picture(tab, folders[id].image, 28)
	_choose(tab, id in path)
	_lock(tab, folders[id].rule)
	tabs[id] = tab
	if arrow:
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var all := button(ALL_ARROW, parent, open_folder.bind(id, true))
		# Tout étroit (demande de l'utilisateur) : la place va au nom et à l'image du dossier.
		all.custom_minimum_size.x = px(20)
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var box: StyleBoxFlat = UiTheme._tab_box(_colors(), state)
			box.border_width_left = box.border_width_right
			box.content_margin_left = px(3)
			box.content_margin_right = px(3)
			all.add_theme_stylebox_override(state, box)
		all.add_theme_font_size_override("font_size", UiTheme.scaled(24, text_scale()))
		all.tooltip_text = ALL_TIP % folders[id].name
		_choose(all, showing_all and id == folder)
		all.disabled = tab.disabled
		all_arrows[id] = all

func _show_content() -> void:
	_empty(_content)
	tiles = {}
	if showing_all:
		_show_all(folder)
		return
	if folders.has(folder) and folders[folder].has("build"):
		folders[folder].build.call(_content)
		return
	var flow := tile_flow(_content)
	for id: String in children_of(folder):
		tiles[id] = tile(flow, folders[id].name, folders[id].image, folders[id].rule, open_folder.bind(id))

# --- Pour les fichiers de dossier : boutons et cases à l'aspect des menus ---

func text_scale() -> float:
	return app._text_scale()

# Une taille, selon « Taille des zones et boutons ».
func px(base: float) -> int:
	return roundi(base * app._element_scale())

# sounded : faux, sans le son des boutons des menus.
func button(text: String, parent: Node, action: Callable, sounded := true) -> Button:
	var made := Button.new()
	made.text = text
	made.custom_minimum_size.y = px(40)
	parent.add_child(made)
	made.pressed.connect(action)
	if sounded:
		app._sounds().attach(made)
	return made

# Un bouton avec une petite image à gauche.
func picture_button(text: String, image: String, parent: Node, action: Callable, sounded := true) -> Button:
	var made := button(text, parent, action, sounded)
	_picture(made, image, 24)
	return made

func tile_flow(parent: Node) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", px(12))
	flow.add_theme_constant_override("v_separation", px(12))
	parent.add_child(flow)
	return flow

# Une case : une image, son nom dessous ; en gris avec un cadenas si sa règle ne permet pas de s'en servir.
func tile(parent: Node, text: String, image: String, rule: String, action: Callable) -> Button:
	var made := button(text, parent, action)
	made.icon = picture(image)
	made.expand_icon = true
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	made.custom_minimum_size = TILE * maxf(app._element_scale(), text_scale())
	_lock(made, rule)
	return made

# --- Détails ---

func _colors() -> Dictionary:
	return UiTheme.palette(app.settings.values.theme_mode)

# 0.1.2.4 : l'image d'un dossier ou d'un réglage : un objet, un tas de matière (« tas:#couleur ») ou une image des menus.
static func picture(image: String) -> Texture2D:
	if image.begins_with(PILE):
		return ItemIcons._cache[image] if ItemIcons._cache.has(image) else ItemIcons._keep(image, ItemIcons._pile("terre", Color(image.trim_prefix(PILE))))
	if image.begins_with("res://"):
		return load(image)
	return ItemIcons.texture(image) if Inventory.ITEMS.has(image) else MenuImages.texture(image)

func _picture(target: Button, image: String, side: float) -> void:
	target.icon = picture(image)
	target.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	target.add_theme_constant_override("icon_max_width", px(side))

func _choose(target: Button, chosen: bool) -> void:
	target.toggle_mode = chosen
	target.set_pressed_no_signal(chosen)

# Réservé : en gris, un petit cadenas dessiné dans le coin, la règle au survol.
func _lock(target: Button, rule: String) -> void:
	if allowed(rule):
		return
	target.disabled = true
	target.tooltip_text = LOCKED_TIP
	var side := 20.0 * text_scale()
	var color: Color = _colors().accent
	var lock := Control.new()
	lock.name = "Cadenas"
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.add_child(lock)
	lock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	lock.offset_left = -side - 6.0
	lock.offset_right = -6.0
	lock.offset_top = 6.0
	lock.offset_bottom = side + 6.0
	lock.draw.connect(func() -> void:
		lock.draw_arc(Vector2(side * 0.5, side * 0.42), side * 0.24, PI, TAU, 16, color, side * 0.12, true)
		lock.draw_rect(Rect2(side * 0.16, side * 0.42, side * 0.68, side * 0.5), color))

# 0.1.2.4 (demande de l'utilisateur) : moins de vide à gauche, la place va à la colonne des dossiers.
func _tight_left(box: PanelContainer, margin: float) -> void:
	box.ready.connect(func() -> void:
		var style: StyleBox = box.get_theme_stylebox("panel").duplicate()
		style.content_margin_left = minf(style.content_margin_left, px(margin))
		box.add_theme_stylebox_override("panel", style))

func _scrolled(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	# Une petite marge : le contour du clavier n'est pas coupé au bord.
	var edge := StyleBoxEmpty.new()
	edge.set_content_margin_all(4)
	scroll.add_theme_stylebox_override("panel", edge)
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", px(6))
	scroll.add_child(box)
	return box

func _empty(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _fit() -> void:
	for side in ["left", "right"]:
		add_theme_constant_override("margin_" + side, roundi(size.x * MARGIN))
	for side in ["top", "bottom"]:
		add_theme_constant_override("margin_" + side, roundi(size.y * MARGIN))
