extends CanvasLayer
# 0.0.8.5 (#211, demandes de l'utilisateur) : écran de fabrication, ouvert avec O + F (Contrôles, modifiable). Le monde est
# figé derrière (dernière image, floutée ; la 3D du monde n'est plus dessinée : léger, aussi sur le Web). À gauche : les
# actions (Tresser, Tailler ; Fendre, Assembler, Ficeler grisées : « bientôt »), puis les objets possibles : un clic les
# met dans une main. À droite, une petite scène à part : les deux mains et ce qu'elles tiennent. Tresser : clic gauche
# maintenu dans la scène (anneau) ; Tailler : un clic par coup (0.0.8.75 : la main droite frappe, des éclats sautent, la pierre
# change de forme). Règles : crafting_rules.gd. Échap ou O + F : fermer.
signal closed

const Rules = preload("res://scripts/items/crafting_rules.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const FirstPersonHand = preload("res://scripts/player/first_person_hand.gd")
const FrozenShot = preload("res://scripts/menus/frozen_shot.gd")
const Fire = preload("res://scripts/items/fire.gd")
const StoneHeads = preload("res://scripts/items/stone_heads.gd")
const ProgressRing = preload("res://scripts/items/progress_ring.gd")
const InventoryUI = preload("res://scripts/items/inventory_ui.gd")
const Fibers = preload("res://scripts/items/fibers.gd")
const CraftingIcons = preload("res://scripts/items/crafting_icons.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const ObjectDetector = preload("res://scripts/items/object_detector.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const SLOT := 46.0
const PANEL_WIDTH := 380.0
const PANEL_MARGIN := 14.0
const HAND_LEFT := Vector3(-0.14, -0.2, -0.42)
const HAND_RIGHT := Vector3(0.14, -0.2, -0.42)

var world: Node
var inventory: Inventory
var text_scale := 1.0
var root: Control
var background: TextureRect
var panel: PanelContainer
var action_buttons := {}
var action_name: Label
var choice_box: VBoxContainer
var status: Label
var view: SubViewport
var view_box: SubViewportContainer
var camera: Camera3D
var hands: Array = []
var ring: Control
var shaped: MeshInstance3D
var chips: Array = []
# Les cases habituelles (mains et poches ; Créatif : la barre), sous la scène, à jour en direct.
var slot_row: HBoxContainer
var slot_gap: Control
var slots: Array = []

var action := ""
var head := "hache"
var picks := {}
var hold_time := 0.0
var holding := false
var hits := 0
# 0.0.8.75 (demandes de l'utilisateur) : ce qu'on fabrique vient de la main gauche et s'y voit toujours : l'objet qu'on
# vient de fabriquer reste montré dans la main gauche (made_shown) jusqu'au choix suivant. Chaque geste annonce ses
# moments (gesture_impact : le percuteur touche, l'éclat s'enfonce, un tour est serré, un nœud est tiré… ; les sons s'y
# caleront) ; impacts : leur nombre depuis l'ouverture.
signal gesture_impact(action: String)
var made_shown := {}
var impacts := 0
var _motion: Tween

func _impact() -> void:
	impacts += 1
	gesture_impact.emit(action)

# 0.0.9.26 (#382, l'utilisateur : « des bruits de garage ») : ficeler, relier, nouer et la pelote : une fine ficelle
# qu'on noue (« ficelle »), plus les grosses cordes (« serrer_lien »).
# 0.0.8.76 : le son de chaque moment, selon l'action (cracking : décortiquer, la coque sous le caillou) et son volume.
const IMPACT_SOUNDS := {"tailler": ["tailler", 0.0], "fendre": ["fendre", 0.0], "ecorcer": ["ecorcer", -2.0],
	"ficeler": ["ficelle", -2.0], "relier": ["ficelle", -2.0], "nouer": ["ficelle", -2.0],
	"tresser": ["tresser", -4.0], "detresser": ["tresser", -4.0], "assembler": ["assembler", 0.0], "torche": ["assembler", 0.0],
	"archet": ["assembler", 0.0], "pelote": ["ficelle", -2.0], "balle_fibres": ["ficelle", -2.0], "feu": ["assembler", 0.0], "defaire": ["assembler", -2.0],
	"epieu": ["ecorcer", -1.0], "gourdin": ["ecorcer", -1.0]}

static func impact_sound(name: String, cracking: bool = false) -> Array:
	if name == "ecorcer" and cracking:
		return ["casser_coque", 0.0]
	return IMPACT_SOUNDS.get(name, [])

# Vrai : l'action en cours décortique (un caillou dans la main droite casse une coque).
func cracking() -> bool:
	return action == "ecorcer" and _roles().has("casse")

# Vrai quand un geste en boucle (phase en tours) vient de passer son moment « at » (0 à 1 dans le tour).
static func beat(before: float, now: float, at: float) -> bool:
	return floori(before - at) != floori(now - at)

# L'objet fabriqué : montré dans la main gauche, qui le lève un peu pour le présenter.
func _made(value: Dictionary) -> void:
	made_shown = Inventory.flat(value.objet, value.pile[0]) if value.has("pile") and not (value.pile as Array).is_empty() else value
	_show_hands()
	if hands.size() < 2 or not is_inside_tree():
		return
	var lift := create_tween()
	lift.tween_property(hands[0], "position", hands[0].rest + Vector3(0.02, 0.03, 0.03), 0.16).set_ease(Tween.EASE_OUT)
	lift.tween_property(hands[0], "position", hands[0].rest, 0.3).set_ease(Tween.EASE_IN_OUT)

# Un geste court de la main droite vers ce que tient la main gauche (assembler, torche, archet, feu, défaire) : elle y
# va, le moment est annoncé quand elle touche, puis elle revient.
func _finish_motion(pose: String = "pince") -> void:
	if hands.size() < 2 or not is_inside_tree():
		_impact()
		return
	hands[1]._go_pose(pose, 1.0)
	hands[1]._gesture_left = 0.45
	hands[0]._go_pose("prise", 0.9)
	hands[0]._gesture_left = 0.45
	if _motion != null:
		_motion.kill()
	_motion = create_tween()
	_motion.tween_property(hands[1], "position", hands[0].rest + Vector3(0.09, 0.07, 0.0), 0.14).set_ease(Tween.EASE_IN)
	_motion.tween_callback(_impact)
	_motion.tween_property(hands[1], "position", hands[0].rest + Vector3(0.11, 0.05, 0.0), 0.06)
	_motion.tween_property(hands[1], "position", hands[1].rest, 0.22).set_ease(Tween.EASE_IN_OUT)

func setup(world_node: Node, inventory_ref: Inventory, skin: String, stone_look: Callable, scale: float) -> void:
	world = world_node
	inventory = inventory_ref
	text_scale = scale
	name = "Fabrication"
	layer = 4
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 0.1.2.3 (#375) : tous les boutons de l'écran : bien visibles, celui qu'on a choisi d'un coup d'œil.
	root.theme = UiTheme.game_theme()
	add_child(root)
	background = TextureRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 0.0.8.11 (rapport Web : flou en gros pixels) : image lissée en l'agrandissant.
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(background)
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.05, 0.08, 0.45)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	root.add_child(row)
	_build_panel(row)
	_build_scene(row, skin, stone_look)
	inventory.changed.connect(_on_inventory_changed)
	visible = false

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.set_content_margin_all(roundf(12 * text_scale))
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
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(pressed)
	parent.add_child(made)
	return made

func _build_panel(row: HBoxContainer) -> void:
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH * text_scale, 0)
	# 0.0.8.9 (demande de l'utilisateur) : bleu-violet, comme l'inventaire.
	panel.add_theme_stylebox_override("panel", _style(Color(0.13, 0.1, 0.25, 0.9)))
	# 0.0.8.11 (rapport Web : panneau collé au bord de l'écran, titre sans marge) : un peu d'air autour.
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, roundi(PANEL_MARGIN * text_scale))
	row.add_child(margin)
	margin.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(8 * text_scale))
	scroll.add_child(box)
	box.add_child(_label("Fabrication", 24, Color(1.0, 0.86, 0.55)))
	box.add_child(_label("Action", 15, Color(0.6, 0.85, 0.82)))
	# 0.0.8.8 (demande de l'utilisateur) : les actions en images (crafting_icons.gd), leur nom au survol et dessous.
	# 0.0.8.40 : 10 actions : sur plusieurs lignes.
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", roundi(6 * text_scale))
	actions.add_theme_constant_override("v_separation", roundi(6 * text_scale))
	box.add_child(actions)
	# 0.0.8.86 : 11 boutons (épieu, gourdin, torche et archet : choix de Tailler et Assembler).
	for each in Rules.SHOWN_ACTIONS:
		# 0.0.8.21 : 6 actions (Nouer) : images un peu plus petites (avant 78), pour que le panneau garde sa largeur et ne
		# pousse pas la barre (elle reste à la place de celle du jeu).
		var button := CraftingIcons.new(each, roundf(66 * text_scale))
		button.tooltip_text = Rules.ACTION_NAMES[each] + ("" if Rules.is_ready(each) else " (bientôt)")
		button.disabled = not Rules.is_ready(each)
		# 0.0.9.9 (#335) : le choix est retenu (détecteur d'objets, O + D).
		button.pressed.connect(func(): choose_action(each); _remember())
		actions.add_child(button)
		action_buttons[each] = button
	action_name = _label("", 17, Color(1.0, 0.95, 0.8))
	box.add_child(action_name)
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", roundi(5 * text_scale))
	box.add_child(choice_box)
	status = _label("", 15, Color(1.0, 0.95, 0.75))
	box.add_child(status)
	_button("Fermer (Échap)", box, func(): closed.emit())

func _build_scene(row: HBoxContainer, skin: String, stone_look: Callable) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	view_box = SubViewportContainer.new()
	view_box.stretch = true
	view_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view_box.mouse_filter = Control.MOUSE_FILTER_STOP
	view_box.gui_input.connect(_scene_input)
	column.add_child(view_box)
	# 0.0.8.12 (rapport Web 0.0.8.11 : barre décalée par rapport à la barre du jeu) : mêmes cases et même place que la barre
	# du jeu (inventory_ui.gd, en bas au centre de l'écran) ; la scène s'arrête au-dessus (bottom) ; poussée à droite
	# seulement si elle toucherait le panneau (place_slot_row).
	slot_row = HBoxContainer.new()
	slot_row.name = "BarreFabrication"
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", InventoryUI.GAP + 4)
	slot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_row.anchor_left = 0.5
	slot_row.anchor_right = 0.5
	slot_row.anchor_top = 1.0
	slot_row.anchor_bottom = 1.0
	slot_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	slot_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	slot_row.offset_bottom = -6
	root.add_child(slot_row)
	slot_row.resized.connect(place_slot_row)
	var bottom := Control.new()
	bottom.custom_minimum_size = Vector2(0, _slot_side() + roundi(10 * text_scale) + 16.0)
	column.add_child(bottom)
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view_box.add_child(view)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	environment.ambient_light_energy = 0.7
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	view.add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0.0)
	sun.light_energy = 1.1
	view.add_child(sun)
	camera = Camera3D.new()
	camera.fov = 55.0
	camera.current = true
	view.add_child(camera)
	for left in [true, false]:
		var hand := FirstPersonHand.new()
		hand.setup(skin, stone_look, left)
		hand.rest = HAND_LEFT if left else HAND_RIGHT
		hand.position = hand.rest
		camera.add_child(hand)
		hands.append(hand)
	ring = ProgressRing.new()
	root.add_child(ring)

