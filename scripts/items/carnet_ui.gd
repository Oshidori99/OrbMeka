extends CanvasLayer
# 0.0.8.16 (#208, demande de l'utilisateur) : écran du Carnet de route (C ; Échap ou C pour fermer).
# 0.1.1.1 (#272, demande de l'utilisateur) : des onglets en haut (carnet.gd TABS) : Fabrication (d'abord), Commandes,
# Récupérer : chacun un arbre de gauche à droite depuis « Départ », des cases (image, deux ou trois mots dessous) reliées par
# des lignes ; et Animaux, une page à part (carnet_animaux.gd). Aspect propre à OrbMeka : bleu-violet, cases arrondies,
# lignes douces. Les cases faites : bord vert et ✓ ; celles qu'on ne peut pas encore faire
# (celle d'avant n'est pas faite) : plus pâles. Un clic sur une case : ses détails, à droite. On déplace la vue en glissant
# avec la souris (n'importe quel bouton), la molette rapproche ou éloigne. En bas : « Réinitialiser » (deux clics) et
# « Fermer ».
const Carnet = preload("res://scripts/items/carnet.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const AnimalsPage = preload("res://scripts/items/carnet_animaux.gd")

signal closed
# 0.0.8.72 : un son du carnet à jouer (une autre case choisie : la page qui tourne) : world.gd le joue.
signal sounded(sound: String)

const DONE_COLOR := Color(0.55, 0.9, 0.5)
const GOLD := Color(1.0, 0.86, 0.55)
const LINE_COLOR := Color(0.62, 0.55, 1.0, 0.65)
# Un trait qui passe derrière une case d'une autre suite. 0.1.2.3 (#422, demande de l'utilisateur) : presque la couleur du
# fond, on le devine à peine (avant : gris bien visible, 0,45).
const BEHIND_COLOR := Color(0.66, 0.66, 0.7, 0.1)
# Une case qu'on ne peut pas encore faire.
const LATER_ALPHA := 0.6
const TILE := 88.0
const SPACING := Vector2(130.0, 134.0)
# Assez grand pour lire les cases ; ce qui dépasse se voit en glissant.
const ZOOM_MIN := 0.62
const ZOOM_MAX := 1.4

var notebook: Carnet
var text_scale := 1.0
var root: Control
var view: Control
var plan: Control
var tab := "fabrication"
var tab_buttons := {}
var tree_page: HBoxContainer
var animals_page: AnimalsPage
# Donnés par le monde avant open() : souvenirs par espèce (animals.gd meetings), et si tous les animaux se voient (Créatif).
var meetings := {}
var creative := false
var tiles := {}
var marks := {}
var detail_title: Label
var detail_keys: Label
var detail_state: Label
var detail_text: Label
var detail_image: TextureRect
var reset_button: Button
var center_button: Button
var chosen := "depart"
var zoom := 1.0
var _confirming := false
var _dragging := false
var _origin := Vector2.ZERO

func setup(book: Carnet, scale: float) -> void:
	notebook = book
	text_scale = scale
	name = "CarnetDeRoute"
	# Au-dessus de tout le jeu (textes F1, F3…), sous le message « qualité conseillée » (30).
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var veil := ColorRect.new()
	veil.color = Color(0.05, 0.04, 0.1, 0.62)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(veil)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, roundi(30 * text_scale))
	root.add_child(margin)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0.12, 0.1, 0.23, 0.96), Color(0.62, 0.55, 1.0, 0.5), 14, 16))
	margin.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", roundi(10 * text_scale))
	panel.add_child(page)
	var header := HFlowContainer.new()
	header.add_theme_constant_override("h_separation", roundi(10 * text_scale))
	header.add_theme_constant_override("v_separation", roundi(6 * text_scale))
	header.theme = UiTheme.game_theme(roundf(8 * text_scale), 10)
	page.add_child(header)
	var title := _label("Carnet de route", 28, GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size.x = roundf(14 * text_scale)
	header.add_child(gap)
	for entry: Dictionary in Carnet.TABS:
		var button := _button(entry.nom, header, choose_tab.bind(entry.id))
		button.name = "Onglet_" + entry.id
		button.toggle_mode = true
		button.icon = picture(entry.image)
		button.expand_icon = true
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.add_theme_constant_override("icon_max_width", roundi(34 * text_scale))
		button.custom_minimum_size = Vector2(150, 46) * text_scale
		tab_buttons[entry.id] = button
	# Petite fenêtre ou grand texte : le titre laisse sa place aux onglets.
	header.resized.connect(func() -> void:
		var wide := title.get_combined_minimum_size().x + gap.custom_minimum_size.x
		for button: Button in tab_buttons.values():
			wide += button.get_combined_minimum_size().x
		wide += 10.0 * text_scale * (tab_buttons.size() + 1)
		title.visible = wide <= header.size.x
		gap.visible = title.visible)
	var body := HBoxContainer.new()
	tree_page = body
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", roundi(14 * text_scale))
	page.add_child(body)
	_build_view(body)
	_build_details(body)
	animals_page = AnimalsPage.new()
	animals_page.setup(text_scale)
	animals_page.turned.connect(func() -> void: sounded.emit("carnet_page"))
	animals_page.visible = false
	page.add_child(animals_page)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", roundi(12 * text_scale))
	footer.theme = UiTheme.game_theme()
	page.add_child(footer)
	reset_button = _button("Réinitialiser", footer, _on_reset)
	reset_button.tooltip_text = "Tout décocher pour recommencer"
	# 0.0.8.36 (demande de l'utilisateur), 0.1.1.1 : « Revenir au début » : le Départ en haut à gauche.
	center_button = _button("Revenir au début", footer, back_to_start)
	center_button.tooltip_text = "Glisser : déplacer la vue ; molette : rapprocher"
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(space)
	_button("Fermer (Échap ou C)", footer, func(): closed.emit())
	# 0.0.9.54 (optimisation) : caché, il ne se refait plus à chaque case cochée en jeu (5 à 9 ms) ; open() le refait.
	notebook.changed.connect(func(_id):
		if visible:
			refresh())
	_style_tabs()
	visible = false

func _style_tabs() -> void:
	for id: String in tab_buttons:
		tab_buttons[id].set_pressed_no_signal(id == tab)

# Un autre onglet : son arbre depuis le début, ou la page des animaux.
func choose_tab(id: String) -> void:
	if id == tab or not tab_buttons.has(id):
		# Recliquer sur l'onglet ouvert : il reste choisi.
		_style_tabs()
		return
	tab = id
	if visible:
		sounded.emit("carnet_page")
	_style_tabs()
	var animals := tab == Carnet.ANIMALS_TAB
	tree_page.visible = not animals
	animals_page.visible = animals
	reset_button.visible = not animals
	center_button.visible = not animals
	chosen = "depart"
	refresh()
	if not animals:
		fit()
		fit.call_deferred()

# Les cases de l'onglet montré (« Départ » est dans les trois).
func shown_nodes() -> Array:
	return Carnet.NODES.filter(func(entry: Dictionary) -> bool: return entry.onglet == tab or entry.id == "depart")

func _box(color: Color, border: Color, radius: int, padding: float, width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(roundf(padding * text_scale))
	return style

func _label(text: String, size: int, color := Color(0.95, 0.95, 0.92)) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", roundi(size * text_scale))
	made.add_theme_color_override("font_color", color)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made

func _button(text: String, parent: Node, pressed: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.add_theme_font_size_override("font_size", roundi(15 * text_scale))
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(pressed)
	parent.add_child(made)
	return made

static func picture(image: String) -> Texture2D:
	var parts := image.split(":")
	if parts.size() != 2:
		return null
	return MenuImages.texture(parts[1]) if parts[0] == "menu" else ItemIcons.texture(parts[1])

# Centre d'une case dans le plan (le Départ en (0, 0)).
func center_of(id: String) -> Vector2:
	return Carnet.place_of(Carnet.node(id)) * SPACING * text_scale

func _build_view(body: HBoxContainer) -> void:
	view = Panel.new()
	view.add_theme_stylebox_override("panel", _box(Color(0.09, 0.075, 0.18, 0.9), Color(0.62, 0.55, 1.0, 0.25), 12, 0, 1))
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_stretch_ratio = 3.2
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_on_view_input)
	view.resized.connect(fit)
	body.add_child(view)
	plan = Control.new()
	plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plan.draw.connect(_draw_lines)
	plan.theme = UiTheme.game_theme(roundf(6 * text_scale), 14)
	view.add_child(plan)
	for entry: Dictionary in Carnet.NODES:
		var tile := Button.new()
		tile.name = "Case_" + entry.id
		tile.toggle_mode = true
		tile.focus_mode = Control.FOCUS_NONE
		tile.text = entry.nom
		tile.icon = picture(entry.image)
		tile.expand_icon = true
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# Un mot long (Fabrication, Ronronnelle) : un peu plus petit, jamais coupé.
		var long_word := Array((entry.nom as String).split(" ")).any(func(word: String) -> bool: return word.length() > 10)
		tile.add_theme_font_size_override("font_size", roundi(int(entry.get("petit", 12 if long_word else 14)) * text_scale))
		# Toutes les cases de la même taille (le nom passe à la ligne s'il le faut).
		tile.clip_text = true
		tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tile.custom_minimum_size = Vector2(TILE, TILE + 18.0) * text_scale
		tile.add_theme_constant_override("icon_max_width", roundi(TILE * 0.62 * text_scale))
		tile.size = Vector2(TILE, TILE + 18.0) * text_scale
		tile.position = center_of(entry.id) - tile.size * 0.5
		tile.tooltip_text = "%s · %s" % [entry.nom, entry.touches]
		tile.pressed.connect(choose.bind(entry.id))
		plan.add_child(tile)
		tiles[entry.id] = tile
		var mark := _label("✓", 18, DONE_COLOR)
		mark.autowrap_mode = TextServer.AUTOWRAP_OFF
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.position = Vector2(tile.size.x - 22.0 * text_scale, 0.0)
		tile.add_child(mark)
		marks[entry.id] = mark

# Un trait vert une fois ses deux cases faites ; celui d'une case « plus_bas » reste gris.
func line_color(entry: Dictionary, from: String) -> Color:
	if entry.has("plus_bas"):
		return BEHIND_COLOR
	return Color(DONE_COLOR.r, DONE_COLOR.g, DONE_COLOR.b, 0.8) if notebook.is_done(entry.id) and notebook.is_done(from) else LINE_COLOR

# Lignes entre chaque case et celle d'avant (à droite, ou juste dessous) ; vertes une fois les deux faites,
# dessinées après les autres.
func _draw_lines() -> void:
	var nodes := shown_nodes()
	nodes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return not notebook.is_done(a.id) and notebook.is_done(b.id))
	for entry: Dictionary in nodes:
		if str(entry.get("parent", "")).is_empty() or entry.has("plus_bas"):
			continue
		# De bord à bord (une case pâle laisserait voir la ligne sous elle) : à droite, ou dessous.
		var edge := Vector2(0.0, TILE + 18.0) if Carnet.is_below(entry) else Vector2(TILE, 0.0)
		var from := center_of(Carnet.line_from(entry).id) + edge * 0.5 * text_scale
		var to := center_of(entry.id) - edge * 0.5 * text_scale
		var color := line_color(entry, Carnet.line_from(entry).id)
		plan.draw_line(from, to, color, 4.0 * text_scale, true)
		if not Carnet.has_extra_line(entry):
			continue
		# La vraie case d'avant est ailleurs (Archet à feu → Allumer le feu) : un trait de plus, droit sur la même ligne, sinon il tourne juste avant la case.
		var side := Vector2(TILE * 0.5 * text_scale, 0.0)
		var first := center_of(entry.apres) + side
		var last := center_of(entry.id) - side
		var turn := center_of(entry.id).x - SPACING.x * 0.5 * text_scale
		color = line_color(entry, entry.apres)
		plan.draw_polyline(PackedVector2Array([first, Vector2(turn, first.y), Vector2(turn, last.y), last]), color, 4.0 * text_scale, true)
	# 0.1.1.2 (#418) : vers une case « plus_bas » (Gourdin) : toujours gris, même fait : rien à voir avec la case devant lui.
	for entry: Dictionary in nodes.filter(func(other: Dictionary) -> bool: return other.has("plus_bas")):
		for piece: PackedVector2Array in pieces_behind(entry):
			plan.draw_line(piece[0], piece[1], line_color(entry, Carnet.line_from(entry).id), 4.0 * text_scale, true)

# Le trait d'une case mise « plus_bas » : tout droit depuis la case au-dessus, derrière celles d'une autre suite (Gourdin,
# derrière Sac en filet). Seulement ses morceaux entre les cases : une case pâle le laisserait voir à travers elle.
func pieces_behind(entry: Dictionary) -> Array[PackedVector2Array]:
	var half := (TILE + 18.0) * 0.5 * text_scale
	var first := center_of(Carnet.line_from(entry).id)
	var last := center_of(entry.id)
	var between := []
	for other: Dictionary in shown_nodes():
		var at := center_of(other.id)
		if is_equal_approx(at.x, last.x) and at.y > first.y + 1.0 and at.y < last.y - 1.0:
			between.append(at.y)
	between.sort()
	var pieces: Array[PackedVector2Array] = []
	var from := first.y + half
	for y: float in between + [last.y]:
		pieces.append(PackedVector2Array([Vector2(last.x, from), Vector2(last.x, y - half)]))
		from = y + half
	return pieces

func _build_details(body: HBoxContainer) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.17, 0.14, 0.32, 0.9), Color(0.62, 0.55, 1.0, 0.0), 10, 16, 0))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	card.custom_minimum_size.x = roundf(270 * text_scale)
	body.add_child(card)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", roundi(8 * text_scale))
	card.add_child(inside)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", roundi(12 * text_scale))
	inside.add_child(top)
	detail_image = TextureRect.new()
	detail_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	detail_image.custom_minimum_size = Vector2.ONE * roundf(84 * text_scale)
	top.add_child(detail_image)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	detail_title = _label("", 22, GOLD)
	names.add_child(detail_title)
	detail_keys = _label("", 15, Color(0.75, 0.85, 1.0))
	names.add_child(detail_keys)
	detail_state = _label("", 14, DONE_COLOR)
	inside.add_child(detail_state)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inside.add_child(scroll)
	detail_text = _label("", 14)
	detail_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(detail_text)

