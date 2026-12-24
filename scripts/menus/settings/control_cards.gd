extends VBoxContainer
# 0.1.2.6 (#275, demande de l'utilisateur) : Paramètres → Contrôles, vue « Images » : une case par action (image, nom court,
# touches dessinées), rangées par partie. Elle ne change rien elle-même : un clic ouvre la fiche de l'action, qui est sa ligne
# de la vue « Texte » (app_controls.gd, open_control_sheet).
# Les cases d'une partie sont faites la première fois qu'on la montre. Une case = un seul bouton qui dessine tout.

const Controls = preload("res://scripts/menus/controls.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")

# Action → [image de assets/ui/menus, pastille, nom court (absent : celui de Controls.ACTIONS)]. Images touche_* :
# sources_blender/menus/generer_images_touches.py. Une action de plus : une ligne ici (tests/touches_images_test.gd le vérifie).
const CARDS := {
	"move_forward": ["touche_avancer"], "move_back": ["touche_reculer"], "move_left": ["touche_gauche", "", "À gauche"], "move_right": ["touche_droite", "", "À droite"],
	"jump": ["reglage_saut"], "crouch": ["reglage_baisser"], "sprint": ["reglage_courir"], "fly": ["reglage_voler"],
	"crouch_lower": ["reglage_baisser", "down", "Baissé : plus bas"], "crouch_higher": ["reglage_baisser", "up", "Baissé : plus haut"],
	"break_block": ["creuser"], "place_block": ["poser"], "brush_next": ["touche_pinceau", "", "Menu des actions"],
	"size_up": ["touche_geste", "plus"], "size_down": ["touche_geste", "minus"],
	"inventory": ["reglage_inventaire"], "crafting": ["tailler"], "detector": ["touche_detecteur", "", "Détecteur"], "animal_card": ["touche_fiche", "", "Fiche de l'animal"],
	"compass_next": ["boussole_cadran", "next", "Animal suivant"], "notebook": ["touche_carnet"], "map": ["reglage_carte"], "waypoint": ["reglage_partie"],
	"open_bag": ["sac_filet", "", "Ouvrir le sac"], "block_previous": ["touche_barre", "previous", "Case précédente"], "block_next": ["touche_barre", "next", "Case suivante"],
	"pick_up": ["main"], "choose_destination": ["touche_destination", "", "Où ranger"], "choose_bar_container": ["touche_sac_barre", "", "2e sac dans la barre"],
	"pick_aimed": ["touche_viser", "", "Prendre en main"], "gather": ["recuperer_materiaux", "", "Prendre une poignée"], "throw": ["touche_jeter", "", "Jeter"],
	"delete_item": ["touche_supprimer", "", "Supprimer le tas"], "show_details": ["touche_details", "", "Détails"],
	"speed_up": ["reglage_mouvements", "up"], "speed_down": ["reglage_mouvements", "down"], "walk_up": ["reglage_marche", "up"], "walk_down": ["reglage_marche", "down"],
	"run_up": ["reglage_courir", "up"], "run_down": ["reglage_courir", "down"], "break_up": ["creuser", "up"], "break_down": ["creuser", "down"],
	"place_up": ["poser", "up"], "place_down": ["poser", "down"],
	"move_reset": ["reglage_mouvements", "reset"], "walk_reset": ["reglage_marche", "reset"], "run_reset": ["reglage_courir", "reset"],
	"break_reset": ["creuser", "reset"], "place_reset": ["poser", "reset"], "speed_reset_all": ["reglage_vitesses", "reset"],
	"commands": ["reglage_vitesses", "", "Commandes"], "worlds_menu": ["reglage_mondes"], "world_info_page": ["infos_jeu", "", "Infos du monde"],
	"change_view": ["reglage_vue"], "go_home": ["touche_depart", "", "Point de départ"],
}
# Touches réservées (Controls.MENU_KEYS) : montrées, pas modifiables.
const MENU_CARDS := {"Pause": ["touche_pause"]}

var app: Control
# Partie → {"box", "flow"} ; action (ou touche réservée) → sa case.
var groups: Dictionary = {}
var cards: Dictionary = {}

func setup(menu: Control) -> void:
	app = menu
	app._sep(self, 14)
	for group: String in Controls.GROUPS.keys() + ["Menus"]:
		var box := VBoxContainer.new()
		box.visible = false
		app._sep(box, 6)
		add_child(box)
		groups[group] = {"box": box, "flow": null}