# --- Ouvrir, fermer ---

func open() -> void:
	visible = true
	root.modulate = Color.WHITE
	# L'image du fond : celle d'après l'interface du jeu cachée (world.open_crafting), sans cet écran.
	# 0.0.8.11 (rapport Web : barre d'objets en double, l'ancienne floutée dans le fond) : deux images plus tard (sur le Web,
	# l'image lue est celle d'avant la dernière).
	root.visible = false
	for wait in range(BACKGROUND_WAIT_FRAMES):
		await get_tree().process_frame
		if not visible:
			return
	# 0.0.9.20 (#327, S5) : la photo floutée faite dans la carte graphique (frozen_shot.gd), plus relue par le processeur.
	FrozenShot.drop(background.texture)
	background.texture = FrozenShot.take(self, get_viewport().get_texture(), 8)
	get_viewport().disable_3d = true
	root.visible = true
	choose_action(action if not action.is_empty() else "tresser")
	refresh_slots()
	place_slot_row.call_deferred()

const BACKGROUND_WAIT_FRAMES := 2
# 0.0.8.11 (rapport Web : flou en gros pixels) : réduite peu à peu (moitié par moitié, chaque point mêlé à ses voisins) au
# huitième, puis agrandie en douceur au quart (courbes) ; affichée lissée (filtre linéaire).
static func soft_blur(shot: Image) -> Image:
	var target := Vector2i(maxi(shot.get_width() / 8, 8), maxi(shot.get_height() / 8, 8))
	while shot.get_width() / 2 >= target.x and shot.get_height() / 2 >= target.y:
		shot.resize(shot.get_width() / 2, shot.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	shot.resize(target.x, target.y, Image.INTERPOLATE_BILINEAR)
	shot.resize(target.x * 2, target.y * 2, Image.INTERPOLATE_CUBIC)
	return shot

# 0.0.8.11 (rapport Web : 196 ms à la première ouverture) : dessiné une fois derrière l'écran de chargement, presque
# transparent (world._step_ui_prewarm) : les mains, les images et les textes sont prêts à la première ouverture.
func prewarm(on: bool) -> void:
	if on:
		choose_action(action if not action.is_empty() else "tresser")
		refresh_slots()
	root.modulate = Color(1.0, 1.0, 1.0, 0.004) if on else Color.WHITE
	root.visible = true
	visible = on

func close() -> void:
	visible = false
	get_viewport().disable_3d = false
	FrozenShot.drop(background.texture)
	background.texture = null
	holding = false
	hold_time = 0.0
	ring.progress = 0.0

func is_open() -> bool:
	return visible

# --- Choix ---

func choose_action(next: String) -> void:
	if not Rules.is_ready(next):
		return
	action = next
	picks = {}
	made_shown = {}
	hits = 0
	hold_time = 0.0
	for each in action_buttons:
		action_buttons[each].set_pressed_no_signal(each == Rules.group_of(action))
	if is_instance_valid(action_name):
		action_name.text = Rules.ACTION_NAMES.get(Rules.group_of(action), "")
	refresh()

func pick(role: String, choice: Dictionary) -> void:
	# 0.0.8.8 (demande de l'utilisateur) : en Survie, l'objet choisi va vraiment dans la case de sa main (case 1 : main
	# gauche, case 2 : main droite) ; ce qu'elle tenait va à sa place, dans une poche libre, ou au sol.
	var roles: Array = _roles()
	var hand := roles.find(role)
	if inventory.mode == Inventory.SURVIVAL and hand >= 0 and hand < Inventory.HANDS.size() and roles.size() == 2:
		choice = _to_hand(choice, Inventory.HANDS[hand])
		for other in roles:
			if other != role and picks.has(other):
				picks[other] = _relocate(other, picks[other])
				if picks[other].is_empty():
					picks.erase(other)
	if choice.is_empty():
		refresh()
		return
	picks[role] = choice
	made_shown = {}
	if role == "pierre":
		hits = 0
	# 0.0.8.65 : l'outil choisi pour l'autre main ne convient plus (un éclat pour une noisette, un caillou pour du bois).
	if action == "ecorcer" and role == "bois":
		picks.erase("casse" if Rules.peel_tool_role(choice.value) == "eclat" else "eclat")
	refresh()

# Ce qui est tombé pendant la fabrication (« » : rien), dit par world_items.gd (close_crafting).
var fallen_text := ""

# Met un objet choisi (une unité précise) dans la case d'une main ; rend le choix à sa nouvelle place.
func _to_hand(choice: Dictionary, slot: int) -> Dictionary:
	if choice.get("creative", false) or choice.get("area", "") == "" or int(choice.get("unit", -1)) < 0:
		return choice
	var there := inventory.item("bar", slot)
	if choice.area == "bar" and choice.index == slot and Inventory.count(there) == 1:
		return choice
	if not Rules.still_there(inventory, choice):
		return {}
	var from_area: String = choice.area
	var from_index: int = choice.index
	var value := inventory.take_unit(from_area, from_index, choice.unit)
	# 0.0.8.64 (signalé par l'utilisateur : 13 ficelles tombées au sol sans message) : la main tient déjà la même sorte
	# d'objet et il y tient encore : rien ne bouge.
	if Inventory.same_kind(inventory.item("bar", slot), Inventory.single(value)) and inventory.fit_count("bar", slot, Inventory.single(value)) > 0:
		inventory._merge_into("bar", slot, Inventory.single(value))
		inventory.changed.emit()
		return {"label": choice.label, "value": choice.value, "area": "bar", "index": slot, "unit": Inventory.count(inventory.item("bar", slot)) - 1}
	var moved := {}
	if not inventory.item("bar", slot).is_empty():
		moved = inventory.remove("bar", slot, true)
	var rest := inventory._merge_into("bar", slot, Inventory.single(value))
	if not rest.is_empty():
		# Trop lourd pour une main : tout revient comme avant.
		inventory._merge_into("bar", slot, moved)
		inventory._merge_into(from_area, from_index, rest)
		status.text = "Trop lourd pour une main."
		return _relocate("", choice)
	if not moved.is_empty():
		var kept := inventory._merge_into(from_area, from_index, moved)
		if not kept.is_empty():
			var placed := inventory.add(kept)
			if world.has_method("_drop_units"):
				world._drop_units(kept, placed)
			# 0.0.8.64 : ce qui ne trouve pas de place tombe à vos pieds, et on le dit.
			var fallen: int = Inventory.count(kept) - placed
			if fallen > 0:
				var text := "Pas de place, au sol à vos pieds : %s." % (("%d %s" % [fallen, Inventory.plural_name(kept)]) if fallen > 1 else Inventory.item_name(kept).to_lower())
				status.text = text
				# 0.0.9.58 (la tête de hache tombait sans qu'on le voie) : redit en fermant la fabrication.
				fallen_text = text
	inventory.changed.emit()
	return {"label": choice.label, "value": choice.value, "area": "bar", "index": slot, "unit": 0}

# Retrouve un objet choisi qui a pu changer de place (même objet, même rôle).
func _relocate(role: String, choice: Dictionary) -> Dictionary:
	# Un choix « × n » (fibres, ficelles, cordelettes : area vide) n'a pas de place précise : vérifié en finissant.
	if choice.get("creative", false) or str(choice.get("area", "")).is_empty() or Rules.still_there(inventory, choice):
		return choice
	var list := _list(role) if not role.is_empty() else []
	for other in list:
		if other.value == choice.value:
			return other
	return {}

func _toggle_optional(role: String, choice: Dictionary) -> void:
	if _same(choice, picks.get(role, {})):
		picks.erase(role)
	else:
		picks[role] = choice
	refresh()

# 0.0.8.86 (demande de l'utilisateur) : Tailler et Assembler : d'abord ce qu'on fait, chaque choix avec son image sous
# son nom (avant : épieu, gourdin, torche, archet étaient des boutons à part ; la forme taillée venait en bas).
var group_buttons := {}

func _choice_picture(id: String) -> Texture2D:
	match id:
		"ficelle":
			return ItemIcons.texture("ficelle_lin")
		"eclat":
			return ItemIcons.texture("eclat_silex")
		"hache":
			return ItemIcons.texture("tete_hache")
		"pioche":
			return ItemIcons.texture("tete_pioche")
		"outil":
			return ItemIcons.texture("hache_pierre")
	return MenuImages.texture(id)

func _add_group_choices() -> void:
	group_buttons = {}
	var group := Rules.group_of(action)
	if not Rules.GROUP_CHOICES.has(group):
		return
	choice_box.add_child(_label("Quoi", 15, Color(0.6, 0.85, 0.82)))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", roundi(5 * text_scale))
	row.add_theme_constant_override("v_separation", roundi(5 * text_scale))
	choice_box.add_child(row)
	for each: Array in Rules.GROUP_CHOICES[group]:
		var button := Button.new()
		button.text = Rules.CHOICE_NAMES[each[0]]
		button.icon = _choice_picture(each[0])
		button.expand_icon = true
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = Vector2(66, 82) * text_scale
		button.add_theme_font_size_override("font_size", roundi(12 * text_scale))
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.set_pressed_no_signal(action == each[1] and (each[2] == "" or each[2] == head))
		button.pressed.connect(func(): choose_in_group(each[1], each[2]); _remember())
		row.add_child(button)
		group_buttons[each[0]] = button

func choose_in_group(next: String, shape: String = "") -> void:
	if next != action:
		if not shape.is_empty():
			head = shape
		choose_action(next)
	elif not shape.is_empty():
		choose_head(shape)
	else:
		refresh()

# 0.0.9.9 (#335) : la fabrication choisie à la main, retenue par le monde (le détecteur d'objets la juge).
func _remember() -> void:
	if is_instance_valid(world) and world.has_method("remember_crafting"):
		world.remember_crafting(action, head)

func choose_head(next: String) -> void:
	head = next
	made_shown = {}
	hits = 0
	refresh()

const ROLES := {"tresser": ["fibres"], "tailler": ["pierre", "percuteur"], "fendre": ["manche", "eclat"], "assembler": ["fendu", "tete"], "ficeler": ["a_ficeler", "lien"], "nouer": ["filet", "bretelle"], "detresser": ["tresse"], "defaire": ["outil_fait"], "relier": ["outil_use", "lien"], "ecorcer": ["bois", "eclat"], "torche": ["baton_torche", "meche"], "archet": ["arc", "corde_arc"], "feu": ["pierres", "bois_feu", "amadou"], "epieu": ["hampe", "eclat"], "gourdin": ["massue", "eclat"], "pelote": ["baton_pelote", "boule_pelote", "fil_pelote"], "balle_fibres": ["boule_balle", "fil_balle"]}
# 0.0.8.21 (#207) : tresser 3 ficelles donne une cordelette ; Nouer : le sac en filet.
const ROLE_TITLES := {"fibres": "3 fibres (une ficelle) ou 3 ficelles (une cordelette), du même type", "percuteur": "Main droite : percuteur (un caillou)", "pierre": "Main gauche : pierre à tailler (silex ou calcaire, taille 3 à 5)",
	"filet": "Main gauche : 3 cordelettes du même type (les mailles)", "bretelle": "Main droite : 1 cordelette ou 1 liane (la bretelle)",
	"manche": "Main gauche : branche (2 à 5 cm, 40 cm à 1 m : un manche ; 1 à 2,5 cm, 15 à 40 cm : une navette)", "eclat": "Main droite : éclat tranchant",
	"fendu": "Main gauche : branche fendue", "tete": "Main droite : tête de hache ou de pioche",
	"a_ficeler": "Main gauche : hache ou pioche à ficeler", "lien": "Main droite : 3 ficelles du même type, ou 1 liane",
	"tresse": "Une ficelle (3 fibres) ou une cordelette (3 ficelles)", "outil_fait": "Une hache ou une pioche (finie ou à ficeler)",
	"outil_use": "Main gauche : hache ou pioche en pierre (usée ; une seule fois par outil)", "bois": "Main gauche : bâton ou bûche à écorcer, noisette à décortiquer ou pomme à éplucher", "casse": "Main droite : un caillou (il casse la coque)",
	"baton_torche": "Main gauche : un bâton (2 à 5 cm, 30 cm à 1,2 m)", "meche": "Main droite : 3 fibres du même type (la mèche)",
	"arc": "Main gauche : une branche fine (1 à 3 cm, 40 cm à 1,2 m)", "corde_arc": "Main droite : une cordelette",
	"baton_pelote": "Main gauche : un bâton fin (1 à 3 cm, 40 cm à 1,2 m)", "boule_pelote": "3 fibres du même type (la pelote)", "fil_pelote": "Main droite : une ficelle (elle attache la pelote au bâton)",
	"boule_balle": "Main gauche : 5 fibres du même type (la balle)", "fil_balle": "Main droite : une ficelle (enroulée autour de la balle)",
	"pierres": "4 cailloux (le cercle du feu)", "bois_feu": "Un bâton ou une bûche", "amadou": "De l'amadou : 3 fibres ou un morceau d'écorce",
	"hampe": "Main gauche : une longue branche droite (2 à 4,5 cm, 90 cm à 2,5 m)", "massue": "Main gauche : une branche ou une bûche épaisse (4 à 10 cm, 40 cm à 1 m)"}
const HOLD_ACTIONS := ["tresser", "fendre", "ficeler", "nouer", "detresser", "relier", "ecorcer", "epieu", "gourdin"]

# --- 0.0.8.104 (demande de l'utilisateur, 09.12 : « vraiment des images partout, le moins de texte possible ») ---
# Chaque rôle : une main en image (gauche : la main telle quelle, vue de dos ; droite : la même, retournée) et quelques mots ;
# la phrase entière (tailles, longueurs) au survol. Chaque objet proposé : son image, une petite indication dessous (taille,
# épaisseur et longueur, nombre), son nom entier au survol.
const ROLE_SHORT := {"fibres": "3 fibres ou 3 ficelles", "percuteur": "Percuteur", "pierre": "Pierre à tailler",
	"filet": "3 cordelettes", "bretelle": "Bretelle", "manche": "Branche", "eclat": "Éclat tranchant",
	"fendu": "Branche fendue", "tete": "Tête", "a_ficeler": "Outil à ficeler", "lien": "Lien",
	"tresse": "Ficelle ou cordelette", "outil_fait": "Outil", "outil_use": "Outil usé", "bois": "À écorcer ou éplucher",
	"casse": "Caillou", "baton_torche": "Bâton", "meche": "Mèche", "arc": "Branche fine", "corde_arc": "Cordelette", "baton_pelote": "Bâton fin", "boule_pelote": "3 fibres", "fil_pelote": "Ficelle", "boule_balle": "5 fibres", "fil_balle": "Ficelle",
	"pierres": "4 cailloux", "bois_feu": "Bois", "amadou": "Amadou", "hampe": "Longue branche", "massue": "Branche épaisse"}
const OPTIONAL_SHORT := {"eclat_aide": "+ éclat (facultatif)", "navette_aide": "+ navette (facultatif)", "resine_aide": "+ écorce de pin (facultatif)"}
const TILE_SIZE := Vector2(64, 78)

# 0.0.9.15 (#353, demande de l'utilisateur) : la ligne d'un rôle dit ce qu'il faut, avec ses détails (épaisseur, longueur…)
# au lieu du seul mot court ; « role » : un objet qui manque (rien ne convient) : un petit bouton loupe « Trouver cet objet »
# allume le détecteur pour lui seul (world_items.gd find_role).
static func role_detail(text: String) -> String:
	var detail := text
	for prefix in ["Main gauche : ", "Main droite : "]:
		if detail.begins_with(prefix):
			detail = detail.substr(prefix.length())
	return detail.left(1).to_upper() + detail.substr(1)

var find_buttons: Dictionary = {}

func _role_title(text: String, short: String, role: String = "", missing: bool = false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(6 * text_scale))
	row.tooltip_text = text
	var side := ""
	if text.begins_with("Main gauche"):
		side = "gauche"
	elif text.begins_with("Main droite"):
		side = "droite"
	if not side.is_empty():
		var picture := TextureRect.new()
		picture.name = "Main " + side
		picture.texture = ItemIcons.hand()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(30, 30) * text_scale
		picture.flip_h = side == "droite"
		picture.tooltip_text = text
		row.add_child(picture)
	var label := _label(role_detail(text) if not role.is_empty() else short, 15, Color(0.6, 0.85, 0.82))
	label.tooltip_text = text
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if missing and ObjectDetector.ROLES.get(action, []).has(role):
		var find := FindButton.new()
		find.name = "Trouver_" + role
		find.custom_minimum_size = Vector2(30, 30) * text_scale
		find.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		find.tooltip_text = "Trouver cet objet : le détecteur le cherche pour vous (%s)" % short.to_lower()
		find.pressed.connect(func() -> void:
			if world != null and world.has_method("find_role"):
				world.find_role(action, head, role))
		row.add_child(find)
		find_buttons[role] = find
	choice_box.add_child(row)

# 0.0.9.15 (#353) : le petit bouton « Trouver » : une loupe dessinée (pas de texte).
class FindButton extends Button:
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		flat = false

	func _draw() -> void:
		var center := size * Vector2(0.42, 0.42)
		var radius := minf(size.x, size.y) * 0.22
		var color := Color(1.0, 0.86, 0.45) if is_hovered() else Color(0.95, 0.92, 0.8)
		draw_arc(center, radius, 0.0, TAU, 24, color, maxf(2.0, size.x * 0.07), true)
		var from := center + Vector2(radius, radius) * 0.72
		draw_line(from, size * Vector2(0.8, 0.8), color, maxf(2.5, size.x * 0.1), true)

func _tile_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", roundi(5 * text_scale))
	row.add_theme_constant_override("v_separation", roundi(5 * text_scale))
	choice_box.add_child(row)
	return row

func _choice_tile(choice: Dictionary, parent: Node, pressed: Callable) -> Button:
	var button := Button.new()
	button.icon = ItemIcons.for_value(choice.value)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.text = choice_caption(choice)
	button.tooltip_text = choice.label
	button.custom_minimum_size = TILE_SIZE * text_scale
	button.add_theme_font_size_override("font_size", roundi(11 * text_scale))
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button

# Petite indication sous l'image : nombre (« × 6 »), épaisseur et longueur du bois, longueur, ou taille d'une pierre.
static func choice_caption(choice: Dictionary) -> String:
	var value: Dictionary = choice.get("value", {})
	var label: String = choice.get("label", "")
	var times := label.find("× ")
	if times >= 0:
		var count := label.substr(times + 2).get_slice(" ", 0)
		return "× " + count
	if value.has("epaisseur") and value.has("longueur"):
		return "Ø%s · %d cm" % [String.num(float(value.epaisseur), 1).replace(".", ","), roundi(float(value.longueur) * 100.0)]
	if value.has("longueur"):
		return "%d cm" % roundi(float(value.longueur) * 100.0)
	if value.has("taille"):
		return "taille %d" % int(value.taille)
	return ""
# 0.0.8.24 (demande de l'utilisateur : l'éclat était pris tout seul) : objets facultatifs, proposés ; sans eux, l'action se
# fait quand même, plus lentement.
const OPTIONAL_ROLES := {"tresser": ["eclat_aide"], "ficeler": ["navette_aide"], "torche": ["resine_aide"]}
# Rôle (Rules.more_choices) des objets proposés ; 0.0.8.25 : la navette, pour ficeler plus vite.
const OPTIONAL_KINDS := {"eclat_aide": "eclat", "navette_aide": "navette", "resine_aide": "resine"}

# 0.1.2.5 (#435) : les vrais temps, réglages compris (avant : « deux fois plus vite »).
func _optional_title(role: String) -> String:
	match role:
		"eclat_aide":
			return "Facultatif : un éclat tranchant pour tresser (%s ; à la main : %s)" % [_flakes_text(), _time_text(Rules.braid_seconds())]
		"navette_aide":
			return "Facultatif : une navette (un tour en %s ; à la main : %s)" % [_time_text(Rules.turn_seconds(true)), _time_text(Rules.turn_seconds(false))]
	return "Facultatif : de l'écorce de pin (une torche forte : 2 fois plus de lumière, %s au lieu de %s)" % [_burn_text(Fire.torch_minutes("torche_forte")), _burn_text(Fire.torch_minutes("torche"))]

static func _flakes_text() -> String:
	return "silex %s, autre éclat %s" % [_time_text(Rules.braid_seconds("silex")), _time_text(Rules.braid_seconds("eclat"))]

# 0.0.8.65 : Écorcer / Éplucher : un caillou dans la main droite pour une noisette (au lieu de l'éclat).
func _roles() -> Array:
	if action == "ecorcer" and picks.has("bois"):
		return ["bois", Rules.peel_tool_role(picks.bois.value)]
	return ROLES.get(action, [])

func _turn_seconds() -> float:
	return Rules.turn_seconds(picks.has("navette_aide"))

# 0.0.8.79 (#283) : la navette ou l'éclat choisi pour « role » s'use ; rend la phrase à ajouter s'il s'est cassé.
func _wear(role: String, amount: int = 1) -> String:
	if not picks.has(role):
		return ""
	var before: Dictionary = picks[role]
	var after := Rules.wear_helper(inventory, before, amount)
	if not after.is_empty():
		picks[role] = after
		return ""
	picks.erase(role)
	var text := "La navette s'est cassée." if before.value.get("objet", "") == "navette" else "%s s'est émoussé : il ne coupe plus." % Inventory.item_name(before.value)
	if world.has_method("_impact_sound") and world.get("player") != null:
		world._impact_sound(world.player.global_position)
	return " " + text

# La sorte de l'éclat choisi pour tresser : « silex », « eclat », ou vide (à la main).
func _blade() -> String:
	return Inventory.blade_kind(picks.eclat_aide.value.objet) if picks.has("eclat_aide") else ""

func _list(role: String) -> Array:
	# 0.0.8.8 : un éclat tranchant se taille dans une pierre de taille 2 à 5.
	if role == "pierre" and head == "eclat":
		return Rules.choices(inventory, "pierre_eclat")
	# 0.0.8.44 : la mèche (3 fibres) ; les cailloux et l'amadou du feu.
	if role == "meche" or role == "boule_pelote":
		return Rules.wick_choices(inventory)
	if role == "boule_balle":
		return Rules.ball_choices(inventory)
	if role in ["pierres", "amadou"]:
		return Rules.fire_choices(inventory, role)
	if role in ["fibres", "percuteur", "pierre"]:
		return Rules.choices(inventory, role)
	return Rules.more_choices(inventory, role)

func refresh() -> void:
	shown_turns = -1
	find_buttons = {}
	for child in choice_box.get_children():
		child.queue_free()
	_add_group_choices()
	var roles: Array = _roles()
	for role in roles:
		var list := _list(role)
		# Un même objet n'est jamais dans les deux mains.
		for other in roles:
			if other != role:
				list = list.filter(func(choice): return not _same(choice, picks.get(other, {})))
		_role_title(ROLE_TITLES[role], ROLE_SHORT.get(role, ROLE_TITLES[role]), role, list.is_empty())
		if list.is_empty():
			choice_box.add_child(_label("Rien qui convienne en main ou en poche." if inventory.mode == Inventory.SURVIVAL else "Rien qui convienne.", 14, Color(0.8, 0.8, 0.8)))
			# 0.0.8.64 (demande de l'utilisateur) : pourquoi le bois qu'on a ne convient pas (3 au plus).
			var reasons := 0
			for place in inventory.carried_places():
				var there: Dictionary = inventory.item(place[0], place[1])
				if reasons >= 3 or there.is_empty() or not there.has("pile"):
					continue
				var why := Rules.wood_refusal(role, Inventory.flat(there.objet, there.pile[-1]))
				if not why.is_empty():
					choice_box.add_child(_label("%s : %s." % [Inventory.item_name(there), why], 13, Color(0.95, 0.75, 0.55)))
					reasons += 1
			# 0.0.8.26 : un bâton trop long (une tige de noisetier fait 5 à 6 m) : le recouper au sol.
			if role == "manche":
				choice_box.add_child(_label("Un bâton trop long ? Posez-le et recoupez-le au sol (clic gauche maintenu dessus) : 40 cm à 1 m pour un manche.", 13, Color(0.85, 0.8, 0.6)))
		var tiles := _tile_row()
		for choice in list:
			var button := _choice_tile(choice, tiles, func(): pick(role, choice))
			button.set_pressed_no_signal(_same(choice, picks.get(role, {})))
	for role in OPTIONAL_ROLES.get(action, []):
		_role_title(_optional_title(role), OPTIONAL_SHORT[role])
		var offered := Rules.aid_choices(inventory, OPTIONAL_KINDS[role])
		if offered.is_empty():
			choice_box.add_child(_label(("Aucun%s en main ou en poche." if inventory.mode == Inventory.SURVIVAL else "Aucun%s.") % (" éclat tranchant" if role == "eclat_aide" else ("e écorce de pin" if role == "resine_aide" else "e navette")), 14, Color(0.8, 0.8, 0.8)))
		var optional_tiles := _tile_row()
		for choice in offered:
			# Cliquer encore sur l'éclat choisi le laisse de côté.
			var button := _choice_tile(choice, optional_tiles, func(): _toggle_optional(role, choice))
			button.set_pressed_no_signal(_same(choice, picks.get(role, {})))
	status.text = _hint()
	_show_hands()

func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return a.get("area") == b.get("area") and a.get("index") == b.get("index") and a.get("unit") == b.get("unit") and a.get("value") == b.get("value") and a.get("label") == b.get("label")

func ready_to_work() -> bool:
	for role in _roles():
		if not picks.has(role):
			return false
	return true

# Un temps tel qu'il est réglé (0.1.2.4) : « 3 s », « 0,6 s ».
static func _time_text(seconds: float) -> String:
	return str(snappedf(seconds, 0.01)).trim_suffix(".0").replace(".", ",") + " s"

# 0.1.2.5 (#274) : un geste du feu (Fire.FIRE_RULES), et ce que dure une flamme en heures du jeu (« 10 h »), réglages compris.
static func _fire_text(use: String) -> String:
	var rule: Array = Fire.FIRE_RULES[use]
	return _time_text(Rules.WorldRules.time(rule[0], rule[3]))

static func _burn_text(minutes: float) -> String:
	return Inventory.burn_text(minutes).trim_suffix(" 00")

func _hint() -> String:
	if not ready_to_work():
		return "Choisissez vos objets : ils viennent dans vos mains." + _owned_text()
	var text := ""
	match action:
		"tresser":
			var cordelette: bool = str(picks.fibres.get("fibres", "")).begins_with("ficelle_")
			var blade := _blade()
			text = "Clic gauche maintenu dans la scène (%s) : tresser %s de 33 cm." % [_time_text(Rules.braid_seconds(blade)), "une cordelette (plus épaisse)" if cordelette else "une ficelle"]
			text += " Avec un éclat tranchant (facultatif) : %s." % _flakes_text() if blade.is_empty() else " Avec l'éclat choisi (à la main : %s)." % _time_text(Rules.braid_seconds())
		"nouer":
			text = "Clic gauche maintenu dans la scène : une rangée de mailles toutes les %s ; relâchez pour finir (%d à %d rangées : plus il y en a, plus les mailles sont serrées)." % [_time_text(Rules.craft_seconds("rangee")), Inventory.BAG_ROWS.x, Inventory.BAG_ROWS.y]
		"tailler":
			var left := Rules.hits_for(picks.pierre.value, head) - hits
			text = "Cliquez dans la scène pour frapper : encore %d coup%s." % [left, "s" if left > 1 else ""]
		"fendre":
			text = "Clic gauche maintenu dans la scène (%s) : fendre le bout de la branche." % _time_text(Rules.craft_seconds("fendre"))
		"assembler":
			text = "Cliquez dans la scène : la tête glisse dans la fente."
		"detresser":
			text = "Clic gauche maintenu dans la scène (%s) : la ficelle redonne ses 3 fibres, la cordelette ses 3 ficelles." % _time_text(_hold_seconds())
		"torche":
			text = "Cliquez dans la scène : une torche (%s de lumière), ou une torche forte avec l'écorce de pin (2 fois plus de lumière, %s). Elle s'allume à un feu de camp." % [_burn_text(Fire.torch_minutes("torche")), _burn_text(Fire.torch_minutes("torche_forte"))]
		"archet":
			text = "Cliquez dans la scène : l'archet à feu (pour allumer un feu de camp)."
		"pelote":
			text = "Cliquez dans la scène : la pelote de fibres, au bout de sa ficelle. En main, agitez-la devant Nekoshi : il joue."
		"balle_fibres":
			text = "Cliquez dans la scène : la balle de fibres. En main, clic droit maintenu puis relâché : elle part (6 s : au plus loin), Nekoshi court après."
		"feu":
			text = "Cliquez dans la scène : un feu de camp (%s de bois), à poser au sol et à allumer à l'archet à feu." % _burn_text(Fire.start_minutes())
		"defaire":
			text = "Cliquez dans la scène : la tête, le manche (branche fendue) et ce qui reste du lien."
		"relier":
			text = "Clic gauche maintenu dans la scène (%s) : un lien neuf, l'outil retrouve des coups. Une seule fois par outil." % _time_text(_hold_seconds())
		"ecorcer":
			text = "Clic gauche maintenu dans la scène (%s) : une écorce part (1 à 5 selon l'épaisseur), le bois est plus léger. Une noisette se décortique avec un caillou, une pomme s'épluche avec un éclat." % _time_text(_hold_seconds())
		"epieu":
			text = "Clic gauche maintenu dans la scène (%s) : l'éclat taille la pointe de la branche en facettes (l'éclat perd %d usages). Ensuite, durcissez-la au-dessus d'un feu : elle durera deux fois plus." % [_time_text(_hold_seconds()), Rules.SPEAR_WEAR]
		"gourdin":
			text = "Clic gauche maintenu dans la scène (%s) : l'éclat écorce la poignée, le gros bout reste pour frapper." % _time_text(_hold_seconds())
		"ficeler":
			text = "Clic gauche maintenu dans la scène : un tour toutes les %s ; relâchez pour finir (%d à %d tours)." % [_time_text(_turn_seconds()), Rules.TURNS_MIN, Rules.TURNS_MAX]
			text += " Avec la navette choisie (à la main : %s)." % _time_text(Rules.turn_seconds(false)) if picks.has("navette_aide") else " Avec une navette (facultatif) : %s." % _time_text(Rules.turn_seconds(true))
	return text + _owned_text()

# 0.0.8.8 (demande de l'utilisateur) : combien on a déjà de ce qu'on fabrique (« Vous avez 2 têtes de pioche. »).
func _owned_text() -> String:
	var id := Rules.result_id(action, picks, head)
	if id.is_empty():
		return ""
	var count := Rules.owned(inventory, id)
	var name: String = "branche fendue" if id == "branche_fendue" else str(Inventory.ITEMS.get(id, {}).get("nom", "")).to_lower()
	if count > 1:
		name = "branches fendues" if id == "branche_fendue" else Inventory.plural_name({"objet": id})
	return "\nVous avez %d %s." % [count, name] if count > 0 else "\nVous n'en avez pas encore."

# --- Les mains ---

func _show_hands() -> void:
	if hands.size() < 2:
		return
	if is_instance_valid(shaped):
		shaped.queue_free()
		shaped = null
	_clear_strands()
	if action == "tresser":
		# Les fibres tendues entre les deux mains (_draw_strands), pas dans les paumes ; 0.0.8.75 : la ficelle qu'on vient
		# de tresser reste dans la main gauche.
		hands[0].show_item(made_shown)
		hands[1].show_item({})
		if picks.has("fibres"):
			_draw_strands(0.0)
		return
	var roles: Array = _roles()
	for index in range(2):
		var role: String = roles[index] if index < roles.size() else ""
		var value: Dictionary = picks[role].value if picks.has(role) else {}
		# 0.0.8.75 : ce qu'on vient de fabriquer reste dans la main gauche tant qu'on n'y a rien choisi d'autre.
		if index == 0 and value.is_empty():
			value = made_shown
		hands[index].show_item(value)
	if action != "tailler" or not picks.has("pierre") or hits == 0 or head == "eclat":
		return
	# Coup après coup : la pierre prend la forme de la tête (0.0.8.75 : dans la main gauche).
	hands[0].show_item({})
	shaped = MeshInstance3D.new()
	shaped.name = "PierreTaillee"
	var stone: Dictionary = picks.pierre.value
	shaped.mesh = StoneHeads.mesh(head, float(hits) / Rules.hits_for(stone, head), int(stone.get("forme", 1)))
	shaped.material_override = StoneHeads.material(Rules.KNAP_STONES.get(stone.objet, 1))
	shaped.scale = Vector3.ONE * StoneHeads.scale_for(head, int(stone.get("taille", 4)))
	shaped.position.y = 0.02
	hands[0].held.add_child(shaped)

# --- 0.0.8.6 (demande de l'utilisateur : l'animation d'avant n'était pas réaliste) : tresser ---
# Les 3 brins sont tendus d'une paume à l'autre ; en maintenant, la main droite roule et les brins s'enroulent en
# spirale, de plus en plus serrés, jusqu'à ne faire qu'une ficelle.
var strands: MeshInstance3D
var strand_material: StandardMaterial3D

func _clear_strands() -> void:
	if is_instance_valid(strands):
		strands.queue_free()
		strands = null

func _draw_strands(share: float) -> void:
	if not picks.has("fibres"):
		return
	if not is_instance_valid(strands):
		strands = MeshInstance3D.new()
		strands.name = "Brins"
		strands.mesh = ImmediateMesh.new()
		camera.add_child(strands)
	if strand_material == null:
		strand_material = StandardMaterial3D.new()
		strand_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		strand_material.roughness = 0.9
	strand_material.albedo_color = Inventory.ITEMS[picks.fibres.fibres].couleur
	var a: Vector3 = camera.to_local(hands[0].held.global_position) + Vector3(0.02, 0.01, 0.0)
	var b: Vector3 = camera.to_local(hands[1].held.global_position) + Vector3(-0.02, 0.01, 0.0)
	var along := b - a
	var side := along.cross(Vector3.BACK).normalized()
	var up := along.cross(side).normalized()
	var radius := lerpf(0.008, 0.0018, share)
	var twists := lerpf(0.4, 7.0, share)
	var width := lerpf(0.0012, 0.0018, share)
	var mesh: ImmediateMesh = strands.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, strand_material)
	var steps := 40
	for strand in range(3):
		var previous := Vector3.ZERO
		for step in range(steps + 1):
			var t := float(step) / steps
			# Serré au milieu, un peu plus lâche près des mains ; légère courbe vers le bas.
			var loose := radius * (0.6 + 0.4 * absf(t - 0.5) * 2.0)
			var angle := t * twists * TAU + strand * TAU / 3.0 + hold_time * 2.0
			var point := a + along * t + side * cos(angle) * loose + up * sin(angle) * loose - up * 0.015 * sin(PI * t)
			if step > 0:
				var lift := Vector3.UP * width
				for corner in [previous - lift, point - lift, point + lift, previous - lift, point + lift, previous + lift]:
					mesh.surface_set_normal(Vector3.BACK)
					mesh.surface_add_vertex(corner)
			previous = point
	mesh.surface_end()

