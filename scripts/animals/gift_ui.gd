extends CanvasLayer
# 0.0.9.10 (#60, 2e partie, décision de l'utilisateur du 12.12) : le cadeau de Brioche.
# Toutes les 12 heures réelles au plus (0.0.9.34 ; avant : une fois par journée de jeu), si Brioche a assez confiance, une caresse lui fait offrir un cadeau : on choisit une sorte
# d'objet parmi tous ceux du jeu (ceux du catalogue du Créatif, en images, nom au survol), puis combien (0.0.9.14 : 1 à 50) ;
# (world_animals.gd receive_gift : ce qui tient dans l'inventaire, 3 de plus au sol au pire). Échap ou la croix : pas de cadeau
# cette fois (il reste prêt). Des images partout, le moins de texte possible.
signal picked(id: String, amount: int)
signal closed

const Inventory = preload("res://scripts/items/inventory.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const AnimalSpecies = preload("res://scripts/animals/animal_species.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const TILE := 58.0

var text_scale := 1.0
var panel: PanelContainer
var tiles: Array[Button] = []
# 0.0.9.14 (#357) : le nombre choisi (1 à MAX).
const MAX := 50
const TITLE := "Un cadeau de Nekoshi : une sorte d'objet"
var title: Label
var choice_scroll: ScrollContainer
var amount_box: VBoxContainer
var chosen_picture: TextureRect
var amount_label: Label
var slider: HSlider
var less_button: Button
var more_button: Button
var chosen := ""
var amount := MAX

# Les objets proposés : tous ceux des onglets du Créatif (dans leur ordre), sans doublon.
static func offered() -> Array:
	var list := []
	for tab: Dictionary in Inventory.CATEGORIES:
		for id: String in tab.objets:
			if not list.has(id) and Inventory.ITEMS.has(id.get_slice(":", 0)):
				list.append(id)
	return list

func setup(scale: float) -> void:
	name = "CadeauBrioche"
	layer = 6
	text_scale = scale
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.05, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	panel = PanelContainer.new()
	panel.name = "Panneau"
	# 0.1.2.3 (#375) : les boutons bien visibles, comme dans la fabrication.
	panel.theme = UiTheme.game_theme()
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.1, 0.09, 0.14, 0.96)
	look.border_color = Color(1.0, 0.82, 0.38, 0.9)
	look.set_border_width_all(2)
	look.set_corner_radius_all(14)
	look.set_content_margin_all(14.0 * scale)
	panel.add_theme_stylebox_override("panel", look)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(640, 440) * scale
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(10 * scale))
	panel.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(10 * scale))
	column.add_child(head)
	var portrait := TextureRect.new()
	portrait.name = "Brioche"
	var path := str(AnimalSpecies.SPECIES.brioche.get("portrait", ""))
	if ResourceLoader.exists(path):
		portrait.texture = load(path)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(56, 56) * scale
	head.add_child(portrait)
	title = Label.new()
	title.text = TITLE
	title.add_theme_font_size_override("font_size", roundi(19 * scale))
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	var close_button := Button.new()
	close_button.name = "Fermer"
	close_button.text = "✕"
	close_button.tooltip_text = "Pas maintenant (Échap)"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(36, 36) * scale
	close_button.pressed.connect(func() -> void: closed.emit())
	head.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.name = "Choix"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	choice_scroll = scroll
	var flow := HFlowContainer.new()
	flow.name = "Objets"
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", roundi(6 * scale))
	flow.add_theme_constant_override("v_separation", roundi(6 * scale))
	scroll.add_child(flow)
	for id: String in offered():
		var value := Inventory.catalog_item(id)
		var button := Button.new()
		button.name = id.replace(":", "_")
		button.icon = ItemIcons.for_value(value)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.tooltip_text = Inventory.item_name(value)
		button.custom_minimum_size = Vector2(TILE, TILE) * scale
		button.focus_mode = Control.FOCUS_NONE
		button.set_meta("objet", id)
		button.pressed.connect(choose.bind(id))
		flow.add_child(button)
		tiles.append(button)
	_build_amount(column, scale)