# Montre ces actions (et les touches réservées) ; les autres cases sont cachées.
func show_actions(shown: Dictionary, menus: bool) -> void:
	for group: String in Controls.GROUPS:
		var any: bool = Controls.GROUPS[group].any(func(action: String) -> bool: return shown.has(action))
		groups[group].box.visible = any
		if any:
			_fill(group, Controls.GROUPS[group])
			for action: String in Controls.GROUPS[group]:
				cards[action].visible = shown.has(action)
	groups.Menus.box.visible = menus
	if menus:
		_fill("Menus", MENU_CARDS.keys())

func refresh(action: String) -> void:
	if cards.has(action):
		cards[action].update()

func _fill(group: String, actions: Array) -> void:
	if groups[group].flow != null:
		return
	var box: VBoxContainer = groups[group].box
	app._explanation(box, group)
	box.get_child(-1).theme_type_variation = "OrbSection"
	if group != "Menus":
		app._add_group_reset(box.get_child(-1), group, false)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	box.add_child(flow)
	groups[group].flow = flow
	for action: String in actions:
		var card := Card.new()
		card.app = app
		card.action = action
		card.disabled = group == "Menus"
		flow.add_child(card)
		card.pressed.connect(func() -> void: app.open_control_sheet(card.action))
		app._sounds().attach(card)
		cards[action] = card