# --- Faire l'action ---

func _scene_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if action in HOLD_ACTIONS:
		var was := holding
		holding = event.pressed and ready_to_work()
		if was and not holding:
			release_hold()
	elif event.pressed and ready_to_work():
		if action == "tailler":
			strike()
		elif action == "assembler":
			assemble()
		elif action == "torche":
			make_torch()
		elif action == "archet":
			make_bow()
		elif action == "pelote":
			make_pelote()
		elif action == "balle_fibres":
			make_ball()
		elif action == "feu":
			make_fire()
		elif action == "defaire":
			undo()

func _process(delta: float) -> void:
	if not visible:
		return
	if holding:
		match action:
			"tresser":
				step_braid(delta)
			"fendre":
				step_split(delta)
			"ficeler":
				step_bind(delta)
			"detresser", "relier", "ecorcer", "epieu", "gourdin":
				step_hold(delta)
			"nouer":
				step_knot(delta)
	for chip in chips.duplicate():
		if not is_instance_valid(chip):
			chips.erase(chip)
			continue
		var speed: Vector3 = chip.get_meta("speed")
		speed.y -= 3.0 * delta
		chip.set_meta("speed", speed)
		chip.position += speed * delta
		var life := float(chip.get_meta("life")) - delta
		chip.set_meta("life", life)
		if life <= 0.0:
			chip.queue_free()
			chips.erase(chip)