# Une case choisie : ses détails à droite.
func choose(id: String) -> void:
	var entry := Carnet.node(id)
	if entry.is_empty():
		return
	if visible and id != chosen:
		sounded.emit("carnet_page")
	chosen = id
	detail_title.text = entry.nom
	detail_keys.text = entry.touches
	detail_text.text = entry.details
	detail_image.texture = picture(entry.image)
	if notebook.is_done(id):
		detail_state.text = "✓ Fait" if id != "depart" else "Le début de tout"
		detail_state.add_theme_color_override("font_color", DONE_COLOR)
	elif notebook.is_open(id):
		detail_state.text = "Au choix" if entry.has("au_choix") else "À faire maintenant"
		detail_state.add_theme_color_override("font_color", GOLD)
	else:
		detail_state.text = "Plus tard : d'abord « %s »" % Carnet.name_of(Carnet.before(entry))
		detail_state.add_theme_color_override("font_color", Color(0.75, 0.72, 0.85))
	_style_tiles()

func _style_tiles() -> void:
	for tile: Button in tiles.values():
		tile.visible = false
	for entry: Dictionary in shown_nodes():
		var tile: Button = tiles[entry.id]
		tile.visible = true
		var finished := notebook.is_done(entry.id)
		# 0.1.2.3 (#375) : la règle commune des boutons ; une case faite : son bord et son nom en vert, sauf si elle est choisie.
		tile.set_pressed_no_signal(entry.id == chosen)
		for state in ["normal", "hover"]:
			if finished:
				tile.add_theme_stylebox_override(state, UiTheme.game_box(state, roundf(6 * text_scale), 14, DONE_COLOR))
			else:
				tile.remove_theme_stylebox_override(state)
		tile.add_theme_color_override("font_color", DONE_COLOR if finished and entry.id != "depart" else Color(0.95, 0.95, 0.92))
		# Pas encore possible : plus pâle, mais lisible ; la case choisie jamais, on doit la retrouver d'un coup d'œil.
		tile.modulate = Color.WHITE if entry.id == chosen or finished or notebook.is_open(entry.id) else Color(1.0, 1.0, 1.0, LATER_ALPHA)
		marks[entry.id].visible = finished and entry.id != "depart"
	plan.queue_redraw()

