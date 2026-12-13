extends CanvasLayer
# 0.0.9.10 (#60, 2e partie, décision de l'utilisateur du 12.12) : le cadeau de Brioche.
# Une fois par journée de jeu, si Brioche a assez confiance, une caresse lui fait offrir un cadeau : on choisit une sorte
# d'objet parmi tous ceux du jeu (ceux du catalogue du Créatif, en images, nom au survol) ; on en reçoit jusqu'à 50
# (world.gd receive_gift : ce qui tient dans l'inventaire, 3 de plus au sol au pire). Échap ou la croix : pas de cadeau
# cette fois (il reste prêt). Des images partout, le moins de texte possible.
signal picked(id: String)
signal closed

const Inventory = preload("res://scripts/inventory.gd")
const ItemIcons = preload("res://scripts/item_icons.gd")
const AnimalSpecies = preload("res://scripts/animal_species.gd")
const TILE := 58.0

var text_scale := 1.0
var panel: PanelContainer
var tiles: Array[Button] = []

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
	var title := Label.new()
	title.text = "Un cadeau de Brioche : une sorte d'objet, jusqu'à 50"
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
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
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
		button.pressed.connect(func() -> void: picked.emit(id))
		flow.add_child(button)
		tiles.append(button)

func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	visible = false

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()