# Une case : tout est dessiné par ce bouton (image, pastille, nom, touches).
class Card extends Button:
	const WIDTH := 148.0
	const PICTURE := 64.0
	const PAD := 7.0
	# Touches : claires dans tous les thèmes, comme de vraies touches ; ce qu'on presse de la souris est orange.
	const KEY := Color("#f5efe2")
	const KEY_EDGE := Color("#8f7fb5")
	const INK := Color("#241638")
	const HOT := Color("#e06a14")
	const BADGES := {"up": Color("#23814a"), "plus": Color("#23814a"), "down": Color("#b4500f"), "minus": Color("#b4500f"),
		"reset": Color("#3a5fb0"), "previous": Color("#3a5fb0"), "next": Color("#3a5fb0")}

	var app: Control
	var action := ""
	var picture: Texture2D
	var badge := ""
	var title := TextParagraph.new()
	# Touches placées : [genre (« key », « mouse », « sign », « none »), rectangle, texte ou bouton de souris].
	var keys: Array = []
	var picture_side := 0.0
	var key_font := 12
	var _measuring := false

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _notification(what: int) -> void:
		# En arrivant dans le menu, puis à chaque taille ou thème changé.
		if what == NOTIFICATION_THEME_CHANGED and not _measuring and not action.is_empty() and is_inside_tree():
			update()

	# Combinaisons à montrer : celles enregistrées (la touche réservée : son nom).
	func combos() -> Array:
		return Controls.options(app.settings.controls[action]).filter(Controls.complete) if Controls.ACTIONS.has(action) else []

	func update() -> void:
		if action.is_empty():
			return
		_measuring = true
		var spec: Array = CARDS.get(action, MENU_CARDS.get(action, ["reglage_touches"]))
		picture = MenuImages.texture(spec[0])
		badge = spec[1] if spec.size() > 1 else ""
		var full: String = Controls.ACTIONS[action].label if Controls.ACTIONS.has(action) else action
		var reserved := not Controls.ACTIONS.has(action)
		var all := combos()
		tooltip_text = "%s : %s" % [full, _reserved_key() + "\nTouche réservée, non modifiable" if reserved else Controls.label({"options": all})]
		accessibility_name = tooltip_text
		var text: float = app._text_scale()
		var zone: float = maxf(app._element_scale(), text)
		var font := get_theme_font("font")
		key_font = UiTheme.scaled(18, text)
		picture_side = PICTURE * zone
		var pad: float = PAD * app._element_scale()
		var width: float = WIDTH * zone
		title.clear()
		title.alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.width = width - 2.0 * pad
		title.add_string(spec[2] if spec.size() > 2 else full, font, UiTheme.scaled(18, text))
		var top := pad + picture_side + 4.0 + title.get_size().y + 6.0
		keys.clear()
		if reserved:
			top = _place([["key", _reserved_key()]], font, top, width, pad)
		elif all.is_empty():
			top = _place([["none", "Aucune"]], font, top, width, pad)
		for combo: Dictionary in all:
			top = _place(_tokens(combo), font, top, width, pad)
		custom_minimum_size = Vector2(width, ceilf(top + pad - 4.0))
		_measuring = false
		queue_redraw()

	func _reserved_key() -> String:
		for entry: Array in Controls.MENU_KEYS:
			if entry[0] == action:
				return entry[1]
		return ""

	# « Maj + Y » puis, avec une flèche, l'étape suivante.
	func _tokens(combo: Dictionary) -> Array:
		var tokens := []
		for step in range(combo.steps.size()):
			if step > 0:
				tokens.append(["sign", "→"])
			for index in range(combo.steps[step].size()):
				if index > 0:
					tokens.append(["sign", "+"])
				var part: Dictionary = combo.steps[step][index]
				tokens.append(["mouse", part.mouse] if part.has("mouse") else ["key", Controls.part_label(part)])
		return tokens

	func _token_size(token: Array, font: Font) -> Vector2:
		var height := key_font * 1.75
		if token[0] == "mouse":
			# La molette tournée : une flèche à côté de la souris ; les boutons du pouce : leur numéro.
			return Vector2(key_font * (2.0 if token[1] in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] else 1.3), height)
		var wide := font.get_string_size(token[1], HORIZONTAL_ALIGNMENT_LEFT, -1, key_font).x
		return Vector2(ceilf(wide) + 2.0, height) if token[0] == "sign" else Vector2(maxf(height, ceilf(wide) + key_font * 0.75), height)

	# Une combinaison au milieu de la case, sur plusieurs lignes si elle est trop longue ; rend le bas.
	func _place(tokens: Array, font: Font, top: float, width: float, pad: float) -> float:
		var gap := 3.0
		var room := width - 2.0 * pad
		var line := []
		var used := 0.0
		# Un dernier, vide : pose la ligne en cours.
		for token: Array in tokens + [[]]:
			var size_of := Vector2.ZERO if token.is_empty() else _token_size(token, font)
			size_of.x = minf(size_of.x, room)
			if token.is_empty() or (not line.is_empty() and used + gap + size_of.x > room):
				var x := (width - used) / 2.0
				for entry: Array in line:
					keys.append([entry[0][0], Rect2(Vector2(x, top), entry[1]), entry[0][1]])
					x += entry[1].x + gap
				top += key_font * 1.75 + 4.0
				line = []
				used = 0.0
			if not token.is_empty():
				used += size_of.x + (gap if not line.is_empty() else 0.0)
				line.append([token, size_of])
		return top

	func _draw() -> void:
		var font := get_theme_font("font")
		var colors: Dictionary = UiTheme.palette(app.settings.values.theme_mode)
		# La case peut être plus haute que son contenu (la même hauteur pour toute la rangée) : les touches restent en bas.
		var left := (size.x - custom_minimum_size.x) / 2.0
		var pad: float = PAD * app._element_scale()
		var ink := get_theme_color("font_disabled_color" if disabled else ("font_pressed_color" if get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED] else "font_color"))
		if picture != null:
			var where := Rect2((size.x - picture_side) / 2.0, pad, picture_side, picture_side)
			draw_texture_rect(picture, where, false)
			if not badge.is_empty():
				_draw_badge(where.end - Vector2.ONE * picture_side * 0.13, picture_side * 0.2)
		title.draw(get_canvas_item(), Vector2(left + pad, pad + picture_side + 4.0), ink)
		draw_set_transform(Vector2(left, size.y - custom_minimum_size.y))
		for entry: Array in keys:
			var rect: Rect2 = entry[1]
			match entry[0]:
				"mouse":
					_draw_mouse(rect, entry[2], font)
				"sign":
					_draw_text(font, rect, entry[2], ink)
				"none":
					var empty := StyleBoxFlat.new()
					empty.bg_color = Color.TRANSPARENT
					empty.set_corner_radius_all(roundi(key_font * 0.3))
					empty.set_border_width_all(1)
					empty.border_color = colors.text_dim
					draw_style_box(empty, rect)
					_draw_text(font, rect, entry[2], ink)
				_:
					draw_style_box(_key_box(), rect)
					_draw_text(font, Rect2(rect.position, rect.size - Vector2(0, key_font * 0.14)), entry[2], INK)
		draw_set_transform(Vector2.ZERO)

	func _key_box() -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = KEY
		box.border_color = KEY_EDGE
		box.set_border_width_all(1)
		box.border_width_bottom = maxi(2, roundi(key_font * 0.22))
		box.set_corner_radius_all(roundi(key_font * 0.3))
		return box

	# Un texte au milieu ; trop long (nom de touche rare) : plus petit.
	func _draw_text(font: Font, rect: Rect2, text: String, color: Color) -> void:
		var side := key_font
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, side).x
		if wide > rect.size.x:
			side = maxi(6, int(side * (rect.size.x - 4.0) / wide))
		var base := rect.position.y + (rect.size.y + font.get_ascent(side) - font.get_descent(side)) / 2.0
		draw_string(font, Vector2(rect.position.x, base), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, side, color)

	# Une souris vue de dessus ; en orange : le bouton à presser, ou la molette et son sens.
	func _draw_mouse(rect: Rect2, button: int, font: Font) -> void:
		var turning := button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		var body := Rect2(rect.position + Vector2(0, 1), Vector2(key_font * 1.3, rect.size.y - 2.0))
		var radius := roundi(body.size.x * 0.48)
		var box := StyleBoxFlat.new()
		box.bg_color = KEY
		box.set_corner_radius_all(radius)
		draw_style_box(box, body)
		var middle := body.position.x + body.size.x / 2.0
		var split := body.position.y + body.size.y * 0.45
		if button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var half := StyleBoxFlat.new()
			half.bg_color = HOT
			var on_left := button == MOUSE_BUTTON_LEFT
			half.corner_radius_top_left = radius if on_left else 0
			half.corner_radius_top_right = 0 if on_left else radius
			draw_style_box(half, Rect2(body.position.x if on_left else middle, body.position.y, body.size.x / 2.0, body.size.y * 0.45))
		var line := maxf(1.0, key_font * 0.08)
		draw_line(Vector2(body.position.x, split), Vector2(body.end.x, split), KEY_EDGE, line)
		draw_line(Vector2(middle, body.position.y), Vector2(middle, split), KEY_EDGE, line)
		var edge := StyleBoxFlat.new()
		edge.draw_center = false
		edge.set_corner_radius_all(radius)
		edge.border_color = INK
		edge.set_border_width_all(maxi(1, roundi(line)))
		draw_style_box(edge, body)
		var wheel := StyleBoxFlat.new()
		wheel.bg_color = HOT if turning or button == MOUSE_BUTTON_MIDDLE else KEY_EDGE
		wheel.set_corner_radius_all(roundi(key_font * 0.2))
		var wide := key_font * (0.44 if turning or button == MOUSE_BUTTON_MIDDLE else 0.26)
		draw_style_box(wheel, Rect2(middle - wide / 2.0, body.position.y + body.size.y * 0.13, wide, body.size.y * 0.27))
		if turning:
			var way := -1.0 if button == MOUSE_BUTTON_WHEEL_UP else 1.0
			_draw_triangle(Vector2(body.end.x + key_font * 0.38, rect.get_center().y), Vector2(0, way) * key_font * 0.34, HOT)
		elif button in [MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
			var low := Rect2(body.position.x, split, body.size.x, body.end.y - split)
			draw_circle(low.get_center(), low.size.y * 0.42, HOT, true, -1.0, true)
			draw_string(font, Vector2(low.position.x, low.get_center().y + key_font * 0.26), "4" if button == MOUSE_BUTTON_XBUTTON1 else "5", HORIZONTAL_ALIGNMENT_CENTER, low.size.x, roundi(key_font * 0.72), Color.WHITE)

	# Triangle plein pointé vers « way » (sa longueur : la moitié de la hauteur).
	func _draw_triangle(center: Vector2, way: Vector2, color: Color) -> void:
		var side := way.orthogonal()
		draw_colored_polygon(PackedVector2Array([center + way, center - way * 0.8 + side, center - way * 0.8 - side]), color)

	# Pastille en bas à droite de l'image : plus, moins, par défaut, avant, après.
	func _draw_badge(center: Vector2, radius: float) -> void:
		draw_circle(center, radius * 1.18, Color.WHITE, true, -1.0, true)
		draw_circle(center, radius, BADGES[badge], true, -1.0, true)
		var arm := radius * 0.55
		match badge:
			"up", "down":
				_draw_triangle(center, Vector2(0, -arm if badge == "up" else arm), Color.WHITE)
			"previous", "next":
				_draw_triangle(center, Vector2(-arm if badge == "previous" else arm, 0), Color.WHITE)
			"plus", "minus":
				draw_line(center - Vector2(arm, 0), center + Vector2(arm, 0), Color.WHITE, radius * 0.3)
				if badge == "plus":
					draw_line(center - Vector2(0, arm), center + Vector2(0, arm), Color.WHITE, radius * 0.3)
			"reset":
				draw_arc(center, arm, -PI * 0.1, PI * 1.45, 20, Color.WHITE, radius * 0.22, true)
				_draw_triangle(center + Vector2(arm, 0), Vector2(0, -radius * 0.34), Color.WHITE)