# Clic relâché pendant une action maintenue : tresser et fendre s'arrêtent (rien n'est fait) ; ficeler finit l'outil s'il
# a assez de tours.
func release_hold() -> bool:
	holding = false
	shown_turns = -1
	var done := false
	if action == "ficeler":
		done = finish_bind(floori(hold_time / _turn_seconds()))
	elif action == "nouer":
		done = finish_knot(floori(hold_time / Rules.craft_seconds("rangee")))
	hold_time = 0.0
	ring.progress = 0.0
	_rest_hands()
	if action == "tresser" and picks.has("fibres"):
		_draw_strands(0.0)
	return done

func _rest_hands() -> void:
	for hand in hands:
		hand.position = hand.rest
		hand.held.rotation = Vector3.ZERO
		hand.held.position = FirstPersonHand.PALM

# 0.1.2.4 (#274) : la durée d'un geste répété pendant un travail de « seconds » s : la sienne, ou tout le travail s'il est plus
# court (réglé dans le panneau de commandes) : le geste se fait et s'entend toujours une fois.
static func _period(own: float, seconds: float) -> float:
	return minf(own, seconds)

const ROLL_PERIOD := TAU / 10.0

func step_braid(delta: float) -> bool:
	if not ready_to_work():
		return false
	hold_time += delta
	# 0.0.8.21 (demande de l'utilisateur) : plus vite avec un éclat tranchant ; 0.1.2.5 : le silex est le meilleur.
	var blade := _blade()
	var seconds := Rules.braid_seconds(blade)
	var share := clampf(hold_time / seconds, 0.0, 1.0)
	ring.progress = share
	# Les mains tendent les brins (un peu plus écartées) ; la main droite roule d'avant en arrière.
	# 0.0.8.75 : la main droite roule vraiment (d'avant en arrière, en montant un peu) ; chaque roulement est annoncé.
	hands[0].position = hands[0].rest + Vector3(-0.015 * share, 0.0, 0.0)
	var turn := TAU / _period(ROLL_PERIOD, seconds)
	hands[1].position = hands[1].rest + Vector3(0.015 * share, 0.008 * sin(hold_time * turn), 0.014 * cos(hold_time * turn))
	if beat((hold_time - delta) * turn / TAU, hold_time * turn / TAU, 0.25):
		_impact()
	# 0.0.8.17 (#224) : les doigts pincent les brins ; la main droite roule (la pince s'ouvre et se ferme un peu).
	hands[0]._go_pose("pince", 1.0)
	hands[1]._go_pose("pince", 0.75 + 0.25 * sin(hold_time * turn))
	for hand in hands:
		hand._gesture_left = 0.2
	_draw_strands(share)
	# 0.0.8.8 (demande de l'utilisateur) : tresser des fibres d'ortie pique un peu (Survie), chaque seconde.
	# 0.1.2.4 (#274) : chaque seconde du temps d'origine : tresser plus vite ou plus lentement pique autant.
	if picks.fibres.fibres == "fibre_ortie" and world.has_method("hurt"):
		var origin: float = Rules.TIME_RULES[Rules.braid_work(blade)][2]
		var stings := floori(share * origin) - floori(clampf((hold_time - delta) / seconds, 0.0, 1.0) * origin)
		if stings > 0:
			world.hurt(Rules.WorldRules.points("points/ortie_tresser", Fibers.NETTLE_BRAID) * stings, "ortie")
	if hold_time < seconds:
		return false
	hold_time = 0.0
	holding = false
	ring.progress = 0.0
	_rest_hands()
	return braid()

