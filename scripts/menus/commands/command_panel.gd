extends MarginContainer
# 0.1.2.3 (#199, demande de l'utilisateur) : panneau de commandes (Alt + C) : il se parcourt comme des dossiers, rien à taper.
# En haut, la flèche de retour et le chemin (Commandes › Attributs du monde › Temps), cliquable ; à gauche, les dossiers ; à côté, le contenu ; en bas,
# « Le jeu continue pendant la pause », le même réglage que dans le menu Échap.
# app.gd l'ouvre (open_commands), le ferme (leave_commands) et met le monde en pause ; fait à l'ouverture, une page seulement quand on y entre.
# Ici : la fenêtre, le chemin, la navigation et la règle des modes. Le contenu : un fichier par dossier du premier niveau (FILES).
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")

# Règle de chaque entrée : permise partout, ou en Créatif et en mode développeur seulement.
const EVERYWHERE := "partout"
const BUILDER := "creatif_ou_developpeur"
const LOCKED_TIP := "Créatif ou mode développeur"
const ROOT_NAME := "Commandes"
# Un premier dossier de plus : son fichier et une ligne ici. Le fichier a FOLDER (« name », « image », « rule »), « panel » et
# pages() : {chemin dans le dossier : « name », « image », « rule », et « build » (func(parent) qui construit la page)}. Une
# entrée sans « build » est un dossier : elle montre les entrées rangées dessous (« sons », puis « sons/pas »). Vide : pas montrée.
const FILES := {
	"monde": "res://scripts/menus/commands/folder_world.gd",
	"joueur": "res://scripts/menus/commands/folder_player.gd",
	"ouvrir": "res://scripts/menus/commands/folder_open.gd",
}
const TILE := Vector2(156, 172)
const COLUMN := 230.0
const MARGIN := 0.07

var app: Control
var world: Node
# Les fichiers de dossier : {"monde": …} ; et toutes les entrées par chemin : « monde », « monde/temps »…
var sources := {}
var folders := {}
# Dossier ouvert (« » : Commandes).
var folder := ""
var crumbs := {}
var tabs := {}
var tiles := {}
var pause_switch: CheckButton
var pause_note: Label
# Les entrées réservées étaient-elles permises quand on a montré ce dossier ?
var _builder := false
var _back: Button
var _path_row: HFlowContainer
var _column: VBoxContainer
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
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", px(10))
	panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", px(10))
	box.add_child(header)
	_back = button("← Retour", header, go_back)
	_back.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_path_row = HFlowContainer.new()
	_path_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_row.add_theme_constant_override("h_separation", px(8))
	header.add_child(_path_row)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "OrbInset"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(inset)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", px(16))
	inset.add_child(body)
	_column = _scrolled(body)
	var column_scroll: ScrollContainer = _column.get_parent()
	column_scroll.size_flags_horizontal = Control.SIZE_FILL
	column_scroll.custom_minimum_size.x = COLUMN * text_scale()
	_content = _scrolled(body)
	_build_pause(box)
	open_folder("")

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
			folders[id + "/" + path] = pages[path]

func allowed(rule: String) -> bool:
	return rule == EVERYWHERE or world.developer_mode or world.game_mode == Catalog.GAME_CREATIVE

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
func open_folder(id: String) -> bool:
	if not can_open(id):
		return false
	folder = id
	_builder = allowed(BUILDER)
	var path := path_of(id)
	_back.tooltip_text = "Un dossier en arrière" if not id.is_empty() else ("Retour au jeu" if app.commands_origin.is_empty() else "Retour aux Paramètres") + " (%s)" % Controls.label(app.settings.controls.commands)
	_show_path(path)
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
	open_folder(id)
	return false

func _process(_delta: float) -> void:
	keep_rule()

func _input(event: InputEvent) -> void:
	if not keep_rule() and (event is InputEventKey or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()

# La flèche et Échap : un dossier plus haut ; tout en haut, on quitte le panneau vers l'endroit d'où l'on vient.
func go_back() -> void:
	if not back():
		app.leave_commands()

# Remonte d'un dossier ; faux : déjà tout en haut.
func back() -> bool:
	return not folder.is_empty() and open_folder(folder.get_base_dir())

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
			var chevron := Label.new()
			chevron.text = "›"
			chevron.add_theme_font_size_override("font_size", UiTheme.scaled(24, text_scale()))
			chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_path_row.add_child(chevron)
		var crumb := button(ROOT_NAME if id.is_empty() else str(folders[id].name), _path_row, open_folder.bind(id))
		_choose(crumb, id == folder)
		crumbs[id] = crumb

# À gauche : les premiers dossiers, et sous celui où l'on est, les siens.
func _show_column(path: Array) -> void:
	_empty(_column)
	tabs = {}
	for id: String in children_of(""):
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
	var tab := button(folders[id].name, parent, open_folder.bind(id))
	tab.theme_type_variation = "OrbTab"
	tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_picture(tab, folders[id].image, 28)
	_choose(tab, id in path)
	_lock(tab, folders[id].rule)
	tabs[id] = tab

func _show_content() -> void:
	_empty(_content)
	tiles = {}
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
	made.icon = MenuImages.texture(image)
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

func _picture(target: Button, image: String, side: float) -> void:
	target.icon = MenuImages.texture(image)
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