func refresh() -> void:
	if tab == Carnet.ANIMALS_TAB:
		animals_page.refresh(meetings, creative)
	else:
		choose(chosen)

# Tout l'arbre dans la vue (pas plus grand que 100 %) ; trop grand même au plus petit zoom : le début, en haut à gauche.
func fit() -> void:
	if view == null or view.size.x <= 0.0:
		return
	var high := Vector2.ZERO
	for entry: Dictionary in shown_nodes():
		high = high.max(center_of(entry.id))
	var span := high + Vector2(TILE * 1.3, TILE * 1.5) * text_scale
	zoom = clampf(minf(view.size.x / span.x, view.size.y / span.y), ZOOM_MIN, 1.0)
	plan.scale = Vector2.ONE * zoom
	plan.position = ((view.size - span * zoom) * 0.5).max(Vector2.ZERO) + Vector2(TILE * 0.65, TILE * 0.75) * text_scale * zoom

func back_to_start() -> void:
	fit()
	choose("depart")

func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			zoom_at(event.position, 1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12)
			view.accept_event()
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = event.pressed
			_origin = event.position
	elif event is InputEventMouseMotion and _dragging:
		plan.position += event.position - _origin
		_origin = event.position

# Rapprocher (factor > 1) ou éloigner, autour d'un point de la vue.
func zoom_at(point: Vector2, factor: float) -> void:
	var new_zoom := clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	var anchor := (point - plan.position) / zoom
	zoom = new_zoom
	plan.scale = Vector2.ONE * zoom
	plan.position = point - anchor * zoom

func _on_reset() -> void:
	if not _confirming:
		_confirming = true
		reset_button.text = "Vraiment tout recommencer ? (cliquer encore)"
		return
	_confirming = false
	reset_button.text = "Réinitialiser"
	notebook.reset()

func open() -> void:
	# 0.1.2.5 (#433) : en Créatif, la tête de sa branche est faite.
	if creative:
		notebook.mark(Carnet.CREATIVE_HEAD)
	_confirming = false
	_dragging = false
	reset_button.text = "Réinitialiser"
	visible = true
	refresh()
	fit.call_deferred()

# 0.0.8.99 (optimisation S4 : 61 ms à la première ouverture sur un PC rapide, 71 à 106 ms sur un PC bon marché) : montré
# presque invisible quelques images derrière l'écran de chargement (world_items.gd _step_ui_prewarm) : la première ouverture est
# aussi rapide que les suivantes.
func prewarm(on: bool) -> void:
	if on:
		refresh()
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).modulate.a = 0.004 if on else 1.0
	visible = on
	if on:
		fit()

func close() -> void:
	visible = false

func is_open() -> bool:
	return visible