func braid() -> bool:
	var choice: Dictionary = picks.get("fibres", {})
	if choice.is_empty() or not Rules.take_fibres(inventory, choice):
		status.text = "Il faut 3 fibres du même type."
		picks.erase("fibres")
		refresh()
		return false
	var cord := Rules.cord_for(choice.fibres)
	world.give_crafted(cord)
	var worn := _wear("eclat_aide")
	made_shown = Inventory.flat(cord.objet, cord.pile[0])
	var keep := Rules.choices(inventory, "fibres").filter(func(other): return other.get("fibres") == choice.fibres and other.get("creative", false) == choice.get("creative", false))
	if keep.is_empty():
		picks.erase("fibres")
	else:
		picks.fibres = keep[0]
	refresh()
	status.text = "%s tressée (33 cm). %s%s" % [Inventory.item_name(cord), _hint(), worn]
	return true

# --- 0.0.8.44 (#214, #209) : Faire une torche, Faire un archet à feu, Monter un feu (un clic chacun) ---
func make_torch() -> bool:
	var stick: Dictionary = picks.get("baton_torche", {})
	var wick: Dictionary = picks.get("meche", {})
	if stick.is_empty() or wick.is_empty() or not Rules.still_there(inventory, stick):
		status.text = "Le bâton ou la mèche n'est plus là."
		picks = {}
		refresh()
		return false
	var strong := picks.has("resine_aide") and Rules.still_there(inventory, picks.resine_aide)
	if not Rules.take_fibres(inventory, wick):
		status.text = "Il faut 3 fibres du même type pour la mèche."
		picks.erase("meche")
		refresh()
		return false
	if strong:
		Rules.take_choice(inventory, picks.resine_aide)
	var found := Rules.more_choices(inventory, "baton_torche").filter(func(other): return other.value == stick.value)
	if not stick.get("creative", false) and (found.is_empty() or not Rules.take_choice(inventory, found[0])):
		status.text = "Le bâton n'est plus là."
		picks = {}
		refresh()
		return false
	var made := Rules.torch_result(stick.value, strong)
	world.give_crafted(made)
	_finish_motion()
	if world.has_method("notebook_mark"):
		world.notebook_mark("torche_faite")
	picks = {}
	refresh()
	_made(made)
	status.text = "%s prête : allumez-la à un feu de camp (clic droit maintenu en le visant)." % Inventory.ITEMS[made.objet].nom
	return true

# 0.0.9.10 (#329) : Faire une pelote (un clic) : le bâton, 3 fibres (la pelote), la ficelle qui l'attache.
func make_pelote() -> bool:
	var stick: Dictionary = picks.get("baton_pelote", {})
	var ball: Dictionary = picks.get("boule_pelote", {})
	var cord: Dictionary = picks.get("fil_pelote", {})
	if stick.is_empty() or ball.is_empty() or cord.is_empty() or not Rules.still_there(inventory, stick) or not Rules.still_there(inventory, cord):
		status.text = "Le bâton, les fibres ou la ficelle ne sont plus là."
		picks = {}
		refresh()
		return false
	if not Rules.take_fibres(inventory, ball):
		status.text = "Il faut 3 fibres du même type pour la pelote."
		picks.erase("boule_pelote")
		refresh()
		return false
	Rules.take_choice(inventory, cord)
	var found := Rules.more_choices(inventory, "baton_pelote").filter(func(other): return other.value == stick.value)
	if not stick.get("creative", false) and (found.is_empty() or not Rules.take_choice(inventory, found[0])):
		status.text = "Le bâton n'est plus là."
		picks = {}
		refresh()
		return false
	var made := Rules.pelote_result(stick.value, str(ball.get("fibres", "")), cord.value)
	world.give_crafted(made)
	_finish_motion()
	if world.has_method("notebook_mark"):
		world.notebook_mark("pelote")
	picks = {}
	refresh()
	_made(made)
	status.text = "Pelote de fibres prête : prenez-la en main et agitez-la devant Nekoshi."
	return true

# 0.0.9.34 (#380) : Faire une balle (un clic) : 5 fibres du même type et la ficelle enroulée autour.
func make_ball() -> bool:
	var ball: Dictionary = picks.get("boule_balle", {})
	var cord: Dictionary = picks.get("fil_balle", {})
	if ball.is_empty() or cord.is_empty() or not Rules.still_there(inventory, cord):
		status.text = "Les fibres ou la ficelle ne sont plus là."
		picks = {}
		refresh()
		return false
	if not Rules.take_fibres(inventory, ball, Rules.BALL_FIBERS):
		status.text = "Il faut 5 fibres du même type pour la balle."
		picks.erase("boule_balle")
		refresh()
		return false
	Rules.take_choice(inventory, cord)
	var made := Rules.ball_result(str(ball.get("fibres", "")), cord.value)
	world.give_crafted(made)
	_finish_motion()
	if world.has_method("notebook_mark"):
		world.notebook_mark("balle")
	picks = {}
	refresh()
	_made(made)
	status.text = "Balle de fibres prête : en main, clic droit maintenu puis relâché pour la lancer."
	return true