# 0.0.9.14 (#357, demande de l'utilisateur) : après l'objet, combien (de 1 à MAX, MAX au départ) : − et + de part et
# d'autre de son image, le nombre dessous, une glissière pour aller vite ; ✔ pour le recevoir, ← pour changer d'objet.
func _build_amount(column: VBoxContainer, scale: float) -> void:
	amount_box = VBoxContainer.new()
	amount_box.name = "Combien"
	amount_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	amount_box.alignment = BoxContainer.ALIGNMENT_CENTER
	amount_box.add_theme_constant_override("separation", roundi(12 * scale))
	amount_box.visible = false
	column.add_child(amount_box)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", roundi(18 * scale))
	amount_box.add_child(row)
	less_button = _round_button("−", "Un de moins", scale)
	less_button.name = "Moins"
	less_button.pressed.connect(func() -> void: set_amount(amount - 1))
	row.add_child(less_button)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", roundi(4 * scale))
	row.add_child(middle)
	chosen_picture = TextureRect.new()
	chosen_picture.name = "Image"
	chosen_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chosen_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chosen_picture.custom_minimum_size = Vector2(TILE, TILE) * 2.0 * scale
	middle.add_child(chosen_picture)
	amount_label = Label.new()
	amount_label.name = "Nombre"
	amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount_label.add_theme_font_size_override("font_size", roundi(30 * scale))
	amount_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	middle.add_child(amount_label)
	more_button = _round_button("+", "Un de plus", scale)
	more_button.name = "Plus"
	more_button.pressed.connect(func() -> void: set_amount(amount + 1))
	row.add_child(more_button)
	slider = HSlider.new()
	slider.name = "Glissiere"
	slider.min_value = 1
	slider.max_value = MAX
	slider.step = 1
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(320, 24) * scale
	slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: set_amount(roundi(value)))
	amount_box.add_child(slider)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", roundi(24 * scale))
	amount_box.add_child(actions)
	var back := _round_button("←", "Choisir un autre objet", scale)
	back.name = "Retour"
	back.pressed.connect(show_items)
	actions.add_child(back)
	var accept := _round_button("✔", "Recevoir le cadeau (Entrée)", scale)
	accept.name = "Recevoir"
	accept.add_theme_color_override("font_color", Color(0.55, 1.0, 0.55))
	accept.pressed.connect(confirm)
	actions.add_child(accept)

func _round_button(text: String, tip: String, scale: float) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", roundi(26 * scale))
	button.custom_minimum_size = Vector2(56, 56) * scale
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button

# Un objet choisi : on passe au nombre (MAX au départ).
func choose(id: String) -> void:
	chosen = id
	var value := Inventory.catalog_item(id)
	chosen_picture.texture = ItemIcons.for_value(value)
	chosen_picture.tooltip_text = Inventory.item_name(value)
	choice_scroll.visible = false
	amount_box.visible = true
	title.text = "Combien ?"
	set_amount(MAX)

func set_amount(value: int) -> void:
	amount = clampi(value, 1, MAX)
	amount_label.text = str(amount)
	slider.set_value_no_signal(amount)
	less_button.disabled = amount <= 1
	more_button.disabled = amount >= MAX

func show_items() -> void:
	chosen = ""
	choice_scroll.visible = true
	amount_box.visible = false
	title.text = TITLE

func confirm() -> void:
	if not chosen.is_empty():
		picked.emit(chosen, amount)

func open() -> void:
	show_items()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	visible = false

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()
	elif not chosen.is_empty() and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		confirm()
	elif not chosen.is_empty() and event.keycode in [KEY_LEFT, KEY_MINUS, KEY_KP_SUBTRACT]:
		get_viewport().set_input_as_handled()
		set_amount(amount - 1)
	elif not chosen.is_empty() and event.keycode in [KEY_RIGHT, KEY_PLUS, KEY_KP_ADD, KEY_EQUAL]:
		get_viewport().set_input_as_handled()
		set_amount(amount + 1)