func make_bow() -> bool:
	var stick: Dictionary = picks.get("arc", {})
	var cord: Dictionary = picks.get("corde_arc", {})
	if stick.is_empty() or cord.is_empty() or not Rules.still_there(inventory, stick) or not Rules.still_there(inventory, cord):
		status.text = "La branche ou la cordelette n'est plus là."
		picks = {}
		refresh()
		return false
	Rules.take_choice(inventory, cord)
	var found := Rules.more_choices(inventory, "arc").filter(func(other): return other.value == stick.value)
	if not stick.get("creative", false) and (found.is_empty() or not Rules.take_choice(inventory, found[0])):
		status.text = "La branche n'est plus là."
		picks = {}
		refresh()
		return false
	var bow := Rules.bow_result(stick.value, cord.value)
	world.give_crafted(bow)
	_finish_motion()
	if world.has_method("notebook_mark"):
		world.notebook_mark("archet")
	picks = {}
	refresh()
	_made(bow)
	status.text = "Archet à feu prêt : posez un feu de camp, puis visez-le, clic droit maintenu (%s) pour l'allumer." % _fire_text("allumer")
	return true

func make_fire() -> bool:
	var stones: Dictionary = picks.get("pierres", {})
	var wood: Dictionary = picks.get("bois_feu", {})
	var tinder: Dictionary = picks.get("amadou", {})
	if stones.is_empty() or wood.is_empty() or tinder.is_empty() or not Rules.still_there(inventory, wood):
		status.text = "Il manque les cailloux, le bois ou l'amadou."
		picks = {}
		refresh()
		return false
	var took_tinder: bool = Rules.take_fibres(inventory, tinder) if tinder.has("fibres") else Rules.take_choice(inventory, tinder)
	if not took_tinder or not Rules.take_stones(inventory, stones.get("creative", false)):
		status.text = "Il faut 4 cailloux et de l'amadou (3 fibres ou un morceau d'écorce)."
		picks = {}
		refresh()
		return false
	var found := Rules.more_choices(inventory, "bois_feu").filter(func(other): return other.value == wood.value)
	if not wood.get("creative", false) and (found.is_empty() or not Rules.take_choice(inventory, found[0])):
		status.text = "Le bois n'est plus là."
		picks = {}
		refresh()
		return false
	world.give_crafted(Rules.fire_result())
	_finish_motion("prise")
	if world.has_method("notebook_mark"):
		world.notebook_mark("feu_monte")
	picks = {}
	refresh()
	_made(Rules.fire_result())
	status.text = "Feu de camp monté : posez-le au sol (clic droit), puis allumez-le à l'archet à feu."
	return true

# --- 0.0.8.40 (#255 à #258) : Détresser, Défaire un outil, Refaire le lien, Écorcer ---
# Clic maintenu (Détresser, Refaire le lien, Écorcer) : les mains travaillent, l'anneau se remplit ; Défaire : un clic.
func _hold_seconds() -> float:
	match action:
		"detresser":
			return Rules.craft_seconds("detresser")
		"relier":
			return Rules.craft_seconds("relier")
		"ecorcer":
			if picks.has("bois") and Rules.PEELED.has(picks.bois.value.get("objet", "")):
				return Rules.craft_seconds(picks.bois.value.objet)
			return Rules.craft_seconds("ecorcer")
		"epieu", "gourdin":
			return Rules.craft_seconds(action)
	return 1.0

func step_hold(delta: float) -> bool:
	if not ready_to_work():
		return false
	hold_time += delta
	var seconds := _hold_seconds()
	ring.progress = clampf(hold_time / seconds, 0.0, 1.0)
	_hold_motion(delta)
	for hand in hands:
		hand._go_pose("pince" if action == "detresser" else "prise", 1.0)
		hand._gesture_left = 0.2
	if hold_time < seconds:
		return false
	hold_time = 0.0
	holding = false
	ring.progress = 0.0
	_rest_hands()
	match action:
		"detresser":
			return untwist()
		"relier":
			return relink()
		"ecorcer":
			return bark()
		"epieu", "gourdin":
			return carve()
	return false

# 0.0.8.83 (demande de l'utilisateur : les premières armes) : Tailler un épieu (la pointe taillée à l'éclat), Faire un
# gourdin (la poignée écorcée) : le bois devient l'arme ; l'éclat s'use (2 usages pour l'épieu, 1 pour le gourdin).
func carve() -> bool:
	var role := "hampe" if action == "epieu" else "massue"
	var wood: Dictionary = picks.get(role, {})
	if wood.is_empty() or not Rules.still_there(inventory, picks.get("eclat", {})):
		status.text = "Le bois ou l'éclat n'est plus là."
		picks = {}
		refresh()
		return false
	if not wood.get("creative", false) and not Rules.take_choice(inventory, wood):
		status.text = "Le bois n'est plus là."
		picks = {}
		refresh()
		return false
	var made := Rules.weapon_result(action, wood.value)
	world.give_crafted(made)
	var worn := _wear("eclat", Rules.SPEAR_WEAR if action == "epieu" else Rules.CLUB_WEAR)
	if world.has_method("notebook_mark"):
		world.notebook_mark(action)
	picks.erase(role)
	refresh()
	_made(made)
	if action == "epieu":
		status.text = "Épieu taillé : tenez sa pointe au-dessus d'un feu allumé (clic droit maintenu en visant le feu, %s) pour la durcir. Clic gauche : un coup d'estoc." % _fire_text("durcir")
	else:
		status.text = "Gourdin prêt : clic gauche pour frapper."
	status.text += worn
	return true


# 0.0.8.75 : chaque action maintenue a son propre geste (avant : la même petite poussée pour les trois).
const PEEL_PERIOD := 0.7
const TAP_PERIOD := 0.55
const UNTWIST_PERIOD := 0.5
# Le long du bois tenu dans la main gauche (il part vers la gauche et monte un peu), depuis la main droite.
const ALONG_WOOD := Vector3(-0.97, 0.24, 0.0)

func _hold_motion(delta: float) -> void:
	var seconds := _hold_seconds()
	match action:
		"relier":
			# Refaire le lien : les mêmes tours que pour ficeler, un par seconde.
			var period := _period(1.0, seconds)
			_wind(hold_time / period, (hold_time - delta) / period)
		"detresser":
			# La main droite pince près de la gauche, puis tire le brin en s'écartant (il se déroule).
			var period := _period(UNTWIST_PERIOD, seconds)
			var phase := hold_time / period
			var p := fposmod(phase, 1.0)
			var away := smoothstep(0.25, 0.8, p) * (1.0 - smoothstep(0.85, 1.0, p))
			hands[1].position = hands[1].rest + Vector3(-0.1 + 0.11 * away, 0.015 + 0.01 * sin(p * TAU), 0.02 * sin(p * TAU))
			if beat((hold_time - delta) / period, phase, 0.25):
				_impact()
		_:
			if _roles().has("casse"):
				# Décortiquer : le caillou de la main droite se lève, puis frappe la coque dans la paume gauche.
				var tap := _period(TAP_PERIOD, seconds)
				var phase := hold_time / tap
				var p := fposmod(phase, 1.0)
				var up := smoothstep(0.0, 0.55, p) * (1.0 - smoothstep(0.62, 0.78, p))
				hands[1].position = hands[0].rest + Vector3(0.09, 0.05 + 0.08 * up, 0.0)
				if beat((hold_time - delta) / tap, phase, 0.78):
					_impact()
				return
			# Écorcer, éplucher : l'éclat se pose loin sur le bois, mord, puis tire vers soi (l'écorce part) ; la main se
			# relève pour revenir.
			var period := _period(PEEL_PERIOD, seconds)
			var phase := hold_time / period
			var p := fposmod(phase, 1.0)
			var far := smoothstep(0.0, 0.25, p) if p < 0.3 else 1.0 - smoothstep(0.3, 0.75, p)
			var lifted := 1.0 - smoothstep(0.2, 0.3, p) if p < 0.5 else smoothstep(0.75, 0.9, p)
			hands[1].position = hands[1].rest + Vector3(-0.05, 0.015, 0.0) + ALONG_WOOD * (0.13 * far) + Vector3(0.0, 0.03 * lifted, 0.02 * lifted)
			if beat((hold_time - delta) / period, phase, 0.3):
				_impact()

# Des tours autour du haut du manche tenu dans la main gauche (ficeler, refaire le lien) : la main droite tourne, et
# tire un petit coup à la fin de chaque tour pour serrer (le moment annoncé). turns : en tours.
func _wind(turns: float, before: float) -> void:
	var p := fposmod(turns, 1.0)
	var angle := turns * TAU
	var tug := smoothstep(0.8, 0.92, p) * (1.0 - smoothstep(0.92, 1.0, p))
	var radius := 0.05 + 0.025 * tug
	hands[1].position = hands[0].rest + Vector3(0.12 + cos(angle) * radius, 0.1 + sin(angle) * 0.02, sin(angle) * radius)
	if beat(before, turns, 0.92):
		_impact()

func untwist() -> bool:
	var cord: Dictionary = picks.get("tresse", {})
	if cord.is_empty() or not Rules.take_choice(inventory, cord):
		status.text = "La ficelle n'est plus là."
		picks = {}
		refresh()
		return false
	var made := Rules.untwist_result(cord.value)
	world.give_crafted(made)
	if world.has_method("notebook_mark"):
		world.notebook_mark("detresser")
	picks.erase("tresse")
	refresh()
	_made(made)
	status.text = "Détressée : %d %s. %s" % [Inventory.count(made), Inventory.plural_name(made).to_lower(), _hint()]
	return true

func undo() -> bool:
	var tool: Dictionary = picks.get("outil_fait", {})
	if tool.is_empty() or not Rules.take_choice(inventory, tool):
		status.text = "L'outil n'est plus là."
		picks = {}
		refresh()
		return false
	var parts := Rules.undo_results(tool.value)
	if world.has_method("notebook_mark"):
		world.notebook_mark("defaire")
	for part in parts:
		world.give_crafted(part)
	_finish_motion("prise")
	picks = {}
	refresh()
	if not parts.is_empty():
		_made(parts[-1])
	status.text = "Défait : la tête, le manche%s." % (" et une ficelle usée" if parts.size() > 2 else "")
	return true

func relink() -> bool:
	var tool: Dictionary = picks.get("outil_use", {})
	var bind: Dictionary = picks.get("lien", {})
	if tool.is_empty() or bind.is_empty() or not Rules.still_there(inventory, tool):
		status.text = "L'outil ou le lien n'est plus là."
		picks = {}
		refresh()
		return false
	var creative: bool = bind.get("creative", false)
	var tied: bool = Rules.take_choice(inventory, bind) if bind.bind == "liane" else Rules.take_count(inventory, bind.bind, Rules.CORDS_PER_TOOL, creative)
	if not tied:
		status.text = "Il faut 3 ficelles du même type, ou une liane."
		picks.erase("lien")
		refresh()
		return false
	if not tool.get("creative", false):
		var found := Rules.more_choices(inventory, "outil_use").filter(func(other): return other.value == tool.value)
		if found.is_empty() or not Rules.take_choice(inventory, found[0]):
			status.text = "L'outil n'est plus là."
			picks = {}
			refresh()
			return false
	var made := Rules.relink_result(tool.value, bind.bind)
	world.give_crafted(made)
	if world.has_method("notebook_mark"):
		world.notebook_mark("relier")
	picks = {}
	refresh()
	_made(made)
	var one := Inventory.flat(made.objet, made.pile[0])
	status.text = "%s : lien refait (%d coups sur %d)." % [Inventory.item_name(one), Inventory.tool_left(one), Inventory.tool_durability(one)]
	return true

func bark() -> bool:
	var wood: Dictionary = picks.get("bois", {})
	var tool_role := Rules.peel_tool_role(wood.get("value", {}))
	if wood.is_empty() or not Rules.still_there(inventory, picks.get(tool_role, {})) or not Rules.take_choice(inventory, wood):
		status.text = "L'objet ou l'outil n'est plus là."
		picks = {}
		refresh()
		return false
	var fruit: bool = Rules.PEELED.has(wood.value.get("objet", ""))
	var made := Rules.peel_result(wood.value) if fruit else Rules.bark_result(wood.value)
	# 0.0.8.44 : l'écorce qui se détache (de pin : pour la torche forte) ; 0.0.8.65 : la coque ou les épluchures.
	world.give_crafted(Rules.peel_piece(wood.value) if fruit else Rules.bark_piece(wood.value))
	world.give_crafted(made)
	var worn := _wear(tool_role) if tool_role == "eclat" else ""
	if world.has_method("notebook_mark"):
		world.notebook_mark("eplucher" if fruit else "ecorcer")
	picks.erase("bois")
	if picks.has(tool_role) and not Rules.still_there(inventory, picks[tool_role]):
		picks.erase(tool_role)
	# 0.0.8.65 : un bois en partie écorcé reste choisi : on continue (clic maintenu encore une fois).
	if not fruit and int(made.pile[0].get("ecorce", 0)) == 0:
		for choice in _list("bois"):
			if choice.value == Inventory.flat(made.objet, made.pile[0]):
				picks.bois = choice
				break
	refresh()
	if not picks.has("bois"):
		_made(made)
	var one := Inventory.flat(made.objet, made.pile[0])
	if fruit:
		status.text = "%s. %s" % [Inventory.item_name(one), _hint()]
	elif int(one.get("ecorce", 0)) == 1:
		status.text = "%s (plus léger). %s" % [Inventory.item_name(one), _hint()]
	else:
		status.text = "%s : encore %d écorce%s à enlever. %s" % [Inventory.item_name(one), Inventory.bark_total(one) - Inventory.bark_removed(one), "s" if Inventory.bark_total(one) - Inventory.bark_removed(one) > 1 else "", _hint()]
	status.text += worn
	return true

# Tailler : un coup. 0.0.8.75 : la pierre est dans la main gauche, le percuteur de la main droite la frappe ; des éclats
# sautent, la pierre prend forme ; au dernier coup, la tête (dans la main gauche).
func strike() -> bool:
	if not ready_to_work() or not Rules.still_there(inventory, picks.pierre) or not Rules.still_there(inventory, picks.percuteur):
		status.text = "La pierre ou le percuteur n'est plus là."
		picks = {}
		refresh()
		return false
	hits += 1
	_strike_motion()
	if hits < Rules.hits_for(picks.pierre.value, head):
		_show_hands()
		status.text = _hint()
		return false
	var stone: Dictionary = picks.pierre.value
	var stone_slot := [picks.pierre.area, picks.pierre.index]
	if not picks.pierre.get("creative", false):
		inventory.take_unit(picks.pierre.area, picks.pierre.index, picks.pierre.unit)
	hits = 0
	var message := ""
	if head == "eclat":
		# 0.0.8.8 : un éclat tranchant ; la pierre, une taille plus petite, reste en main (la taille 2 est utilisée).
		var flaked: Array = Rules.flake_results(stone)
		var smaller: Dictionary = flaked[1]
		if not smaller.is_empty() and not picks.pierre.get("creative", false):
			var rest := inventory._merge_into(stone_slot[0], stone_slot[1], smaller)
			if not rest.is_empty():
				world.give_crafted(rest)
		world.give_crafted(flaked[0])
		message = "Un éclat tranchant%s." % ("" if not smaller.is_empty() else " (la pierre est entièrement utilisée)")
		if not smaller.is_empty() and picks.pierre.get("creative", false):
			picks.pierre.value = Inventory.flat(smaller.objet, smaller.pile[0])
		made_shown = Inventory.flat(flaked[0].objet, flaked[0].pile[0]) if smaller.is_empty() else {}
	else:
		var made: Array = Rules.knap_results(stone, head)
		made_shown = Inventory.flat(made[0].objet, made[0].pile[0])
		# 0.0.8.21 (signalé par l'utilisateur : on voyait « Éclat de silex » au lieu de la tête) : l'éclat d'abord, la tête
		# en dernier : elle arrive dans la première main (ce qu'on vient de faire), l'éclat passe dans l'autre.
		world.give_crafted(made[1])
		world.give_crafted(made[0])
		message = "%s taillée, et un éclat tranchant." % Inventory.item_name(Inventory.flat(made[0].objet, made[0].pile[0]))
		picks.erase("pierre")
	# Ce qui est fabriqué va dans la première main : le percuteur et la pierre ont pu changer de place.
	for role in ["percuteur", "pierre"]:
		if picks.has(role) and not picks[role].get("creative", false):
			var found := _relocate(role, picks[role])
			if found.is_empty() and role == "pierre":
				# La pierre plus petite : la même, une taille de moins.
				var list := _list("pierre").filter(func(c): return c.value.get("objet") == stone.objet and int(c.value.get("taille", 0)) == int(stone.get("taille", 0)) - 1)
				found = list[0] if not list.is_empty() else {}
			if found.is_empty():
				picks.erase(role)
			else:
				picks[role] = found
	refresh()
	status.text = "%s %s" % [message, _hint()]
	return true

# 0.0.8.75 : un vrai coup : le percuteur (main droite) part de haut, touche la pierre de la main gauche STRIKE_LEAD s
# après le clic (éclats, moment annoncé), rebondit et reste levé un instant, prêt pour le coup suivant, puis revient.
const STRIKE_LEAD := 0.07
const STRIKE_RAISED := Vector3(0.02, 0.09, 0.0)

func _strike_motion() -> void:
	if hands.size() < 2 or not is_inside_tree():
		_impact()
		return
	var hammer: Node3D = hands[1]
	var target: Vector3 = hands[0].rest + Vector3(0.075, 0.035, 0.0)
	# 0.0.8.17 (#224) : la main qui frappe serre fort son caillou, l'autre tient la pierre.
	hammer._go_pose("prise", 1.0)
	hammer._gesture_left = 1.0
	hands[0]._go_pose("prise", 0.8)
	hands[0]._gesture_left = 1.0
	var stone: Dictionary = picks.pierre.value
	var color: Color = StoneHeads.COLORS[Rules.KNAP_STONES.get(stone.objet, 1)]
	if _motion != null:
		_motion.kill()
	# Au premier coup, la main part déjà levée (l'élan) ; ensuite elle l'est restée.
	if hammer.position.y < hammer.rest.y + STRIKE_RAISED.y * 0.5:
		hammer.position = hammer.rest + STRIKE_RAISED
	hands[0].position = hands[0].rest
	_motion = create_tween()
	_motion.tween_property(hammer, "position", target, STRIKE_LEAD).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_motion.tween_callback(_strike_hit.bind(color))
	_motion.tween_property(hammer, "position", hammer.rest + STRIKE_RAISED, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_motion.tween_interval(0.45)
	_motion.tween_property(hammer, "position", hammer.rest, 0.22).set_ease(Tween.EASE_IN_OUT)

# Le percuteur touche : le son, les éclats, la main gauche encaisse le coup.
func _strike_hit(color: Color) -> void:
	# 0.0.8.76 : le son vient du moment annoncé (world_survival.gd _on_craft_impact).
	_impact()
	var jolt := create_tween()
	jolt.tween_property(hands[0], "position", hands[0].rest + Vector3(-0.006, -0.012, 0.0), 0.04)
	jolt.tween_property(hands[0], "position", hands[0].rest, 0.14).set_ease(Tween.EASE_OUT)
	var chip_material := StandardMaterial3D.new()
	chip_material.albedo_color = color
	for index in range(4):
		var chip := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * randf_range(0.004, 0.009)
		chip.mesh = box
		chip.material_override = chip_material
		chip.position = hands[0].rest + Vector3(0.04, 0.05, 0.0)
		chip.set_meta("speed", Vector3(randf_range(-0.15, 0.35), randf_range(0.2, 0.6), randf_range(-0.2, 0.2)))
		chip.set_meta("life", 0.5)
		camera.add_child(chip)
		chips.append(chip)

# --- 0.0.8.6 : Fendre, Assembler, Ficeler ---

# Fendre : clic maintenu ; la main droite enfonce l'éclat dans le bout de la branche par petits coups.
const SPLIT_PERIOD := 0.55

func step_split(delta: float) -> bool:
	if not ready_to_work():
		return false
	hold_time += delta
	var seconds := Rules.craft_seconds("fendre")
	var share := clampf(hold_time / seconds, 0.0, 1.0)
	ring.progress = share
	# 0.0.8.75 : de vrais petits coups : l'éclat se lève, s'abat sur le bout de la branche (moment annoncé), et s'enfonce
	# un peu plus à chaque coup.
	var period := _period(SPLIT_PERIOD, seconds)
	var phase := hold_time / period
	var p := fposmod(phase, 1.0)
	var up := smoothstep(0.0, 0.55, p) * (1.0 - smoothstep(0.62, 0.78, p))
	hands[1].position = hands[1].rest + Vector3(-0.045, 0.07 * up - 0.02 * share, 0.0)
	if beat((hold_time - delta) / period, phase, 0.78):
		_impact()
	# 0.0.8.17 (#224) : les deux mains serrent (la branche, l'éclat qu'on enfonce).
	for hand in hands:
		hand._go_pose("prise", 1.0)
		hand._gesture_left = 0.2
	if hold_time < seconds:
		return false
	hold_time = 0.0
	holding = false
	ring.progress = 0.0
	_rest_hands()
	return split()

func split() -> bool:
	var stick: Dictionary = picks.get("manche", {})
	if stick.is_empty() or not Rules.still_there(inventory, picks.get("eclat", {})) or not Rules.take_choice(inventory, stick):
		status.text = "La branche ou l'éclat n'est plus là."
		picks = {}
		refresh()
		return false
	var made := Rules.split_result(stick.value)
	world.give_crafted(made)
	var worn := _wear("eclat")
	picks.erase("manche")
	if picks.has("eclat") and not Rules.still_there(inventory, picks.eclat):
		picks.erase("eclat")
	refresh()
	_made(made)
	status.text = "%s : prête à recevoir une tête. %s%s" % [Inventory.item_name(Inventory.flat(made.objet, made.pile[0])), _hint(), worn]
	return true

# Assembler : un clic ; la main droite glisse la tête dans la fente.
func assemble() -> bool:
	var stick: Dictionary = picks.get("fendu", {})
	var stone: Dictionary = picks.get("tete", {})
	if stick.is_empty() or stone.is_empty() or not Rules.still_there(inventory, stick) or not Rules.still_there(inventory, stone):
		status.text = "La branche fendue ou la tête n'est plus là."
		picks = {}
		refresh()
		return false
	Rules.take_choice(inventory, stick)
	if not stone.get("creative", false):
		# La branche a pu être prise dans la même case : on retrouve la tête.
		var found := Rules.more_choices(inventory, "tete").filter(func(other): return other.value == stone.value)
		if found.is_empty() or not Rules.take_choice(inventory, found[0]):
			status.text = "La tête n'est plus là."
			picks = {}
			refresh()
			return false
	var made := Rules.assemble_result(stick.value, stone.value)
	world.give_crafted(made)
	# 0.0.8.17 (#224) : la tête, pincée, glisse dans la fente (0.0.8.75 : moment annoncé quand elle y est).
	_finish_motion()
	picks.erase("fendu")
	picks.erase("tete")
	# 0.0.8.21 (demande de l'utilisateur) : l'outil assemblé reste dans la main gauche, et on passe à Ficeler (l'étape
	# suivante), lui déjà choisi.
	var made_flat := Inventory.flat(made.objet, made.pile[0])
	action = "ficeler"
	for each in action_buttons:
		action_buttons[each].set_pressed_no_signal(each == action)
	if is_instance_valid(action_name):
		action_name.text = Rules.ACTION_NAMES.get(action, "")
	var found: Array = _list("a_ficeler").filter(func(other): return other.value == made_flat)
	if not found.is_empty():
		picks["a_ficeler"] = found[0]
	elif stick.get("creative", false):
		picks["a_ficeler"] = {"label": Inventory.item_name(made_flat), "value": made_flat, "area": "", "index": -1, "unit": -1, "creative": true}
	refresh()
	status.text = "%s : assemblée, dans la main gauche. Il reste à la ficeler (choisissez le lien)." % Inventory.item_name(made_flat)
	return true

# Ficeler : clic maintenu ; la main droite tourne autour du haut du manche, un tour toutes les TURN_SECONDS.
var shown_turns := -1

func step_bind(delta: float) -> bool:
	if not ready_to_work():
		return false
	hold_time += delta
	var seconds := _turn_seconds()
	var turns := mini(floori(hold_time / seconds), Rules.TURNS_MAX)
	ring.progress = float(turns) / Rules.TURNS_MAX + fmod(hold_time, seconds) / seconds / Rules.TURNS_MAX
	# 0.0.8.75 : la main droite tourne autour du haut du manche et serre à la fin de chaque tour (_wind).
	_wind(hold_time / seconds, (hold_time - delta) / seconds)
	# 0.0.8.17 (#224) : la main droite pince la ficelle en tournant, la gauche serre le manche.
	hands[1]._go_pose("pince", 1.0)
	hands[0]._go_pose("prise", 1.0)
	for hand in hands:
		hand._gesture_left = 0.2
	status.text = "Tours : %d (relâchez pour finir, %d au moins, %d au plus)." % [turns, Rules.TURNS_MIN, Rules.TURNS_MAX]
	# Chaque tour se voit sur le manche (le lien et ses tours sur l'outil de la main gauche).
	if turns != shown_turns:
		shown_turns = turns
		var preview: Dictionary = picks.a_ficeler.value.duplicate()
		if turns > 0:
			preview.lien = int(Rules.BINDS.get(picks.lien.bind, 1))
			preview.tours = turns
		hands[0].show_item(preview)
	if turns < Rules.TURNS_MAX:
		return false
	holding = false
	var done := finish_bind(turns)
	hold_time = 0.0
	ring.progress = 0.0
	_rest_hands()
	return done

func finish_bind(turns: int) -> bool:
	if turns < Rules.TURNS_MIN:
		status.text = "Pas assez de tours : %d au moins. Maintenez plus longtemps." % Rules.TURNS_MIN
		return false
	var tool: Dictionary = picks.get("a_ficeler", {})
	var bind: Dictionary = picks.get("lien", {})
	if tool.is_empty() or bind.is_empty() or not Rules.still_there(inventory, tool):
		status.text = "L'outil ou le lien n'est plus là."
		picks = {}
		refresh()
		return false
	var creative: bool = bind.get("creative", false)
	var tied := false
	if bind.bind == "liane":
		tied = Rules.take_choice(inventory, bind)
	else:
		tied = Rules.take_count(inventory, bind.bind, Rules.CORDS_PER_TOOL, creative)
	if not tied:
		status.text = "Il faut 3 ficelles du même type, ou une liane."
		picks.erase("lien")
		refresh()
		return false
	# L'outil a pu changer de place : on le retrouve.
	if not tool.get("creative", false):
		var found := Rules.more_choices(inventory, "a_ficeler").filter(func(other): return other.value == tool.value)
		if found.is_empty() or not Rules.take_choice(inventory, found[0]):
			status.text = "L'outil n'est plus là."
			picks = {}
			refresh()
			return false
	var made := Rules.bind_result(tool.value, bind.bind, turns)
	world.give_crafted(made)
	var worn := _wear("navette_aide", turns)
	picks = {}
	refresh()
	_made(made)
	status.text = "%s ficelée (%d tours) !%s" % [Inventory.item_name(Inventory.flat(made.objet, made.pile[0])), turns, worn]
	return true

# --- 0.0.8.21 (#207) : Nouer un sac en filet ---
# Clic maintenu : les deux mains font des nœuds (pincent, tirent), une rangée de mailles toutes les ROW_SECONDS ;
# relâcher (ou BAG_ROWS.y rangées) : le sac.
func step_knot(delta: float) -> bool:
	if not ready_to_work():
		return false
	hold_time += delta
	var seconds := Rules.craft_seconds("rangee")
	var rows := mini(floori(hold_time / seconds), Inventory.BAG_ROWS.y)
	ring.progress = clampf(hold_time / (seconds * Inventory.BAG_ROWS.y), 0.0, 1.0)
	# 0.0.8.75 : à chaque rangée, les mains se rejoignent (le nœud se fait), puis tirent d'un coup chacune de son côté
	# pour le serrer (moment annoncé) et reviennent.
	var phase := hold_time / seconds
	var p := fposmod(phase, 1.0)
	var near := smoothstep(0.0, 0.45, p) * (1.0 - smoothstep(0.55, 0.7, p))
	var pull := smoothstep(0.55, 0.7, p) * (1.0 - smoothstep(0.75, 1.0, p))
	var across := 0.07 * near - 0.03 * pull
	hands[0].position = hands[0].rest + Vector3(across, 0.025 * near, 0.0)
	hands[1].position = hands[1].rest + Vector3(-across, 0.025 * near, 0.0)
	if beat((hold_time - delta) / seconds, phase, 0.7):
		_impact()
	for hand in hands:
		hand._go_pose("pince", 0.7 + 0.3 * maxf(near, pull))
		hand._gesture_left = 0.2
	status.text = "Rangées de mailles : %d (relâchez pour finir, %d au moins, %d au plus)." % [rows, Inventory.BAG_ROWS.x, Inventory.BAG_ROWS.y]
	if rows < Inventory.BAG_ROWS.y:
		return false
	holding = false
	var done := finish_knot(rows)
	hold_time = 0.0
	ring.progress = 0.0
	_rest_hands()
	return done

func finish_knot(rows: int) -> bool:
	if rows < Inventory.BAG_ROWS.x:
		status.text = "Pas assez de rangées : %d au moins. Maintenez plus longtemps." % Inventory.BAG_ROWS.x
		return false
	var net: Dictionary = picks.get("filet", {})
	var strap: Dictionary = picks.get("bretelle", {})
	if net.is_empty() or strap.is_empty() or not Rules.net_ready(inventory, net, strap):
		status.text = "Il faut 3 cordelettes du même type, et une cordelette ou une liane pour la bretelle."
		picks = {}
		refresh()
		return false
	var strap_id: String = strap.bretelle
	var tied := false
	if strap_id == "liane":
		tied = Rules.take_choice(inventory, _relocate("bretelle", strap))
	else:
		tied = Rules.take_count(inventory, strap_id, 1, strap.get("creative", false))
	if not tied or not Rules.take_count(inventory, net.cordes, Rules.NET_CORDS, net.get("creative", false)):
		status.text = "Les cordelettes ou la liane ne sont plus là."
		picks = {}
		refresh()
		return false
	var made := Rules.bag_result(net.cordes, strap_id, rows)
	var worn: int = world.wear_crafted_bag(made) if world.has_method("wear_crafted_bag") else -1
	if worn < 0:
		world.give_crafted(made)
	picks = {}
	refresh()
	_made(made)
	var flat := Inventory.flat(made.objet, made.pile[0])
	var where: String = ["sur l'épaule : cases 7 à 10", "sur l'autre épaule : ses cases sont dans l'inventaire (I)"][worn] if worn >= 0 else "en main"
	status.text = "Sac en filet noué (%d rangées) : il porte %s. Il est %s." % [rows, Inventory.format_weight(Inventory.bag_capacity(flat)), where]
	return true

# --- Cases d'inventaire (demande de l'utilisateur) ---

func refresh_slots() -> void:
	if not is_instance_valid(slot_row):
		return
	# 0.0.8.21 (#207) : en Survie, aussi les cases du sac porté (7 à 10).
	var shown: Array = Inventory.HANDS + Inventory.POCKETS + (Inventory.BAG if inventory.bag_worn(0) else []) if inventory.mode == Inventory.SURVIVAL else inventory.bar_slots()
	while slots.size() < shown.size():
		var slot = InventoryUI.Slot.new(_slot_side(), true, roundi(10 * text_scale))
		slot.show_title = false
		slot.custom_minimum_size.y = slot.side + slot.font_px + 5.0
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_row.add_child(slot)
		slots.append(slot)
	for at in range(slots.size()):
		var slot: Control = slots[at]
		slot.visible = at < shown.size()
		if not slot.visible:
			continue
		var index: int = shown[at]
		var value := inventory.item("bar", index)
		var note := "" if value.is_empty() or inventory.mode == Inventory.CREATIVE else Inventory.format_weight(Inventory.stack_weight(value))
		slot.show_item(value, false, false, note)
	# Un peu d'espace entre les mains et les poches (Survie), comme la barre du jeu.
	if not is_instance_valid(slot_gap):
		slot_gap = Control.new()
		slot_gap.custom_minimum_size = Vector2(14, 0)
		slot_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_row.add_child(slot_gap)
	slot_row.move_child(slot_gap, mini(Inventory.HANDS.size(), slot_row.get_child_count() - 1))
	slot_gap.visible = inventory.mode == Inventory.SURVIVAL

# Taille des cases : celle de la barre du jeu.
func _slot_side() -> float:
	return roundf(InventoryUI.HUD_SLOT * text_scale)

# Centrée sur l'écran comme la barre du jeu ; poussée à droite seulement si elle toucherait le panneau.
func place_slot_row() -> void:
	if not is_instance_valid(slot_row) or not is_instance_valid(panel):
		return
	var width := slot_row.size.x
	var screen_width := root.size.x
	var left := maxf(screen_width * 0.5 - width * 0.5, panel.get_global_rect().end.x + PANEL_MARGIN * text_scale)
	slot_row.offset_left = left - screen_width * 0.5
	slot_row.offset_right = slot_row.offset_left + width

func _on_inventory_changed() -> void:
	if visible:
		refresh_slots()
